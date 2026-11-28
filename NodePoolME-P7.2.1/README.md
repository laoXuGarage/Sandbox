# NodePoolME P7.2.1｜质量与测速配置权威统一

版本 `v2.057`（P7.2.1-R1 修正版），基线 `v2.056`。R1 只修正 Legacy 总开关对 P4 测速作业的跨作用域影响，页面无变化；截图沿用 P7.2.1 的 v2.056 验证结果。

## 文档

1. [P7.2.1 实施报告](01-P7.2.1实施报告.md)
2. [配置权威与修改前后对照](02-配置权威与修改前后对照.md)
3. [P4/P5 读取链路与测速隔离说明](03-读取链路与测速隔离说明.md)
4. [测试回归与发布记录](04-测试回归与发布记录.md)

## 页面截图

### P4 质量配置

![P4 质量页：门槛已改为 80 / 73](p4-quality-thresholds-desktop.png)

![P4 参数弹窗：质量门槛唯一权威说明](p4-settings-quality-authority.png)

![P4 参数弹窗：P4 新测速与 Legacy 独立说明](p4-settings-speed-isolation.png)

### P5 只读引用

![P5 页面读取 P4 的 80 / 73](p5-thresholds-desktop.png)

![P5 参数弹窗：只读门槛卡，来源 P4](p5-thresholds-readonly.png)

![P5 移动端：动态准入门槛 80 / 73](p5-thresholds-mobile.png)

### 设置中心

![设置中心桌面总览：3 组活跃冲突](settings-center-desktop-overview.png)

![设置中心冲突与权威：C1/C2 已移除，C3–C5 保留](settings-center-desktop-conflicts-authority.png)

![注册表：P4 质量门槛唯一权威，P5 只读引用](settings-center-registry-quality.png)

![注册表：P4 新测速唯一编辑入口，旧键 Legacy 独立](settings-center-registry-speed-legacy.png)

![设置中心移动端总览](settings-center-mobile-overview.png)

![设置中心移动端冲突区](settings-center-mobile-conflicts.png)

> 截图步骤：先在 P4 将质量门槛改为 `quality_pass=80`、`min_maturity=73`，再打开 P5 验证读取同一值；截图完成后本地演示库已恢复默认 75/70。发布默认值仍为 75/70。
