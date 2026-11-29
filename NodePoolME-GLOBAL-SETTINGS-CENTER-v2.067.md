# NodePoolME 第二批施工报告｜Global Settings Center

- 版本：**v2.067**
- 分支：`main`
- 源码提交：`bdf5dbae6b410a292279d9b4388018850e96ce94`
- 上一版基线：`3220e741702edae9f6a4fa6b9d9967e30fec82fd`（v2.066）
- 施工范围：只完成全局配置中心，不进入第三批任务调度中心，不重构五大导航 UI
- 结论：唯一权威默认源、统一读写服务、三级恢复默认、前端设置中心改造、数据保护与全量回归均已完成

## 一、原有配置体系的问题

审查 `backend/config.py`、`backend/settings_center/`、`backend/scheduler/`、`backend/health/`、`backend/business/`、`backend/competition/`、`backend/nodepool/`、`backend/testers/`、`backend/subscription_release/`、`backend/unified_subscription/`、所有 settings 表读取点、设置页面与配置 API 后，确认：

1. **三套并行定义**：`settings_center/registry.py`、`management.py`、`overview.py` 各自维护模块和字段，设置中心内部先出现漂移。
2. **默认值散落**：`config.DEFAULT_SETTINGS`、`quality/calculator.py`、`quality/store.py`、`competition/store.py` 多处重复默认；前端还维护了 `4 / 50 / 75 / Asia/Shanghai` 等回退值。
3. **默认与用户值不可区分**：`db.init_db()` 把所有默认值全量播种进 `settings` 表，导致“用户改过”与“从未修改”无法判断，恢复默认也缺少可靠边界。
4. **读取点各自带字面默认**：P1/P2/P3 执行器大量使用 `db.get_int(key, 字面默认)`，配置中心改了值，执行器仍可能走旧默认。
5. **恢复能力不完整**：原 API 只有模块读取、模块保存、模块恢复，没有单参数恢复和全局恢复；前端只有“恢复本模块”，不能覆盖模块注册的全部字段。
6. **前端假保存风险**：部分页面保存后只更新本地状态；P4 页面还有独立硬编码回退，后端失败时界面仍可能显示已保存。
7. **旧配置残留**：`test_on_start` 已无自动检测入口却仍在注册表；`p4_weights / p4_window_days / p4_timezone / latency_dual_enabled` 是被新方案替代的旧键。

## 二、新配置中心架构

### 唯一权威源

`backend/settings_center/catalog.py` 是全站唯一标量配置注册表，当前注册 **9 个模块、50 个可编辑标量字段**。每条字段包含：

- 唯一 `key`、所属 `module`、分组 `group`
- 参数名称与说明
- 数据类型、默认值、最小值/最大值/步长/单位/可选项/最大长度
- 当前有效值（由 service 计算，不在 catalog 另存第二份）
- 生效方式、应用时机、是否需要重启、权威归属、实际读取入口
- 是否允许用户修改

默认值只写在 catalog。`config.DEFAULT_FILTER_KEYWORDS`、`quality/calculator.py::DEFAULT_SETTINGS`、`competition/store.py` 的默认投影都从 catalog 派生，不再构成第二套默认。

### 唯一读写服务

`backend/settings_center/service.py` 是唯一标量读写入口：

- `raw_settings()`：只读 `settings` 表中的用户覆盖行。
- `effective_value()`：无行返回注册默认；损坏、越界、非法选项安全回退注册默认。
- `get_int/get_float/get_bool/get_str/get_list`：所有执行器、调度器和业务服务的统一读取入口。
- `write_values()`：**值等于注册默认时删除行，而不是写入默认行**；表里只保留真实用户差异。
- `reset_keys/reset_module/reset_all`：三级恢复统一走这里。
- `prune_legacy_defaults()`：启动时只清理“存储值等于注册默认”的标量种子行和明确废弃键，不动记录与历史。

### 统一管理编排

`management.py` 的 `EDITABLE_SPECS` 全部由 catalog 生成，不再手写字段清单。模块详情从 service 取有效值和 `configured` 状态；保留并集中跨字段校验：

- runtime：单标签并发 ≤ 全局并发；请求间隔上限 ≥ 下限。
- business：结果有效期 ≥ 检测周期。
- quality：优 > 良 > 最低线；成熟有效天数 ≤ 7。
- competition：保留分 ≤ 候选分。

