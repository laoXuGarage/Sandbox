# P7.5-R1 节点事件展示修正报告

- 基线：`v2.062` / `616c84d`
- 修正版本：`v2.063`（前端 `2.0.63`）
- 范围：只修正 P7.5 节点详情中的 P1 节点事件展示
- 状态：完成，停止施工，等待验收

## 一、问题与根因

`NodeDetailP75.vue` 原来按旧字段读取事件：

```text
formatTs(e.at)
e.old_value → e.new_value
```

但后端 `node_detail()` 返回的是 `np_node_events` 的真实字段：

```text
at
from_layer / to_layer
from_health / to_health
from_competition / to_competition
reason
detail
```

其中不存在 `old_value/new_value`。因此旧页面只能显示时间、事件代码和固定“— → —”，管理层、健康、竞争状态的变化全部无法呈现。

## 二、修正内容

只修改节点详情的事件展示，没有改 P1–P6.3.2 业务逻辑、检测、评价、竞争、优选或发布规则。

### 2.1 字段与状态

新增 `frontend/src/utils/nodeEvents.js`，统一处理事件展示：

- `eventLabel()`：把 `node_ingested / name_changed / health_update / layer_transition / competition_update / qualification_granted` 等映射为中文名称，同时保留原始 `kind` 便于核对。
- `eventAxes()`：读取 `from_layer/to_layer`、`from_health/to_health`、`from_competition/to_competition`，转换为：
  - 管理层：原始池 / 健康池 / 观察池
  - 基础健康：健康 / 不健康 / 未知
  - 竞争状态：候选 / 优选 / 观察 / 淘汰
- 空值统一显示 `—`，不会把缺失字段补成“健康”或其他猜测值。
- 初始入库事件显示 `— → 观察池`，表示事件发生前的确没有历史状态，而不是伪造前值。

### 2.2 名称变化与资格事件

- `name_changed` 优先读取 `detail_json` 的 `old/new`，展示实际名称 `旧展示名 → 新展示名`。
- 兼容 `old_name/new_name`、`previous_name/current_name` 两种真实命名形式。
- `qualification_granted / qualification_revoked` 展示 `detail_json.qualification` 的实际资格名。
- `detail_json` 没有对应内容时不显示该行，不使用空字符串冒充名称。

### 2.3 原因

每条事件固定展示“原因”：

- 有 `reason` 时显示原始原因；
- `reason` 为 `null/空` 时显示 `—`；
- 同时展示 `actor` 记录者，仅在存在时显示。

## 三、修改文件

| 文件 | 内容 |
| --- | --- |
| `frontend/src/views/NodeDetailP75.vue` | 事件卡片改用真实字段；新增管理层/健康/竞争三轴、名称、资格、原因和记录者展示；补充样式 |
| `frontend/src/utils/nodeEvents.js` | 新增纯函数映射，供页面与前端单测共用 |
| `frontend/tests/nodeEvents.test.mjs` | 4 项 Node 原生单测 |
| `tests/test_p75_insights.py` | 新增接口字段契约专项，断言无 `old_value/new_value`，验证真实状态字段与 `detail_json` |
| `backend/config.py` | `2.062 → 2.063` |
| `frontend/package.json` / `package-lock.json` | `2.0.62 → 2.0.63`，新增 `test:node-events` |

## 四、验证

### 4.1 前端事件单测

```text
node --test tests/nodeEvents.test.mjs
4 pass / 0 fail
```

覆盖：

- 10 类 P1 事件标签；
- `name_changed` 优先 `detail_json`，缺失名称不伪造；
- 三轴前后值及 `—` 回退；
- 原因和资格缺失时不生成内容。

### 4.2 后端接口契约

`tests/test_p75_insights.py::test_p75_r1_node_event_payload_contract_for_detail_display`：

- 断言 `at` 为真实事件时间；
- 断言三层状态前后字段与真实值一致；
- 断言 `name_changed.detail == {"old":"旧展示名","new":"新展示名"}`；
- 断言响应中不存在 `old_value/new_value`；
- 断言无原因事件返回 `reason=None`，前端显示 `—`。

专项：`6 passed`。

### 4.3 全量回归

```text
595 passed, 1 skipped, 1 warning in 80.93s
```

### 4.4 前端构建

```text
✓ built in 13.96s
```

构建成功，未引入新依赖。

## 五、页面验收

截图使用独立演示库 `/tmp/p75-demo.db`，由 P7.5 测试夹具生成并额外写入名称变化、层级转换、竞争更新、资格授予事件；仅验证真实字段接线和页面渲染，不代表生产统计。

![P7.5-R1 节点事件展示](P7.5-R1-node-events.png)

页面实际渲染已验证：

- 名称变化：`旧展示名 → 新展示名`；
- 层级转换：`观察池 → 健康池`；
- 基础健康：`未知 → 健康`；
- 竞争状态：`观察 → 候选`；
- 无原因事件：`原因 —`；
- 资格事件：`资格 streaming`。

## 六、数据边界

- 只读取 `np_node_events` 已有记录，不新增、不回填、不推导事件。
- 旧事件本身没有记录的字段显示 `—`，不根据节点当前状态倒推历史。
- 前端只负责展示，不重新计算任何业务状态。
- 本次未删除、未替换、未新增其他页面，未修改 `/settings-center`。

## 七、提交与发布

| 项目 | 值 |
| --- | --- |
| 修正提交 | `c1fe733` |
| Tag | `v2.063` |
| 后端版本 | `2.063` |
| 前端版本 | `2.0.63` |
| GitHub | https://github.com/laoXuHome/NodePoolME |
| Release | https://github.com/laoXuHome/NodePoolME/releases/tag/v2.063 |
| 在线报告 | https://github.com/laoXuHome/laoXuHome/tree/main/NodePoolME-P7.5-R1 |
| CI main | `46230219135`，success |
| CI tag | `46230223515`，success |
| 离线包 | `nodepoolme-v2.063-offline-amd64.tar.gz`，88,775,335 bytes |
| SHA256 | `b904aba7aae5eb6686ef26b438b66324aaf134ff33d0adfec8af26f4bd0bb4e6` |

## 八、停止边界

P7.5-R1 到此停止，不进入 P7.6，等待验收。
