# P7.3 设置中心配置管理报告

版本：`v2.060`　基线：`v2.059` / `f1122ac`　代码提交：`19efe94`　日期：2026-11-29

## 1. 结论

P7.3 已完成。`/settings-center` 已从只读配置总览升级为正式配置管理入口，保留原八模块结构与只读总览，并新增六模块、47 项可编辑配置。

保存不是前端假写入：后端先按各模块既有权威规则完成类型、范围、必填、枚举、时间/时区、组合依赖校验，再调用对应权威写入路径；保存后 API 重新读取真实配置并返回生效方式与待处理状态，前端据此重建控件与结果卡。非法配置不会写入，刷新页面仍读取数据库真实值。

算法固定参数、安全参数、环境变量、启动期配置和业务运行记录继续只读；未开放 P4 固定窗口、P4 固定权重、P5 对 P4 门槛的引用或任何 Token/密码/Secret。

P7.3 只增加配置管理能力：未改变 P1–P6.3.2 业务规则，未恢复 Legacy 或新旧双轨，未自动触发检测、测速、评价、竞争、生成或发布。

## 2. 基线与边界

- 基线为 P7.2.3 验收后的 v2.059，唯一客户端订阅入口仍是 `/sub/p632/{clash|singbox|base64|loon}`，Token 仍只认 `X-Nodepool-Sub-Token`。
- 原设置中心只有 `GET /api/settings-center/overview`，页面与注册表均标注只读。
- 新增 `backend/settings_center/management.py` 作为唯一编排层，不建立第二套配置存储。
- P1 使用 settings 标量键；P2 调用 `health.service.update_settings`；P3 调用 `business.store.update_settings`；P4 调用 `quality.store.update_settings`；P5 调用 `competition.store.update_settings` / `restore_defaults`；P6.2.2 调用 `unified_subscription.service.update_sub_name`。
- 未调用 `health_store.restore_defaults()` 或 `business_store.restore_defaults()`，因为二者重置的是 P2/P3 目标记录，不是配置默认值。

### 新增 API

| 方法 | 路径 | 作用 |
|---|---|---|
| GET | `/api/settings-center/modules/{module}` | 读取模块当前真实值、默认值、可编辑/只读字段、生效方式、待处理状态 |
| PATCH | `/api/settings-center/modules/{module}` | 校验并保存该模块提交的字段，返回重新读取后的模块详情与保存结果 |
| POST | `/api/settings-center/modules/{module}/defaults` | 仅恢复当前模块的代码默认值 |

原 `GET /api/settings-center/overview` 保留为只读快照，并新增每模块 `editable_count` / `readonly_count`、总览 `editable_total=47` / `readonly_total=36` / `editable_module_count=6`。

## 3. 实际可编辑配置清单（47 项 / 6 模块）

### 全局运行与调度（runtime，11 项）

| 键 | 名称 | 类型 | 范围/枚举 | 默认 | 生效方式 |
|---|---|---|---|---|---|
| `global_concurrency` | 全局并发上限 | int | 1–300个 | `10` | 下一轮 P1 检测或调度读取新值。 |
| `group_concurrency` | 单标签并发上限 | int | 1–100个 | `5` | 下一轮 P1 检测或调度读取新值。 |
| `ip_concurrency` | 同 IP 并发上限 | int | 1–10个 | `1` | 下一轮 P1 检测或调度读取新值。 |
| `subnet_concurrency` | 同网段并发上限 | int | 1–20个 | `2` | 下一轮 P1 检测或调度读取新值。 |
| `request_interval_min_ms` | 随机间隔下限 | int | 0–10000ms | `200` | 下一轮 P1 检测或调度读取新值。 |
| `request_interval_max_ms` | 随机间隔上限 | int | 0–10000ms | `800` | 下一轮 P1 检测或调度读取新值。 |
| `test_interval_minutes` | P1 完整检测周期 | int | 1–1440分钟 | `30` | 下一轮 P1 检测或调度读取新值。 |
| `test_on_start` | 启动后立即检测 | bool | 启用/停用 | `1` | 下一轮 P1 检测或调度读取新值。 |
| `fail_threshold` | 连续失败阈值 | int | 1–20次 | `3` | 下一轮 P1 检测或调度读取新值。 |
| `history_days` | 历史保留天数 | int | 7–365天 | `30` | 下一轮 P1 检测或调度读取新值。 |
| `dispersion_mask` | 相似节点分散粒度 | enum | 8 / 16 / 24 / 32 | `24` | 下一轮 P1 检测或调度读取新值。 |

