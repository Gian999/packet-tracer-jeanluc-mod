// Prueba del plan, paso 1: ¿responde el zoom/scroll de Packet Tracer a deltas pequeños de rueda?
// Uso: WheelTest info                      -> imprime el rectángulo de la ventana de PT
//      WheelTest wheel <delta> <n> <x> <y> [ctrl] -> mueve el cursor a (x,y) y envía n eventos de rueda de <delta>
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;

static class WheelTest
{
    [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc cb, IntPtr l);
    delegate bool EnumProc(IntPtr h, IntPtr l);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowText(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
    [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
    [DllImport("user32.dll")] static extern void mouse_event(uint f, int dx, int dy, int data, UIntPtr extra);
    [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    const uint WHEEL = 0x0800, KEYUP = 2;

    static List<KeyValuePair<IntPtr, string>> PtWindows()
    {
        var ids = new HashSet<uint>();
        foreach (var p in Process.GetProcessesByName("PacketTracer")) ids.Add((uint)p.Id);
        var res = new List<KeyValuePair<IntPtr, string>>();
        EnumWindows((h, l) =>
        {
            uint pid; GetWindowThreadProcessId(h, out pid);
            if (ids.Contains(pid) && IsWindowVisible(h))
            {
                var sb = new StringBuilder(256); GetWindowText(h, sb, 256);
                if (sb.Length > 0) res.Add(new KeyValuePair<IntPtr, string>(h, sb.ToString()));
            }
            return true;
        }, IntPtr.Zero);
        return res;
    }

    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool IsIconic(IntPtr h);
    [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int cmd);
    static void Main(string[] a)
    {
        SetProcessDPIAware();   // coordenadas físicas, iguales a las de las capturas
        if (a.Length == 0) { Console.WriteLine("info | wheel <delta> <n> <x> <y> [ctrl]"); return; }
        if (a[0] == "info")
        {
            foreach (var w in PtWindows())
            {
                RECT r; GetWindowRect(w.Key, out r);
                Console.WriteLine("{0} | {1},{2} -> {3},{4} | {5}", w.Key, r.L, r.T, r.R, r.B, w.Value);
            }
            return;
        }
        bool horiz = a[0] == "hwheel";
        int delta = int.Parse(a[1]), n = int.Parse(a[2]), x = int.Parse(a[3]), y = int.Parse(a[4]);
        bool ctrl = a.Length > 5 && a[5] == "ctrl";
        bool shift = a.Length > 5 && a[5] == "shift";
        var ws = PtWindows();
        if (ws.Count > 0)
        {
            keybd_event(0x12, 0, 0, UIntPtr.Zero); keybd_event(0x12, 0, KEYUP, UIntPtr.Zero);   // Alt: permite cambiar el foco
            if (IsIconic(ws[0].Key)) ShowWindow(ws[0].Key, 9);
            SetForegroundWindow(ws[0].Key);
        }
        Thread.Sleep(450);
        SetCursorPos(x, y); Thread.Sleep(150);
        if (ctrl) keybd_event(0x11, 0, 0, UIntPtr.Zero);
        if (shift) keybd_event(0x10, 0, 0, UIntPtr.Zero);
        for (int i = 0; i < n; i++) { mouse_event(horiz ? 0x1000u : WHEEL, 0, 0, delta, UIntPtr.Zero); Thread.Sleep(30); }
        if (ctrl) keybd_event(0x11, 0, KEYUP, UIntPtr.Zero);
        if (shift) keybd_event(0x10, 0, KEYUP, UIntPtr.Zero);
        Console.WriteLine("enviados {0} eventos de delta {1} en ({2},{3}) ctrl={4}", n, delta, x, y, ctrl);
    }
}
