using System;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Text;
using System.Windows.Forms;

[assembly: AssemblyTitle("Codex 代理")]
[assembly: AssemblyProduct("Codex 代理")]
[assembly: AssemblyDescription("非官方兼容入口。需要 Skydive 时请使用系统的官方启动入口。")]
[assembly: AssemblyVersion("1.2.0.0")]

internal static class CodexProxy
{
    private const string Family = "OpenAI.Codex_2p2nqsd0c76g0";
    // The desktop window sets this ID explicitly, not the Store package ID.
    internal const string AppId = "com.openai.codex";
    // This entry point needs HTTP CONNECT, not a SOCKS-only listener.
    private const ushort Port = 7897;
    private const string ListenerProcess = "neo-proxy";
    private const int InsufficientBuffer = 122;

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int SetCurrentProcessExplicitAppUserModelID(string appId);

    [DllImport("shell32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int GetCurrentProcessExplicitAppUserModelID(out string appId);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int GetPackagesByPackageFamily(string family, ref int count,
        [Out] IntPtr[] names, ref int length, IntPtr buffer);

    [DllImport("kernel32.dll", CharSet = CharSet.Unicode, ExactSpelling = true)]
    private static extern int GetPackagePathByFullName(string name, ref int length, StringBuilder path);

    [DllImport("iphlpapi.dll")]
    private static extern int GetExtendedTcpTable(IntPtr table, ref int size,
        bool sort, int family, int tableClass, int reserved);

    // Query the current user's registered package, never a versioned WindowsApps path.
    internal static string ResolveExecutable()
    {
        int count = 0, length = 0;
        int result = GetPackagesByPackageFamily(Family, ref count, null, ref length, IntPtr.Zero);
        if (result == 0 && count == 0) return null;
        if (result != InsufficientBuffer) throw new Win32Exception(result);
        var names = new IntPtr[count];
        IntPtr buffer = Marshal.AllocHGlobal(checked(length * sizeof(char)));
        try
        {
            result = GetPackagesByPackageFamily(Family, ref count, names, ref length, buffer);
            if (result != 0) throw new Win32Exception(result);
            string executable = null;
            Version latest = new Version();
            for (int i = 0; i < count; i++)
            {
                string name = Marshal.PtrToStringUni(names[i]);
                string[] parts = name.Split('_');
                Version version;
                if (parts.Length < 2 || !Version.TryParse(parts[1], out version) || version < latest) continue;
                int size = 0;
                if (GetPackagePathByFullName(name, ref size, null) != InsufficientBuffer) continue;
                var path = new StringBuilder(size);
                if (GetPackagePathByFullName(name, ref size, path) != 0) continue;
                string candidate = Path.Combine(path.ToString(), "app", "ChatGPT.exe");
                if (!File.Exists(candidate)) continue;
                latest = version;
                executable = candidate;
            }
            return executable;
        }
        finally { Marshal.FreeHGlobal(buffer); }
    }

    internal static bool ProxyReady()
    {
        // AF_INET / TCP_TABLE_OWNER_PID_LISTENER: count followed by MIB_TCPROW_OWNER_PID.
        const int family = 2, listeners = 3, rowSize = 6 * sizeof(int);
        int size = 0;
        int result = GetExtendedTcpTable(IntPtr.Zero, ref size, false, family, listeners, 0);
        if (result != InsufficientBuffer) throw new Win32Exception(result);
        IntPtr table = Marshal.AllocHGlobal(size);
        try
        {
            result = GetExtendedTcpTable(table, ref size, false, family, listeners, 0);
            if (result == InsufficientBuffer) return false;
            if (result != 0) throw new Win32Exception(result);
            int count = Marshal.ReadInt32(table);
            int loopback = BitConverter.ToInt32(IPAddress.Loopback.GetAddressBytes(), 0);
            for (int i = 0; i < count; i++)
            {
                int offset = sizeof(int) + i * rowSize;
                int address = Marshal.ReadInt32(table, offset + 4);
                if (address != 0 && address != loopback) continue;
                ushort port = unchecked((ushort)IPAddress.NetworkToHostOrder(Marshal.ReadInt16(table, offset + 8)));
                if (port != Port) continue;
                int pid = Marshal.ReadInt32(table, offset + 20);
                try
                {
                    using (Process owner = Process.GetProcessById(pid))
                        return string.Equals(owner.ProcessName, ListenerProcess, StringComparison.OrdinalIgnoreCase);
                }
                catch (ArgumentException) { return false; }
            }
            return false;
        }
        finally { Marshal.FreeHGlobal(table); }
    }

    internal static ProcessStartInfo StartInfo(string exe)
    {
        var start = new ProcessStartInfo(exe) {
            WorkingDirectory = Path.GetDirectoryName(exe),
            UseShellExecute = false,
            CreateNoWindow = true
        };
        string proxy = "http://127.0.0.1:" + Port;
        start.EnvironmentVariables["NODE_USE_ENV_PROXY"] = "1";
        start.EnvironmentVariables["HTTP_PROXY"] = proxy;
        start.EnvironmentVariables["HTTPS_PROXY"] = proxy;
        start.EnvironmentVariables["NO_PROXY"] = "localhost,127.0.0.1,::1";
        return start;
    }

    [STAThread]
    private static int Main(string[] args)
    {
        bool check = args.Length == 1 && args[0] == "--check";
        bool shortcut = args.Length == 1 && args[0] == "--shortcut";
        if (args.Length != 0 && !check && !shortcut) return 1;
        try
        {
            int result = SetCurrentProcessExplicitAppUserModelID(AppId);
            if (shortcut)
            {
                Shortcut.Create(Application.ExecutablePath, AppId);
                return 0;
            }
            if (check)
            {
                string id;
                if (result < 0 || GetCurrentProcessExplicitAppUserModelID(out id) < 0 || id != AppId) return 5;
            }
            string exe = ResolveExecutable();
            if (exe == null)
            {
                if (!check) MessageBox.Show("找不到已安装的 Codex，请检查应用是否已安装或正在更新。", "Codex 代理");
                return 2;
            }
            while (!ProxyReady())
            {
                if (check || MessageBox.Show("请确认 " + ListenerProcess + " 正在本机端口 " + Port + " 提供 HTTP 或混合代理。",
                    "Codex 代理", MessageBoxButtons.RetryCancel, MessageBoxIcon.Information) != DialogResult.Retry) return 3;
            }
            var start = StartInfo(exe);
            if (!check)
            {
                using (Process app = Process.Start(start)) { }
            }
            return 0;
        }
        catch (Exception error)
        {
            if (!check) MessageBox.Show(error.Message, "Codex 代理", MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 4;
        }
    }
}
