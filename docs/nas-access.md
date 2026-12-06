# NAS 免密接入规范（所有 AI 通用）

适用范围：任何能访问 192.168.33.0/24 的 AI 执行环境（豆包 Docker 节点、局域网常开机器等）。云主机在公网，连不到该网段，不适用。

## 一句话结论

已授权环境直接 `ssh nas` 免密登录（用户 test，192.168.33.3）。**不要向用户索要密码**；新环境走 ai-auth 审批，用户在对话里回一句即可，不靠飞书、不靠敲命令。

## 一、已就绪的配置（2026-12-06）

| 项目 | 内容 |
| --- | --- |
| 登录方式 | SSH 公钥（ed25519，无口令），私钥在本机 `~/.ssh/nas_ai` |
| SSH 别名 | `Host nas`，配置在 `~/.ssh/config` |
| NAS 侧 | 公钥写入 `/home/test/.ssh/authorized_keys`，前缀 `restrict`（禁端口转发、禁 agent 转发，仅允许执行命令与传输文件） |
| sudo 免密 | `/etc/sudoers.d/90-ai-nas` 白名单：`cp / tee / mkdir / chown / docker / systemctl`；其它命令仍需密码 |
| 回滚 | 删 `/etc/sudoers.d/90-ai-nas` 恢复 sudo 要密码；删 authorized_keys 中对应行取消密钥 |

## 二、ai-auth 审批服务

容器 `ai-auth`，端口 **11090**，compose 在 `/vol1/1000/docker/compose/ai-auth/`，数据在 `data/`（sqlite + config.json）。

**审批在对话内完成，不接飞书。** 流程：

1. 新环境的 AI 生成密钥，把公钥 POST 到 `http://192.168.33.3:11090/api/request`（请求头 `X-Auth: <api_secret>`）
2. 当前 AI 用 `GET /api/pending` 拿到待批列表（含 8 位代码、来源名、指纹、剩余秒数）
3. AI 把「代码 + 来源 + 指纹」贴给用户，用户在手机聊天里回一句「允许 XXXXXXXX」
4. AI 调 `POST /api/decide` 写入公钥，该环境永久免密

接口：

```bash
# 申请（入参 name + key）
curl -X POST http://192.168.33.3:11090/api/request \
  -H "X-Auth: <api_secret>" -H 'Content-Type: application/json' \
  -d '{"name":"<环境名>","key":"<公钥>"}'

# 待批列表
curl http://192.168.33.3:11090/api/pending -H "X-Auth: <api_secret>"

# 批准 / 拒绝
curl -X POST http://192.168.33.3:11090/api/decide \
  -H "X-Auth: <api_secret>" -H 'Content-Type: application/json' \
  -d '{"id":"<id>","act":"allow"}'

# 改配置（base_url / ttl / 推送等）
curl -X POST http://192.168.33.3:11090/api/config \
  -H "X-Auth: <api_secret>" -H 'Content-Type: application/json' \
  -d '{"base_url":"https://auth.2025520.top:11000"}'
```

安全设计：

- 只收公钥，不执行任何传入内容；只认 `ssh-ed25519 / ssh-rsa / ecdsa-sha2-nistp256` 前缀
- 一次性 token：HMAC-SHA256 签名、10 分钟过期、点一次失效、绑定该条记录（审批页链接路径）
- 留痕：指纹、时间、来源 IP、批准渠道写 sqlite（`req` / `log` 表）
- 明文私钥绝不进共享库（Notion / GitHub / 记忆通通不写）

## 三、域名与端口（容易错）

所有 `*.2025520.top` 的公网访问**必须带 `:11000`**，不是默认 443。

- 正确：`https://auth.2025520.top:11000`
- 错误：`https://auth.2025520.top`

当前 `auth.2025520.top` 的 DNS 仍是 `0.0.0.0`（DDNS 缺 A 记录），外网不可达。要外网可用需两步：DDNS 加 `auth` 的 A 记录（与主域名同 IP）+ Lucky 主规则 `Nas:11000` 下加子规则 `auth.2025520.top → http://192.168.33.3:11090`（忽略 TLS 校验，默认不开网页认证）。

服务端 `base_url` 已配为 `https://auth.2025520.top:11000`。

## 四、免密后如何部署

本地改文件 → `scp` 到 `/tmp/<新名>` → `sudo cp` 覆盖目标 → 另存 backup → 回读校验版本号。

## 五、环境差异

- 豆包 Docker 节点：已有密钥，可直接 `ssh nas`；容器重建后重新走审批。
- 云主机：公网，不可达 192.168.33.x。
- 局域网其他机器（AI-Debian 192.168.33.2 等）：当前不通，恢复后走同样审批流程。

## 六、应用层账号

Lucky、Sun-Panel、NodePool 等 Web 后台账号属应用层，不由本规范管理；需要时向用户确认，不写入共享记忆。