新增 API：

- `POST /api/settings-center/fields/{key}/defaults`：单参数恢复。
- `POST /api/settings-center/modules/{module}/defaults`：模块恢复。
- `POST /api/settings-center/defaults`：全局恢复。

原有模块读取/保存接口保留，但全部改为 catalog + service 驱动。

## 三、配置模块与字段清单

新库启动后没有 settings 种子行，以下“当前值”即注册默认的实际生效值。用户修改后，当前值来自 settings 表中的真实覆盖，不再由前端另行维护。

### 全局运行与调度（`runtime`，10 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `global_concurrency` | 全局并发上限 | int | 10 | 10 | 1–300个 | 下一轮任务读取（next_cycle） |
| `group_concurrency` | 单标签并发上限 | int | 5 | 5 | 1–100个 | 下一轮任务读取（next_cycle） |
| `ip_concurrency` | 同 IP 并发上限 | int | 1 | 1 | 1–10个 | 下一轮任务读取（next_cycle） |
| `subnet_concurrency` | 同网段并发上限 | int | 2 | 2 | 1–20个 | 下一轮任务读取（next_cycle） |
| `request_interval_min_ms` | 随机间隔下限 | int | 200 | 200 | 0–10000ms | 下一轮任务读取（next_cycle） |
| `request_interval_max_ms` | 随机间隔上限 | int | 800 | 800 | 0–10000ms | 下一轮任务读取（next_cycle） |
| `test_interval_minutes` | 完整检测周期 | int | 30 | 30 | 1–1440分钟 | 下一轮任务读取（next_cycle） |
| `fail_threshold` | 连续失败阈值 | int | 3 | 3 | 1–20次 | 下一轮任务读取（next_cycle） |
| `history_days` | 历史/日志保留天数 | int | 30 | 30 | 7–365天 | 下一维护周期与后续日志写入读取（next_maintenance） |
| `dispersion_mask` | 相似节点分散粒度 | int | 24 | 24 | 8 / 16 / 24 / 32 | 下一轮任务读取（next_cycle） |

### 基础健康检测（`health`，10 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `latency_test_url` | P1 延迟目标 1 链接 | url | http://www.google.com/favicon.ico | http://www.google.com/favicon.ico | ≤500 字 | 下一轮任务读取（next_cycle） |
| `latency_test_name` | P1 延迟目标 1 名称 | text | Google | Google | ≤16 字 | 下一轮任务读取（next_cycle） |
| `sub_max_latency` | P1 延迟目标 1 上限 | int | 1000 | 1000 | 0–60000ms | 下一轮任务读取（next_cycle） |
| `latency_test_url2` | P1 延迟目标 2 链接 | url | http://www.wikipedia.org/favicon.ico | http://www.wikipedia.org/favicon.ico | ≤500 字 | 下一轮任务读取（next_cycle） |
| `latency_test_name2` | P1 延迟目标 2 名称 | text | Wikipedia | Wikipedia | ≤16 字 | 下一轮任务读取（next_cycle） |
| `sub_max_latency2` | P1 延迟目标 2 上限 | int | 1000 | 1000 | 0–60000ms | 下一轮任务读取（next_cycle） |
| `latency_test_status` | P1 延迟期望状态 | http_status | 200-399 | 200-399 | ≤80 字 | 下一轮任务读取（next_cycle） |
| `latency_test_timeout` | P1 延迟探测超时 | int | 8 | 8 | 1–60秒 | 下一轮任务读取（next_cycle） |
| `p2_interval_minutes` | P2 基础健康周期 | int | 30 | 30 | 5–1440分钟 | 下一轮任务读取（next_cycle） |
| `p2_concurrency` | P2 基础健康并发 | int | 10 | 10 | 1–50个 | 下一轮任务读取（next_cycle） |

### 业务专项检测（`business`，3 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `p3_interval_minutes` | P3 业务检测周期 | int | 360 | 360 | 30–1440分钟 | 下一轮任务读取（next_cycle） |
| `p3_valid_hours` | P3 业务结果有效时长 | int | 24 | 24 | 1–72小时 | 下一轮任务读取（next_cycle） |
| `p3_concurrency` | P3 业务检测并发 | int | 10 | 10 | 1–50个 | 下一轮任务读取（next_cycle） |

