# NodePoolME 第一批施工交付报告

## Runtime Pipeline Consolidation｜底层运行链路收敛

- 版本：v2.065
- 分支：main
- 提交：`6511c9ce0f282a4a564182d33202357d0ba1b74f`
- 施工日期：2026-11-29
- 范围：后端运行链路、Mihomo 引擎状态、任务状态基础
- 不在本批：前端 UI、筛选算法、全局默认设置中心、独立测试环境、企业级兼容层

## 一、结论

第一批已完成。

1. 自动调度中已移除旧 P1 `job_cycle`，正式检测入口只剩 P2、P3、P4、P5、P6。
2. 已删除旧 `/api/run`、`/api/run/pause`、`/api/run/resume`、`/api/run/stop` 四个 HTTP 批次入口。
3. Mihomo 启动失败后不再静默创建 TCP 引擎并返回 `ready=True`。引擎正常必须同时满足：进程运行、控制 API 可用、真实 SOCKS 出口请求成功。
4. P2 基础检测、P3 业务检测、下载测速均增加了真实代理出口门禁。没有代理出口时，依赖代理的业务检测和测速不会执行。
5. 引擎状态与任务状态已分开：`/api/runtime` 返回结构化引擎快照和任务数组；`/healthz` 增加 `engine_ready`、`engine_state`。
6. 未清空机场资料、原始节点、历史检测数据、质量/测速记录、竞争记录、统一订阅历史、订阅发布历史。
7. 后端全量测试 605 passed、1 skipped；前端构建通过；GitHub CI 的 test、smoke、build 全部成功。
8. 已发布 Tag `v2.065` 与 GitHub Release，CI 已生成 linux/amd64 离线包。

## 二、施工前真实调用关系

审计以当前 main 最新代码和实际注册表为准，不按文件名判断。

### 2.1 自动调度器

施工前 `start_scheduler()` 注册了以下任务：

| 任务 | 周期 | 实际职责 | 处理结果 |
|---|---|---|---|
| `job_fetch` | 1 分钟 | 按机场间隔拉取订阅 | 保留 |
| `job_cycle` | 1 分钟 tick | 按 `test_interval_minutes` 调旧 P1 `run_cycle` | 删除并停止注册 |
| `job_maintenance` | 6 小时 | 数据库维护 | 保留 |
| `job_health_p2` | 5 秒 | P2 基础健康检测 | 保留 |
| `job_business_p3` | 10 秒 | P3 业务能力检测 | 保留 |
| `job_quality_p4` | 10 分钟 | P4 质量评价 | 保留 |
| `job_competition_p5` | 5 分钟 | P5 竞争与优选 | 保留 |
| `job_final_p6` | 5 分钟 | P6.1 最终优选快照 | 保留 |

施工前确实存在旧 P1 与 P2–P5 同时自动运行的问题：旧批次写 `nodes`、`batches`、`latency_results`、`test_results`，P2–P6 主要写 `np_nodes`、`np2_*`–`np6_*`。机场拉取同时更新 `nodes` 与 `np_nodes`。旧批次和 P2 虽然表不同，但会争用同一套节点探测和引擎端口，属于重复检测执行链路。

### 2.2 旧检测入口

- `job_cycle()` 是旧 P1 整批的自动入口。
- `/api/run` 是旧 P1 整批的手动入口。
- `/api/run/pause|resume|stop` 是旧批次控制入口。
- 前端没有调用以上四个 `/api/run*` 接口。
- 前端仍在调用 `/api/nodes/{id}/test`，该接口走 `manager.test_single_node()`，与旧整批共用延迟探测、结果写入等底层 helper，但不能在第一批直接删除，否则会破坏当前 Nodes 页的“单节点检测”。

### 2.3 其他职责边界

- 机场拉取是否依赖检测引擎：不依赖。`job_fetch` 只检查维护态、并发拉取状态和下载测速门禁；Mihomo 不可用不会阻止机场拉取。
- 统一订阅生成：只有手动 API `/api/unified-subscription/generate`，无自动调度。
- 订阅发布：只有手动 API `/api/subscription-release/publish`，无自动调度。
- 统一订阅与发布代码不引用检测引擎、下载测速队列或检测门禁，职责保持独立。

## 三、本批实际修改

### 3.1 调度收敛

