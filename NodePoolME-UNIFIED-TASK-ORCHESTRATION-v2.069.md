# NodePoolME v2.069 第三批交付报告

## Unified Task Orchestration｜统一任务调度中心

- 基线：`v2.068`，`528068871d3d8b71386f981bbb2c44b8bc026bab`
- 交付版本：`v2.069`
- 分支：`main`
- 最终提交：`83d4e3998846c9f678b727f6164c24da9989f443`
- Tag：`v2.069`
- 范围：统一任务调度、执行控制、状态与进度、任务前端。未进入第四批，未改造五大导航。

本批直接复用前两批已经建立的运行链路和全局配置中心，没有重新实现检测算法，也没有重建节点池或清理业务数据。

---

## 一、原有任务体系存在的问题

审查基于本批开始时的 `main` 实际代码，而不是旧版本推断。原有体系存在以下结构性问题。

### 1. 自动调度是多个独立作业，不是统一流程

旧 `backend/scheduler/manager.py` 分别注册：

- `fetch`，1 分钟
- `maintenance`，6 小时
- `p2_health`，5 秒
- `p3_business`，10 秒
- `p4_quality`，10 分钟
- `p5_competition`，5 分钟
- `p6_final`，5 分钟

旧 P1 `job_cycle` 已故意不注册。各作业独立判断到期，彼此之间没有统一的任务实体、阶段依赖和整体结果。

### 2. 任务状态有两套

一套是 `backend/services/task_runtime.py` 的进程内状态，只有 `key/label/state/running/started_at/finished_at/error/detail`。另一套是各业务表里的检测、测速、竞争和订阅记录。同一业务操作在页面上可能同时存在“运行时状态”和“业务结果状态”，但两者不能互相校验，也不能持久化任务进度。

`task_runtime` 没有任务 ID、触发来源、当前阶段、总阶段数、完成阶段数、成功/失败/跳过数量，也没有重启恢复。服务重启后，进程内状态直接丢失，无法判断上次任务是否异常中断。

### 3. 手动入口分散

机场拉取、基础检测、业务检测、质量评价、下载测速、竞争、统一订阅生成、订阅发布分别由不同 HTTP 路由触发。前端各页面自行拼装调用，完整业务流程没有唯一入口，也无法保证顺序和前置条件。

### 4. 暂停、继续、停止只覆盖局部

旧 `RuntimeState.request_pause/resume/stop` 只服务旧 `run_cycle`。检测批次、测速队列和各业务作业没有统一的暂停点。`runtime_gate` 只覆盖检测与测速 owner gate，并不是任务级控制。

### 5. 原始节点更新不是独立阶段

`fetch_airport()` 内部通过 `_upsert()` 原子调用 `nodepool_store.ingest_fetch()`，拉取和原始节点入库本来就在同一个事务链路中。因此“原始节点更新”在完整流程中作为可确认阶段存在，但不单独暴露为用户可执行阶段。

### 6. 测速有独立调度循环

旧 `speed_queue` 自带 20 秒 schedule loop，和 APScheduler 的作业周期形成两个调度时钟。任务层无法统一判断测速是否应当执行，也无法把暂停/停止可靠传到队列。

### 7. 旧入口与重复逻辑并存

旧调度作业、旧 `task_runtime`、各页面手动入口和业务服务内部到期判断同时存在。自动执行和手动执行不走同一套编排，容易重复触发，也无法统一互斥。

---

## 二、统一任务编排架构

新增 `backend/tasks/` 作为唯一任务编排层：

- `catalog.py`：阶段目录、状态词汇、跳过分类
- `control.py`：任务控制、暂停点、停止传播、真实进度上报
- `store.py`：任务、阶段、事件持久化，重启恢复，历史裁剪
- `service.py`：唯一编排入口、自动调度、完整流程、单阶段、互斥与终态
- `__init__.py`：包入口

编排层只负责依赖、顺序、状态、进度和控制。每个阶段调用现有真实业务服务，不复制检测算法。

### 完整流程的十个阶段

1. 机场订阅拉取
2. 原始节点更新
3. 基础健康检测
4. 业务可用性检测
5. 节点质量评价
6. 下载测速
7. 智能节点竞争
8. 最终优选快照
9. 统一订阅生成
10. 订阅发布