### 质量评价与测速（`quality`，15 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `p4_min_daily_snapshots` | 最少日快照 | int | 12 | 12 | 6–24次 | 保存提升 P4 config_version；下一 P4 tick 重算（next_evaluation） |
| `p4_min_quality_days` | 最少有效天数 | int | 5 | 5 | 3–7天 | 下一轮任务读取（next_evaluation） |
| `p4_min_maturity` | 最低成熟度 | int | 70 | 70 | 50–90% | 下一轮任务读取（next_evaluation） |
| `p4_quality_pass` | 质量合格线 | int | 75 | 75 | 60–90分 | 下一轮任务读取（next_evaluation） |
| `p4_speed_excellent` | P4“优”阈值 | float | 5.0 | 5.0 | 0.5–50MB/s | 下一轮任务读取（next_evaluation） |
| `p4_speed_good` | P4“良”阈值 | float | 2.0 | 2.0 | 0.25–20MB/s | 下一轮任务读取（next_evaluation） |
| `p4_speed_minimum` | P4 最低实用线 | float | 0.5 | 0.5 | 0.25–1.0MB/s | 下一轮任务读取（next_evaluation） |
| `p4_speed_ttl_days` | 测速结果有效期 | int | 7 | 7 | 1–14天 | 下一轮任务读取（next_evaluation） |
| `p4_speed_limit_mb` | 单节点单轮流量上限 | int | 50 | 50 | 10–50MB | 下一轮任务读取（next_speed_batch） |
| `p4_speed_window_start` | 测速窗口开始 | time | 17:00 | 17:00 | — | 下一轮任务读取（next_speed_schedule） |
| `p4_speed_window_end` | 测速窗口结束 | time | 24:00 | 24:00 | — | 下一轮任务读取（next_speed_schedule） |
| `p4_speed_schedule_enabled` | 定时测速开关 | bool | 启用 | 启用 | — | 下一轮任务读取（next_speed_schedule） |
| `p4_speed_every_days` | 测速间隔天数 | int | 1 | 1 | 1–7天 | 下一轮任务读取（next_speed_schedule） |
| `p4_speed_concurrency` | 测速并发节点 | int | 4 | 4 | 1–16节点 | 下一轮任务读取（next_speed_batch） |
| `speed_timezone` | 统一调度时区 | timezone | Asia/Shanghai | Asia/Shanghai | Asia/Shanghai / Asia/Hong_Kong / Asia/Taipei / Asia/Tokyo / Asia/Seoul / Asia/Singapore / Asia/Bangkok / Asia/Dubai / Europe/London / Europe/Paris / Europe/Berlin / Europe/Moscow / America/New_York / America/Chicago / America/Los_Angeles / America/Sao_Paulo / Australia/Sydney / UTC | 下一轮任务读取（next_speed_schedule） |

### 智能节点竞争（`competition`，7 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `p5_observation_days` | 新节点观察期 | int | 3 | 3 | 1–7天 | 下一轮任务读取（next_competition） |
| `p5_candidate_score` | 候选晋级分数 | int | 80 | 80 | 70–95分 | 下一轮任务读取（next_competition） |
| `p5_retain_score` | 优选保留分数 | int | 70 | 70 | 60–85分 | 下一轮任务读取（next_competition） |
| `p5_failure_limit` | 连续不达标次数 | int | 3 | 3 | 2–5次 | 下一轮任务读取（next_competition） |
| `p5_recovery_successes` | 恢复连续成功次数 | int | 2 | 2 | 2–5次 | 下一轮任务读取（next_competition） |
| `p5_replace_gap` | 替换最低分差 | int | 8 | 8 | 5–15分 | 下一轮任务读取（next_competition） |
| `p5_cycle_minutes` | 自动竞争周期 | int | 60 | 60 | 10–1440分钟 | 下一轮任务读取（next_competition） |

### 机场与节点（`airport`，1 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `airport_filter_keywords` | 默认过滤关键词 | list | 官网、工单、客服、下载、失效、复制、客户端、如果、网站、剩余、套餐、重置、到期、流量 | 官网、工单、客服、下载、失效、复制、客户端、如果、网站、剩余、套餐、重置、到期、流量 | — | 下一次新建机场或迁移读取（next_fetch） |

### 订阅管理（`delivery`，1 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `sub_name` | 统一订阅名称 | text | NodePool Unified | NodePool Unified | ≤40 字 | 重新生成 P6.2.2 并发布 P6.3.1 后客户端生效（next_generation） |

