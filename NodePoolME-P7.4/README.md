# P7.4 统一配置入口与旧入口收口报告

- 版本：`v2.061`（前端 `2.0.61`）
- 基线：`v2.060` / `34ef22a`
- 功能提交：`aa62659`
- Tag：`v2.061`
- 状态：施工完成，等待 ChatGPT 验收
- 在线报告：https://github.com/laoXuHome/laoXuHome/tree/main/NodePoolME-P7.4
- 边界：本批只处理 P7.4，未进入 P7.5 或 P8

## 一、结论

普通用户可编辑的标量配置现在只有一个正式写入入口：设置中心 `/settings-center`。设置中心仍然调用 P1/P2/P3/P4/P5/P6.2.2 原有的权威校验与写入方法，47 项可编辑配置全部保留，36 项只读配置没有被开放。

六个业务页面的重复参数弹窗、保存按钮和独立保存调用已删除。业务页面保留自己的业务页、业务动作与记录型配置 CRUD，只保留标量配置的只读快照和跳转设置中心对应模块的入口。本批没有新增兼容层、迁移逻辑或新旧双轨。

## 二、全项目配置入口盘点

盘点以“实际可修改的配置项”为单位，而不是只按页面名称判断。前端共 17 个业务页面，结果如下。

| 页面 | 原有配置能力 | 本批处理 | 最终入口 |
| --- | --- | --- | --- |
| `Settings.vue` `/settings` | P1/P2 大量标量表单，`PATCH /api/settings`；同页还有密码、备份、运行信息 | 删除全部配置编辑和保存，页面改为“系统维护” | 设置中心；本页只留运行信息、备份恢复、密码 |
| `HealthP2.vue` `/health` | “基础检测设置”弹窗，`PATCH /api/health/settings` | 删除弹窗、表单和保存 | 设置中心 `health` 模块；页面只读展示 |
| `BusinessP3.vue` `/business` | “业务专项检测设置”弹窗，`PATCH /api/business/settings` | 删除弹窗、表单和保存 | 设置中心 `business` 模块；页面只读展示 |
| `QualityP4.vue` `/quality` | 15 项质量/速度参数弹窗，`PATCH /api/quality/settings` | 删除参数弹窗、表单和保存 | 设置中心 `quality` 模块；页面只读展示 |
| `CompetitionP5.vue` `/competition` | 7 项竞争参数弹窗，`PATCH /api/competition/settings`；`POST /api/competition/settings/defaults` | 删除参数弹窗、保存和恢复默认 | 设置中心 `competition` 模块；页面只读展示 |
| `UnifiedSubscriptionP622.vue` `/unified-subscription` | 订阅名称输入与保存，`PATCH /api/unified-subscription/settings` | 删除名称输入、保存函数和保存按钮 | 设置中心 `delivery` 模块；页面只读展示名称 |
| `SettingsCenter.vue` `/settings-center` | P7.3 已实现的 47 项配置管理 | 保留并增加 `?module=` 深链 | 唯一正式配置编辑入口 |
| `Airports.vue` `/airports` | 机场记录 CRUD；固定 UA 只读 | 保留记录型 CRUD；没有标量保存表单 | 业务页唯一记录入口；UA 仍为环境变量只读 |
| `Groups.vue` `/groups` | 检测标签记录 CRUD，含每标签最大延迟、排序等记录属性 | 保留记录型 CRUD；只把“系统设置”文案改为“设置中心” | 业务页唯一标签入口 |
| `NodePoolP1.vue` `/nodepool` | 三层池查看与检测动作 | 无标量编辑，保持原状 | 只读/动作 |
| `Nodes.vue` `/nodes` | 节点查看、单节点检测动作 | 无标量编辑，保持原状 | 只读/动作 |
| `FinalP6.vue` `/final` | P6.1 快照查看 | 无标量编辑，保持原状 | 只读 |
| `FinalFilterP621.vue` `/final-filter` | 关键词规则记录 CRUD、预览 | 保留记录型 CRUD，不算重复标量入口 | 业务页唯一规则入口 |
| `SubscriptionReleaseP631.vue` `/subscription-release` | 发布版本管理动作 | 保留业务动作 | 业务动作 |
| `SubscriptionAccessP632.vue` `/subscription-access` | Token 记录 CRUD、访问统计 | 保留记录型 CRUD；安全参数只读 | Token 业务页；安全参数不开放 |
| `Dashboard.vue` `/dashboard` | 总览指标 | 只读，无配置编辑 | 只读 |
| `Login.vue` `/login` | 登录 | 不涉及配置 | 认证 |

