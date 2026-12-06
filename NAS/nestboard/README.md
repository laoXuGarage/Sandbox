占位：NestBoard 单文件导航页（v5.14.1，含 matchMedia 兜底）。该文件与 NAS 线上 11010 部署一致，源码见 NestBoard 私有仓库；此处仅作部署留痕。

## 改动记录

- 2026-12-06：修复旧 WebView 缺 `window.matchMedia` 时脚本中断、图标排不齐、设置面板不响应的问题（脚本顶部加 matchMedia 兜底）。
- 2026-12-06：统一图标尺寸。1×1 单卡图片图标原先按 76% 缩小，现改为与 2×1 宽卡图标同一尺寸 `calc(var(--icon-size) - 6px)`，磨砂框四周留白一致（手机 65×65、桌面 62×62，四周各留 3px）。
- 2026-12-06：整块网格由居中对齐改为靠左对齐。`main` 去掉 `margin:0 auto`，`#groups` 去掉 `margin:0 auto`；分组标题与卡片左缘对齐到内容区左内边距（桌面 28px）。

部署路径：NAS `/vol1/1000/docker/nestboard/public/index.html`，容器 `nestboard`（11010:3000），静态挂载直读，无需重启容器。覆盖前备份 `index.backup-20261206-1215-icon.html`、`index.backup-20261206-1226-left.html`。