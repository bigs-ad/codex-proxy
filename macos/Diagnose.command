#!/bin/zsh -f
set -eu
source "${0:A:h}/setup.zsh"
managed || { print '未找到本工具安装的启动器。'; exit 1; }
port=$(field "$dest" ProxyPort)
print -r -- "目标：$(field "$dest" ProxyTarget)"
if nc -z -w 2 127.0.0.1 "$port"; then
  print "本地端口 $port 可连接（不代表上游可用）。"
else
  print "端口 $port 不可用，请检查代理。"
fi
print '到该端口的已建立 TCP 连接（进程名、PID、连接数）：'
lsof -nP -iTCP:"$port" -sTCP:ESTABLISHED | awk -v p="$port" \
  '$9 ~ ("->127.0.0.1:" p "$") && tolower($1) ~ /chatgpt|codex/ {counts[$1" "$2]++}
   END {for (k in counts) print k, counts[k]; if (!length(counts)) print "暂未发现，请在发送消息时再试。"}'