阶段名称全部使用真实业务名称。前端和 API 的 `label` 不出现 P1–P6。

### 各阶段调用的现有服务

| 阶段 | 现有服务入口 |
| --- | --- |
| 机场订阅拉取 | `backend.services.fetcher.fetch_airport` / `due_airports` |
| 原始节点更新 | 拉取事务内的 `nodepool_store.ingest_fetch`，阶段只确认写入结果 |
| 基础健康检测 | `backend.health.service.tick` / `wait_batch` |
| 业务可用性检测 | `backend.business.service.tick` / `wait_batch` |
| 节点质量评价 | `backend.quality.service.tick` / `evaluate_all` |
| 下载测速 | `backend.services.speed_queue.queue` |
| 智能节点竞争 | `backend.competition.service.run` |
| 最终优选快照 | `backend.final_results.service.snapshot` / `auto_snapshot` |
| 统一订阅生成 | `backend.unified_subscription.service.generate` |
| 订阅发布 | `backend.subscription_release.service.publish` |

### 依赖关系

- `nodes` 依赖 `fetch`
- `health` 依赖 `nodes`
- `business` 依赖 `health`
- `quality` 依赖 `business`
- `speed` 依赖 `quality`
- `competition` 依赖 `quality`、`speed`
- `final` 依赖 `competition`
- `generate` 依赖 `final`
- `release` 依赖 `generate`

依赖由编排层统一执行；任一阶段失败，后续阶段被标记为 `skipped`，原因 `dependency`，不会继续执行。

### 保持独立的设计

- 引擎核心就绪状态、DIRECT 状态、真实节点代理出口继续相互独立。
- 旧 P1 `job_cycle` 没有恢复，也没有新增自动或 HTTP 入口。
- 正式检测继续使用现有 P2–P6 业务执行入口和现有服务，没有重建检测算法。

---

## 三、任务依赖与智能执行

统一编排不是每次无条件重跑全部阶段。每个阶段先判断当前数据和有效期，再决定执行或跳过。

### 阶段有效期判断

- `fetch`：按机场到期时间判断；无到期机场时 `not_due`。
- `nodes`：不单独调度，只确认本次拉取事务已经写入原始节点。
- `health`：存在到期或从未检测的活跃节点时执行；全部仍有效时 `up_to_date`。
- `business`：存在到期业务检测或启用业务变化时执行；结果未过期时 `up_to_date`。
- `quality`：依据现有质量评价有效期判断；证据仍有效时复用历史数据。
- `speed`：同时满足用户配置的测速开关、测速窗口和周期才执行；窗口外 `outside_window`，未启用 `schedule_off`，无节点 `no_nodes`。
- `competition`：依据现有竞争规则到期判断。
- `final`：需要新的优选结果时生成不可变快照，否则 `up_to_date`。
- `generate`：没有有效最终优选版本时 `no_data`。
- `release`：没有已完整生成并校验的批次时 `no_data`。

### 跳过分类

非阻断跳过：

- `not_due`
- `up_to_date`
- `manual_only`
- `outside_window`
- `schedule_off`

阻断跳过：

- `no_data`
- `no_nodes`
- `dependency`
- `batch_running`

非阻断跳过不会把系统误报为正常完成，也不会把健康缓存命中当成失败。阻断跳过会在任务记录中明确标记，单阶段 HTTP 入口对生成/发布返回 409，而不是伪装成功。

### 手动强制

单阶段入口支持 `force=true`，绕过普通有效期跳过规则，但仍要求：

- 满足安全前置条件。
- 依赖阶段已具备有效结果。
- 不绕过订阅生成和发布自身的完整性校验。

### 失败、部分完成和全部跳过

- 阶段失败：记录失败原因，后续阶段标记 `dependency` 跳过。
- 全部阶段都因非阻断原因跳过：任务不能记为“全部成功”。
- 部分阶段成功、部分失败或阻断跳过：任务为 `partial`。
- `completed_stages` 只统计 `completed` 和 `partial` 阶段，失败阶段不计入“已完成阶段数”。

---

## 四、统一任务控制

### 1. 自动运行

- 唯一自动入口是 `job_task_auto()`，每 5 秒调用 `task_service.auto_tick()`。
- 自动调度开关来自全局配置中心 `task_auto_enabled`，默认开启。
- 自动调度只执行到“最终优选快照”，不会自动生成或发布订阅。生成和发布保持手动。
- 自动任务和手动任务使用同一套阶段执行器、同一把执行锁和同一活动任务检查。