`backend/scheduler/manager.py`

- 删除旧 `job_cycle()` 函数。
- `start_scheduler()` 不再注册 `cycle` job。
- 自动任务只保留 `fetch`、`maintenance`、`p2_health`、`p3_business`、`p4_quality`、`p5_competition`、`p6_final`。
- 为 `job_fetch`、`job_final_p6` 增加任务状态登记。
- 旧 `run_cycle()` / `_run_cycle()` 函数仍在文件中，但已无自动调度和 HTTP 入口。保留原因见“六、旧调度器与旧入口处理清单”。

### 3.2 旧 API 清理

`backend/api/routes.py`、`backend/models/schemas.py`

- 删除 `/api/run`。
- 删除 `/api/run/pause`。
- 删除 `/api/run/resume`。
- 删除 `/api/run/stop`。
- 删除 `RunIn` schema。
- `/api/runtime` 原地改为只读统一运行状态接口，返回：
  - `engine`：结构化引擎快照；
  - `tasks`：P2/P3/P4/P5/P6/fetch/speed 任务状态；
  - `fetching_airport_ids`；
  - `legacy_batch`：明确说明旧整批不自动调度、无 HTTP 触发。
- `/api/settings` 的 `system` 增加 `engine_status`。
- `/healthz` 增加 `engine_ready` 与 `engine_state`，原字段保留。

### 3.3 Mihomo 状态修复

`backend/config.py`、`backend/testers/engine.py`

新增配置：

| 配置 | 默认值 | 用途 |
|---|---|---|
| `MIHOMO_HEALTH_PORT` | `31900` | 独立 DIRECT SOCKS 健康监听端口 |
| `ENGINE_EGRESS_URL` | `http://www.baidu.com/` | 代理出口验证目标 |
| `ENGINE_EGRESS_TIMEOUT` | `8` 秒 | 出口验证超时 |

核心修改：

- `MihomoEngine._write_config()` 始终写入独立的 `np-engine-health` SOCKS listener，`proxy: DIRECT`，不绑定任何节点。
- 新增 `is_running()`、`health_port_open()`、`verify_egress()`。
- `verify_egress()` 先确认核心进程仍在运行，再等待健康 SOCKS 端口打开，最后通过该 SOCKS 请求 `ENGINE_EGRESS_URL`；只有 HTTP 200–399 才算通过。
- `_api_alive()` 改为 `trust_env=False`，避免宿主环境代理污染 127.0.0.1:9090 的检查。
- 重写 `EngineManager`：
  - `ready=True` 的唯一含义是：Mihomo 核心进程运行 + 控制 API 可用 + 真实代理出口验证通过。
  - 显式 `NODEPOOL_TEST_ENGINE=tcp`：`mode=tcp`、`state=tcp_only`、`ready=False`、`proxy_ready=False`，只声明 `capabilities.basic_tcp=True`，不再冒充 Mihomo。
  - Mihomo 启动失败：`mode=failed`、`engine=None`、`name=none`、`ready=False`、`error_code=engine_start_failed`，保留原始失败原因，不再创建 TCP 引擎替身。
  - Mihomo 进程和 API 正常但出口失败：`mode=mihomo`、`state=proxy_unavailable`、`core_running=True`、`api_alive=True`、`proxy_ready=False`、`ready=False`、`error_code=proxy_egress_unavailable`。
  - 新增 `ensure_proxy_ready()`：成功缓存 60 秒，失败后 15 秒内不重复探测，故障重启冷却 30 秒；核心死亡或恢复时允许后续任务重新启动。
  - `start(force=False)` 增加生命周期锁与重启冷却，避免 P2/P3 并发重启引擎。
  - `snapshot()` 输出 `mode/state/name/ready/core_running/api_alive/proxy_ready/degraded/error_code/error/checked_at/capabilities`。
- 日志可区分：启动失败、核心进程退出、代理出口不可用、正常运行、出口恢复。

### 3.4 下游代理门禁

`backend/health/service.py`

- `_default_prepare_ports()` 先调用 `ensure_proxy_ready()`。
- 未通过时不返回任何节点端口，P2 不执行依赖代理的检测。

`backend/business/service.py`

- P3 继续复用 P2 的 `prepare_ports`。
- 没有端口时不执行 `node_probe`，业务结果写 `engine_unavailable` / unknown。