盘点中确认的展示不一致：`QualityP4.vue` 只读条把 `p4_speed_limit_mb` 单位误显示为 `KB/s`，本批改为 `MB/s`；配置值和 P4 规则均未变化。

## 三、清理前后重复编辑入口对照

| 配置域 | 清理前写入入口 | 清理前表现 | 清理后写入入口 | 业务页保留 |
| --- | --- | --- | --- | --- |
| P1/P2 系统设置 | `PATCH /api/settings` + `/settings` 表单 | 两个“保存设置”按钮，P1/P2 标量可直接改 | `PATCH /api/settings-center/modules/{module}` | `/settings` 只读 4 项 P1 快照 + 运行信息/备份/密码 |
| P2 基础健康 | `PATCH /api/health/settings` + 弹窗 | 周期、并发可独立保存 | 设置中心 `health` | 只读周期/并发 + “配置管理” |
| P3 业务专项 | `PATCH /api/business/settings` + 弹窗 | 周期、有效期、并发可独立保存 | 设置中心 `business` | 只读周期/有效期/并发 + 跳转 |
| P4 质量/测速 | `PATCH /api/quality/settings` + 15 项弹窗 | 质量线、成熟度、速度阈值、窗口、时区可独立保存 | 设置中心 `quality` | 只读质量线/成熟度/每日快照/速度最低线/时区；保留机场排除和动作 |
| P5 智能竞争 | `PATCH /api/competition/settings`；`POST /api/competition/settings/defaults` | 参数保存和恢复默认均绕过设置中心 | 设置中心 `competition` | 只读 7 项 + “执行竞争” |
| P6.2.2 订阅名称 | `PATCH /api/unified-subscription/settings` | 名称输入和“保存名称” | 设置中心 `delivery` | 名称只读 `el-tag` + “前往设置中心” |
| 设置中心 | 已是 P7.3 唯一模块化管理页 | — | 保持唯一 | 47 项可编辑、6 个可编辑模块 |

清理前共 7 个重复配置写接口、6 个业务页的 7 个保存按钮和 1 个竞争恢复默认按钮；清理后这些路径全部不存在。

## 四、最终唯一配置编辑入口

唯一正式入口：`/settings-center`，支持模块深链：

| 模块 | 深链 | 可编辑项 | 权威写入方法 |
| --- | --- | --- | --- |
| 全局运行与调度 `runtime` | `/settings-center?module=runtime` | 11 | P1 settings 表事务写入；周期变化同步 `schedule_history` |
| 基础健康检测 `health` | `/settings-center?module=health` | 10 | P1 settings 表 + `health/service.py::update_settings` |
| 业务专项检测 `business` | `/settings-center?module=business` | 3 | `business/store.py::update_settings` |
| 质量评价与测速 `quality` | `/settings-center?module=quality` | 15 | `quality/store.py::update_settings` + `calculator.validate_settings` |
| 智能节点竞争 `competition` | `/settings-center?module=competition` | 7 | `competition/store.py::update_settings` / `restore_defaults` |
| 订阅输出与过滤 `delivery` | `/settings-center?module=delivery` | 1（`sub_name`） | `unified_subscription/service.py::update_sub_name` |

设置中心接口：

- `GET /api/settings-center/overview`
- `GET /api/settings-center/modules/{module}`
- `PATCH /api/settings-center/modules/{module}`
- `POST /api/settings-center/modules/{module}/defaults`

保存配置不会自动触发检测、测速、评价、竞争、快照、生成或发布。

## 五、保留的业务页面与只读配置展示

