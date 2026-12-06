# NAS 免密接入规范（所有 AI 通用）

适用范围：任何能访问 192.168.33.0/24 的 AI 执行环境（豆包 Docker 节点、局域网常开机器等）。云主机在公网，连不到该网段，不适用。

## 一句话结论

已授权环境直接 `ssh nas` 免密登录（用户 test，192.168.33.3）。**不要向用户索要密码**；新环境走 ai-auth 弹窗审批，全程不需要用户敲命令。

## 一、已就绪的配置（2026-12-06）

| 项目 | 内容 |
| --- | --- |
| 登录方式 | SSH 公钥（ed25519，无口令），私钥在本机 `~/.ssh/nas_ai` |
| SSH 别名 | `Host nas`，配置在 `~/.ssh/config` |
| NAS 侧 | 公钥写入 `/home/test/.ssh/authorized_keys`，前缀 `restrict`（禁端口转发、禁 agent 转发，仅允许执行命令与传输文件） |
| sudo 免密 | `/etc/sudoers.d/90-ai-nas` 白名单：`cp / tee / mkdir / chown / docker / systemctl`；其它命令仍需密码 |
| 回滚 | 删 `/etc/sudoers.d/90-ai-nas` 恢复 sudo 要密码；删 authorized_keys 中对应行取消密钥 |

## 二、ai-auth 审批服务（新环境接入用）

容器 `ai-auth`，端口 **11090**，compose 在 `/vol1/1000/docker/compose/ai-auth/`，数据在 `data/`（sqlite + config.json）。

流程：AI 生成密钥 → POST 公钥到 `http://192.168.33.3:11090/api/request`（请求头 `X-Auth: <api_secret>`）→ 飞书收到带「允许接入 / 拒绝」按钮的卡片 → 用户点一下 → 公钥自动写入 authorized_keys（自动加 `restrict`）→ 该环境永久免密。

安全设计：

- 只收公钥，不执行任何传入内容；只认 `ssh-ed25519 / ssh-rsa / ecdsa-sha2-nistp256` 前缀
- 一次性 token：HMAC-SHA256 签名、10 分钟过期、点一次失效、绑定该条记录
- 留痕：指纹、时间、来源 IP、批准渠道写 sqlite（`req` / `log` 表）
- 明文私钥绝不进共享库（Notion / GitHub / 记忆通通不写）

接口：

```bash
# 申请（返回 approve_url）
curl -X POST http://192.168.33.3:11090/api/request \
  -H "X-Auth: <api_secret>" -H 'Content-Type: application/json' \
  -d '{"name":"<环境名>","key":"<公钥>"}'

# 改配置（webhook / 加签 secret / base_url / ttl）
curl -X POST http://192.168.33.3:11090/api/config \
  -H "X-Auth: <api_secret>" -H 'Content-Type: application/json' \
  -d '{"feishu_secret":"<加签密钥>"}'
```

飞书机器人注意：**安全设置必须选「签名校验」，不能选「自定义关键词」**——关键词校验只作用于纯文本消息，消息卡片会因为拿不到关键词返回 `19024 Key Words Not Found`。

## 三、免密后如何部署

本地改文件 → `scp` 到 `/tmp/<新名>` → `sudo cp` 覆盖目标 → 另存 backup → 回读校验版本号。批量部署按此固定套路，不直接改容器内文件。

## 四、环境差异

- 豆包 Docker 节点：已有密钥，可直接 `ssh nas`；容器重建后私钥丢失，重新走 ai-auth 审批。
- 云主机：公网，不可达 192.168.33.x。
- 局域网其他机器（AI-Debian 192.168.33.2 等）：当前不通，恢复后走同样审批流程。

## 五、应用层账号

Lucky、Sun-Panel、NodePool 等 Web 后台账号属应用层，不由本规范管理；需要时向用户确认，不写入共享记忆。
