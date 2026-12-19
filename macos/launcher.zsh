#!/bin/zsh -f
set -eu
info=${0:A:h:h}/Info.plist
app=$(plutil -extract ProxyTarget raw "$info")
port=$(plutil -extract ProxyPort raw "$info")
bin="$app/Contents/MacOS/ChatGPT"
if [[ ! -x "$bin" ]] || ! nc -z -w 2 127.0.0.1 "$port"; then
  osascript -e 'display alert "ChatGPT Proxy" message "未找到 ChatGPT 或本机代理未启动。请检查代理端口及安装位置。"'
  exit 1
fi
export NODE_USE_ENV_PROXY=1
export HTTP_PROXY="http://127.0.0.1:$port"
export HTTPS_PROXY="$HTTP_PROXY" ALL_PROXY="socks5h://127.0.0.1:$port"
export NO_PROXY="localhost,127.0.0.1,::1,.local,192.168.0.0/16,10.0.0.0/8,172.16.0.0/12"
export http_proxy="$HTTP_PROXY" https_proxy="$HTTPS_PROXY" all_proxy="$ALL_PROXY" no_proxy="$NO_PROXY"
exec "$bin" --proxy-server="$HTTP_PROXY" \
  '--proxy-bypass-list=localhost;127.0.0.1;[::1];*.local;192.168.0.0/16;10.0.0.0/8;172.16.0.0/12' "$@"
