# 真实路由与页面清单 · NodePoolME v2.063

路由为 Vue Router `createWebHashHistory`，浏览器地址必须使用 `/#/...`。下表由 `frontend/src/main.js` 实际路由与 `App.vue` 的 17 个 `menus` 对照得出；`/` 仅重定向到 `/dashboard`，不渲染独立页面；没有 catch-all 404 路由。

| # | 页面 | 路由 | 侧栏入口 | 组件 | 独立路由 | 数据状态 | 主要内容 |
|---|---|---|---|---|---|---|---|
| 01 | 登录 | /login | 无（未登录） | 登录页 | 是 | 否 | 公开 | 登录、错误提示、版本号 |
| 02 | 数据总览 | /dashboard | 总览 | Dashboard | 是 | 否 | 正常/空库 | 9 KPI 区、六类、发布、引擎、决策 |
| 03 | 决策历史 | /history | 总览 | DecisionHistoryP75 | 是 | 否 | 正常/空库 | 筛选、44 条事件、类型 Chip |
| 04 | 节点详情 | /node/:node_id | 隐藏详情 | NodeDetailP75 | 否 | 否 | 正常/异常 | P1–P6.3.2 证据、六类、事件 |
| 05 | 机场接入 | /airports | 源与资产 | Airports | 是 | 否 | 正常/空库 | 3 机场表、拉取/过滤/历史/编辑/删除 |
| 06 | 节点池 | /nodes | 资产 | Nodes | 是 | 否 | 正常/空库 | 14 节点、7 筛选、缓存状态 |
| 07 | 三层节点池 | /nodepool | 资产 | NodePoolP1 | 是 | 否 | 正常/空库 | P1 原始/健康/观察/仅原始层 |
| 08 | 基础健康 | /health | 检测流水线 | HealthP2 | 是 | 否 | 正常/空库 | 2 目标、11 节点、P2 检查 |
| 09 | 业务专项检测 | /business | 检测流水线 | BusinessP3 | 是 | 否 | 正常/空库 | 5 业务、目标、11 节点表 |
| 10 | 质量评价与下载速度 | /quality | 检测流水线 | QualityP4 | 是 | 否 | 正常/空库 | 6 KPI、4 段、6 档速度、12 列表 |
| 11 | 智能节点竞争 | /competition | 检测流水线 | CompetitionP5 | 是 | 否 | 正常/空库 | 6 KPI、6 类竞争、12 行状态 |
| 12 | 最终优选结果 | /final | 交付链路 | FinalP6 | 是 | 否 | 正常/空库 | 版本 KPI、6 类别、明细、差异、历史 |
| 13 | 最终关键词过滤 | /final-filter | 交付链路 | FinalFilterP621 | 是 | 否 | 正常/空库 | 8 规则、六类结果、预览 |
| 14 | 统一订阅生成 | /unified-subscription | 交付链路 | UnifiedSubscriptionP622 | 是 | 否 | 正常/空库 | 6 类合并、5 标签、4 格式、代码预览 |
| 15 | 订阅发布版本 | /subscription-release | 交付链路 | SubscriptionReleaseP631 | 是 | 否 | 正常/空库 | 当前版本、四格式、批次检查、差异 |
| 16 | 客户端订阅获取 | /subscription-access | 交付链路 | SubscriptionAccessP632 | 是 | 否 | 正常/空库 | 4 地址、3 Token、9 访问日志 |
| 17 | 检测标签 | /groups | 配置/标签 | Groups | 是 | 否 | 正常/空库 | 3 标签、检测目标、开关 |
| 18 | 设置中心 | /settings-center | 系统 | SettingsCenter | 是 | 否 | 正常/空库 | 8 模块抽屉 + 83 项注册表 |
| 19 | 系统维护 | /settings | 系统 | Settings | 是 | 否 | 正常/空库 | 运行信息、备份恢复、管理密码 |

## 子页面 / 非路由层级

设置中心内部 8 个模块不是独立路由，通过模块卡与 `?module=` 打开抽屉；可编辑模块 6 个：runtime、health、business、quality、competition、delivery；只读模块 2 个：release、diagnostics。

节点详情是唯一没有侧栏入口的一级业务页，只能通过节点池、三层节点池、竞争/质量列表或直接 URL 到达。

## 不在当前页面清单的内容

- `/`：重定向，不是页面。
- `/not-a-real-route` 及任意未知路径：无 404 路由，仅渲染全局壳层；已作为异常态截图记录，不列为真实页面。
- 旧“配置管理/测速/订阅”等弹窗不是独立路由，已计入各页子状态或设置中心抽屉。