| 业务页 | 只读展示 | 仍保留的业务能力 |
| --- | --- | --- |
| `/settings` 系统维护 | 全局并发、检测周期、单标签并发、请求随机间隔；版本/引擎/调度器/目录 | 创建备份、下载数据库、上传恢复、修改管理密码 |
| `/health` 基础健康 | 检测周期、检测并发 | P2 目标新增/编辑/启停/删除/测试、单节点检测、全部检测 |
| `/business` 业务专项 | 周期、有效期、并发 | P3 目标编辑/启停/恢复默认、单节点检测、五类全部检测 |
| `/quality` 质量评价 | 质量线、最低成熟度、每日快照、速度最低线、调度时区 | 机场测速排除、单节点测速、新节点测速、全部重测、刷新评价 |
| `/competition` 智能竞争 | 7 项竞争参数 | 执行竞争、节点详情 |
| `/unified-subscription` 统一订阅 | 当前订阅名称 | 重新读取、重新生成、四格式预览、复制下载 |
| `/final-filter` | 关键词规则记录 | 规则 CRUD、预览 |
| `/subscription-access` | Token/安全只读信息 | Token CRUD、启停、访问统计 |

所有业务页只读条统一显示“只读快照 · 修改请前往设置中心”，并提供对应模块跳转；业务页面自身功能未被删除。

## 六、配置项完整归属核查

注册总数 83：可编辑 47、只读 36、可编辑模块 6，冲突 0。

### 6.1 47 项可编辑配置

| 模块 | 数量 | 配置键 |
| --- | --- | --- |
| runtime | 11 | `global_concurrency`、`group_concurrency`、`ip_concurrency`、`subnet_concurrency`、`request_interval_min_ms`、`request_interval_max_ms`、`test_interval_minutes`、`test_on_start`、`fail_threshold`、`history_days`、`dispersion_mask` |
| health | 10 | `latency_test_url`、`latency_test_url2`、`latency_test_name`、`latency_test_name2`、`latency_test_status`、`latency_test_timeout`、`sub_max_latency`、`sub_max_latency2`、`p2_interval_minutes`、`p2_concurrency` |
| business | 3 | `p3_interval_minutes`、`p3_valid_hours`、`p3_concurrency` |
| quality | 15 | `p4_min_daily_snapshots`、`p4_min_quality_days`、`p4_min_maturity`、`p4_quality_pass`、`p4_speed_excellent`、`p4_speed_good`、`p4_speed_minimum`、`p4_speed_ttl_days`、`p4_speed_limit_mb`、`p4_speed_window_start`、`p4_speed_window_end`、`p4_speed_schedule_enabled`、`p4_speed_every_days`、`p4_speed_concurrency`、`speed_timezone` |
| competition | 7 | `p5_observation_days`、`p5_candidate_score`、`p5_retain_score`、`p5_failure_limit`、`p5_recovery_successes`、`p5_replace_gap`、`p5_cycle_minutes` |
| delivery | 1 | `sub_name` |

`latency_test_name` 与 `latency_test_name2` 在设置中心允许空值，以保留 P1 原先“清空名称回退内置名称”的行为；其余 45 项的校验规则未变。

### 6.2 36 项只读配置归属

| 模块 | 数量 | 只读项与归属 |
| --- | --- | --- |
| runtime | 2 | `airports`（机场接入记录）、`NODEPOOL_UA`（部署环境变量） |
| health | 3 | `test_groups`（检测标签）、`np2_targets`（基础健康记录）、`p2_fixed`（代码常量） |
| business | 2 | `np3_targets`（业务专项记录）、`p3_fixed`（代码常量） |
| quality | 6 | `p4_window_days`、`p4_weights`（P4 算法固定）；`speed_sources`（测速引擎记录）；`p4_quality_weights`、`p4_maturity_weights`、`p4_eval_policy`（评分算法常量） |
| competition | 2 | `p5_entry_thresholds`（只读引用 P4 质量线）、`p5_tcp_stability`（安全/稳定性常量） |
| delivery | 3 | `np621_rules`（最终过滤记录）、`p6_clash_format`、`p6_singbox_format`（格式常量） |
| release | 5 | `np632_tokens`（订阅访问记录）、管理员初始密码、`NODEPOOL_SECRET`、`NODEPOOL_SESSION_HOURS`、`p6_access_rate`（安全参数） |
| diagnostics | 13 | 数据/配置/日志/备份/状态目录、数据库路径、迁移开关与故障日志、测试引擎、Mihomo 路径/API/端口/批次，全部为环境变量或启动期配置 |