### 基础健康检测（health，10 项）

| 键 | 名称 | 类型 | 范围/枚举 | 默认 | 生效方式 |
|---|---|---|---|---|---|
| `latency_test_url` | P1 延迟目标 1 链接 | url | http(s) URL，≤500 | `http://www.google.com/favicon.ico` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `latency_test_name` | P1 延迟目标 1 名称 | text | 非空，≤16 字符 | `Google` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `sub_max_latency` | P1 延迟目标 1 上限 | int | 0–60000ms | `1000` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `latency_test_url2` | P1 延迟目标 2 链接 | url | http(s) URL，≤500 | `http://www.wikipedia.org/favicon.ico` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `latency_test_name2` | P1 延迟目标 2 名称 | text | 非空，≤16 字符 | `Wikipedia` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `sub_max_latency2` | P1 延迟目标 2 上限 | int | 0–60000ms | `1000` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `latency_test_status` | P1 延迟期望状态 | http_status | 100–599 / 范围 / 逗号 | `200-399` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `latency_test_timeout` | P1 延迟探测超时 | int | 1–60秒 | `8` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `p2_interval_minutes` | P2 基础健康周期 | int | 5–1440分钟 | `30` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |
| `p2_concurrency` | P2 基础健康并发 | int | 1–50个 | `10` | P1 延迟项下一轮检测读取，P2 周期与并发在下一 P2 tick（5 秒）读取。 |

### 业务专项检测（business，3 项）

| 键 | 名称 | 类型 | 范围/枚举 | 默认 | 生效方式 |
|---|---|---|---|---|---|
| `p3_interval_minutes` | P3 业务检测周期 | int | 30–1440分钟 | `360` | 下一 P3 tick（10 秒）读取新值。 |
| `p3_valid_hours` | P3 业务结果有效时长 | int | 1–72小时 | `24` | 下一 P3 tick（10 秒）读取新值。 |
| `p3_concurrency` | P3 业务检测并发 | int | 1–50个 | `10` | 下一 P3 tick（10 秒）读取新值。 |

### 质量评价与测速（quality，15 项）

| 键 | 名称 | 类型 | 范围/枚举 | 默认 | 生效方式 |
|---|---|---|---|---|---|
| `p4_min_daily_snapshots` | 最少日快照 | int | 6–24次 | `12` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_min_quality_days` | 最少有效天数 | int | 3–7天 | `5` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_min_maturity` | 最低成熟度 | int | 50–90% | `70` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_quality_pass` | 质量合格线 | int | 60–90分 | `75` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_excellent` | P4‘优’阈值 | float | 0.5–50MB/s | `5.0` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_good` | P4‘良’阈值 | float | 0.25–20MB/s | `2.0` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_minimum` | P4 最低实用线 | float | 0.25–1.0MB/s | `0.5` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_ttl_days` | P4 测速结果 TTL | int | 1–14天 | `7` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_limit_mb` | P4 测速流量上限 | int | 10–50MB | `50` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_window_start` | P4 测速窗口开始 | time | HH:MM | `17:00` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_window_end` | P4 测速窗口结束 | time | HH:MM | `24:00` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_schedule_enabled` | P4 定时测速开关 | bool | 启用/停用 | `True` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_every_days` | P4 测速间隔天数 | int | 1–7天 | `1` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `p4_speed_concurrency` | P4 测速并发节点 | int | 1–16节点 | `4` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |
| `speed_timezone` | 统一调度时区 | timezone | 18 个 IANA 时区 | `Asia/Shanghai` | 不触发立即重算。下一 P4 tick（10 分钟）重算，P5 下一次竞争读取新门槛。 |

### 智能竞争（competition，7 项）

| 键 | 名称 | 类型 | 范围/枚举 | 默认 | 生效方式 |
|---|---|---|---|---|---|
| `p5_observation_days` | 新节点观察期 | int | 1–7天 | `3` | 不触发立即竞争。下一次到期竞争读取新参数。 |
| `p5_candidate_score` | 候选晋级分数 | int | 70–95分 | `80` | 不触发立即竞争。下一次到期竞争读取新参数。 |
| `p5_retain_score` | 优选保留分数 | int | 60–85分 | `70` | 不触发立即竞争。下一次到期竞争读取新参数。 |
| `p5_failure_limit` | 连续不达标次数 | int | 2–5次 | `3` | 不触发立即竞争。下一次到期竞争读取新参数。 |
| `p5_recovery_successes` | 恢复连续成功次数 | int | 2–5次 | `2` | 不触发立即竞争。下一次到期竞争读取新参数。 |
| `p5_replace_gap` | 替换最低分差 | int | 5–15分 | `8` | 不触发立即竞争。下一次到期竞争读取新参数。 |
| `p5_cycle_minutes` | 自动竞争周期 | int | 10–1440分钟 | `60` | 不触发立即竞争。下一次到期竞争读取新参数。 |