### 2. 完整流程运行

- `POST /api/tasks/flow` 创建一条 `flow` 任务。
- 按十阶段依赖顺序执行。
- 任务记录每个阶段的真实状态、进度、计数和日志。
- 前端不再串联多个底层接口拼凑流程。

### 3. 单阶段运行

- `POST /api/tasks/stages/{stage_key}` 创建一条 `stage` 任务。
- 可执行阶段使用真实业务名称：机场订阅拉取、基础健康检测、业务可用性检测、节点质量评价、下载测速、智能节点竞争、统一订阅生成、订阅发布。
- “原始节点更新”和“最终优选快照”不作为用户独立启动入口；前者由拉取事务保证，后者由竞争结果驱动。
- 各业务页面原有按钮全部改为调用统一任务入口，只提示统一任务号，不再自行启动底层批次。

### 4. 暂停

- `TaskControl` 通过 `contextvars` 绑定到当前任务执行上下文。
- 长循环在节点、机场、测速任务等安全边界调用 `checkpoint()`。
- 暂停后任务进入 `pausing`，到达安全边界后进入 `paused`。
- 暂停期间不派发新的节点或阶段；已经发出的网络请求允许安全结束。
- 暂停后测速队列进入 hold，等待中的测速任务不继续派发。

### 5. 继续

- 从暂停点继续，不重新执行已经成功完成的阶段。
- 任务 ID、阶段记录、事件和进度全部保留。
- 已暂停的测速任务恢复派发。

### 6. 停止

- 停止设置停止标记，后续调度不再派发。
- 正在进行的必要清理允许完成。
- 未执行阶段标记 `canceled`。
- 任务终态为 `stopped`，不会伪装为成功。
- 已完成的阶段历史保留。
- 停止后可以重新发起任务。

暂停、继续、停止均作用于真实执行上下文，而不是只改数据库状态字段。

### 统一控制 API

- `GET /api/tasks/overview`
- `GET /api/tasks/history`
- `GET /api/tasks/auto`
- `POST /api/tasks/auto`
- `POST /api/tasks/flow`
- `POST /api/tasks/stages/{stage_key}`
- `GET /api/tasks/{task_id}`
- `POST /api/tasks/{task_id}/pause`
- `POST /api/tasks/{task_id}/resume`
- `POST /api/tasks/{task_id}/stop`
- `POST /api/tasks/{task_id}/cancel`

`/api/runtime` 的 `tasks` 字段改为统一 `task_service.overview()` 的活动/最近任务摘要。旧 `/api/run` 及 `/api/run/pause|resume|stop` 不存在。

---

## 五、任务状态与进度模型

### 状态

- `pending` 等待中
- `running` 运行中
- `pausing` 暂停中
- `paused` 已暂停
- `stopping` 正在停止
- `completed` 已完成
- `partial` 部分完成
- `failed` 已失败
- `stopped` 已停止
- `canceled` 已取消
- `skipped` 已跳过

活动状态：`pending/running/pausing/paused/stopping`。终态：`completed/partial/failed/stopped/canceled/skipped`。

### 任务记录

`task_runs` 记录：

- 任务 ID
- 任务类型：`auto/flow/stage`
- 触发来源：`auto/manual`
- 当前阶段
- 当前状态
- 总阶段数
- 已完成阶段数
- 当前阶段进度
- 整体进度
- 开始时间
- 结束时间
- 耗时
- 成功数量
- 失败数量
- 跳过数量
- 失败原因
- 停止原因
- 是否强制
- 详情 JSON

`task_stages` 记录每个阶段的顺序、名称、状态、进度、起止时间、耗时、成功/失败/跳过数量、原因和跳过类型。

`task_events` 记录任务事件日志，供任务详情抽屉展示。

### 进度真实性

- 进度按已完成阶段数和当前阶段真实计数计算，不按时间推算。
- 健康、业务批次按已处理节点数上报。
- 测速通过 `set_counters()` 同步真实测速任务完成数。
- 全部阶段被跳过时，任务不会被报告为“全部成功”。

### 终态区分

