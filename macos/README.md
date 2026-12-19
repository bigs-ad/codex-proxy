# macOS：只给 ChatGPT 桌面应用设置代理

适合网页正常、桌面应用却显示“正在重新连接”或后台 `durable` 连接超时的情况。启动器只给本次启动的 ChatGPT 及继承环境的子进程传入代理设置，不改系统代理，不需要 TUN、管理员权限或 ProxyBridge。

## 安装

1. 启动本机代理，确认有同时支持 HTTP 和 SOCKS5 的混合端口。默认是 `127.0.0.1:7897`。准备好已安装的官方 ChatGPT，建议放在 `/Applications/ChatGPT.app`。
2. [下载仓库 ZIP](https://github.com/bigs-ad/codex-proxy/archive/refs/heads/main.zip)，解压并保留整个 `macos` 目录。先检查脚本，确认来源可信后双击 [Install.command](Install.command)。也可在该目录下用终端运行 `zsh -f Install.command`。不要关闭系统安全保护。
3. 核对自动找到的是官方应用，回车确认，或输入完整绝对路径（不加引号）。确认端口。启动器会复制官方图标，安装到 **`~/Applications/ChatGPT.app`**，不会修改官方应用。若这里已有其他程序或手工创建的旧版启动器，安装会停止，不要删除官方应用。旧方案已正常工作的用户无需重新安装。
4. 可选：输入 `y` 将 Dock 中的官方固定项替换为启动器；没有则追加。Dock 会短暂刷新。默认回车不改 Dock，此时从访达“前往文件夹”打开 `~/Applications/` 下的 ChatGPT。
5. 保存工作，等任务结束，用 Command + Q 完全退出 ChatGPT，再点击新入口。已运行的实例不会自动换路。Spotlight、登录启动和外部链接仍可能打开原版；可在 Dock 图标的“选项 → 在访达中显示”核对路径。

## 验证和排查

安装时会用 macOS 的 `codesign` 核对目标应用签名、开发团队 `2DC432GLL2` 和标识 `com.openai.codex`。不接受同名的未签名副本。若官方变更签名或标识，请先核对来源并更新安装器，不要跳过校验。

- 发消息时双击 [Diagnose.command](Diagnose.command)，检查端口和 ChatGPT / Codex 相关进程到该端口的 TCP 连接。检查只读，不读取聊天记录。瞬时快照可能漏掉短连接，也可能包含同名进程。
- 同时查看本地代理日志，确认目标域名命中预期节点而非 DIRECT。能连接本机端口不代表上游可用。若仍重连，检查代理是否支持长连接、是否误开原版，以及桌面日志中 `hostId=durable` 的状态。不要公开原始日志。
- 更换端口或官方应用路径后重新运行安装程序。旧版启动器会备份到 `~/Library/Application Support/codex-proxy-mac/backup.*`。代理未启动或找不到目标时启动器会提示并退出。

## 撤销

退出 ChatGPT，双击 [Uninstall.command](Uninstall.command)，确认后将本工具安装的启动器移入上述备份目录。若本工具改过 Dock 且该入口仍在，会恢复原固定项或移除新增项，不还原整个 Dock。若你已经手动删除入口，请自行将官方应用拖回 Dock。之后直接打开官方应用即可。备份留在本机，可在确认无误后自行清理。

## 原理和验证边界

[启动脚本](launcher.zsh) 通过 Electron 的 `--proxy-server`、大小写代理环境变量及 `NODE_USE_ENV_PROXY=1` 覆盖支持这些选项的请求，包括部分后台 WebSocket。回环和常用局域网地址配置为例外，各网络库对例外规则的支持可能不同。这不是强制流量拦截；不能保证所有子进程、DNS、语音或 UDP 都走代理，也不设置独立启动的 CLI 或 Skydive。

本方案的原型在 Mac 上使用 Clash Neo 混合端口 7897、TUN 关闭时，观察到 `durable` 进入 connected、本地执行器首次连接成功，并看到应用进程连接 127.0.0.1:7897。当时保留了已有系统代理，不能据此断言所有流量都由启动器接管。

维护者可在仓库根目录运行 `zsh -f tests/macos.zsh`。测试使用临时目录、模拟应用、模拟端口检查和独立 Dock 数据，不操作真实 Dock，不代替真实会话测试。