`backend/services/speed_queue.py`

- 新增 `_proxy_ready()`。
- 批次拿到门禁后、执行前再次检查代理出口。
- 未通过时所有任务标 `engine_error`，写明确原因，不调用 `_run_batch_inner`，不执行测速。

### 3.5 统一运行状态基础

新增 `backend/services/task_runtime.py`

- 进程内任务状态注册表。
- 状态：`running`、`completed`、`failed`、`interrupted`、`skipped`。
- 字段：`label`、`started_at`、`finished_at`、`error`、`detail`。
- P2、P3、P4、P5、P6、fetch、speed 均登记开始和结束。
- 取消记 `interrupted`，异常记 `failed`，异常不再伪装成功。
- `/api/runtime` 将引擎状态与任务状态分开返回，后续总览可以接统一接口读真实状态。

## 四、修改文件清单

修改：

- `backend/api/routes.py`
- `backend/business/service.py`
- `backend/competition/service.py`
- `backend/config.py`
- `backend/health/service.py`
- `backend/models/schemas.py`
- `backend/quality/service.py`
- `backend/scheduler/manager.py`
- `backend/services/speed_queue.py`
- `backend/testers/engine.py`
- `frontend/package-lock.json`
- `frontend/package.json`
- `frontend/src/views/Login.vue`
- `tests/test_maintenance_lock.py`
- `tests/test_p3_business.py`

新增：

- `backend/services/task_runtime.py`
- `tests/test_engine_status.py`
- `tests/test_runtime_pipeline.py`

提交统计：18 files changed，772 insertions，98 deletions。

说明：`frontend/src/views/Login.vue` 只改版本兜底字符串，不改布局或交互；本批没有 UI 改造。

## 五、新旧运行链路关系

### 5.1 自动链路

```text
AsyncIOScheduler
├─ fetch          每 1 分钟   → 机场订阅拉取（独立，不依赖 Mihomo）
├─ maintenance    每 6 小时   → 数据库维护
├─ p2_health      每 5 秒     → P2 基础健康检测 → np_nodes / np2_*
├─ p3_business    每 10 秒    → P3 业务检测     → np3_*
├─ p4_quality     每 10 分钟  → P4 质量评价     → np4_*
├─ p5_competition 每 5 分钟   → P5 竞争与优选   → np5_*
└─ p6_final       每 5 分钟   → P6.1 最终快照   → np6_*
```

旧 `cycle` 不再出现在 scheduler 注册表中。

### 5.2 手动链路

```text
/api/nodes/{id}/test
└─ manager.test_single_node()
   └─ 复用旧底层延迟探测/结果写入 helper
      仅处理用户指定的一个节点，不是整批检测
```

```text
/api/unified-subscription/generate → 独立生成
/api/subscription-release/publish  → 独立发布
/api/airports/{id}/fetch           → 独立机场拉取
```

### 5.3 数据表关系

- 机场拉取同时维护旧 `nodes` 与新 `np_nodes`，属于兼容写入，不是检测执行。
- P1 历史仍保留在 `nodes`、`batches`、`latency_results`、`test_results`。
- P2–P6 使用 `np_nodes`、`np2_*`–`np6_*`。
- 本批没有新增数据库迁移，没有删除表，没有清空历史。

## 六、旧调度器与旧入口处理清单

| 对象 | 处理 | 原因 |
|---|---|---|
| `job_cycle()` | 已删除 | 旧 P1 整批自动入口，必须停止 |
| scheduler `cycle` job | 已删除注册 | 防止每分钟继续触发旧整批 |
| `/api/run` | 已删除 | 无前端调用，旧整批手动入口 |
| `/api/run/pause` | 已删除 | 无前端调用 |
| `/api/run/resume` | 已删除 | 无前端调用 |
| `/api/run/stop` | 已删除 | 无前端调用 |
| `RunIn` | 已删除 | 仅旧 `/api/run` 使用 |
| `run_cycle()` / `_run_cycle()` | 保留，未注册、无 HTTP 入口 | 当前 `/api/nodes/{id}/test` 与既有测试仍共用其底层 helper；强行物理移除会连带破坏 Nodes 页单节点检测和 CI 旧测试，按“可能破坏仍在使用的业务功能先停止删除”原则保留 |
| `test_single_node()` | 保留 | 前端 Nodes 页仍在调用 |
| `job_fetch` | 保留 | 机场拉取仍承担实际业务 |
| `job_maintenance` | 保留 | 数据库维护仍承担实际业务 |
| P2–P6 job | 保留 | 新检测体系唯一正式链路 |