### 最终交付（delivery，1 项）

| 键 | 名称 | 类型 | 范围/枚举 | 默认 | 生效方式 |
|---|---|---|---|---|---|
| `sub_name` | 统一订阅名称 | text | 非空，≤40 字符 | `NodePool Unified` | 不自动生成或发布。重新生成 P6.2.2 并发布 P6.3.1 后客户端才生效。 |

P4 `p4_weights` 与 `p4_window_days` 未进入可编辑清单；P4 固定权重在注册表中由 `normal` 改为 `fixed`，避免设置中心误开算法权重。

## 4. 只读配置清单与原因（36 项）

### 全局运行与调度（runtime）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `airports` | 机场记录 | record/normal | airports | 业务运行记录，请在对应业务页面操作，不作为普通配置编辑。 |
| `NODEPOOL_UA` | 固定拉取 UA | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |

### 基础健康检测（health）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `test_groups` | P1 检测标签 | record/normal | test_groups | 业务运行记录，请在对应业务页面操作，不作为普通配置编辑。 |
| `np2_targets` | P2 基础健康目标 | record/normal | np2_targets | 业务运行记录，请在对应业务页面操作，不作为普通配置编辑。 |
| `p2_fixed` | P2 固定复核参数 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |

### 业务专项检测（business）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `np3_targets` | P3 业务目标 | record/normal | np3_targets | 业务运行记录，请在对应业务页面操作，不作为普通配置编辑。 |
| `p3_fixed` | P3 固定复核参数 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |

### 质量评价与测速（quality）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `p4_window_days` | 评价窗口天数 | p4/fixed | P4 评分代码固定 | 算法、协议或安全固定参数，保持只读。 |
| `p4_weights` | 时段权重 | p4/fixed | P4 评分代码固定 | 算法、协议或安全固定参数，保持只读。 |
| `speed_sources` | 测速源 | record/fixed | speed_sources | 业务运行记录，请在对应业务页面操作，不作为普通配置编辑。 |
| `p4_quality_weights` | P4 质量分权重 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |
| `p4_maturity_weights` | P4 成熟度权重 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |
| `p4_eval_policy` | P4 评价节奏 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |

### 智能竞争（competition）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `p5_entry_thresholds` | P5 准入质量门槛 | reference/reference | P4（唯一权威） | 只读引用其他阶段的权威配置，不能在这里修改。 |
| `p5_tcp_stability` | P5 TCP/稳定性门槛 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |

### 最终交付（delivery）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `np621_rules` | P6.2.1 关键词规则 | record/normal | np621_rules | 业务运行记录，请在对应业务页面操作，不作为普通配置编辑。 |
| `p6_clash_format` | P6.2.2 Clash 格式常量 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |
| `p6_singbox_format` | P6.2.2 sing-box 格式常量 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |

### 发布与访问安全（release）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `np632_tokens` | P6.3.2 访问 Token | record/normal | np632_tokens | 业务运行记录，请在对应业务页面操作，不作为普通配置编辑。 |
| `NODEPOOL_ADMIN_PASSWORD` | 管理员初始密码 | env/security | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_SECRET` | 会话签名 Secret | env/security | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_SESSION_HOURS` | 会话有效期 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `p6_access_rate` | P6.3.2 访问限速 | constant/fixed | 代码常量 | 算法、协议或安全固定参数，保持只读。 |

### 运行参数与诊断（diagnostics）