### 订阅发布与访问（`release`，3 项）

| 键 | 参数 | 类型 | 默认值 | 新库当前值 | 范围/可选项 | 生效方式 |
|---|---|---|---|---|---|---|
| `subscription_rate_per_token` | Token 每分钟请求上限 | int | 120 | 120 | 1–10000次/窗口 | 下一条访问请求立即读取（immediate） |
| `subscription_rate_per_ip` | IP 每分钟请求上限 | int | 240 | 240 | 1–10000次/窗口 | 下一条访问请求立即读取（immediate） |
| `subscription_rate_window_seconds` | 限速窗口秒数 | int | 60 | 60 | 10–3600秒 | 下一条访问请求立即读取（immediate） |


## 四、旧配置的清理与替换

| 旧位置/旧键 | 处理 |
|---|---|
| `config.DEFAULT_SETTINGS` | 删除，不再作为兼容投影 |
| `db.init_db()` 全量 settings 播种 | 删除；缺行即注册默认 |
| 启动时双延迟目标写入 | 删除；`latency_test_*` 直接读 catalog |
| `test_on_start` | 删除；P1 自动检测入口已不存在 |
| `latency_dual_enabled` | 删除；双目标为固定产品能力 |
| `p4_window_days / p4_weights / p4_timezone` | 删除；7 天窗口、时段权重和统一时区改为只读常量/`speed_timezone` |
| `quality/store.py::_setting_int` 与字面回退 | 改为 service 读取；修复重构中 `config_version()` 的 NameError |
| `quality/calculator.py` 独立默认 | 改为 catalog 投影；7 天窗口与时段权重保持固定算法常量 |
| `competition/store.py::DEFAULTS/FIELDS` | 改为 catalog 派生 |
| P1/P2/P3 路由与调度器的字面默认 | 全部改为 `settings_service.get_*` |
| `subscription_access` Token/限速 | 每次请求实时读取配置中心 |
| 机场默认关键词 | `config.DEFAULT_FILTER_KEYWORDS` 指向 catalog；旧库迁移和新建机场读取同一默认 |
| 前端 `4 / 50 / 75 / Asia/Shanghai / 70 / 3 / 7` 回退 | 删除；缺失时显示 `—`，等待后端真实值 |
| `SettingsCenter` 模块恢复使用前端旧表单 | 改为使用后端返回的 `res.module` 回读 |

未保留两套长期并存的配置体系。

## 五、三级恢复默认实现

### 单参数恢复

`reset_field(key)` 校验该键存在且可编辑，删除对应 settings 行；随后按所属模块执行副作用：runtime 记录调度历史，quality/P5 提升配置版本并写审计，订阅名称写事件表。返回结果重新读取模块详情，前端展示后端真实值。

### 模块恢复

`reset_module(module)` 删除该模块 catalog 注册的**全部可编辑键**，不是只恢复页面当前渲染的几个字段。保存结果同样由后端重新读取整个模块，返回 `res.module` 供前端替换。

### 全局恢复

`reset_all()` 删除全部 50 个注册标量键，然后：

- 重新登记调度周期；
- 提升 P4、P5 配置版本，让执行器读取恢复后的门槛；
- 写运行日志，不触发检测、测速、竞争、生成或发布。

恢复后 `settings` 表中不再有这些用户自定义行，所有模块读取结果一致，当前值等于 catalog 注册默认。普通配置都不需要重启；本批没有 `requires_restart=true` 的可编辑字段。

## 六、数据保护边界验证

新增专项测试 `tests/test_settings_center_v2067.py`，在全局恢复前写入机场、P4 当前评价、P5 状态，执行全局恢复后逐项核对行数不变；另以一次性验收脚本写入 `np_nodes` 节点记录，全局恢复前后均为 1 行。验证断言包括：

- 机场资料、订阅地址与已采集节点不被删除；
- P4/P5 历史评价与竞争记录保留；
- Token、订阅生成/发布历史、日志不被清空；
- 不重建节点池、不删除历史表；
- 只删除 catalog 标量配置行。

恢复默认不触碰记录型配置；机场独立关键词也不会被全局恢复覆盖。历史检测 URL 保留在历史记录中，实际运行目标使用恢复后的默认配置。

