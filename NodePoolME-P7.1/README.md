# NodePoolME P7.1 · 设置中心入口与只读总览（v2.055）

P7.1 交付索引。设置中心入口为后台菜单「设置中心」/ `/settings-center`，只读总览，不迁移配置、不新增保存 API、不触发任何业务动作。

## 五份交付文档

| 文档 | 内容 |
| --- | --- |
| [01-P7.1实施报告.md](01-P7.1实施报告.md) | 施工范围、页面结构、API、边界与验收结论 |
| [02-设置中心功能清单.md](02-设置中心功能清单.md) | 九模块、入口跳转、只读能力与页面清单 |
| [03-配置注册信息与分类说明.md](03-配置注册信息与分类说明.md) | 115 项注册信息、默认值与当前值口径、分类、重复配置与敏感脱敏 |
| [04-配置权威及生效链路说明.md](04-配置权威及生效链路说明.md) | 保存者、读取者、生效时机、C1–C5 冲突与 Legacy 分区 |
| [05-测试回归与发布记录.md](05-测试回归与发布记录.md) | 专项测试、全量回归、CI、Release、离线包与截图 |

## 截图

| 桌面端 | 移动端 |
| --- | --- |
| ![桌面总览](settings-center-desktop-overview.png) | ![移动总览](settings-center-mobile-overview.png) |
| ![重点冲突](settings-center-desktop-conflicts.png) | ![移动冲突](settings-center-mobile-conflicts.png) |
| ![注册表与 Legacy](settings-center-desktop-registry-legacy.png) | ![移动注册表](settings-center-mobile-registry.png) |

截图使用独立演示实例，画面中的“当前值”是演示库值，不是生产配置；真实实例运行时读取自身 settings 表与运行环境。

## 版本与产物

- 代码提交 `3acc6708ed9e046a8147c4ebeca7c6322008c8a0`，Tag `v2.055`
- main CI `46170350430` success；Tag CI `46170359746` success
- Release: <https://github.com/laoXuHome/NodePoolME/releases/tag/v2.055>
- 离线包仅 amd64：`nodepoolme-v2.055-offline-amd64.tar.gz`，88,799,357 bytes
- SHA256：`32f451c0d199a24280069408c4c759984c717b595d2ff04c425e5b7531310c38`

P7.1 到此停止，等待审查验收；未进入 P7.2。
