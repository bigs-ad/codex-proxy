# 旧版 CodexProxy：无黑窗启动器

[返回推荐方案](../README.md) · [为什么 durable 可能重连](../docs/diagnosis.md)

**需要 Skydive 时请跳过这个目录。** 旧入口直接启动商店包里的 `ChatGPT.exe`，本机曾出现“未能打开 Skydive：该进程没有程序包标识符”。启动器设置的任务栏标识只管图标分组，不能补回 Windows 包身份。优先使用开始菜单中的官方应用，加上按进程匹配的 ProxyBridge 配置。

这里保留的是整理过的 C# 源码，供不想装网络驱动、又愿意自行构建和维护的用户参考。旧方案曾让 `durable` 到达 `connected`，不保证其他版本、其他网络请求或 UDP 也生效。仓库不提供编译好的程序、第三方图标或需要管理员权限的安装脚本。

## 它做了什么

- [CodexProxy.cs](CodexProxy.cs) 查询当前用户已注册的 `OpenAI.Codex` 包，寻找 `app\ChatGPT.exe`，不写死 WindowsApps 版本路径。
- 只为将启动的应用设置 `NODE_USE_ENV_PROXY=1`、`HTTP_PROXY`、`HTTPS_PROXY` 及回环例外。不会永久修改系统变量。是否读取它们取决于各组件，[Node 的环境代理机制](https://nodejs.org/api/cli.html#node_use_env_proxy1)也有版本限制。
- 默认要求 `neo-proxy.exe` 在 `127.0.0.1:7897` 或 IPv4 通配地址监听。使用的是 **HTTP 或混合端口**，不是 SOCKS5 专用端口。其他客户端要在源码修改 `ListenerProcess`（不含 `.exe`）和 `Port` 后重新构建；检查进程名不等于认证代理的身份。
- [Build.ps1](Build.ps1) 使用 Windows GUI 子系统编译，图标来自本机已安装的应用。构建不启动新程序，不修改任务栏。日常打开生成的 EXE 时不需要命令行窗口。
- [Shortcut.cs](Shortcut.cs) 仅在显式请求时在程序旁边生成一个新快捷方式。它引用 EXE 的内嵌图标，并写入旧版桌面窗口使用的 `com.openai.codex` 标识。不替换官方快捷方式，不自动固定到任务栏。

## 构建和检查

只适用于 Windows x64，依赖当前账户的商店应用、`Get-AppxPackage`、.NET Framework 4.x 的 64 位 C# 编译器和安装包中的 `icon-chatgpt.ico`。先审阅源码，在最终想保留的目录中解压仓库。以下命令均从**仓库根目录**运行。

```powershell
.\legacy\Build.ps1
```

输出为 `legacy\bin\CodexProxy.exe`。检查构建过程与本机防护状态；脚本若被策略禁止，或安全软件报警，请停止，改用官方入口。不要关闭 Defender、放宽策略或给整个目录添加排除项。

可选自检，不打开 ChatGPT：

```powershell
$exe = (Resolve-Path .\legacy\bin\CodexProxy.exe).Path
$p = Start-Process -FilePath $exe -ArgumentList '--check' -Wait -PassThru -WindowStyle Hidden
$p.ExitCode
```

| 退出码 | 含义 |
| --- | --- |
| 0 | 自检通过；不证明外网、应用登录或 WebSocket 已连通。 |
| 1 | 参数无效。 |
| 2 | 未找到兼容的商店应用。 |
| 3 | 未找到预期的监听进程和端口。 |
| 4 | 查询或启动出现异常。 |
| 5 | 任务栏标识设置或回读失败。 |

## 生成任务栏入口

1. 将 `CodexProxy.exe` 放在打算长期保留的位置，再执行下面的命令。如果移动过文件，先把 `$exe` 改成新路径。它只创建同目录的 `CodexProxy.lnk`，遇到同名文件会停止。
2. 在资源管理器中找到新快捷方式。可以复制到桌面，或复制到当前用户的 `%APPDATA%\Microsoft\Windows\Start Menu\Programs` 后从开始菜单手动固定到任务栏。
3. 如果之前固定的是空白图标，先取消固定**旧代理入口**，再固定新生成的快捷方式。不要删除官方图标。更换目录会使旧快捷方式失效。
4. 要使用该入口，先保存工作并完全退出已运行的桌面应用。否则新请求可能只激活旧进程，旧进程并不会获得这次的环境变量。

```powershell
$exe = (Resolve-Path .\legacy\bin\CodexProxy.exe).Path
Start-Process -FilePath $exe -ArgumentList '--shortcut' -Wait
```

Windows 依靠 [AppUserModelID](https://learn.microsoft.com/en-us/windows/win32/shell/appids) 关联快捷方式与运行窗口。它和[进程是否有应用包身份](https://learn.microsoft.com/en-us/windows/win32/api/appmodel/nf-appmodel-getcurrentpackagefullname)是两件事。新版应用如果更改窗口标识、包名或图标目录，旧方案可能不再适用。

**验证范围和撤销：** 原版入口曾验证过代理环境、任务栏图标和长连接。仓库整理版已在 Windows x64 编译并检查 GUI 子系统，没有在用户电脑上运行新版启动器或重建固定项。要撤销，取消固定自己创建的代理入口，退出该入口启动的应用，从官方入口重开即可；无需改注册表或清空图标缓存。
