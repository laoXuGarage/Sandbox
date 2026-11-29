# NodePoolME v2.066 引擎就绪语义修正交付报告

> 范围：只修正引擎就绪语义、状态接口及相关 P2 / P3 / 测速门禁。未修改前端 UI、默认设置和既有筛选算法，未进入第二批。
>
> 结论：v2.066 已提交、打 Tag、推送并完成 CI；amd64 离线包已生成。等待验收。

## 1. 基线与问题

- 基线提交：`6511c9ce0f282a4a564182d33202357d0ba1b74f`（`v2.065`）。
- v2.065 的健康监听使用 `proxy: DIRECT`，但对外把“DIRECT 出口可访问”表述为 `proxy_ready`。
- 该结果只能证明三项内容：Mihomo 核心在运行、控制 API 可用、宿主机网络可以走 DIRECT 通道。
- 它不能证明任何一个真实代理节点的出口可用。健康 listener 的 `proxy: DIRECT` 不携带节点认证，也不经过节点服务器。

v2.066 的核心修改是删除这个合并状态，改为三个独立概念：

1. `core`：Mihomo 核心本身。
2. `direct`：宿主机的 DIRECT 通道。
3. `proxy`：最后一次显式执行的真实节点代理出口验证。
4. `node_health`：每个节点在 P2 中的独立检测结果，不并入引擎状态。

## 2. 状态语义

### 2.1 `core`

| 字段 | 类型 | 含义 |
|---|---|---|
| `ready` | `bool` | 核心进程、控制 API、健康监听端口三项均正常 |
| `running` | `bool` | Mihomo 核心进程在运行 |
| `api_alive` | `bool` | 控制 API 可响应 |
| `health_port` | `bool` | 健康监听端口可连接 |

`core.ready` 是 Mihomo 任务的总门禁。核心不可用时，P2、P3 和测速都不能执行。

### 2.2 `direct`

| 字段 | 类型 | 含义 |
|---|---|---|
| `ready` | `bool` | DIRECT 健康监听访问出口目标的结果 |
| `target` | `string` | 本次 DIRECT 验证目标 |
| `checked_at` | `string \| null` | 最后检查时间 |
| `error` | `string \| null` | DIRECT 验证错误 |

该轴只代表宿主机网络和核心 DIRECT 通道，不参与节点任务门禁。

### 2.3 `proxy`

| 字段 | 类型 | 含义 |
|---|---|---|
| `available` | `bool \| null` | 最后一次真实节点出口验证是否成功；未验证为 `null` |
| `scope` | `"last_verified_node"` | 明示该结果只覆盖最后验证的那个节点 |
| `node_id` | `int \| null` | 被验证节点 ID |
| `checked_at` | `string \| null` | 验证时间 |
| `error` | `string \| null` | 验证错误或未验证原因 |

该字段不是“所有节点都可用”的全局结论。生产链路不会因为查询状态接口而自动发起节点探测；未显式验证时保持 `null`。每个节点的真实结果仍以 P2 的 `np2_*` 数据和 P3 的节点业务检测为准。

### 2.4 `node_health`

`node_health` 是 P2 每个节点自己的检测结果，来源为 `np2_*`。它不写入引擎快照，也不由 `core` 或 `direct` 推导。

`/api/runtime` 中以元信息明确标注：

```json
{
  "scope": "per_node",
  "source": "P2 基础检测数据（np2_*）",
  "not_engine_state": true
}
```

## 3. 快照结构

```json
{
  "mode": "mihomo|tcp|failed|stopped",
  "state": "running|failed|tcp_only|core_unavailable|stopped",
  "name": "mihomo|none|tcp",
  "core": {
    "ready": true,
    "running": true,
    "api_alive": true,
    "health_port": true
  },
  "direct": {
    "ready": false,
    "target": "http://127.0.0.1:1/never",
    "checked_at": "2026-11-29 18:26:49",
    "error": "DIRECT 出口验证失败：RemoteProtocolError"
  },
  "proxy": {
    "available": null,
    "scope": "last_verified_node",
    "node_id": null,
    "checked_at": null,
    "error": "尚未执行实际节点代理出口验证"
  },
  "error_code": null,
  "error": null,
  "checked_at": "2026-11-29 18:26:49",
  "capabilities": {
    "basic_tcp": true,
    "node_proxy": true,
    "business_probe": true,
    "speedtest": true,
    "direct_egress": false
  }
}
```

顶层不再存在 `ready` 或 `proxy_ready`。

## 4. 代码修改

### 4.1 `backend/testers/engine.py`

