# Codex、ChatGPT 和 Skydive 分应用代理

两种方案都不需要开 TUN，也不修改官方应用。请按系统选择：

- **[macOS：ChatGPT 桌面版](macos/README.md)**：用独立启动器给应用及支持代理的后台连接设置代理，可替换 Dock 入口。不使用 ProxyBridge，不覆盖独立 CLI 或 Skydive。
- **[Windows：Codex、ChatGPT 和 Skydive](#windows)**：用 ProxyBridge 按进程转发，保留官方启动入口。

这是社区配置和排查指南，不是 OpenAI 官方项目。你需要自己的可用代理，本仓库不提供节点、订阅或第三方安装包。

## Windows

### 选一个配置

| 你想解决的问题 | 下载配置 | 查看规则 |
| --- | --- | --- |
| Codex / ChatGPT 和 Skydive 都要走代理 | **[组合版](https://github.com/bigs-ad/codex-proxy/releases/latest/download/Codex-ChatGPT-Skydive.pbprofile)** | [4 条](profiles/Codex-ChatGPT-Skydive.pbprofile) |
| 只处理 Codex / ChatGPT，包括桌面端的 `durable` | [桌面版](https://github.com/bigs-ad/codex-proxy/releases/latest/download/Codex-ChatGPT.pbprofile) | [3 条](profiles/Codex-ChatGPT.pbprofile) |
| 其他连接正常，只处理 Skydive | [Skydive 版](https://github.com/bigs-ad/codex-proxy/releases/latest/download/Skydive.pbprofile) | [1 条](profiles/Skydive.pbprofile) |

也可以[下载整个仓库 ZIP](https://github.com/bigs-ad/codex-proxy/archive/refs/heads/main.zip)，解压后从 `profiles` 选一个。**不要依次导入来叠加规则**，ProxyBridge 同一时间只使用一套配置。已有其他应用规则的用户，请先看[如何合并](docs/routing.md#保留现有规则)。

桌面版匹配 `ChatGPT.exe`、`codex.exe`、`codex-code-mode-host.exe`。组合版再加 `Skydive.exe`。按文件名匹配也会覆盖其他目录的同名程序，包括独立安装的 Codex CLI。不会因为某个程序是它们的子进程就自动代理它。

## 快速开始

1. **启动本地代理。** 默认地址是 `127.0.0.1:7897`，要求 SOCKS5 或支持 SOCKS5 的混合端口。`Clash Neo` 是配置里的显示名称，不限定客户端。只支持 HTTP 的端口不能直接用。
2. **安装 [ProxyBridge Windows 版](https://github.com/InterceptSuite/ProxyBridge/releases/tag/v4.4.0_Windows)。** 这是实测版本。安装会使用后台服务和 WinDivert 驱动，需要管理员确认。请从官方仓库获取并核对签名，不要关闭系统防护。只想给 Codex 后台配置 HTTP 代理的用户，可以先试[免驱方案](docs/routing.md#只给-codex-后台设置代理)。
3. **导入。** 在 ProxyBridge 中选择 `配置 → 导入配置`（`Profile → Import Profile`），选择下载的 `.pbprofile`。确认窗口标题显示所选配置名。如果端口不是 `7897`，在 `代理 → 代理设置`（`Proxy → Proxy Settings`）里编辑服务器，改成自己客户端的端口。
4. **建立新连接。** 保存工作后，退出并从开始菜单重新打开官方桌面应用。只测 Skydive 时，单独退出再从应用内打开它即可。不要强制结束正在执行任务的进程。
5. **看两处证据。** 在 ProxyBridge 的 `实时连接 / Live Connections` 看进程、目标、命中的规则和双向字节；再看本地代理的日志，核对同一时间的目标域名确实走了期望节点，而不是 `DIRECT`。

**想开机后自动运行？** 在 ProxyBridge 的 `设置 / Settings` 勾选 `开机时运行 / Run at Startup` 和 `关闭到系统托盘 / Close to Tray`。本地代理也要随登录启动。点窗口的 × 可以留在托盘，点“退出”则停止转发。导入配置不会替你启用开机启动。[官方说明](https://proxybridge.interceptsuite.com/docs/windows-settings/)

## 实测边界

在 Windows 11、ProxyBridge 4.4.0、本地混合端口 `7897`、TUN 关闭的环境中做了以下对照：

| 测试 | 结果 |
| --- | --- |
| 仅 Skydive | 重开后，3 条 TCP 连接通过本机代理到达 `chatgpt.com` 和 `ab.chatgpt.com`。实时连接可见双向流量。 |
| 从仅 Skydive 切到组合版 | 此前 `durable` 在 `connecting` 和 `error` 之间反复切换；导入后，下一次重试出现 `connected`、`initialized=true`。同时看到 `ChatGPT.exe` 经 SOCKS5 连接 `codex-cloud-backend.chatgpt.com:443`，上游日志命中代理节点。 |
| 桌面版 | 规则与组合版中对应的三条一致，通过配置检查。没有单独做完整会话测试。 |
| 语音 / UDP | 配置允许 TCP 和 UDP。上面的实测只覆盖 TCP，不能据此保证语音通话正常。 |

切换前后保留了原有的本地代理和 Codex 环境变量。没有逐一验证每个子进程，也不能据此保证所有重连都消失。**旧连接不会因为切换配置立即换路**，验证和撤销时都要看新连接。

## 有问题先看这里

- [一直重连、durable、SYN_SENT 和 TLS 错误怎么区分](docs/diagnosis.md)
- [Clash 分流、TUN、免驱配置、Proxifier 和撤销方法](docs/routing.md)
- [可选的本机检查工具](tools/Test-Proxy.ps1)：默认只读 TCP 快照，不需要运行它才能导入配置。
- [旧版 CodexProxy 源码、无命令行窗口和任务栏图标](legacy/README.md)：仅用于兼容和参考。**需要 Skydive 时不要用这个入口**，实测可能出现“该进程没有程序包标识符”。

## 隐私与范围

这些配置不改 Windows 系统代理；没匹配的应用保持原来的网络行为。匹配的进程按所有目标、所有端口转发，回环地址除外。需要访问内网服务时，先看[分流注意事项](docs/routing.md)。本方案不是断网保护，也不保证所有 DNS 查询都经代理。

本仓库示例不含凭据。ProxyBridge 导出的配置可能含明文密码，排错时不要上传自己的配置、订阅、原始日志或聊天记录。[配置格式与导入说明](https://proxybridge.interceptsuite.com/docs/windows-profiles/)

维护者可在仓库根目录运行 [`./tests/Test-Profiles.ps1`](tests/Test-Profiles.ps1) 离线核对三份模板的进程范围、端口和凭据字段。这个检查不会切换本机配置，也不代替实际连接测试。
