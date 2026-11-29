# NodePoolME P7.2.2：时区配置与统一订阅名称权威收敛

- 版本：v2.058 / 2.0.58
- 基线：v2.057
- 范围：仅 C3、C4，不进入 P7.2.3 或 P8
- Release：https://github.com/laoXuHome/NodePoolME/releases/tag/v2.058
- CI：https://github.com/laoXuHome/NodePoolME/actions/runs/46208878895

## 一页结论

**C3**：`speed_timezone` 是唯一调度时区。P4「评价设置」是唯一编辑入口；`p4_timezone` 退出有效注册、保存和读取链路，历史值保留但不覆盖权威值。P4 页面、P4 定时测速、Legacy 定时测速与日期键计算读取同一个值。

**C4**：`sub_name` 的唯一编辑入口收敛至 P6.2.2「统一订阅生成」。旧订阅分发页保留但名称只读。改名只写配置并标记当前批次需要重新生成，不自动生成、不自动发布；只有重新生成并经 P6.3.1 发布后，客户端当前有效版本才显示新名称。

设置中心从 3 组活跃冲突降为 1 组，仅保留 C5；C3、C4 已按新权威关系落地。

## 文档

1. [P7.2.2 实施报告](01-P7.2.2实施报告.md)
2. [C3 时区权威收敛](02-C3时区权威收敛.md)
3. [C4 订阅名称权威收敛](03-C4订阅名称权威收敛.md)
4. [测试回归与发布记录](04-测试回归与发布记录.md)

## 验证摘要

| 项目 | 结果 |
| --- | --- |
| P7.2.2 专项 + 相关回归 | 50 passed |
| 全量回归 | 647 passed, 1 skipped |
| 前端生产构建 | ✓ built in 12.71s |
| GitHub main CI | success |
| v2.058 Tag CI | success |
| amd64 离线包 | 88,805,113 bytes |
| SHA256 | `f918f36e53b43a4fedafad6e018993f83cd59dd4fbb527b4ca8fd378d237df10` |

## 页面证据

### P4 时区

![P4 页面时区展示](p4-timezone-authority-desktop.png)

![P4 评价设置唯一时区入口](p4-settings-timezone-authority.png)

### P6.2.2 名称

![P6.2.2 名称唯一入口与 stale](p622-subname-authority-stale.png)

![P6.2.2 移动端](p622-subname-mobile.png)

### 旧页只读与设置中心

![旧订阅分发页名称只读](legacy-subscription-readonly.png)

![设置中心总览](settings-center-overview-p722.png)

![设置中心仅剩 C5 活跃冲突](settings-center-conflicts-p722.png)

## 兼容性

- 未删除页面、菜单、旧链路、旧 Token 或历史配置。
- 未改变 P4/P5 已验收的质量门槛、测速阈值、队列作用域与调度开关语义。
- 未改变 P6.2.2 四种格式与统一节点集规则。
- 未改变 P6.3.1 原子发布和历史版本规则。
- 未改变 P6.3.2 Token 鉴权与客户端访问规则。
- 未改变默认时区与实际调度时区，不造成时间偏移。

## 升级

```bash
sudo npup v2.058
```