归属结果：47 项普通可编辑标量全部落在设置中心 6 个模块；7 类记录型配置落在对应业务页；其余为算法固定参数、安全参数、环境变量、启动期配置和运行记录。没有未分类的有效配置，也没有已删除但仍被页面引用的配置。

已删除的旧 Legacy 测速、旧订阅配置、旧测速开关没有重新引入。

## 七、被删除的重复能力清单

后端接口删除 7 条：

1. `PATCH /api/settings`
2. `PATCH /api/health/settings`
3. `PATCH /api/business/settings`
4. `PATCH /api/quality/settings`
5. `PATCH /api/competition/settings`
6. `POST /api/competition/settings/defaults`
7. `PATCH /api/unified-subscription/settings`

保留的六条 `GET` 配置快照：`/api/settings`、`/api/health/settings`、`/api/business/settings`、`/api/quality/settings`、`/api/competition/settings`、`/api/unified-subscription/settings`，仅用于只读展示、运行信息或业务摘要。`GET /api/settings` 的 `fetch_ua` 继续供机场页只读显示。

后端模型与代码：

- 删除 `SettingsIn`（25 个可选字段）及不再使用的 `ConfigDict` 导入。
- 删除对应的请求处理函数、旧校验分支和分散的 `db.set_setting` 保存路径。
- 权威 service/store 写入函数全部保留，由设置中心调用。

前端删除：

- `Settings.vue` 的 P1/P2 参数表单、两个“保存设置”按钮、`save()` 配置保存逻辑、`el-input-number`。
- `HealthP2.vue` 的基础检测设置弹窗、`settingsDialog`、`settingsForm`、保存函数。
- `BusinessP3.vue` 的检测设置弹窗、同名表单状态与保存函数。
- `QualityP4.vue` 的 15 项参数弹窗、表单状态、保存函数，以及仅服务弹窗的 `.p4-field`、`.p4-weight-grid`、`.p4-time-range`、`.p4-settings` 样式。
- `CompetitionP5.vue` 的竞争参数弹窗、保存、恢复默认，以及 `.p5-field`、`.p5-setting-actions`、`.p5-setting-boundary`、`.p5-settings`、`.p5-setting-note`、`.p5-setting-grid` 样式。
- `UnifiedSubscriptionP622.vue` 的名称输入、`saveSubName`、`savingName`、`nameChanged` 等保存状态。
- 上述页面对应旧接口的前端调用；全项目不再存在这 7 条旧写接口的前端引用。

路由与菜单：

- 没有独立“旧配置页”路由可删；`/settings` 页面仍承载密码、备份、运行信息，因此保留并语义调整为“系统维护 / SYSTEM MAINTENANCE / INFO · BACKUP · PASSWORD”。
- 菜单标签由“系统设置”改为“系统维护”，短名“维护”；无失效菜单残留。
- 设置中心菜单和 `/settings-center` 路由保持。

功能提交规模：34 个文件，344 行新增、646 行删除（含 8 张截图和 P7.4 专项测试）。

## 八、前端构建

最终构建命令：`cd frontend && npm run build`

```text
../backend/static/assets/index-BQele01S.js   1,239.77 kB │ gzip: 402.59 kB
✓ built in 22.83s
```

升版后另一次构建：`✓ built in 20.72s`。两次均成功，无构建错误；`backend/static` 为 `.gitignore` 生成目录，由 CI 重新构建。

## 九、自动化测试

全量回归：

```text
589 passed, 1 skipped, 1 warning in 178.74s (0:02:58)
```

P7.4 专项与受影响文件：

```text
56 passed, 1 warning in 3.41s
```

P7.4 单独专项：

```text
3 passed, 1 warning in 1.61s
```