- 全部成功：`completed`
- 部分成功：`partial`
- 失败：`failed`
- 用户主动停止：`stopped`
- 依赖失败或主动取消：`canceled`
- 无可执行数据：`skipped`

---

## 六、任务冲突与重复执行

- 一个全局 `_EXECUTION_LOCK` 控制真实执行。
- 一个活动任务检查阻止第二个活动任务创建。
- 完整流程运行期间，另一个完整流程不能启动。
- 相同阶段不能同时运行冲突实例。
- 自动任务和手动任务遵循同一互斥规则。
- 阶段按依赖串行；当前实现不为了并行而破坏依赖。
- 服务启动时调用 `task_service.recover_interrupted()`，把上次活动任务标记为 `failed`，原因“服务重启，任务异常中断”，不会恢复为成功。
- 没有引入分布式队列、消息中间件或独立任务服务。

任务表使用 SQLite 旁路表，不改变冻结的 17 张业务表结构摘要。

---

## 七、前端任务控制界面

新增 `frontend/src/views/TaskCenter.vue`，路由 `/tasks`，标题“统一任务调度”，入口放在“总览”组首位。

页面包含：

- 自动运行开关
- 完整流程运行按钮
- 当前任务、当前阶段
- 整体进度和阶段进度
- 成功、失败、跳过数量
- 暂停、继续、停止按钮，按真实状态显示
- 单阶段执行网格，使用真实业务名称
- 最近任务记录与失败原因
- 任务详情抽屉，展示阶段与事件日志
- 活动任务 1.5 秒轮询，空闲 5 秒轮询

其他页面改造：

- `Dashboard.vue` 增加统一任务状态条。
- `HealthP2.vue`、`BusinessP3.vue` 的全量检测改为提示统一任务号。
- `QualityP4.vue` 的单节点/新节点/全部测速改为提示统一任务号。
- `UnifiedSubscriptionP622.vue`、`SubscriptionReleaseP631.vue` 使用统一任务返回字段。
- 保持现有视觉基础和五大导航，不提前整站重构。
- 页面不显示 P1–P6 内部编号。

---

## 八、旧任务入口清理

已删除：

- `backend/services/task_runtime.py`
- 旧调度作业 `job_fetch`
- 旧调度作业 `job_health_p2`
- 旧调度作业 `job_business_p3`
- 旧调度作业 `job_quality_p4`
- 旧调度作业 `job_competition_p5`
- 旧调度作业 `job_final_p6`
- 旧 `fetch_now`
- 测速队列自带的 `_schedule_loop` 和 `_schedule_task`

保留：

- `job_maintenance`，仅维护清理。
- 唯一自动入口 `job_task_auto()`。
- 旧 `manager.run_cycle` / `RuntimeState` 仅作为底层 helper 和历史测试依赖，不再有自动调度或 HTTP 入口。
- P2–P6 业务服务本身，继续作为阶段执行器。

全仓 `backend` 已无 `task_runtime` 引用。没有保留两套长期并存的用户任务系统。

---

## 九、数据保护

本批没有清空数据库，没有重建节点池，没有改变现有业务表。

保留：

- 机场资料和订阅地址
- 原始节点
- 历史基础检测
- 历史业务检测
- 历史质量评价
- 历史测速
- 历史竞争和优选记录
- 订阅生成记录
- 订阅发布记录
- 现有运行日志
- Token 和发布记录

新增的 `task_runs`、`task_stages`、`task_events` 是旁路任务记录表，懒创建。

`backend/database/migrate.py` 新增 `TASK_OPTIONAL_TABLES`，把三张任务表排除在冻结结构摘要之外。冻结的 17 张业务表仍保持原结构，备份校验和迁移 profile 不受任务表存在与否影响。

---

## 十、测试与 CI

### 本地回归

- 全量：`628 passed, 1 skipped`，耗时 69.72 秒。
- 迁移/备份专项：77 项通过。
- 前端：`npm run build` 成功，产出 `TaskCenter-*.js` 等资源。

### 专项测试 `tests/test_tasks_v2069.py`

9 项，覆盖：

1. 阶段目录使用真实业务名称，完整流程顺序正确。
2. 阶段失败后后续阶段依赖阻断。
3. 全部阶段跳过不误报为完成。
4. 暂停、继续、停止作用于真实执行。
5. 互斥阻止第二个任务，自动任务使用同一入口。
6. 重启恢复把中断任务标记为失败。
7. 自动开关读取配置中心。
8. 任务 API 路径与 `overview` 合同。
9. 现有管理接口通过 `task_service` 转发。

