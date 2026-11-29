# P7.5 决策历史与数据总览报告

- 版本：`v2.062`（前端 `2.0.62`）
- 基线：`v2.061` / `aa62659`（P7.4 设置中心已验收）
- 功能提交：`616c84d`（在 `2443e7e` 基础上补充当前发布版本的分类来源统计）
- Tag：`v2.062`
- 状态：施工完成，等待 ChatGPT 在线验收
- 在线报告：https://github.com/laoXuHome/laoXuHome/tree/main/NodePoolME-P7.5
- 边界：本批只实施 P7.5，未进入 P7.6 或 P8

## 一、结论

P7.5 已把 P1–P6.3.2 已经落库的数据汇总为一个只读观察面：

- `/dashboard` 改为“数据总览”，回答节点池规模、六类优选、发布版本、引擎最近执行、业务通过、质量与竞争分布、近期真实趋势和异常。
- `/history` 新增“决策历史”，把 P1 入库、P5 状态转移、P6.1 成员变更与版本、P6.3.1 发布版本归一化为 13 类真实决策，可解释节点为什么进入观察、晋级、保留、替换、降级或淘汰。
- `/node/:node_id` 新增统一节点详情，以单个节点为主体汇总 P1 身份、P2 健康、P3 五类业务、P4 七天质量与测速、P5 六类竞争、P6.1 快照、P6.2.2 批次成员、P6.3.1 发布成员和该节点决策历史。

本批没有新建数据库表，没有新增第二套节点模型，没有重跑检测、评价或竞争，也没有恢复旧订阅、Legacy 测速或旧配置入口。P7.4 已验收的设置中心 `/settings-center` 保持原状。

## 二、数据源与只读边界

### 2.1 读取的数据源

| 阶段 | 表 | P7.5 用途 |
| --- | --- | --- |
| P1 | `airports`、`np_nodes`、`np_node_names`、`np_node_events` | 机场来源、节点身份、三层归属、基础健康、原始节点事件 |
| P2 | `np2_node_state`、`np2_checks`、`np2_target_results`、`np2_stage_results`、`np2_tcp_samples` | 最近健康状态、目标结果、阶段与 TCP 样本 |
| P3 | `np3_state`、`np3_checks` | 五类业务资格、最近业务检测 |
| P4 | `np4_current`、`np4_evaluations`、`np4_speed_meta`、`speed_runs` | 当前质量、小时评价桶、测速结果 |
| P5 | `np5_state`、`np5_history`、`np5_runs` | 六类竞争实时状态、状态转移、竞争批次 |
| P6.1 | `np6_versions`、`np6_entries`、`np6_changes` | 最终优选版本、成员快照、成员变更 |
| P6.2.2 | `np622_batches`、`np622_nodes` | 最新统一订阅批次与当前成员 |
| P6.3.1 | `np631_versions`、`np631_nodes`、`np631_state` | 当前发布版本、发布成员、当前指针 |
| P1 拉取 | `np_fetch_batches` | 最近节点拉取状态 |

`speed_runs` 是 P4 当前测速链路使用的运行记录表，不是已删除的 Legacy 测速页面或 Legacy 配置。P7.5 只读取其结果，不创建测速任务。

### 2.2 只读保证

`backend/insights/service.py` 只执行 `SELECT`：

- 不调用 `quality/service.summary()`，避免触发 P4 评价写入。
- 不调用 P2/P3/P4/P5/P6 的执行、重算、发布或 `ensure_schema` 方法。
- 不创建表、不写缓存、不写事件、不补造历史。
- 专项测试在调用总览和节点详情前后，断言 `np4_evaluations` 与 `np5_history` 行数完全不变。

### 2.3 现有历史可追踪范围

- 起点：各来源表中实际最早一条记录，取 P1 事件、P5 转移、P6.1 变更/版本、P6.3.1 发布版本的最小时间。
- 终点：各来源实际最新记录时间。
- 范围：只覆盖已经落库的真实记录；没有回填、推断或生成历史。
- 空库：返回空数组、零计数和明确空态，不渲染虚构节点或决策。

## 三、数据总览 Dashboard

页面：`/dashboard`，菜单名称“数据总览”。

### 3.1 页面能力