保留的旧接口及其实际依赖：

| 接口 | 调用方 | 依赖 |
|---|---|---|
| `POST /api/nodes/{id}/test` | `frontend/src/views/Nodes.vue` | `manager.test_single_node()`、旧探测 helper |
| `POST /api/airports/{id}/fetch` | `frontend/src/views/Airports.vue` | `fetcher`、旧/新节点双写 |
| `/api/dashboard` | 当前 Dashboard | P1 历史与计划数据仍被读取 |
| 统一订阅/发布 API | 对应前端页面 | 独立业务，不依赖检测引擎 |

`/api/runtime` 没有前端调用方，本批只改后端返回结构，未改 UI。

## 七、Mihomo 状态修复说明

### 7.1 修复前的问题

修复前 `EngineManager.start()` 在 Mihomo 启动失败后创建 `TcpEngine`，最后无条件把 `ready` 置为 `True`。这会让依赖代理出口的 P3 业务检测、测速把“TCP 可连接”误认为“Mihomo 代理正常”。

### 7.2 修复后的判定

`ready=True` 必须同时满足：

1. Mihomo 核心进程仍在运行；
2. 控制 API `/version` 可访问；
3. 通过独立 DIRECT SOCKS 监听端口访问外部目标，HTTP 状态为 200–399。

任一条件失败，`ready=False`，并返回明确 `error_code` 和原因。

### 7.3 状态矩阵

| 场景 | mode | state | ready | proxy_ready |
|---|---|---|---|---|
| Mihomo 正常且出口通过 | `mihomo` | `running` | `true` | `true` |
| Mihomo 进程/API 正常、出口失败 | `mihomo` | `proxy_unavailable` | `false` | `false` |
| Mihomo 启动失败 | `failed` | `failed` | `false` | `false` |
| 显式 TCP 模式 | `tcp` | `tcp_only` | `false` | `false` |
| 进程退出 | `failed` | `failed` | `false` | `false` |

### 7.4 恢复逻辑

- 核心死亡或出口失败后，后续任务可以重试启动。
- 重启冷却 30 秒，避免风暴。
- 出口恢复后重新置 `ready=True`，并写恢复成功日志。
- 无代理出口时，P3 和测速不会执行；P2 只写 `engine_unavailable`/unknown，不伪装成节点失败。

## 八、数据保留情况

本批没有执行以下操作：

- 没有清空数据库。
- 没有重建节点池。
- 没有删除机场资料或订阅地址。
- 没有删除原始节点。
- 没有删除历史基础检测数据。
- 没有删除历史业务检测数据。
- 没有删除历史质量评价和测速记录。
- 没有删除历史竞争与优选记录。
- 没有删除统一订阅生成历史。
- 没有删除订阅发布历史。
- 没有执行全局恢复默认。

数据安全检查：本批提交的 diff 中没有 `DROP TABLE`、`TRUNCATE`、业务表 `DELETE FROM` 或清库调用；`task_runtime.reset_all()` 只清理进程内任务状态，仅测试使用，不触碰数据库。

## 九、验证与测试结果

### 9.1 后端全量

命令：`python -m pytest -q`

结果：**605 passed, 1 skipped，78–79 秒**。

日志：`/tmp/np-batch1-pytest.log`。

### 9.2 新增专项测试

`tests/test_engine_status.py` 7 项：

- 显式 TCP 只报告 `tcp_only`，不冒充 Mihomo ready。
- Mihomo 启动失败不降级 TCP。
- 核心和 API 正常但出口失败时不 ready。
- 出口验证通过后 ready，并可在恢复后重新 ready。
- 下游任务无代理时拒绝。
- 引擎状态与任务状态分离。
- 测速批次无代理时不执行探测。

`tests/test_runtime_pipeline.py` 2 项：

- 旧 `cycle` job 未注册。
- 旧 `/api/run*` 路由不存在，`/api/runtime` 仍存在。

