#!/bin/bash

# -----------------------------
# PromptFuzz 启动脚本 (WSL2 + rootless Docker)
# 同时支持：
# 1️⃣ 内网 vllm 访问
# 2️⃣ 外网 HTTP/HTTPS 代理
# -----------------------------

# 当前工作目录
PROJECT_DIR=$(pwd)

# -----------------------------
# 外网代理配置（Clash/socat）
# -----------------------------
PROXY_LOCAL_PORT=7890    # ClashMeta 本地端口
PROXY_FORWARD_PORT=7892  # 转发给容器的端口

# 获取 WSL2 宿主机可访问 IP（容器可访问）
HOST_IP=$(grep nameserver /etc/resolv.conf | awk '{print $2}')
if [ -z "$HOST_IP" ]; then
    echo "无法获取宿主机 IP，请确认网络"
    exit 1
fi

# 检查 socat 是否已启动
if ! ss -tulnp | grep -q ":$PROXY_FORWARD_PORT"; then
    echo "未检测到 socat 转发，自动启动..."
    socat TCP-LISTEN:$PROXY_FORWARD_PORT,fork,bind=0.0.0.0 TCP:127.0.0.1:$PROXY_LOCAL_PORT &
    sleep 1
    echo "socat 已启动: 0.0.0.0:$PROXY_FORWARD_PORT -> 127.0.0.1:$PROXY_LOCAL_PORT"
fi

# -----------------------------
# 内网 vllm 配置
# -----------------------------
# 如果你用 SSH 隧道，本地端口可以保持 30000
VLLM_LOCAL_PORT=30001

echo "宿主机 IP：$HOST_IP"
echo "代理: http://$HOST_IP:$PROXY_FORWARD_PORT"
echo "当前目录: $PROJECT_DIR"

# -----------------------------
# 启动 Docker 容器
# -----------------------------
docker run -it \
  --network=host \
  -v "$PROJECT_DIR":/root/promptfuzz \
  -e HTTP_PROXY="http://$HOST_IP:$PROXY_FORWARD_PORT" \
  -e HTTPS_PROXY="http://$HOST_IP:$PROXY_FORWARD_PORT" \
  -e OPENAI_PROXY_BASE="http://$HOST_IP:$VLLM_LOCAL_PORT/v1" \
  -e NO_PROXY="127.0.0.1,localhost,oneapi,$HOST_IP" \
  promptfuzz bash


# docker run -it \
#   -v "$PROJECT_DIR":/root/promptfuzz \
#   -e ALL_PROXY=socks5h://$WSL_IP:$PROXY_PORT \
#   promptfuzz bash