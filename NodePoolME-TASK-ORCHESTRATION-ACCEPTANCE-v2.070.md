# NodePoolME v2.070 任务调度验收修正报告

## 一、交付摘要

本次修正在 `v2.069` / `83d4e39` 基线上完成，不重做第三批，不改变已确认的总体架构，不进入第四批。

三项修正均已落地：

1. 统一任务编排器强制执行阶段依赖检查。
2. 质量评价阶段改为非阻塞、可暂停继续停止、逐节点真实进度。
3. 智能竞争阶段增加任务级控制，逐节点安全边界与真实进度，中断不误报成功。

未重建数据库、未清空业务数据、未修改冻结的 17 张业务表结构、未改动五大导航。

## 二、版本与提交

| 项目 | 值 |
| --- | --- |
| 基线 | `83d4e3998846c9f678b727f6164c24da9989f443` / `v2.069` |
| 修正提交 | `132665132ae7b58211687399fb222933fa665f82` |
| 提交标题 | `v2.070: enforce task stage dependencies and real quality/competition control` |
| HEAD | `132665132ae7b58211687399fb222933fa665f82` |
| Tag | `v2.070` |
| Release | https://github.com/laoXuHome/NodePoolME/releases/tag/v2.070 |
| 应用版本 | `2.070` |

修改文件：

- `backend/tasks/service.py`
- `backend/tasks/control.py`
- `backend/tasks/store.py`
- `backend/quality/service.py`
- `backend/competition/engine.py`
- `backend/competition/service.py`
- `backend/config.py`
- `tests/test_tasks_v2070.py`（新增）

## 三、修正一：编排器强制执行阶段依赖

### 实现

在 `backend/tasks/service.py::_run_task()` 中，每个阶段在 `store.begin_stage()` 之前统一执行 `_dependency_block()`：

- `flow` / `auto`：依赖范围限定为本次实际阶段集合。
- `stage`：依赖范围仅含该单阶段自身，不受未参与的完整流程阶段误限制。
- 前置阶段缺失、`failed`、`stopped`、`canceled`，或阻断性跳过：后续阶段不调用业务执行器。
- 阻断性跳过集合沿用目录定义：`no_data`、`no_nodes`、`dependency`、`batch_running`。
- 非阻断跳过：`not_due`、`up_to_date`、`manual_only`、`outside_window`、`schedule_off`，允许后续阶段使用有效历史数据继续。
- 阻断时仍创建阶段记录，立即标记 `skipped`，`skip_kind="dependency"`，原因写明具体前置阶段。
- 阶段返回 `failed` 后不再直接跳出整条流程，而是让后续阶段逐一通过依赖检查并标记 `dependency`。
- 阶段抛异常仍保留异常失败语义，剩余阶段不得静默执行。
- 原阶段顺序、业务算法、自动阶段集合均未改变。

关键逻辑：

```python
def _dependency_block(key, results, scope):
    for dep in STAGE_BY_KEY[key].get("depends_on") or []:
        if dep not in scope:
            continue
        item = results.get(dep)
        if not item:
            return f"前置阶段“{STAGE_BY_KEY[dep]['label']}”未执行"
        status = item.get("status") or "skipped"
        if status == "failed":
            return f"前置阶段“{STAGE_BY_KEY[dep]['label']}”已失败"
        if status in ("stopped", "canceled"):
            return f"前置阶段“{STAGE_BY_KEY[dep]['label']}”已停止/取消"
        if status == "skipped" and item.get("skip_kind") in BLOCKING_SKIPS:
            return f"前置阶段“{STAGE_BY_KEY[dep]['label']}”阻断跳过：{item.get('reason')}"
    return None
```

## 四、修正二：质量评价任务控制与真实进度

### 实现

`backend/quality/service.py`：

- 新增 `evaluation_plan()`：只完成有效期判断、节点清单与设置准备，不执行批量评价。
- 新增 `record_evaluation()`：保留原中文日志语义。
- `evaluate_all()` 复用计划后逐节点调用 `evaluate_node()`；评分算法和 `sync_speed=False` 未变。

`backend/tasks/service.py::_stage_quality()`：

- 不再在异步事件循环中同步遍历节点池。
- 计划生成通过 `asyncio.to_thread()` 执行。
- 每个节点评价单次 `asyncio.to_thread()` 执行，事件循环不阻塞。
- 每个节点前调用 `await control.checkpoint()`；暂停后不再派发新节点，停止抛出 `TaskStopped`。
- 已开始的单节点计算允许完成。
- 每节点后 `control.set_counters(done=..., success=..., failure=..., total=...)`，进度来自真实完成节点，不做时间估算。
- 单节点异常计入失败并继续剩余节点；终态区分 `completed` / `partial` / `failed`。
- 评分结果、评分算法、日志含义不变。