`tests/test_p3_business.py` 新增 1 项：

- 无代理端口时，业务探测调用数为 0，状态为 unknown，队列正确清空。

以上专项共 **23 passed**（包含该文件原有测试）。

### 9.3 服务启动验证

真实 Mihomo v1.19.34（linux/amd64）验证：

- 正常：`/healthz` 返回 `engine=mihomo`、`engine_ready=true`、`engine_state=running`。
- 真实 EngineManager 脚本：`mode=mihomo`、`state=running`、`ready=True`、`core_running=True`、`api_alive=True`、`proxy_ready=True`。
- 真实出口请求：204/body/状态码不匹配三类目标均符合预期。

故障验证：

- `NODEPOOL_MIHOMO_BIN=/nonexistent/mihomo` 启动服务，`/healthz` 返回 `engine=none`、`engine_ready=false`、`engine_state=failed`。
- `/api/runtime` 返回 `error_code=engine_start_failed`、`error="Mihomo 内核启动失败...未找到 mihomo 内核"`，任务全部 idle。
- 证明启动失败不再伪装为正常或 TCP 降级。

### 9.4 前端

- `npm run build` 成功，13.01 秒。
- `npm run test:node-events` 4/4 通过。
- 本批无 UI 改动。

## 十、CI 与 Git

### 10.1 Git

- 基线：`6014581`
- 提交：`6511c9c`
- 当前 HEAD：`6511c9ce0f282a4a564182d33202357d0ba1b74f`
- Tag：`v2.065`
- 提交信息：`fix(runtime): v2.065 收敛检测链路并修复引擎误报`

### 10.2 CI

main push：

- https://github.com/laoXuHome/NodePoolME/actions/runs/46249996222
- test：成功 39 秒
- smoke：成功 41 秒
- build：成功 1 分 2 秒

tag v2.065 push：

- https://github.com/laoXuHome/NodePoolME/actions/runs/46250001575
- test：成功 47 秒
- smoke：成功 37 秒
- build：成功 1 分 2 秒

CI 中容器 `smoke` 流程实际通过：健康检查、登录、机场创建/拉取、节点池读取、单节点 Mihomo 与业务检测、备份、重启后迁移状态与数据行检查。

### 10.3 Release

- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.065
- 资产：
  - `nodepoolme-v2.065-offline-amd64.tar.gz`
  - `nodepoolme-v2.065-sha256sums.txt`
  - `npup`
- 离线包 SHA256：`f7ff7d70942c67c0305f39d25e06312cf9a3f77852aee6d39f585aef7debdd3a`

## 十一、需要验收方注意的边界

1. 旧 `run_cycle()` / `_run_cycle()` 作为未注册、无 HTTP 入口的内部代码保留。它不是运行中的第二条链路，但仍存在于代码中。物理移除会破坏 `/api/nodes/{id}/test` 共用的底层 helper 和现有 CI 旧测试，本批按“先停止删除”原则未扩大范围。
2. 显式 `NODEPOOL_TEST_ENGINE=tcp` 只保留单节点 TCP 诊断能力，P2 正式基础检测仍需要节点 SOCKS 端口。当前没有新增“无代理时的独立直连 TCP 基础检测结果”，避免把 TCP 结果混入新的基础健康数据。此语义需要在后续批次确认是否作为正式能力。
3. `test_on_start` 等 P1 启动检测设置仍留在设置中心注册表，但旧 P1 已不再自动执行；本批不提前实施全局设置中心，留待第二批统一治理。
4. 设置页旧文案仍可能显示“引擎降级”，后端已不再降级且返回精确状态；本批明确不改 UI，留待 UI 板块处理。
5. `ENGINE_EGRESS_URL` 默认百度，生产环境如出口目标不可达，会正确进入 `proxy_unavailable`，可通过 `NODEPOOL_ENGINE_EGRESS_URL` 调整。
6. `backend/static` 是构建产物且被 `.gitignore` 忽略；本批未提交静态产物，CI 从源码重新构建镜像。
7. `/api/runtime` 尚无前端消费方，本批只完成后端状态基础。

## 十二、停止状态

第一批施工到此停止。

未进入第二批，未执行全局默认设置中心，未改前端 UI，未改筛选算法，未清空任何业务数据。

等待 ChatGPT 验收。