1. 六池 KPI：原始节点池、健康池、观察池、候选池、优选池、淘汰节点。
2. 六类优选结果：标准综合、GPT、YouTube、Telegram、GitHub、国外综合；每类同时显示 P5 实时 `preferred` 与 P6.1 最新快照数量，二者不一致时明确提示，不强行统一。
3. 发布与快照：当前有效发布版本、发布时间、节点数、**当前发布成员的标准/GPT/YouTube/Telegram/GitHub/国外综合分类来源计数**、P6.1 快照、P6.2.2 最新批次。
4. 最近执行状态：节点拉取、基础健康、业务专项、七天质量评价、下载测速、智能竞争。
5. 业务通过情况：五类业务 `qualified / pending / suspended / untested / unknown`。
6. 质量等级分布：P4 当前 `pass / fail / unknown / 未评价`，并显示速度等级分布。
7. 竞争状态分布：按六类最高状态去重后的 `preferred / candidate / observation / eliminated`。
8. 真实趋势：近 1/7/30 天质量评分与竞争决策数量；没有记录的日期不插零、不插估计值。
9. 最近决策：直接复用决策历史归一化结果。
10. 节点定位：按节点名、服务器、机场、区域搜索，并可跳转节点详情。
11. 统计口径：页面底部折叠面板逐项列出数据来源和规则。

### 3.2 统计口径

| 指标 | 来源 | 口径 |
| --- | --- | --- |
| 原始节点池 | `np_nodes` | `source_active=1` 且机场 `enabled=1` 的当前节点数；历史节点另列，不混入 |
| 健康池 | `np_nodes.management_layer` | `management_layer=healthy` 的当前节点数 |
| 观察池 | `np_nodes.management_layer` | `management_layer=observation` 的当前节点数 |
| 候选池 | `np5_state` | 六类中至少一类 `candidate`，且没有 `preferred` 的节点数（按最高状态去重） |
| 优选池 | `np5_state` | 六类中至少一类 `preferred` 的节点数（按最高状态去重） |
| 淘汰节点 | `np5_state` | 六类最高状态为 `eliminated` 的节点数 |
| 六类优选实时值 | `np5_state` | 每个分类 `state=preferred` 的当前节点数 |
| 六类优选快照值 | `np6_versions.category_counts_json` | P6.1 最新版本快照中的分类计数 |
| 当前发布分类来源 | `np631_nodes.categories_json` | 当前 `np631_state.current_version_id` 发布成员中，每个分类包含的节点数（一个节点可属于多个分类） |
| 质量等级 | `np4_current` | 直接读取最近评价；未评价节点单列，不按 0 分处理 |
| 业务通过 | `np3_state` | 按当前有效节点统计五类业务状态 |
| 最近执行 | `np_fetch_batches`、`np2_checks`、`np3_checks`、`np4_current`、`speed_runs`、`np5_runs` | 各表最近一条真实执行记录 |
| 趋势 | `np4_evaluations.bucket`、`np5_history.at` | 仅聚合实际存在的日期 |

口径说明：

- 健康池/观察池来自 P1 管理分层，候选池/优选池/淘汰来自 P5 竞争状态，是同一节点的两个真实维度，允许重叠。例如一个节点可以同时在健康池且已进入优选。
- P5 实时值与 P6.1 快照值本就可能不同：P5 是当前状态，P6.1 是最近一次版本快照；页面明确并列并提示差异，不擅自改写。
- 淘汰只按最高状态统计，不会把“某类淘汰但另一类优选”的节点算作淘汰节点。

### 3.3 异常提示

页面把需要关注的情况放到顶部“当前状态提示”：

- 节点池为空；
- 历史节点当前来源不可用；
- 尚未产生健康/竞争记录；
- 最近健康检测非成功；
- 当前节点没有质量评价；
- 没有有效发布版本；
- P5 实时优选与 P6.1 快照数量不一致。

这些提示只描述实际状态，不自动修复、不触发执行。

## 四、节点详情 Node Details

页面：`/node/:node_id`（隐藏路由，不进入侧栏菜单；由总览节点定位和决策历史“节点详情”跳转）。

### 4.1 页面结构

