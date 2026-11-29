# NodePoolME P7.2.3 文档

- 版本：v2.059
- 基线：v2.058
- 主题：全仓库旧方案清理与新架构全面接管
- 状态：已发布，等待 ChatGPT 验收；不进入 P7.3 / P8

## 文档索引

1. [01-P7.2.3实施报告.md](01-P7.2.3实施报告.md) — 完整盘点、删除清单、最终模块、分域结果、调用关系、验证与边界。
2. [02-旧方案盘点与删除清单.md](02-旧方案盘点与删除清单.md) — 旧订阅、旧测速、旧配置、旧 API、旧页面与旧测试。
3. [03-最终模块与调用关系.md](03-最终模块与调用关系.md) — P1–P6.3.2 最终模块和删除后的实际链路。
4. [04-测试回归与发布记录.md](04-测试回归与发布记录.md) — 本地回归、CI、前端构建、Tag、Release 与 amd64 离线包。

## 代码与发布

- 代码仓库：https://github.com/laoXuHome/NodePoolME
- 发布提交：`f1122ac8040eaf636dd69a476c4ce091af670e55`
- README：https://github.com/laoXuHome/NodePoolME/blob/main/README.md
- 项目说明：https://github.com/laoXuHome/NodePoolME/blob/main/docs/项目说明.md
- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.059

## 核心结论

唯一客户端入口为 `/sub/p632/{clash|singbox|base64|loon}`；Token 只通过 `X-Nodepool-Sub-Token` 请求头传递。旧 `/sub/all`、旧 `sub_token`、旧订阅 Builder、旧定时发布任务、旧测速 API 与 Legacy 测速作用域已删除，不做兼容、迁移或双轨运行。
