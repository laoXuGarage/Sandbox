# NAS 免密接入规范（所有 AI 通用）

适用范围：任何能访问 192.168.33.0/24 的 AI 执行环境（豆包 Docker 节点、局域网常开机器等）。云主机在公网，连不到该网段，不适用。

## 一句话结论

`ssh nas` 即可免密登录 NAS（用户 test，192.168.33.3）。**不要向用户索要密码**；密钥不通时按下方「新环境接入」流程处理。

## 已就绪的配置（2026-12-06）

| 项目 | 内容 |
| --- | --- |
| 登录方式 | SSH 公钥（ed25519，无口令），私钥在本机 `~/.ssh/nas_ai` |
| SSH 别名 | `Host nas`，配置在 `~/.ssh/config`（也可 `ssh 192.168.33.3 -i ~/.ssh/nas_ai`） |
| 公钥指纹 | `SHA256:` + `ssh-keygen -lf ~/.ssh/nas_ai.pub` 查看 |
| NAS 侧 | 公钥写入 `/home/test/.ssh/authorized_keys`，前缀 `restrict`（禁端口转发、禁 agent 转发，仅允许执行命令与传输文件） |
| sudo 免密 | `/etc/sudoers.d/90-ai-nas` 白名单：`cp / tee / mkdir / chown / docker / systemctl`；其它命令仍需密码 |
| 回滚 | 删 `/etc/sudoers.d/90-ai-nas` 恢复 sudo 要密码；删 authorized_keys 中对应行取消密钥 |

## 新环境接入（AI 自行完成，只在最后一步找用户点头）

1. 生成密钥（无口令）：

```bash
mkdir -p ~/.ssh && chmod 700 ~/.ssh
[ -f ~/.ssh/nas_ai ] || ssh-keygen -t ed25519 -N "" -f ~/.ssh/nas_ai -C "$(hostname)-ai" -q
cat ~/.ssh/nas_ai.pub
```

2. 把公钥交给用户批准。用户可在任一已授权机器（如 Mac 终端）执行：

```bash
ssh nas "echo 'restrict <粘贴公钥>' >> /home/test/.ssh/authorized_keys"
```

3. 写入本机别名并验证：

```bash
cat >> ~/.ssh/config <<'EOF'
Host nas
    HostName 192.168.33.3
    User test
    IdentityFile ~/.ssh/nas_ai
    IdentitiesOnly yes
    StrictHostKeyChecking no
EOF
chmod 600 ~/.ssh/config
ssh -o BatchMode=yes nas "echo OK"
```

## 硬性规则

- 私钥**不得**写入任何共享位置：Notion、GitHub、聊天记忆、群消息。每人每机一把，丢失或重建就重新生成并授权一次。
- 不要为了图省事把 `id_rsa`/`nas_ai` 内容贴进对话。
- 明文密码不再作为凭据流转；如确需绕过白名单，请用户本人操作，而不是索取密码。
- 批量部署仍按要求走：本地改文件 → `scp` 到 `/tmp/<新名>` → `sudo cp` 覆盖目标 → 另存 backup → 回读校验版本号。

## 环境差异备忘

- 豆包 Docker 节点：已具备密钥，可直接 `ssh nas`；容器重建后私钥丢失，按「新环境接入」重新走一次。
- 云主机：公网，不可达 192.168.33.x，配了也没用。
- 局域网其他机器（AI-Debian 192.168.33.2 等）：当前不通，恢复后按同样流程接入。

## 私有服务的账号（非 SSH，仍由用户保存）

Lucky、Sun-Panel 等 Web 后台账号属于应用层，不由本规范管理；需要时向用户确认，不要写入共享记忆。