- 身份 Hero：节点名、机场、协议/服务器/端口、来源有效性、首次/最近出现、质量分、当前池与竞争状态、是否进入当前订阅。
- 事实条：机场来源、区域、基础健康、数据状态、当前竞争、当前订阅版本。
- 六类竞争矩阵：每类状态、评分、最近原因、是否进入 P6.1 快照及快照分数。
- 基础健康检测：P2 检查状态、P80、目标成功数，以及 `np2_target_results` 的目标结果、阶段和 TCP 样本。
- 五类业务检测：P3 状态与最近检查结果；未检测/未知明确显示。
- 最近七天质量：P4 质量分、可用率、延迟、稳定性、成熟度、有效快照、原因、七日趋势。
- 下载测速：P4 速度等级、速度、时间、有效字节、运行批次；无数据时显示“未测速/无数据”，不使用推测值。
- 最终优选与订阅：P6.1 最新快照成员、P6.3.1 当前发布版本、P6.2.2 最新批次成员。
- 该节点相关决策：复用统一决策归一化结果，可跳转完整历史。
- P1 节点事件：仅展示 `ts / kind / from_* / to_* / reason`，不参与决策推导。

### 4.2 数据来源

| 展示块 | 来源 |
| --- | --- |
| 身份与池 | `np_nodes` + `airports` + `np5_state` |
| P2 健康 | `np2_node_state`、`np2_checks`、`np2_target_results`、`np2_stage_results`、`np2_tcp_samples` |
| P3 业务 | `np3_state`、`np3_checks` |
| P4 质量与趋势 | `np4_current`、`np4_evaluations` |
| 下载测速 | `np4_current`、`np4_speed_meta`、`speed_runs` |
| P5 六类 | `np5_state` |
| P6.1 | `np6_versions`、`np6_entries` |
| P6.2.2 | `np622_batches`、`np622_nodes` |
| P6.3.1 | `np631_versions`、`np631_nodes`、`np631_state` |
| 决策历史 | P1/P5/P6.1/P6.3.1 归一化结果 |
| P1 原始事件 | `np_node_events` |

缺失时明确显示“未检测”“无数据”“不适用”或“未进入”，不重复执行检测，也不生成第二套节点数据。

## 五、决策历史 Decision History

页面：`/history`，菜单“决策历史”。

### 5.1 交互

- 时间线卡片按时间倒序展示。
- 顶部筛选：节点名/服务器/机场/原因/版本、机场来源、节点当前池、六类优选类别、决策类型、开始/结束日期、重置。
- 决策类型以 chips 展示，可单独筛选。
- 每条记录展示节点、时间、类型、前后状态、前后分、原因、来源记录，以及关联的 P5 竞争批次/P6 版本/发布版本。
- P5 准入记录可展开 `admission.checks` 明细。
- 节点记录提供“节点详情”跳转；节点详情提供“完整历史”跳转。
- 页面底部展示“现有历史可追溯范围与数据边界”。

### 5.2 决策类型清单

| 类型 | 标签 | 真实来源 | 触发依据 |
| --- | --- | --- | --- |
| `observation_entered` | 进入观察 | P1 `np_node_events.kind='node_ingested'` | 节点首次入库；`health_update` 明确排除 |
| `candidate_promoted` | 观察晋级候选 | P5 `np5_history.to_state='candidate'` | 实际状态转移与 reason |
| `preferred_promoted` | 候选晋级优选 | P5 `to_state='preferred'` 且无替换节点 | 实际状态转移与 reason |
| `replacement_promoted` | 替换优选 | P5 `to_state='preferred'` 且存在 `replaced_node_id` 或替换原因 | 新候选替换旧优选 |
| `preferred_replaced` | 被新节点替换 | P5 `preferred→observation`，reason=`replaced_by_new_node` | 旧优选被新节点替换 |
| `demoted` | 降级观察 | P5 其他进入 `observation` 的转移 | 实际状态转移 |
| `eliminated` | 淘汰 | P5 `to_state='eliminated'` | 实际状态转移与 reason |
| `readmitted` | 恢复重新观察 | P5 `eliminated→observation` 或 `source_readmitted` | 来源恢复或重新准入 |
| `preferred_retained` | 优选跨版本保留 | P6.1 `np6_changes.change_type='retained'` | 新版本快照中继续保留 |
| `preferred_result_added` | 优选结果新增 | P6.1 `added` | 新版本新增成员 |
| `preferred_result_removed` | 优选结果移出 | P6.1 `removed` | 新版本移除成员 |
| `final_version` | 最终优选版本变化 | P6.1 `np6_versions` | 实际生成版本 |
| `release_version` | 订阅发布版本变化 | P6.3.1 `np631_versions` | 实际手动发布 |

### 5.3 决策依据

