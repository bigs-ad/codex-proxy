# 怎么选代理方式

[返回首页](../README.md) · [连接排查](diagnosis.md)

先分清两件事：**谁把这条连接交给本地代理**，以及**本地代理最终让它从哪里出去**。前者靠应用设置或 ProxyBridge，后者看 Clash 等客户端的分流规则。把域名写进 Clash，并不能让一个原本绕开 Clash 的程序自动进来。

| 需求 | 优先选择 | 注意 |
| --- | --- | --- |
| 只给 Codex CLI 或部分后台请求设代理 | [Codex 主目录的 .env](#只给-codex-后台设置代理) | 无须驱动；不代表桌面主进程或 Skydive 也会读取它。 |
| 保留官方入口，解决指定 Windows 进程绕过本地代理的问题 | [ProxyBridge 配置](../README.md#选一个配置) | 需安装服务和驱动；按连接发起进程匹配。 |
| 已有正常工作的 Proxifier | [在现有软件中添加规则](#已有其他代理工具) | 不要让两套软件同时接管同一个进程。 |
| 管理整台机器的路由 | 了解客户端的 TUN 和排除规则 | 不是本仓库的前提。 |
| 想研究启动时注入环境变量、无黑窗和图标 | [旧启动器](../legacy/README.md) | 可能丢失 Windows 应用包身份，不推荐与 Skydive 配合。 |

**安装前留意：** “只代理指定应用”指的是转发规则，不代表软件仅在这些应用内部运行。ProxyBridge 使用系统服务、WinDivert 和本机中继。本次安装时还观察到针对 `ProxyBridgeSvc.exe` 的 Windows 防火墙入站允许规则。受管设备请先确认网络策略允许安装，不能安装驱动时可用下面的免驱方案。[安装说明](https://proxybridge.interceptsuite.com/docs/installation-windows/) · [工作原理](https://proxybridge.interceptsuite.com/docs/windows-how-it-works/)

## 只给 Codex 后台设置代理

先确认本地代理有 **HTTP 或混合端口**。这一步和 ProxyBridge 示例所需的 SOCKS5 协议不同。混合端口支持两者时，才能直接共用 `7897`。

在 Windows 资源管理器中打开 `%USERPROFILE%\.codex`；若自己设置了 `CODEX_HOME`，用该目录。把[示例中的三行](../examples/codex.env.example)合并到其中的 `.env`。这是 Codex 的主目录，不是每个项目的 `.env`，也不是 Windows 的全局环境变量。

```dotenv
HTTP_PROXY=http://127.0.0.1:7897
HTTPS_PROXY=http://127.0.0.1:7897
NO_PROXY=localhost,127.0.0.1,::1
```

- 如果已有同名键，先记下旧值；不要覆盖整个文件或重复添加。已有的 `NO_PROXY` 例外要合并保留。注意文件不要被保存为 `.env.txt`。
- `HTTPS_PROXY` 的值也是 `http://`，表示本机代理用 HTTP CONNECT 建立隧道，不是把目标网站改成明文 HTTP。
- 完全退出相关进程后重新打开。配置会影响读取该主目录的 Codex 进程，也可能影响它们启动的工具。不要把真实凭据提交进仓库。
- 免驱对照中，独立的 Codex 后台曾经通过本地代理发起请求。桌面应用的 `durable` 连接仍可能失败，因此先验证再决定是否需要进程规则。见 [Codex 的环境文件读取逻辑](https://github.com/openai/codex/blob/main/codex-rs/arg0/src/lib.rs)。

## 保留现有规则

[导入配置](https://proxybridge.interceptsuite.com/docs/windows-profiles/)会创建并切换到新配置，旧配置仍在，但旧规则不再用于新连接。如果你已有必须保留的代理或阻止规则，**别直接切换**，在当前配置里手动添加：

1. `代理 → 代理设置`：添加 SOCKS5 服务器，地址 `127.0.0.1`，端口填实际值。保留“将域名发送给代理”的选项。若服务器需要认证，在本机填写，不要共享填过密码的文件。
2. `代理 → 代理规则`：选下表中需要的程序，每个进程名建一条。目标主机和端口均为 `*`，协议为 `Both`，动作选择刚建的代理，**不要勾选代理 localhost**。
3. 注意顺序。把需要保留的阻止、内网直连等例外放在宽泛的代理规则之前。不要用全应用通配符，也不要把代理客户端、`ProxyBridgeSvc.exe`、`System` 或所有 `node.exe` 都加进去。

| 程序名 | 覆盖范围 |
| --- | --- |
| `ChatGPT.exe` | 本次验证中发起 `durable` WebSocket 的进程。 |
| `codex.exe` | 包含同名的后台、CLI 和部分版本的桌面入口。 |
| `codex-code-mode-host.exe` | 仅在该宿主自己发起连接时命中。 |
| `Skydive.exe` | 独立的 Skydive 进程，仅代理它时只加这条。 |

**范围要点：** [进程名匹配](https://proxybridge.interceptsuite.com/docs/windows-rules/)不区分大小写。需要区分同名程序时可改用完整路径，但商店更新后路径可能变化。其他进程、WSL 或容器里的连接不一定由表中进程发起。模板关闭了本机回环转发，**不等于所有内网地址都直连**。如果应用会访问内网，先给相同进程添加目标内网网段的 `Direct` 规则，或只匹配你确认需要代理的目标。

## Clash 分流

在本地客户端确认端口、规则模式和实际选中的节点。配置里的 `Clash Neo` 只是服务器名，不会替你选择节点。下面仅演示规则顺序，**不是可替换订阅的完整配置**：

```yaml
rules:
  - DOMAIN-SUFFIX,chatgpt.com,你的代理组
  - DOMAIN-SUFFIX,openai.com,你的代理组
```

把“你的代理组”换成已有策略组名，选用实际代理节点。若已有合适规则且日志命中预期节点，无须添加。否则使用客户端的持久化覆写功能，放在会先行匹配的直连或兜底规则之前；不要另建重复的 `rules:` 节点或覆盖原来的列表。**域名规则会影响所有进入该客户端且命中域名的流量**，不是按进程隔离。

- `chatgpt.com` 后缀覆盖本次观测到的 `ab.chatgpt.com` 和 `codex-cloud-backend.chatgpt.com`。这两个后缀不是所有 OpenAI 功能的完整域名列表。登录、上传等问题请核对 [OpenAI 网络建议](https://help.openai.com/en/articles/9247338-network-recommendations-for-chatgpt-errors-on-web-and-apps)。
- `SendDomainToProxy` 只能在 ProxyBridge 知道域名时转交域名。遇到加密 DNS、缓存或按 IP 发起的连接，仍可能只看到 IP。不要把这个选项当成全局远程 DNS。
- 已经使用系统代理的组件可能本来就连到 `127.0.0.1`。此时不再经过第二次转发是预期行为，不要为追求日志全是“代理”而勾选 localhost。
- **TUN 不等于所有流量都走远端节点。** TUN 决定哪些流量被接管，分流规则决定代理、直连还是拒绝。这里只需要部分 Windows 进程，不必为此启用全机接管。

参考：[混合端口](https://wiki.metacubex.one/config/inbound/port/) · [路由规则](https://wiki.metacubex.one/config/rules/) · [TUN 路由](https://wiki.metacubex.one/config/inbound/tun/) · [ProxyBridge 的代理服务器设置](https://proxybridge.interceptsuite.com/docs/windows-proxy-servers/)

## 已有其他代理工具

- **系统代理**：应用可以选择不读取。开启系统代理不证明某个程序的全部连接都用了它。此仓库不会修改系统代理，也不要求把已有设置关掉。
- **Proxifier**：如果已有可用授权，可以按[官方规则说明](https://www.proxifier.com/docs/win-v4/rules.html)建立类似的程序规则，把本机、内网和代理客户端本身放在直连例外中，保留原有规则。需要按域名分流时检查名称解析设置。本次对照中试用已过期，不能把“驱动在运行”或“配置已保存”当作成功验证。
- **WinProcessProxy**：曾评估 [v1.1.2](https://github.com/wobushiafa/win-process-proxy/releases/tag/v1.1.2)，没有安装或验证其转发效果。使用其他网络驱动时，不建议为同一问题同时叠加多个进程代理工具。
- **启动脚本**：为某个进程设置 HTTP 代理变量或 Chromium 的代理参数，不代表所有独立进程和 UDP 都会继承。若旧脚本会自动关闭其他网络工具，排查时不要使用它。

## 自启、托盘与撤销

1. 在 ProxyBridge 勾选 `Settings → Run at Startup`，并勾选 `Close to Tray`。在 4.4.0 中前者是当前账户的登录启动项，使用 `--minimized`；后者只决定点关闭按钮时是否继续运行。单有后台服务不等于配置已激活。[官方说明](https://proxybridge.interceptsuite.com/docs/windows-settings/) · [该版本的启动实现](https://github.com/InterceptSuite/ProxyBridge/blob/v4.4.0_Windows/Windows/gui/ui/startup.h)
2. 本地代理也要能自动启动。重登后检查两个托盘图标、本地端口和当前配置名。未测试重启时，启动项存在只代表已配置，并非重登实测。
3. 要停止代理，优先通过 `配置 → 切换配置` 切回原方案；也可以退出 ProxyBridge。已有连接可能保留旧路径，重新建立连接后再判断。禁用本程序不能撤销其他代理软件的设置。
4. 若还改过 `.env`、Clash 规则或开机选项，分别还原自己改动的条目。不要删除整个 `.codex` 目录、重置系统代理或手动删除驱动文件。