| 键 | 名称 | 类型/状态 | 权威 | 只读原因 |
|---|---|---|---|---|
| `NODEPOOL_DATA_DIR` | 数据根目录 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_CONFIG_DIR` | Mihomo 工作目录 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_LOG_DIR` | 日志目录 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_BACKUP_DIR` | 备份目录 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_STATE_DIR` | 维护状态目录 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_DB` | SQLite 数据库路径 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_MIGRATION_ENABLED` | 迁移入口开关 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_MIGRATION_FAULT_LOG` | 迁移故障日志 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_TEST_ENGINE` | 检测引擎 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_MIHOMO_BIN` | Mihomo 二进制 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_MIHOMO_API` | Mihomo API | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_MIHOMO_BASE_PORT` | Mihomo 起始端口 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |
| `NODEPOOL_MIHOMO_BATCH` | Mihomo 单批节点 | env/normal | 环境变量 | 环境变量 / 启动期配置，需在部署环境修改并重启，页面不提供编辑。 |

## 5. 各模块保存功能与生效状态

| 模块 | 可编辑项 | 权威写入 | 保存副作用 | 生效方式 |
|---|---:|---|---|---|
| 全局运行与调度 `runtime` | 11 | settings 标量键 + `schedule_history` | 仅写配置；修改检测周期只留调度计划记录，不启动检测 | 下一轮 P1 检测或调度读取；不立即重算 |
| 基础健康检测 `health` | 10 | P1 延迟键直写；P2 周期/并发调用 health service | 仅写配置；不跑 P2 | P1 延迟下一轮检测读取；P2 下一 tick（5 秒）读取 |
| 业务专项检测 `business` | 3 | `business.store.update_settings` | 仅写配置；不跑 P3 | 下一 P3 tick（10 秒）读取 |
| 质量评价与测速 `quality` | 15 | `quality.store.update_settings` → `calculator.validate_settings` | 提升 `p4_config_version`；不调用 evaluate | 下一 P4 tick（10 分钟）重算；P5 下一次竞争读取门槛 |
| 智能竞争 `competition` | 7 | `competition.store.update_settings` / `restore_defaults` | 提升 `p5_config_version`；不调用竞争 | 下一次到期竞争读取 |
| 最终交付 `delivery` | 1 | `unified_subscription.service.update_sub_name` | 只写名称；不生成、不发布 | 重新生成 P6.2.2 并发布 P6.3.1 后才在客户端生效 |

保存返回 `save.immediate=false`，并按模块返回 `apply_mode`、`effect_text`、`pending`。前端保存成功后再次 GET 模块详情，用真实值重建表单；页面刷新后再读取同一接口，不依赖内存状态。

### 待处理状态

- P4：`p4_config_version > MAX(np4_current.config_version)` 时显示“待重新评价 1”。
- P5：`p5_config_version > MAX(np5_state.config_version)` 时显示“待重新竞争 1”。
- P6.2.2：最新 `np622_batches.sub_name` 与当前配置不一致时显示“待重新生成 P6.2.2”。
- 待处理标记随模块详情常驻显示，不是只在保存后才出现；保存结果卡同时显示“立即生效”和“待处理”。

## 6. 配置校验结果

所有校验在写库前完成；同一请求任一字段非法即整体拒绝，不会部分写入。

| 类别 | 覆盖 |
|---|---|
| 类型 | 整数、浮点、布尔、文本；拒绝布尔冒充数字、非整数、NaN/Infinity、非数字字符串 |
| 范围 | 全部数值字段有上下限；速度阈值、测速流量上限 10–50MB 等边界生效 |
| 必填 | 文本、URL、时区、时间、枚举空值拒绝 |
| 枚举 | `dispersion_mask` 仅 8/16/24/32；时区仅 18 个允许 IANA 名称 |
| 时间/时区 | `HH:MM`；24 点仅允许 24:00；`ZoneInfo` 必须可解析 |
| URL/状态码 | 仅 `http://` / `https://`；HTTP 状态码 100–599、范围或逗号列表 |
| 组合 | `group_concurrency <= global_concurrency`；`request_interval_max >= min`；P3 `valid_hours*60 >= interval_minutes`；P4 速度阈值严格递减；P4 `min_quality_days <= 7`；P5 `retain_score <= candidate_score` |
| 只读/未知 | P4 `p4_weights`、release 模块任意键返回 `readonly_or_unknown` |

自动化覆盖 18 类拒绝用例，覆盖 `range_error`、`invalid_value`、`dependency_error`、`required`、`readonly_or_unknown`。拒绝后所有代表字段和 `p4_config_version` 均与请求前一致。

页面实测：把全局并发 10、单标签并发 12 提交，后端返回“单标签并发不能高于全局并发”，页面顶部显示“操作未完成 / 单标签并发不能高于全局并发”，当前值仍显示 17，未出现成功卡。

## 7. 模块级恢复默认验证

恢复默认只能操作当前模块：