## 五、修正三：智能竞争任务控制与真实进度

### 实现

`backend/tasks/control.py`：

- 新增 `thread_gate` 与 `checkpoint_sync()`，供后台线程在执行安全边界检查暂停/停止。
- 暂停在 worker 线程内阻塞并上报一次 `paused`；恢复后上报 `resumed`。
- 停止从暂停中立即退出，抛 `TaskStopped`。

`backend/competition/engine.py`：

- `run()` 新增可选 `control` / `progress` 参数；独立 HTTP、调度等调用者不传时保持原批次路径与行为。
- 有控制时先刷新 P4，再预加载类别状态，计算真实总节点数。
- 每类别、每节点前检查暂停/停止。
- 节点改为逐节点事务：节点提交后立即上报真实进度，暂停不会持有写锁等待。
- 已开始节点允许完成；停止后不再启动新节点，已提交有效结果保留。
- 中断时 `np5_runs.status="stopped"`，记录 `interrupted=true`，记录事件，并重新抛出原异常；绝不把竞争批次记成 `success`。
- 原有竞争评分、晋级、淘汰、恢复规则未改。
- `backend/competition/service.py` 仅透传 `control` / `progress`。

`backend/tasks/service.py::_stage_competition()`：

- 将任务控制与进度回调传入竞争服务。
- 成功、失败、跳过均使用引擎真实节点结果计数。
- `TaskStopped` 由任务主循环统一按停止处理。

## 六、必要测试与覆盖

新增 `tests/test_tasks_v2070.py`，覆盖要求的十类场景：

| 序号 | 场景 | 测试 |
| --- | --- | --- |
| 1 | 阻断性跳过阻止依赖阶段执行 | `test_blocking_skip_stops_dependent_executor` |
| 2 | 非阻断性跳过允许后续使用有效历史 | `test_non_blocking_skip_uses_valid_history_and_continues` |
| 3 | 单阶段任务不受完整流程依赖错误限制 | `test_single_stage_does_not_require_a_full_flow_context` |
| 4 | 质量评价可暂停、继续、停止 | `test_quality_task_pause_progress_and_resume`、`test_quality_task_stop_preserves_finished_nodes` |
| 5 | 质量进度随真实节点推进 | 质量暂停用例中断言真实处理节点数 |
| 6 | 竞争可暂停、继续、停止 | `test_competition_task_pause_progress_resume`、`test_competition_task_stop_is_not_reported_success` |
| 7 | 竞争进度真实推进 | 以 `TaskControl` 首个真实节点进度触发暂停并断言 `done < total` |
| 8 | 停止后未开始节点不继续处理 | 质量/竞争停止用例均断言节点调用数不再增加 |
| 9 | 竞争中断不误报成功 | 断言 `np5_runs.status == "stopped"` 且任务阶段为 `stopped` |
| 10 | 原有评分、竞争结果及历史数据不受影响 | 既有 P4/P5 全量回归；`test_competition_control_path_keeps_existing_scores` 对比受控/非受控评分与状态 |

测试不只使用完全模拟执行器：质量用例使用真实 `evaluate_node`（仅加延迟包装），竞争用例使用真实 `engine._evidence` / `_process` 与真实节点、P4/P5 状态表，仅对证据函数加延迟以建立控制窗口。

## 七、验证结果

- 全量后端测试：`637 passed, 1 skipped`，耗时 `165.89s`。
- 专项回归：任务/竞争/质量 `40 passed`。
- 前端生产构建：`npm run build` 成功，`✓ built in 21.77s`。
- main CI：`46271375355`，`success`。
  - https://github.com/laoXuHome/NodePoolME/actions/runs/46271375355
- Tag CI：`46271715801`，`success`。
  - test：success
  - smoke：success
  - build：success
  - https://github.com/laoXuHome/NodePoolME/actions/runs/46271715801
- 容器 smoke：`"result": "PASS"`；重启后 `airports=1, nodes=1, baseline_rows=1`，停机后维护状态 `INACTIVE`。
- 离线包：`nodepoolme-v2.070-offline-amd64.tar.gz`，`88,809,160` bytes。
- SHA256：`aab9d5817d316f957d386b9f7196acd026355c86bf176cb821c6eb8163148b34`。
- 校验文件：https://github.com/laoXuHome/NodePoolME/releases/download/v2.070/nodepoolme-v2.070-sha256sums.txt

## 八、约束遵守

- 在现有 `main` 分支修复，未重做第三批。
- 未重建数据库，未清空业务数据。
- 未修改冻结的 17 张业务表结构；无新增迁移。
- 未改动五大导航，未进入第四批。
- 原有质量、竞争、晋级、淘汰、恢复算法未改。
- 独立 HTTP 竞争入口不传控制参数时走原批次路径，行为保持。
