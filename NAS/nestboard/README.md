占位：NestBoard 单文件导航页（v5.14.1，含 matchMedia 兜底）。该文件与 NAS 线上 11010 部署一致，源码见 NestBoard 私有仓库；此处仅作部署留痕。

## 改动记录

- 2026-12-06：修复旧 WebView 缺 `window.matchMedia` 时脚本中断、图标排不齐、设置面板不响应的问题（脚本顶部加 matchMedia 兜底）。
- 2026-12-06：统一图标尺寸。1×1 单卡图片图标原先按 76% 缩小，现改为与 2×1 宽卡图标同一尺寸 `calc(var(--icon-size) - 6px)`，磨砂框四周留白一致（手机 65×65、桌面 62×62，四周各留 3px）。
- 2026-12-06：修复混合宽卡/单卡分组换行后左右错位。`repackGrid` 先排满 2×1 宽卡、1×1 单卡集中末尾；删除旧的末尾混搬均衡逻辑（会把宽卡与单卡穿插搬运造成错位）。实测「内网服务」分组：前两行各 6 张宽卡，第 3 行宽卡在前、单卡（AI-Auth、Chromium、LocalHub）收尾，无重叠错位。
- 2026-12-06：整块网格恢复水平居中（先前误改为左对齐，导致右侧大片留白）。`main` 加回 `margin:0 auto`，`#groups` 加回 `margin:0 auto`，`.grid` 用 `justify-content:center`，`.group-head` 用 `justify-content:center`；标题与卡片同处页面中线，和搜索框、时钟对齐方式一致。

## 待观察

- 搜索框无法输入：线上代码层与无头浏览器桌面/手机双视口均复现为正常可聚焦、可输入，事件绑定（回车搜索、必应/谷歌按钮）齐全，无全局拦截或遮挡、无 JS 报错；真机根因尚未闭环，需在实际浏览器（设备/浏览器型号、点击后是否聚焦、能否粘贴）再核对。

部署路径：NAS `/vol1/1000/docker/nestboard/public/index.html`，容器 `nestboard`（11010:3000），静态挂载直读，无需重启容器。覆盖前备份 `index.backup-20261206-1215-icon.html`、`index.backup-20261206-1226-left.html`、`index.backup-20261206-1240-repack.html`、`index.backup-20261206-1245-center.html`。