### CI

- main CI：`46261288701`，提交 `83d4e39`，`success`。
- Tag CI：`46261577671`，Tag `v2.069`，`success`。
- Tag CI 包含 test、容器 smoke、镜像构建和 amd64 离线包。

### 容器 smoke

本批修复了两个 smoke 问题：

1. 全新库没有 `np6_versions` 表时，统一订阅生成阶段在预查询处抛 `OperationalError`。改为由统一订阅服务自身 `_ensure` 建表并返回“无最终优选版本”的业务状态，单阶段 API 返回 409，smoke 接受冷启动 409。
2. 测速接口改为异步统一任务后不再同步返回 `created`。smoke 改为轮询 `/api/tasks/{id}`，要求测速任务进入 `completed` 或 `partial`，验证真实任务终态，而不是只验证入队数字。

最终 smoke 通过，`result: PASS`。

---

## 十一、修改文件

后端：

- `backend/tasks/__init__.py`（新增）
- `backend/tasks/catalog.py`（新增）
- `backend/tasks/control.py`（新增）
- `backend/tasks/store.py`（新增）
- `backend/tasks/service.py`（新增）
- `backend/api/routes.py`
- `backend/health/service.py`
- `backend/business/service.py`
- `backend/quality/service.py`
- `backend/competition/service.py`
- `backend/services/speed_queue.py`
- `backend/services/task_runtime.py`（删除）
- `backend/scheduler/manager.py`
- `backend/main.py`
- `backend/settings_center/catalog.py`
- `backend/database/migrate.py`
- `backend/config.py`

前端：

- `frontend/src/views/TaskCenter.vue`（新增）
- `frontend/src/App.vue`
- `frontend/src/main.js`
- `frontend/src/views/Dashboard.vue`
- `frontend/src/views/HealthP2.vue`
- `frontend/src/views/BusinessP3.vue`
- `frontend/src/views/QualityP4.vue`
- `frontend/src/views/UnifiedSubscriptionP622.vue`
- `frontend/src/views/SubscriptionReleaseP631.vue`

测试与脚本：

- `tests/test_tasks_v2069.py`（新增）
- `tests/conftest.py`
- `tests/test_engine_status.py`
- `tests/test_runtime_pipeline.py`
- `tests/test_maintenance_lock.py`
- `tests/test_settings_center_v2067.py`
- `tests/test_p73_settings_management.py`
- `tests/test_p74_unified_entry.py`
- `scripts/docker_smoke.py`

共 35 个文件，+2832 / -418。

---

## 十二、Git、Tag、Release 与离线包

- 基线：`528068871d3d8b71386f981bbb2c44b8bc026bab`（v2.068）
- 功能提交：`6a95eba20322b499795f0db067da2db1ad26d264`
- 结构修正：`77d3c71`
- smoke 兼容修正：`83d4e3998846c9f678b727f6164c24da9989f443`
- HEAD：`83d4e39`
- Tag：`v2.069`，指向 `83d4e39`
- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.069
- 离线包：`nodepoolme-v2.069-offline-amd64.tar.gz`
- 大小：88,806,432 bytes
- SHA256：`5616f5fcb6c104455b69686b995648223da738434f4ce64addcc7a89c4f1384e`
- 校验文件：https://github.com/laoXuHome/NodePoolME/releases/download/v2.069/nodepoolme-v2.069-sha256sums.txt

---

## 十三、结论与停止点

第三批目标已完成：

- 唯一任务编排入口已建立。
- 自动、完整流程、单阶段共用同一执行器。
- 依赖顺序、有效期跳过、强制单阶段可运行。
- 暂停、继续、停止作用于真实执行上下文。
- 状态、进度、计数和日志持久化。
- 自动与手动互斥；重启不误报成功。
- 订阅发布不能绕过生成和完整校验。
- 全局配置中心被调度器读取。
- 原有业务数据未被清理或重建。
- 后端回归、前端构建、main CI、Tag CI 与容器 smoke 通过。

本批到此停止，等待 ChatGPT 验收。未进入第四批，未提前进行整站 UI 重构或五大导航改版。
