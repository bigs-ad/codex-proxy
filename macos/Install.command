#!/bin/zsh -f
set -eu
source "${0:A:h}/setup.zsh"
app=$(find_app) || app=''
read -r "location?官方应用路径（回车使用 $app）："
app=${location:-$app}
read -r 'port?本机 HTTP + SOCKS5 混合端口 [7897]：'
install_launcher "$app" "${port:-7897}"
read -r 'reply?替换官方 Dock 固定项（没有则添加）并刷新 Dock？[y/N] '
if [[ $reply == [yY] ]]; then dock_change install "$app"; fi
print '保存工作并完全退出原应用，再从新入口启动。'