## 七、前端设置中心

- 设置总览和模块详情全部从 `/api/settings-center/*` 读取。
- 每个可编辑字段显示名称、说明、类型、默认值、当前值、约束和生效方式。
- 支持 bool 开关、枚举、时区、list 多选可创建、数字、时间与文本输入。
- 支持单字段“恢复此项默认”。
- 支持模块恢复和全局恢复，均有确认提示。
- 保存、模块恢复、全局恢复后使用后端返回的实际模块数据回填，消除“前端显示已保存、后端未生效”。
- 保持现有视觉基础，未重做五大导航。

后端 `/api/settings` 返回全部有效值；`/api/quality/settings` 的字段数组从 catalog 派生，不再输出前端字面默认。

## 八、验证结果

| 项目 | 结果 |
|---|---|
| 全量后端测试 | **615 passed, 1 skipped** |
| 第二批专项测试 | **7 passed** |
| 设置中心 P7.3 回归 | **8 passed** |
| P4 质量专项 | 13 passed |
| P5 竞争专项 | 18 passed |
| 前端生产构建 | `vite build` 成功 |
| Python 编译/导入 | 通过 |
| `git diff --check` | 通过 |
| 总览口径 | `registry_total=90`、`editable_total=50`、`readonly_total=40`、`editable_module_count=8`、`module_count=9`、`conflict_count=0` |

专项覆盖：

- 50 个键唯一、字段元数据完整、默认值在范围内。
- 无 settings 行时返回注册默认；损坏 bool/小数/越界值回退默认。
- 单参数保存后 service 与 API 同值；恢复后行被删除、执行器读到默认。
- 模块恢复覆盖模块全部注册字段，不影响其他模块。
- 全局恢复覆盖 50 项，业务记录行数前后一致。
- 非法输入返回 400，不写入、不谎报保存。
- 启动清理只删等于默认的种子行和废弃键。

## 九、Git、CI 与 Release

- 源码提交：`bdf5dbae6b410a292279d9b4388018850e96ce94`
- Tag：`v2.067`
- main CI：https://github.com/laoXuHome/NodePoolME/actions/runs/46254952509（success）
- Tag CI：https://github.com/laoXuHome/NodePoolME/actions/runs/46255217379（success）
- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.067
- 离线包：`nodepoolme-v2.067-offline-amd64.tar.gz`（linux/amd64，88,785,676 bytes）
- SHA256：`fc108c6c44c9409f03fc60d580efe560bd877f2a5d1c764ad22c000a52bb616b`
- 校验文件：https://github.com/laoXuHome/NodePoolME/releases/download/v2.067/nodepoolme-v2.067-sha256sums.txt

## 十、修改文件

- `backend/api/routes.py`
- `backend/business/service.py`
- `backend/business/store.py`
- `backend/competition/store.py`
- `backend/config.py`
- `backend/database/db.py`
- `backend/health/prober.py`
- `backend/health/service.py`
- `backend/health/store.py`
- `backend/main.py`
- `backend/node_state.py`
- `backend/quality/calculator.py`
- `backend/quality/store.py`
- `backend/scheduler/manager.py`
- `backend/services/fetcher.py`
- `backend/services/speed_queue.py`
- `backend/settings_center/catalog.py`
- `backend/settings_center/management.py`
- `backend/settings_center/overview.py`
- `backend/settings_center/registry.py`
- `backend/settings_center/service.py`
- `backend/subscription_access/service.py`
- `backend/testers/engine.py`
- `backend/testers/speedtest.py`
- `backend/unified_subscription/service.py`
- `backend/unified_subscription/store.py`
- `frontend/src/components/OperationsMap.vue`
- `frontend/src/views/CompetitionP5.vue`
- `frontend/src/views/Login.vue`
- `frontend/src/views/QualityP4.vue`
- `frontend/src/views/SettingsCenter.vue`
- `tests/test_p723_cleanup.py`
- `tests/test_p73_settings_management.py`
- `tests/test_p74_unified_entry.py`
- `tests/test_settings_bool.py`
- `tests/test_settings_center_v2067.py`
- `tests/test_settings_latency_caps.py`
- `tests/test_subscription_access_p632.py`

## 十一、停止点

第二批配置中心已完成。未进入第三批任务调度中心，未重构五大导航 UI，等待 ChatGPT 验收后再继续。
