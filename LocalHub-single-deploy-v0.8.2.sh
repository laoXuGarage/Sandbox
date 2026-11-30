#!/usr/bin/env bash
set -euo pipefail

# LocalHub 单容器重新部署脚本（保留原数据目录与既有 .env 中的账户配置）
# 默认路径沿用此前的飞牛部署：
#   Compose: /vol1/1000/docker/compose/localhub
#   Data:    /vol1/1000/docker/localhub/data

VERSION="${LOCALHUB_VERSION:-v0.8.2}"
COMPOSE_DIR="${LOCALHUB_COMPOSE_DIR:-/vol1/1000/docker/compose/localhub}"
DATA_DIR="${LOCALHUB_DATA_DIR:-/vol1/1000/docker/localhub/data}"
PORT="${LOCALHUB_PORT:-11020}"
PUID_VALUE="${PUID:-1000}"
PGID_VALUE="${PGID:-1000}"
IMAGE="ghcr.io/laoxugarage/localhub:${VERSION}"
HOST_SOCKET="${LOCALHUB_DOCKER_SOCKET:-/var/run/docker.sock}"

say() { printf '\n==> %s\n' "$*"; }
die() { printf '\n[失败] %s\n' "$*" >&2; exit 1; }

[ "$(id -u)" -eq 0 ] || die "请使用 root 运行：curl -fsSL <脚本链接> | sudo bash"
command -v docker >/dev/null 2>&1 || die "未找到 docker 命令"
docker info >/dev/null 2>&1 || die "Docker 未运行或当前用户无权限"
[ -S "$HOST_SOCKET" ] || die "未找到 Docker Socket：$HOST_SOCKET"
case "$PUID_VALUE" in ''|*[!0-9]*) die "PUID 必须是数字" ;; esac
case "$PGID_VALUE" in ''|*[!0-9]*) die "PGID 必须是数字" ;; esac
case "$PORT" in ''|*[!0-9]*) die "LOCALHUB_PORT 必须是数字" ;; esac
[ "$PUID_VALUE" -ne 0 ] || die "PUID 不能为 0"
[ "$PGID_VALUE" -ne 0 ] || die "PGID 不能为 0"

DOCKER_GID="$(stat -c '%g' "$HOST_SOCKET")"
say "Docker Socket 组号：${DOCKER_GID}"

mkdir -p "$COMPOSE_DIR" "$DATA_DIR"
cd "$COMPOSE_DIR"

STAMP="$(date +%Y%m%d%H%M%S)"
BACKED_UP=0
if [ -f .env ]; then cp .env ".env.bak.${STAMP}"; BACKED_UP=1; fi
if [ -f docker-compose.yml ]; then cp docker-compose.yml "docker-compose.yml.bak.${STAMP}"; BACKED_UP=1; fi

say "停止旧双容器栈（不删除数据）"
if [ -f docker-compose.yml ]; then
  docker compose down --remove-orphans || true
fi
docker rm -f localhub localhub-docker-socket-proxy >/dev/null 2>&1 || true
docker network rm localhub_docker-proxy >/dev/null 2>&1 || true

say "写入单容器 Compose"
cat > docker-compose.yml <<'YAML'
services:
  localhub:
    image: ${LOCALHUB_IMAGE:-ghcr.io/laoxugarage/localhub:v0.8.2}
    container_name: localhub
    ports:
      - "${LOCALHUB_PORT:-11020}:11030"
    environment:
      PUID: "${PUID:-1000}"
      PGID: "${PGID:-1000}"
      TZ: "${LOCALHUB_TZ:-Asia/Shanghai}"
      LOCALHUB_DATA_DIR: "/data"
      LOCALHUB_HTTP_ADDR: "0.0.0.0"
      LOCALHUB_HTTP_PORT: "11030"
      LOCALHUB_LOG_LEVEL: "${LOCALHUB_LOG_LEVEL:-info}"
      LOCALHUB_ADMIN_USERNAME: "${LOCALHUB_ADMIN_USERNAME:-admin}"
      LOCALHUB_ADMIN_PASSWORD: "${LOCALHUB_ADMIN_PASSWORD:-admin}"
      LOCALHUB_SESSION_TTL: "${LOCALHUB_SESSION_TTL:-2160h}"
      LOCALHUB_COOKIE_SECURE: "${LOCALHUB_COOKIE_SECURE:-0}"
      LOCALHUB_TRUST_PROXY: "${LOCALHUB_TRUST_PROXY:-0}"
      LOCALHUB_LOGIN_MAX_FAILURES: "${LOCALHUB_LOGIN_MAX_FAILURES:-5}"
      LOCALHUB_LOGIN_WINDOW: "${LOCALHUB_LOGIN_WINDOW:-15m}"
      LOCALHUB_LOGIN_LOCKOUT: "${LOCALHUB_LOGIN_LOCKOUT:-15m}"
      LOCALHUB_DOCKER_API_URL: "${LOCALHUB_DOCKER_API_URL:-unix:///var/run/docker.sock}"
      LOCALHUB_DOCKER_GID: "${LOCALHUB_DOCKER_GID:-999}"
      LOCALHUB_DOCKER_TIMEOUT: "${LOCALHUB_DOCKER_TIMEOUT:-3s}"
      LOCALHUB_DOCKER_REFRESH_INTERVAL: "${LOCALHUB_DOCKER_REFRESH_INTERVAL:-30s}"
    group_add:
      - "${LOCALHUB_DOCKER_GID:-999}"
    volumes:
      - "${LOCALHUB_DATA_DIR:-/vol1/1000/docker/localhub/data}:/data"
      - type: bind
        source: "${LOCALHUB_DOCKER_SOCKET:-/var/run/docker.sock}"
        target: "/var/run/docker.sock"
        read_only: true
    security_opt:
      - no-new-privileges:true
    restart: unless-stopped
    healthcheck:
      test: ["CMD", "/localhub", "--healthcheck"]
      interval: 30s
      timeout: 5s
      retries: 3
      start_period: 15s