- P5 展示 `before_score`、`after_score`、`reason`、`replace_reason`、`admission_json`，并展示由 `np5_runs.started_at/finished_at` 时间窗推导的竞争批次。
- P6.1 展示版本号、变更前后状态、变更计数；`detail_json` 中的 `changed_fields` 如存在则展示。
- P6.3.1 展示发布版本、节点数、新增/移除/保留计数。
- 所有记录均来自已有表，未合成一条“看起来合理”的历史。

## 六、查询与筛选

| 能力 | 接口参数 | 说明 |
| --- | --- | --- |
| 节点名称 | `q` | 节点名、服务器、机场、区域、协议 |
| 机场来源 | `airport_id` | 精确机场 |
| 节点池状态 | `pool` | `healthy/observation` 按 P1 管理分层；`candidate/preferred/eliminated` 按 P5 最高状态 |
| 优选类别 | `category` | 六类分类 |
| 决策类型 | `type` | 13 类之一 |
| 时间范围 | `start/end` | 支持日期或日期时间，按来源记录时间过滤 |
| 分页 | `page/per_page` | 节点默认 20，决策默认 30，最大 200 |

节点列表和决策历史都返回筛选选项、总数、分页和统计范围；不建设复杂报表系统。

## 七、接口

| 方法 | 路径 | 说明 |
| --- | --- | --- |
| GET | `/api/insights/overview?days=7` | 只读总览 |
| GET | `/api/insights/nodes?q=&airport_id=&pool=&category=&page=&per_page=` | 节点定位与筛选 |
| GET | `/api/insights/nodes/{node_id}?decision_limit=50` | 节点详情；不存在返回 404 |
| GET | `/api/insights/decisions?node_id=&q=&airport_id=&pool=&category=&type=&start=&end=&page=&per_page=` | 决策历史 |

四个接口均使用 `protected`，未登录返回 401。

## 八、页面、功能与旧功能处理

### 8.1 新增

- `backend/insights/__init__.py`
- `backend/insights/service.py`
- `frontend/src/views/DecisionHistoryP75.vue`
- `frontend/src/views/NodeDetailP75.vue`
- `tests/test_p75_insights.py`
- `docs/P7.5/` 报告与三张验收截图

### 8.2 修改

- `backend/insights/service.py`：总览补充当前发布版本按 `np631_nodes.categories_json` 的分类来源计数。
- `backend/api/routes.py`：新增四个只读接口；旧 `/api/dashboard` 保留给 App 侧栏。
- `frontend/src/views/Dashboard.vue`：整页替换为 P7.5 数据总览。
- `frontend/src/main.js`：新增 `/history`、`/node/:node_id` 路由；`/dashboard` 元信息改为 P7.5。
- `frontend/src/App.vue`：菜单“控制总览”改为“数据总览”，新增“决策历史”，不把节点详情放进菜单。
- `backend/config.py`、`frontend/package.json`、`frontend/package-lock.json`：版本升至 `2.062` / `2.0.62`。

### 8.3 旧功能处理

- 旧 `/dashboard` 展示已被新数据总览直接替代。
- 旧 `TrendChart.vue`、`OperationsMap.vue` 不再被 Dashboard 引用；本批未删除文件，避免无关全仓清理。它们不参与 P7.5 运行。
- 旧 `/api/dashboard` 未删除：App 侧栏和现有顶部汇总仍依赖它。
- 未恢复旧订阅体系、Legacy 测速、旧配置入口。
- 未改变 P1–P6.3.2 检测、七天质量、竞争、最终优选和发布规则。
- `/settings-center` 与 `/settings` 保持 P7.4 验收状态。

## 九、验证结果

### 9.1 自动化测试

- 专项：`python3 -m pytest -q tests/test_p75_insights.py`
- 结果：`5 passed`
- 覆盖：
  - 总览真实表统计与只读（前后 `np4_evaluations`、`np5_history` 行数不变）
  - 空库明确为空
  - 节点名称/机场/池/类别筛选、节点详情、404
  - 13 类决策来源、类型/类别/时间筛选、边界说明
  - 未登录 401
- 全量：`python3 -m pytest -q`
- 结果：`594 passed, 1 skipped`（181.12s，最终提交 `616c84d`）

测试过程中发现并修正的真实问题：

1. P1 事件表没有 `at/old_value/new_value`，实际字段为 `ts/from_*/to_*/reason`。
2. P6.1 版本表没有 `change_reason`，原查询会让 P6.1 变更静默为空。
3. 业务统计漏选 `node_id`，导致活跃节点过滤后全部归零。
4. 发布指针 `np631_state id=1` 已由 `release_store.ensure_schema` 初始化，测试改为更新已有行。
5. 健康分层与竞争状态是两个真实维度，节点池筛选按对应轴分别匹配，避免“优选节点无法按优选筛选”。

