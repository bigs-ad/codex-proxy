#!/bin/zsh -f
set -eu
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
export HOME="$tmp/User Name"
source "${0:A:h:h}/macos/setup.zsh"
[[ "$dest" == "$tmp/"* ]]
app="$tmp/Test App/ChatGPT.app"
mkdir -p "$app/Contents/"{MacOS,Resources} "$tmp/bin" "$state"
plutil -create xml1 "$app/Contents/Info.plist"
plutil -insert CFBundleIconFile -string test "$app/Contents/Info.plist"
touch "$app/Contents/Resources/test.icns"
print -l '#!/bin/zsh -f' '[[ $NODE_USE_ENV_PROXY == 1 && $HTTPS_PROXY == http://127.0.0.1:8787 && $all_proxy == socks5h://127.0.0.1:8787 && $1 == --proxy-server=$HTTPS_PROXY && $3 == "test value" ]]' > "$app/Contents/MacOS/ChatGPT"
ln -s /usr/bin/true "$tmp/bin/nc"
chmod +x "$app/Contents/MacOS/ChatGPT"
for bad in 0 65536 -1 abc 7897.1 01; do
  if valid_port "$bad"; then exit 1; fi
done
mkdir -p "$dest"
if install_launcher "$app" 7897; then exit 1; fi
rmdir "$dest"
if install_launcher "$app" 7897; then exit 1; fi
[[ ! -e "$dest" ]]
# Only the unsigned test fixture needs a simulated signature check.
ln -s /usr/bin/true "$tmp/bin/codesign"
export PATH="$tmp/bin:$PATH"
install_launcher "$app" 7897
managed
[[ $(field "$dest" ProxyPort) == 7897 ]]
install_launcher "$app" 8787
PATH="$tmp/bin:$PATH" "$dest/Contents/MacOS/Proxy" "test value"

# Exercise the same native plist operations without writing real preferences.
fixture="$tmp/apps.plist"
dock_test() {
  osascript -l JavaScript "$src/dock.js" "$1" "$dest" "$app" "$bundle" "$state/dock.plist" "$fixture"
}
plutil -create xml1 "$fixture"
plutil -replace apps -json '[]' "$fixture"
plutil -extract apps xml1 -o "$fixture" "$fixture"
dock_test install
dock_test install
[[ $(plutil -extract 0.tile-data.bundle-identifier raw "$fixture") == "$bundle" ]]
dock_test restore
[[ $(plutil -convert json -o - "$fixture") == '[]' ]]
plutil -insert 0 -json '{"tile-data":{"file-data":{"_CFURLString":"file:///unrelated.app/"}}}' "$fixture"
plutil -insert 1 -json '{"tile-data":{"file-data":{}}}' "$fixture"
plutil -insert 1.tile-data.file-data._CFURLString -string "file://${app// /%20}/" "$fixture"
dock_test install
[[ $(plutil -extract 1.tile-data.bundle-identifier raw "$fixture") == "$bundle" ]]
dock_test restore
[[ $(plutil -extract 1.tile-data.file-data._CFURLString raw "$fixture") == "file://${app// /%20}/" ]]
[[ $(plutil -extract 0.tile-data.file-data._CFURLString raw "$fixture") == file:///unrelated.app/ ]]
archive_launcher
[[ ! -e "$dest" && -x "$app/Contents/MacOS/ChatGPT" ]]
print -l "$app" 8787 n | "$src/Install.command"
managed
PATH="$tmp/bin:$PATH" "$src/Diagnose.command"
# The preceding Dock fixture is unrelated to this CLI-only installation.
mv "$state/dock.plist" "$tmp/fixture-backup"
print n | "$src/Uninstall.command"
managed
print y | "$src/Uninstall.command"
[[ ! -e "$dest" ]]
print 'macOS smoke tests passed.'