- 确认弹窗明确显示模块名、受影响项数，以及“不影响其他模块、节点池、质量历史、竞争记录、发布版本和 Token”。
- 自动化测试先改 runtime/health/business/quality，再重置 health：P2 周期与超时恢复默认，runtime 17、P3 600、P4 78 保持不变；P4/P5 config_version 不变；`share_history` 记录保留。
- 再重置 quality：P4 合格线恢复 75，runtime 17 与 P5 版本保持不变，业务记录仍保留。
- 页面实测 runtime 模块恢复 11 项：全局并发回 10、单标签并发回 5，提示“本模块默认值已恢复，其他模块未改动”。
- 不提供全局一键恢复。

## 8. 页面与截图

桌面总览：47 可编辑、36 只读、83 注册、6 个开放模块。总览仍为只读快照。

![设置中心总览](settings-center-overview-p73.png)

保存成功：全局并发从 10 改为 17，显示“已保存 1 项配置；下一轮 P1 检测或调度读取新值”“立即生效：否，下一轮 P1 读取”“待处理：当前无待处理”，当前值 17。

![保存成功与生效状态](settings-center-save-success.png)

非法组合被拒：尝试 10/12，后端拒绝且当前值仍为 17。

![保存失败原因](settings-center-save-rejected.png)

模块恢复默认确认与结果：

![恢复默认确认](settings-center-reset-confirm.png)

![恢复默认结果](settings-center-reset-result.png)

P4/P5 待处理标记（演示数据只用于确认 UI 能读取版本差，不触发评价或竞争）：

![待重新评价](settings-center-pending-quality.png)

![待重新竞争](settings-center-pending-competition.png)

P4 只读区实际展示，含固定窗口、固定权重、测速源记录及原因：

![质量模块只读清单](settings-center-quality-readonly.png)

移动端 390×844：

![移动端总览](settings-center-mobile-overview.png)

![移动端编辑抽屉](settings-center-mobile-editor.png)

UI 验证环境为 `127.0.0.1:18090`，临时数据 `/tmp/p73-ui`，密码 `test123`；18080 被本机 nginx 占用，不用于验收。

## 9. 构建与自动化测试

| 项目 | 结果 |
|---|---|
| 后端编译 | `python -m compileall -q backend` 通过 |
| P7.3 专项 | `8 passed`（`tests/test_p73_settings_management.py`） |
| 全量回归 | `586 passed, 1 skipped`，177.41s |
| 前端构建 | 成功，最新 `✓ built in 20.28s`；产物写入 gitignore 的 `backend/static/` |
| 构建产物 | `index-*.js` 约 1.24MB，gzip 约 403KB |

P7.3 专项覆盖：清单计数与只读原因、P1 保存回填、18 类非法输入拒绝且不写入、P4/P5 升版本但不执行、P4/P5 待处理标记、P6.2.2 改名不生成/发布、模块恢复默认隔离、前端/OpenAPI 契约。

全量回归首次运行时 UI 验证服务仍占用同名 `nodepool.db`，备份测试的 `holders_of` 按文件名判定而失败；停止验证服务后重跑为 `586 passed, 1 skipped`。这是测试环境句柄干扰，不是 P7.3 回归。

## 10. GitHub、版本与 CI

- 代码提交：`19efe94`（`P7.3: add validated settings-center configuration management`）
- Tag：`v2.060`
- main CI：https://github.com/laoXuHome/NodePoolME/actions/runs/46220974153 ，成功，2m37s
- tag CI：https://github.com/laoXuHome/NodePoolME/actions/runs/46220997325 ，成功，2m46s
- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.060
- 在线报告：https://github.com/laoXuHome/laoXuHome/tree/main/NodePoolME-P7.3
- 离线包：`nodepoolme-v2.060-offline-amd64.tar.gz`，88,774,707 bytes，SHA256 `b0185cd8c3aca8506d681e5bb8a6735be8ef9dea6d291bdc6e6c8bcb18cde5e0`
- 离线包仅构建 `linux/amd64`；Release 同时附 `sha256sums.txt` 与 `npup`。

## 11. 未改变与未执行

- 未改变 P1–P6.3.2 已验收规则、调度机制、质量权威、竞争权威和发布链路。
- 未恢复 Legacy、兼容层、旧配置、旧接口、旧页面或新旧双轨。
- 未开放算法固定参数、安全参数、环境变量和运行记录。
- 保存配置不自动触发检测、测速、评价、竞争、生成或发布。
- 未执行真实公网环境测试或复杂升级演练。
- 未进入 P7.4 或其他后续阶段。

P7.3 到此停止施工，等待 ChatGPT 验收。