### 9.2 前端构建

- 命令：`npm run build`
- 结果：`✓ built in 22.55s`（最终提交 `616c84d`）
- 构建包含 `Dashboard-kbOck4CE.js`、`DecisionHistoryP75-D5wxArLM.js`、`NodeDetailP75-BOvo3wZk.js`。
- `backend/static/*` 仍由 `.gitignore` 忽略，不提交构建产物。

### 9.3 页面截图

截图使用独立验收库 `/tmp/p75-demo.db`，由专项测试夹具写入 2 个节点和真实表结构数据；关闭 P2–P6 调度器，`127.0.0.1:18090`，不连接生产库，不污染生产数据。截图仅用于验证页面渲染和真实字段接线，不代表生产统计。

![数据总览](P7.5-dashboard.png)

![决策历史](P7.5-decision-history.png)

![节点详情](P7.5-node-detail.png)

## 十、数据缺失边界

| 场景 | 页面行为 |
| --- | --- |
| 节点没有 P2 记录 | 显示“未检测”，不推断健康 |
| 节点没有 P3 状态 | 业务显示“未检测/未知” |
| 节点没有 P4 当前评价 | 质量显示“未评价”，不按 0 分 |
| 节点没有测速结果 | 显示“未测速/无数据”，不推测速度 |
| 节点没有进入 P5 竞争 | 六类显示“未进入” |
| 节点不在 P6.1 快照 | 显示“未进入最新最终优选快照” |
| 节点不在 P6.3.1 发布版本 | 显示“未进入最终订阅” |
| P5 保留成功 | P5 不写 `np5_history`；由 P6.1 `retained` 呈现，若 P6.1 未生成新版本则无该条记录 |
| P5 批次关联 | `np5_history` 无 `run_id`；按 `np5_runs` 时间窗推导，不在窗口内标记“P5 竞争记录” |
| P6.2.2 历史 | 没有每次合并/过滤的独立历史，只展示最新批次当前成员 |
| P4 评价批次 | 没有全局批次，只有 `np4_evaluations.bucket` 小时桶 |
| P2 事件 | `health_update` 每轮都会写，含未变化噪声，明确排除出决策历史 |

## 十一、完成标准自检

| 要求 | 结果 |
| --- | --- |
| Dashboard 展示真实节点池与引擎状态 | 已实现，数据来自 P1–P6.3.1 实际表 |
| 查看节点完整详情 | 已实现，隐藏路由 `/node/:node_id` |
| 追踪晋级、保留、替换、淘汰原因 | 已实现，13 类决策与前后分/原因/准入明细 |
| 查看六类优选结果变化 | 已实现，P5 实时 + P6.1 快照 + 版本变更 |
| 数据来源明确、缺失不伪造 | 已实现，页面口径、边界和空态均明确 |
| 不破坏 P1–P6.3.2 | 全量 594 项通过，未改业务规则 |
| 不破坏 v2.061 设置中心 | 未改 `/settings-center` 与 `/settings` |
| 测试与构建通过 | 专项 5 项、全量 594 项、前端构建通过 |

## 十二、发布信息

| 项目 | 值 |
| --- | --- |
| 功能提交 | `616c84d`（`2443e7e` + 发布分类来源补充） |
| Tag | `v2.062` |
| 后端版本 | `2.062` |
| 前端版本 | `2.0.62` |
| GitHub | https://github.com/laoXuHome/NodePoolME |
| Release | https://github.com/laoXuHome/NodePoolME/releases/tag/v2.062 |
| 在线报告 | https://github.com/laoXuHome/laoXuHome/tree/main/NodePoolME-P7.5 |

| CI main | `46228116075`，`success` |
| CI tag | `46228123411`，`success` |
| 离线包 | `nodepoolme-v2.062-offline-amd64.tar.gz`，88,775,509 bytes |
| SHA256 | `82aa3f934829dd2dd7d79e5e26e2dcf4270d9663c2bbd83d061e56c1fdd1d69a` |

tag 工作流自动构建并上传 linux/amd64 离线包、`sha256sums.txt` 和 `npup`；未生成其他架构。

## 十三、停止边界

P7.5 到此停止，不进入 P7.6。等待 ChatGPT 在线验收。
