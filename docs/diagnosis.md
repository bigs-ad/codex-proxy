# Codex 一直重连，先看哪条连接断了

[返回首页](../README.md) · [分流和撤销](routing.md)

“正在重新连接 3/5”说明客户端在重试，**单凭这行提示不能确定是绕过代理**。先看 [OpenAI 服务状态](https://status.openai.com/)，然后在同一个时间窗口内对照应用、ProxyBridge 和本地代理三处信息。

## 不用命令的检查方法

1. **确认配置。** ProxyBridge 窗口标题应是你导入的配置名。打开 `代理设置`，检查端口和协议。若只选了 Skydive 版，`ChatGPT.exe` 发起的 `durable` 连接不在规则里。
2. **触发一次新连接。** 想测 Skydive，只退出并重开 Skydive，不必开麦。想测 Codex，可以等它自然重试，或等当前任务结束再重开官方桌面应用。切换配置不会搬迁已有连接。
3. **看 ProxyBridge。** `实时连接 / Live Connections` 应出现目标进程、域名或 IP、规则和代理地址。确认发送量、接收量都在变化。短连接可能已经关闭，再看 `连接 / Connections`。日志默认会合并重复记录，必要时临时启用 `Log Every Connection`。[官方日志说明](https://proxybridge.interceptsuite.com/docs/windows-monitoring/)
4. **看本地代理。** 对齐时间、目标和本机来源端口。若匹配 `DIRECT`，只说明请求进了本地代理，不代表走了代理节点。若出站是期望节点但仍断开，检查该节点和长连接策略，而不是继续扩大进程列表。

这些预设筛选“连接”页的新记录，旧记录可能仍显示。**日志筛选器不是转发规则。** 要检查其他应用，先检查 `代理规则`，必要时临时调整日志筛选器，不要公开原始日志。

## durable 是什么

在实测的 Windows 桌面版中，`durable` 是日志里一种长连接的标记，不是名为 `durable.exe` 的独立程序。这里观测到的是 `ChatGPT.exe` 发往 `codex-cloud-backend.chatgpt.com:443` 的 WebSocket。其他版本可能不同。[社区问题记录](https://github.com/openai/codex/issues/55557)也提到过这个主机；它不是所有 Codex 请求的固定目标。

这和模型回复流、远程控制连接是不同的排查对象。`durable` 出错时，你可能仍然可以正常对话；反过来，即使它已连接，回复流也可能重试。OpenAI 的[网络建议](https://help.openai.com/en/articles/9247338-network-recommendations-for-chatgpt-errors-on-web-and-apps)指出部分功能需要 WebSocket，除了 HTTPS 还要关注协议升级、空闲超时和长连接是否被提前关闭。

**一次实测对照，非成功率承诺：**

| 条件 | 观察到的结果 |
| --- | --- |
| 保留原有本机代理与 Codex 环境变量，仅启用 Skydive 配置 | 已有一部分请求经过本机端口；桌面应用仍反复出现 `connecting → error`，同时观测到等待握手的 443 连接。 |
| 不重启桌面应用，导入仓库的组合配置 | 下一次重试约 1 秒后出现 `connected` 和 `initialized=true`。实时连接显示 `ChatGPT.exe` 匹配代理，Clash 对应来源端口命中 `chatgpt.com` 代理规则，能看到双向字节增长。 |
| 切回仅 Skydive | 旧连接继续传输。不能据此推断下一次 `durable` 重连仍会走同一条路径。 |

## 可选：本机只读检查

下载仓库 ZIP 并解压，在仓库根目录用 PowerShell 运行。日常导入配置**不需要**执行任何脚本。如果组织策略不允许运行脚本，用上面的图形界面步骤即可，无需放宽安全策略。

```powershell
.\tools\Test-Proxy.ps1
.\tools\Test-Proxy.ps1 -Port 7897 -ProbeSocks -CheckDurable
```

[检查脚本](../tools/Test-Proxy.ps1)默认只统计进程和 TCP 状态。端口不是 `7897` 时替换参数，脚本不会替你修改代理设置。

| 输出或参数 | 应该怎样看 |
| --- | --- |
| `TCP listener` | 只是有程序监听该端口，不证明协议或节点可用。 |
| `-ProbeSocks` | 只对指定的 `127.0.0.1` 端口做一次无认证 SOCKS5 协商，不发送目标地址。`OK` 不是外网、UDP 或登录验证。 |
| `-CheckDurable` | 按需在两个常见的本地 Codex 日志目录各查看最近 6 个日志文件，仅读出匹配的最后一次状态变更。时间是 UTC。输出不含原始日志、凭据、命令行或外部 IP。 |
| `Running` | 当前进程数，桌面程序出现多个同名进程很常见。 |
| `ToLocalPort` | 到指定本机端口的已建立 TCP 连接数。应用自带代理时，连接通常在应用名下；经过 ProxyBridge 时，连接可能在 `ProxyBridgeSvc` 名下。 |
| `Established443` | 系统看到的 443 连接数。透明转发后仍可能看到原始目标，不能直接当成绕过代理的证据。 |
| `SynSent443` | 正在等待 TCP 握手的连接数。短暂出现很正常，持续出现才值得结合日志排查。 |

`connected initialized=true` 表示**日志记录时**已初始化，不表示此刻一定还在线。状态可能来自上一轮启动。`unknown` 表示未找到可识别的日志，不能当作断线。若版本变化，查找 `app_server_connection.state_changed`、`hostId=durable` 和 `next=`；不要把 `previous=error` 当成当前状态。

**不要只取一次快照。** 在重试时重新运行，注意状态时间是否变化。部分版本的应用日志位于 `%LOCALAPPDATA%\Codex\logs` 或商店包的 `LocalCache\Local\Codex\logs`。部分 Codex 版本还有主目录中的 `logs_2.sqlite`，可在本机区分 `responses_retry` 和远程控制 WebSocket 错误。脚本不会读取这个数据库。

## 进一步区分本机代理和上游故障

下面的命令会通过你的本机 SOCKS5 代理向 `https://chatgpt.com/` 发起一次不带登录信息的请求。它不同于上面的本机只读检查。`socks5h` 让代理处理目标域名。

```powershell
curl.exe -q --proxy socks5h://127.0.0.1:7897 --noproxy localhost,127.0.0.1 --head --max-time 12 --silent --show-error --output NUL --write-out "HTTP %{http_code}\n" https://chatgpt.com/
```

- 能收到 HTTP 响应，说明这次请求至少到达了可响应的服务。`401`、`403`、`405` 不是登录成功，也不是 WebSocket 已升级的证据。
- 如果多次尝试有时返回 HTTP，有时出现 Schannel、TLS EOF 或连接重置，代理路径本身也可能不稳定。一次只改变一个因素，例如保持规则不变、换一个已知可用的节点再对照。切换共享策略组也会影响使用这个组的其他应用。
- 如果稳定返回 HTTP 但长连接掉线，检查 WebSocket 升级、代理空闲超时、企业网络策略和服务状态。不要通过忽略证书校验解决 TLS 错误。

## 常见误判

| 现象 | 下一步 |
| --- | --- |
| 只看到本机端口，看不到 ProxyBridge 规则 | 应用可能已使用系统代理或 `.env`，而回环连接默认不再转发。先看 Clash 的出站日志。 |
| 能显示界面但语音不通 | TCP 和 UDP 分开验证。查看是否出现 UDP 流、本地 SOCKS5 与当前节点是否支持 UDP。这里只验证过启动阶段的 TCP。 |
| Skydive 提示“该进程没有程序包标识符” | 先保存当前工作，完全退出旧启动器打开的应用，从开始菜单的官方入口重开。换端口或节点不能修复包身份。 |
| 关掉 ProxyBridge 又开始重试 | 区分关闭到托盘和彻底退出，并检查下次登录后本地代理与 ProxyBridge 是否都在运行。 |
| 安全软件报警 | 停止运行相关文件，保留防护，核对来源和签名并进行扫描。不要添加排除项或恢复未经核实的隔离文件。 |

反馈问题时，只需提供系统及应用版本、所选模板、目标进程、协议、状态变化和是否命中代理。请隐藏账号、目录、内外网地址、节点名称、认证信息、消息、截图中的其他窗口和完整日志。