- 删除 `ready`、`proxy_ready` 合并状态。
- 删除 `ensure_proxy_ready()`。
- 新增 `ensure_core_ready()`：只以 `core` 为门禁。
- 新增 `refresh_direct()`：DIRECT 独立刷新，不改变节点门禁。
- 新增 `verify_node_proxy(node, target=None)`：通过真实节点专属 SOCKS 监听验证出口，并记录最后一次验证结果。
- `_verify_core()` 只检查核心进程、API 和健康端口；核心从不可用恢复时自动刷新 DIRECT。
- `_set_core_failure()` 只表示核心失败，同时清空 DIRECT / PROXY 结果，避免残留旧结果。
- `snapshot()` 输出 `core / direct / proxy` 三轴，不再输出顶层 `ready / proxy_ready`。
- `MihomoEngine.verify_egress()` 改名为 `verify_direct()`，错误文案改为 DIRECT 语义。
- 健康 listener 仍为 `np-engine-health`、`proxy: DIRECT`，注释明确它只验证核心、listener 和宿主机网络，不作为代理节点证据。

### 4.2 `backend/health/service.py`

- P2 的 `_default_prepare_ports()` 从 `ensure_proxy_ready()` 改为 `ensure_core_ready()`。
- 核心正常即准备节点专属 SOCKS 端口，并逐节点检测。
- DIRECT 失败不再导致整批 P2 跳过。
- 核心不可用仍返回空端口，由调用方将结果置为 unknown，而不是冒充节点失败。

### 4.3 `backend/services/speed_queue.py`

- `_proxy_ready()` 改为 `_core_ready()`，测速批次只由核心状态放行。
- `_run_batch_inner()` 在准备端口后逐个检查 `block_ports`。
- 没有节点专属端口时，任务标为 `engine_error`，不调用 `speedtest.run_node`。
- 若整批全部无端口，批次状态记为 `failed`，不伪装为 `completed`。
- 核心不可用时，整个测速批次仍直接失败。

### 4.4 `backend/api/routes.py`

- `/healthz` 删除 `engine_ready`，改为：
  - `engine_core_ready`
  - `engine_direct_ready`
  - `engine_proxy_available`（对象，包含 `available / scope / node_id / checked_at / error`）
  - `engine_state`
- `/api/runtime` 返回新的三轴 `engine`、任务状态、拉取机场集合和 `legacy_batch`。
- `/api/runtime` 增加 `node_health` 的 `per_node` 元信息，明确它不属于引擎状态。
- `/api/settings` 的 `system.engine_status` 自动使用新快照。

### 4.5 修改文件清单

| 文件 | 修改 |
|---|---|
| `backend/testers/engine.py` | 三轴状态、`ensure_core_ready`、`refresh_direct`、`verify_node_proxy` |
| `backend/health/service.py` | P2 改用核心门禁 |
| `backend/services/speed_queue.py` | 测速核心门禁和真实节点端口检查 |
| `backend/api/routes.py` | `/healthz` 与 `/api/runtime` 新状态结构 |
| `backend/config.py` | `VERSION="2.066"` |
| `frontend/package.json` | `2.0.66` |
| `frontend/package-lock.json` | `2.0.66` |
| `frontend/src/views/Login.vue` | 版本兜底 `2.066`；未改界面 |
| `tests/test_engine_status.py` | 三轴与门禁专项测试 |
| `tests/test_p3_business.py` | P3 无真实端口不探测 |
| `tests/test_runtime_pipeline.py` | `/healthz`、`/api/runtime` 状态字段测试 |

## 5. 下游门禁

| 能力 | 核心不可用 | 核心正常、DIRECT 失败 | 核心正常、DIRECT 正常、节点出口失败 |
|---|---|---|---|
| P2 基础检测 | 不准备端口；结果 unknown | 准备节点专属 SOCKS 端口并逐节点检测 | 节点按真实出口结果判定；DIRECT 成功不代判节点可用 |
| P3 业务检测 | 禁止执行 | 有实际端口才执行 `node_probe` | 业务探测失败计入节点自身结果 |
| 测速 | 批次失败 | 有实际端口才执行 | 无端口标 `engine_error`；全部无端口则批次失败 |

核心状态是唯一可以阻断 Mihomo 任务的条件。DIRECT 结果不再参与 P2、P3 或测速的放行判断。

## 6. 必要测试与结果

### 6.1 专项测试

命令：

```bash
python -m pytest -q tests/test_engine_status.py tests/test_runtime_pipeline.py tests/test_p3_business.py
```

结果：`26 passed, 1 warning in 24.36s`。

覆盖场景：

| 场景 | 断言 |
|---|---|
| DIRECT 失败，真实节点可用 | `core.ready=True`、`direct.ready=False`、P2 仍返回 `{1: 32010}`、`verify_node_proxy=True` |
| DIRECT 成功，真实节点不可用 | `direct.ready=True`、`proxy.available=False`，不得判定节点可用 |
| Mihomo 核心启动失败 | `core.ready=False`、不得回退为 TCP 并宣称代理可用 |
| 核心正常、节点出口正常 | `core.ready=True`、节点验证成功 |
| 核心正常、节点出口失败 | 节点验证失败，DIRECT 结果不改变节点结论 |
| 核心不可用 | P2 返回空端口，测速 `_core_ready()` 拒绝执行 |
| 测速无真实节点端口 | 任务 `engine_error`，不调用 `run_node` |
| 状态接口 | `/healthz` 三轴字段，`/api/runtime` 引擎与 `node_health` 分离 |