networks:
  default:
    driver: bridge
YAML

touch .env
sed -i 's/\r$//' .env
sed -i -e '$a\' .env
sed -i '/^LOCALHUB_DOCKER_PROXY_/d' .env

set_env() {
  key="$1"
  value="$2"
  grep -v "^${key}=" .env > .env.tmp || true
  printf '%s=%s\n' "$key" "$value" >> .env.tmp
  mv .env.tmp .env
}

ensure_env() {
  key="$1"
  value="$2"
  if ! grep -q "^${key}=" .env; then
    printf '%s=%s\n' "$key" "$value" >> .env
  fi
}

ensure_env LOCALHUB_TZ "Asia/Shanghai"
ensure_env LOCALHUB_LOG_LEVEL "info"
ensure_env LOCALHUB_ADMIN_USERNAME "admin"
ensure_env LOCALHUB_ADMIN_PASSWORD "admin"
ensure_env LOCALHUB_COOKIE_SECURE "0"
ensure_env LOCALHUB_TRUST_PROXY "0"
ensure_env LOCALHUB_LOGIN_MAX_FAILURES "5"
ensure_env LOCALHUB_LOGIN_WINDOW "15m"
ensure_env LOCALHUB_LOGIN_LOCKOUT "15m"
ensure_env LOCALHUB_DOCKER_TIMEOUT "3s"
ensure_env LOCALHUB_DOCKER_REFRESH_INTERVAL "30s"

set_env LOCALHUB_IMAGE "$IMAGE"
set_env LOCALHUB_PORT "$PORT"
set_env LOCALHUB_DATA_DIR "$DATA_DIR"
set_env PUID "$PUID_VALUE"
set_env PGID "$PGID_VALUE"
set_env LOCALHUB_SESSION_TTL "2160h"
set_env LOCALHUB_DOCKER_API_URL "unix:///var/run/docker.sock"
set_env LOCALHUB_DOCKER_SOCKET "$HOST_SOCKET"
set_env LOCALHUB_DOCKER_GID "$DOCKER_GID"
chmod 600 .env

say "校验 Compose 配置"
docker compose config >/dev/null

say "拉取 ${IMAGE}"
docker pull "$IMAGE"

say "启动单容器"
docker compose up -d --remove-orphans

say "等待健康检查"
healthy=0
for _ in $(seq 1 90); do
  status="$(docker inspect -f '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' localhub 2>/dev/null || true)"
  if [ "$status" = "healthy" ]; then
    healthy=1
    break
  fi
  sleep 1
done
if [ "$healthy" -ne 1 ]; then
  docker compose logs --tail=120 localhub || true
  die "服务未在 90 秒内变为 healthy"
fi

NAS_IP="$(hostname -I 2>/dev/null | awk '{print $1}')"
[ -n "$NAS_IP" ] || NAS_IP="<飞牛IP>"

say "部署完成"
printf '访问地址: http://%s:%s\n' "$NAS_IP" "$PORT"
printf 'Compose:  %s\n' "$COMPOSE_DIR"
printf '数据目录: %s\n' "$DATA_DIR"
printf '容器数:   1（localhub）\n'
printf '登录保持: %s\n' "90 天（2160h）"
printf 'Docker GID: %s\n' "$DOCKER_GID"
if [ "$BACKED_UP" -eq 1 ]; then
  printf '旧的 .env / Compose 已备份为 .bak.%s；数据目录未删除。\n' "$STAMP"
else
  printf '首次部署，无旧配置需要备份；数据目录未删除。\n'
fi