唯一警告为既有 `pytest-asyncio` 配置提示和 Starlette TestClient 弃用提示，不影响结果。

P7.4 专项断言覆盖：

1. 六条旧路径只剩 `GET`，`/api/competition/settings/defaults` 不存在。
2. 设置中心 `GET/PATCH modules/{module}` 与 `POST defaults` 是唯一标量写入口。
3. 47 项可编辑、36 项只读、6 个可编辑模块保持不变，所有写入口指向设置中心，无 `duplicate` 标记。
4. 记录型 CRUD 与业务动作仍在：机场、标签、P2/P3 目标、P6.2.1 规则、Token、P4 机场排除、竞争、测速、检测。
5. 六个业务页无旧 `api.patch`、无 `settingsDialog/settingsForm`，都有模块深链。
6. `Settings.vue` 无“保存设置”、无 `el-input-number`；P6.2.2 无 `saveSubName`。
7. 设置中心支持 `route.query.module` 和 `openRouteModule`。

同时更新的既有测试包括配置读写、P2/P3 周期、P4 时区与质量线、延迟名称、布尔设置和 P7.3 前端契约。

## 十、UI 验证

使用独立数据目录 `/tmp/p74-ui`、`127.0.0.1:18090`、TCP 测试引擎验证 v2.061 构建。

- 设置中心：83 注册、8 模块、47 可编辑、36 只读，P7.4 / SINGLE CONFIG ENTRY。
- `?module=health` 深链自动打开 P2 模块抽屉。
- P2/P3/P4/P5 均有只读条和“配置管理”入口，未出现旧参数弹窗或保存按钮。
- P6.2.2 名称只读，显示“设置中心唯一入口”。
- `/settings` 为系统维护，只读快照 + 运行信息 + 备份 + 密码。
- 最终截图共 8 张，均来自 v2.061 构建。

截图：

- `settings-center-single-entry.png`
- `p2-health-readonly.png`
- `p3-business-readonly.png`
- `p4-quality-readonly.png`
- `p5-competition-readonly.png`
- `p6-unified-name-readonly.png`
- `settings-maintenance.png`
- `settings-center-deeplink-health.png`

## 十一、GitHub、版本与 CI

| 项目 | 结果 |
| --- | --- |
| 功能提交 | `aa62659` `P7.4: unify config entry in settings center` |
| 提交地址 | https://github.com/laoXuHome/NodePoolME/commit/aa62659 |
| Tag | `v2.061` |
| 后端版本 | `2.061` |
| 前端版本 | `2.0.61` |
| main CI | run `46223916691`，success，2m32s |
| tag CI | run `46224133533`，success，2m32s |
| Release | https://github.com/laoXuHome/NodePoolME/releases/tag/v2.061 |
| 离线包 | `nodepoolme-v2.061-offline-amd64.tar.gz`，88,768,062 bytes |
| SHA256 | `f7e0a7fe9f1d03245738ca9c97342219df579108c930e5811f61a873d6702952` |
| 离线包地址 | https://github.com/laoXuHome/NodePoolME/releases/download/v2.061/nodepoolme-v2.061-offline-amd64.tar.gz |

CI 包含解析/API 测试、全量 pytest、amd64 容器冒烟、amd64 Release 镜像与离线包。离线包仅生成 amd64。

## 十二、完成标准核对

| 完成标准 | 结果 |
| --- | --- |
| 普通用户修改配置只有设置中心一个正式入口 | 通过，7 条旧写接口已删除 |
| 业务页面不再存在重复配置编辑能力 | 通过，6 页弹窗/保存/旧调用清零 |
| 原有业务页面和功能正常保留 | 通过，17 页均在，记录 CRUD 与动作未删 |
| 47 项可编辑配置仍正常 | 通过，设置中心 47/36/6 未变，专项实测 |
| 只读配置未被意外开放 | 通过，36 项归属与只读清单核对 |
| 所有有效配置均有明确归属 | 通过，83 项全部归类，无未分类项 |
| 无已删除配置残留页面引用或无效编辑入口 | 通过，全项目扫描无旧写调用/保存按钮 |

本批施工到此停止，等待 ChatGPT 验收。