专项测试名称：

- `test_explicit_tcp_is_tcp_only_without_proxy_claim`
- `test_mihomo_start_failure_does_not_fall_back`
- `test_direct_failure_does_not_block_real_node_ports`
- `test_direct_success_does_not_make_a_broken_node_available`
- `test_core_ready_node_proxy_ok_and_failed`
- `test_core_unavailable_blocks_node_jobs`
- `test_speed_requires_real_node_port`
- `test_engine_state_is_separate_from_task_state`
- `test_healthz_exposes_three_engine_axes`
- `test_runtime_keeps_engine_and_node_health_separate`
- `test_no_proxy_port_skips_every_business_probe`

### 6.2 全量回归

```bash
python -m pytest -q
```

结果：`608 passed, 1 skipped, 1 warning in 79.17s`。

日志：`/tmp/np-batch1r-pytest.log`。

### 6.3 前端

```bash
npm run build
npm run test:node-events
```

- 构建：`✓ built in 12.76s`。
- 节点事件测试：`# pass 4`、`# fail 0`。

### 6.4 真实 Mihomo 三轴验证

脚本：`/tmp/np_engine_axes_live.py`。
环境：真实 Mihomo v1.19.34 二进制、本地 SOCKS5 节点、本地 HTTP 204 目标。

实际输出：

```text
start direct-fail: state=running, core.ready=True, direct.ready=False, proxy.available=None
P2 ports with direct failure: {1: 32010}
actual node with direct failure: True 节点代理出口可用
direct success: True DIRECT 出口可用（HTTP 204，4ms）
actual node bad with direct success: False 3 秒内无响应
AXES LIVE OK
```

这组结果同时证明：

- DIRECT 失败没有阻止 P2 准备真实节点端口。
- DIRECT 失败时真实节点仍可验证为可用。
- DIRECT 成功时坏节点仍为不可用，不会错误放行。

### 6.5 真实服务状态接口验证

1. Mihomo 缺失时：`/healthz` 返回 `engine_core_ready=false`、`engine_direct_ready=false`、`engine_proxy_available.available=null`、`engine_state=failed`。
2. 真实 Mihomo 启动、DIRECT 目标返回 404 时：`/healthz` 返回 `engine_core_ready=true`、`engine_direct_ready=false`、`engine_state=running`；`/api/runtime` 的 `engine.proxy.available=null`，`node_health` 明确为 `not_engine_state=true`。

状态接口没有把 DIRECT 失败解释为核心失败，也没有把 DIRECT 结果解释为代理节点可用。

## 7. Git 与 CI

### 7.1 Git

- 提交：`3220e741702edae9f6a4fa6b9d9967e30fec82fd`
- 提交标题：`fix(engine): separate core, direct and node proxy readiness semantics`
- 分支：`main`
- Tag：`v2.066`，指向同一提交。
- 基线：`6511c9ce0f282a4a564182d33202357d0ba1b74f`
- 改动：11 个文件，`+395 / -201`。

### 7.2 CI

| 运行 | 链接 | 结果 |
|---|---|---|
| main | https://github.com/laoXuHome/NodePoolME/actions/runs/46251959977 | 成功；test 37s、smoke 44s、build 47s |
| v2.066 Tag | https://github.com/laoXuHome/NodePoolME/actions/runs/46251966035 | 成功；test 43s、smoke 42s、build 1m5s |

### 7.3 Release

- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.066
- 离线包：`nodepoolme-v2.066-offline-amd64.tar.gz`
- 校验文件：`nodepoolme-v2.066-sha256sums.txt`
- SHA256：`87bf17cb2e1a668d652c6a98b03adecf040a854d79a1cee5e4ebf96d0b263eb2`
- 升级工具：`npup`

## 8. 边界与遗留

- 本批没有新增自动调用 `verify_node_proxy()` 的生产入口。`engine.proxy.available` 的语义是“最后一次显式验证的单个节点结果”，不是所有节点的全局可用性；未验证时为 `null`。
- 每个节点的真实可用性仍以 P2 的 `np2_*` 数据、P3 的业务检测和各自节点专属 SOCKS 端口结果为准。
- 旧 `run_cycle()` 等内部实现继续保留，原因是 `/api/nodes/{id}/test` 和 CI 旧测试仍共用；它未注册、无 HTTP 入口。
- 本批未修改 Settings.vue 等前端界面，未修改默认设置，未修改既有筛选算法。
- 第二批未开始。

## 9. 验收结论

v2.066 已把“宿主机 DIRECT 可访问”和“真实代理节点出口可用”分开，并对 P2、P3、测速分别使用核心能力和实际节点端口作为门禁。专项、全量、真实 Mihomo 场景和 CI 均已通过。

当前状态：等待验收。
