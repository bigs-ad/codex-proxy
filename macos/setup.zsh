# Shared by the interactive scripts and the isolated smoke test.
src=${${(%):-%x}:A:h}
dest="$HOME/Applications/ChatGPT.app"
state="$HOME/Library/Application Support/codex-proxy-mac"
bundle=io.github.bigs-ad.chatgpt-proxy
field() { plutil -extract "$2" raw "$1/Contents/Info.plist" 2>/dev/null; }
managed() { [[ ! -L "$dest" && $(field "$dest" CFBundleIdentifier) == "$bundle" ]]; }
valid_port() { [[ "$1" == [1-9]* && "$1" == <1-65535> && ${#1} -le 5 ]]; }
find_app() {
  local candidate
  for candidate in /Applications/ChatGPT.app "$HOME/Applications/ChatGPT.app" \
      "${(@f)$(mdfind 'kMDItemFSName == "ChatGPT.app"' 2>/dev/null)}"; do
    if [[ -x "$candidate/Contents/MacOS/ChatGPT" && "${candidate:A}" != "${dest:A}" ]]; then
      print -r -- "$candidate"
      return
    fi
  done
  return 1
}
archive_launcher() {
  managed || return 1
  mkdir -p "$state"
  backup=$(mktemp -d "$state/backup.XXXXXXXX")
  mv "$dest" "$backup/launcher"
  print -r -- "旧启动器已备份：$backup"
}
install_launcher() (
  local app="$1" port="$2" icon stage info backup=''
  valid_port "$port" || { print -u2 '端口必须是 1 到 65535 的整数。'; exit 1; }
  [[ "$app" == /* && -x "$app/Contents/MacOS/ChatGPT" && "${app:A}" != "${dest:A}" ]] || {
    print -u2 '请选择官方 ChatGPT.app。'; exit 1
  }
  if [[ -e "$dest" || -L "$dest" ]] && ! managed; then
    print -u2 "已有其他应用或旧启动器，未覆盖：$dest"
    exit 1
  fi
  codesign --verify -R '= anchor apple generic and certificate leaf[subject.OU] = "2DC432GLL2" and identifier "com.openai.codex"' "$app" || {
    print -u2 '无法验证 ChatGPT 官方签名，未安装。请检查应用来源和路径。'
    exit 1
  }
  icon=$(field "$app" CFBundleIconFile)
  [[ "$icon" == *.icns ]] || icon+=.icns
  [[ "$icon" != */* && -f "$app/Contents/Resources/$icon" ]] || {
    print -u2 '找不到官方应用图标。'; exit 1
  }
  mkdir -p "${dest:h}"
  stage=$(mktemp -d "${dest:h}/.proxy.XXXXXXXX")
  trap '[[ -n "$stage" && -d "$stage" ]] && rm -rf -- "$stage"' EXIT
  mkdir -p "$stage/Contents/"{MacOS,Resources}
  install -m 755 "$src/launcher.zsh" "$stage/Contents/MacOS/Proxy"
  cp "$app/Contents/Resources/$icon" "$stage/Contents/Resources/App.icns"
  info="$stage/Contents/Info.plist"
  plutil -create xml1 "$info"
  plutil -insert CFBundleIdentifier -string "$bundle" "$info"
  plutil -insert CFBundleName -string ChatGPT "$info"
  plutil -insert CFBundleDisplayName -string ChatGPT "$info"
  plutil -insert CFBundleExecutable -string Proxy "$info"
  plutil -insert CFBundleIconFile -string App.icns "$info"
  plutil -insert CFBundlePackageType -string APPL "$info"
  plutil -insert ProxyTarget -string "$app" "$info"
  plutil -insert ProxyPort -integer "$port" "$info"
  if managed; then archive_launcher; fi
  if ! mv "$stage" "$dest"; then
    if [[ -n "$backup" && ! -e "$dest" ]]; then mv "$backup/launcher" "$dest"; fi
    exit 1
  fi
  print -r -- "已安装：$dest"
)
dock_change() {
  mkdir -p "$state"
  osascript -l JavaScript "$src/dock.js" "$1" "$dest" "$2" "$bundle" "$state/dock.plist"
  killall -u "$USER" Dock || print '请重新登录以刷新 Dock。'
}
