#!/bin/zsh -f
set -eu
source "${0:A:h}/setup.zsh"
managed || { print '未找到本工具安装的启动器，不作修改。'; exit 1; }
read -r 'reply?移走代理启动器并还原本工具修改的 Dock 入口？[y/N] '
[[ $reply == [yY] ]] || exit 0
if [[ -f "$state/dock.plist" ]]; then
  dock_change restore "$(field "$dest" ProxyTarget)"
fi
archive_launcher
print '已卸载。请从官方入口重新启动。'
