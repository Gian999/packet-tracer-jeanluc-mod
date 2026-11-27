// SuavizadorRueda: scroll fluido en Packet Tracer.
//   * Reparte cada giro de rueda en muchos pasos pequeños a la tasa de la pantalla (144 Hz por defecto).
//   * Sobre la lista de modelos de dispositivos (barra inferior) convierte la rueda en scroll HORIZONTAL; el propio
//     QScrollArea de PT lo limita a donde hay contenido (medido: no se pasa del primer ni del último elemento).
//   * Ctrl+rueda (zoom) se deja pasar: PT da un paso entero por evento sea cual sea el delta (medido), no se puede interpolar.
// No modifica Packet Tracer; intercepta la rueda con un gancho de bajo nivel y reenvía el mismo recorrido en fracciones.
//
// Uso: SuavizadorRueda.exe [--hz 144] [--tau 60] [--gain 1.0] [--follow] [--no-horizontal] [--accept-injected] [--log f] [--verbose]
using System;
using System.Collections.Concurrent;
using System.Collections.Generic;
using System.Diagnostics;
using System.IO;
using System.Runtime.InteropServices;
using System.Threading;
using System.Windows;
using System.Windows.Automation;

static class SuavizadorRueda
{
    // ---- Win32 ----
    delegate IntPtr HookProc(int code, IntPtr wParam, IntPtr lParam);
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; }
    [StructLayout(LayoutKind.Sequential)] struct MSLLHOOKSTRUCT { public POINT pt; public uint mouseData, flags, time; public UIntPtr extra; }
    [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public UIntPtr extra; }
    [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public MOUSEINPUT mi; }
    [StructLayout(LayoutKind.Sequential)] struct MSG { public IntPtr hwnd; public uint message; public UIntPtr wParam; public IntPtr lParam; public uint time; public POINT pt; }

    [DllImport("user32.dll", SetLastError = true)] static extern IntPtr SetWindowsHookEx(int id, HookProc fn, IntPtr mod, uint thread);
    [DllImport("user32.dll")] static extern bool UnhookWindowsHookEx(IntPtr h);
    [DllImport("user32.dll")] static extern IntPtr CallNextHookEx(IntPtr h, int code, IntPtr w, IntPtr l);
    [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr GetModuleHandle(string n);
    [DllImport("user32.dll")] static extern int GetMessage(out MSG m, IntPtr h, uint a, uint b);
    [DllImport("user32.dll")] static extern bool TranslateMessage(ref MSG m);
    [DllImport("user32.dll")] static extern IntPtr DispatchMessage(ref MSG m);
    [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern short GetAsyncKeyState(int vk);
    [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] inp, int size);
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);
    [DllImport("winmm.dll")] static extern uint timeEndPeriod(uint ms);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool PostThreadMessage(uint tid, uint msg, UIntPtr w, IntPtr l);
    [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();

    const int WH_MOUSE_LL = 14, WM_MOUSEWHEEL = 0x020A;
    const uint LLMHF_INJECTED = 0x1, INPUT_MOUSE = 0, MOUSEEVENTF_WHEEL = 0x0800, MOUSEEVENTF_HWHEEL = 0x1000;
    const uint MAGIC = 0x53554156;   // marca de los eventos que emite este programa

    // ---- estado ----
    static double hz = 144, tauMs = 60, gain = 1.0;
    static bool follow, acceptInjected, verbose, horizontalOnList = true;
    static string logPath;
    static uint mainTid;
    static volatile bool running = true;
    static HookProc proc;
    static HashSet<uint> ptPids = new HashSet<uint>();
    static long ptPidsStamp;

    struct Evt { public int delta, x, y; }
    static readonly ConcurrentQueue<Evt> queue = new ConcurrentQueue<Evt>();

    // dos canales: 0 = vertical, 1 = horizontal
    static readonly double[] pending = new double[2];
    static readonly double[] carry = new double[2];
    static long eventsIn, eventsOut; static double outTotal;

    static void Log(string s)
    {
        if (logPath == null) return;
        try { File.AppendAllText(logPath, DateTime.Now.ToString("HH:mm:ss.fff") + " " + s + Environment.NewLine); } catch { }
    }

    static bool IsPtPid(uint pid)
    {
        long now = Stopwatch.GetTimestamp();
        if (ptPids.Count == 0 || (now - ptPidsStamp) > Stopwatch.Frequency * 2)
        {
            var set = new HashSet<uint>();
            foreach (var p in Process.GetProcessesByName("PacketTracer")) set.Add((uint)p.Id);
            ptPids = set; ptPidsStamp = now;
        }
        return ptPids.Contains(pid);
    }

    // ---- gancho: solo decide si se traga el evento y lo encola; nada pesado aquí ----
    static IntPtr Hook(int code, IntPtr wParam, IntPtr lParam)
    {
        if (code >= 0 && wParam.ToInt32() == WM_MOUSEWHEEL)
        {
            var info = (MSLLHOOKSTRUCT)Marshal.PtrToStructure(lParam, typeof(MSLLHOOKSTRUCT));
            bool injected = (info.flags & LLMHF_INJECTED) != 0;
            bool mine = injected && info.extra == (UIntPtr)MAGIC;
            if (!mine && (!injected || acceptInjected))
            {
                bool mod = (GetAsyncKeyState(0x11) & 0x8000) != 0 || (GetAsyncKeyState(0x10) & 0x8000) != 0 || (GetAsyncKeyState(0x12) & 0x8000) != 0;
                if (!mod)
                {
                    uint pid; GetWindowThreadProcessId(WindowFromPoint(info.pt), out pid);
                    if (IsPtPid(pid))
                    {
                        queue.Enqueue(new Evt { delta = (short)(info.mouseData >> 16), x = info.pt.X, y = info.pt.Y });
                        return (IntPtr)1;
                    }
                }
            }
        }
        return CallNextHookEx(IntPtr.Zero, code, wParam, lParam);
    }

    // ---- clasificación por UI Automation: ¿el cursor está sobre la lista de modelos de dispositivos? ----
    static int cacheX = -9999, cacheY = -9999; static long cacheStamp; static bool cacheIsList;
    static bool OverModelList(int x, int y)
    {
        long now = Stopwatch.GetTimestamp();
        if (Math.Abs(x - cacheX) < 6 && Math.Abs(y - cacheY) < 6 && (now - cacheStamp) < Stopwatch.Frequency / 2) return cacheIsList;
        bool res = false;
        try
        {
            var el = AutomationElement.FromPoint(new System.Windows.Point(x, y));
            // sube hasta 6 niveles buscando un QScrollArea cuyo ancestro sea la caja de componentes de red
            AutomationElement cur = el; bool sawScroll = false;
            for (int i = 0; i < 6 && cur != null; i++)
            {
                string cls = cur.Current.ClassName;
                if (cls == "QScrollArea") sawScroll = true;
                if (cls == "CNetworkComponentBox") { res = sawScroll; break; }
                if (cls == "CLogicalWorkspace" || cls == "CUserCreatedPDU") break;
                cur = TreeWalker.ControlViewWalker.GetParent(cur);
            }
        }
        catch (Exception ex) { Log("UIA: " + ex.Message); }
        cacheX = x; cacheY = y; cacheStamp = now; cacheIsList = res;
        return res;
    }

    static void Send(int ch, int delta)
    {
        var inp = new INPUT[1];
        inp[0].type = INPUT_MOUSE;
        inp[0].mi.mouseData = unchecked((uint)delta);
        inp[0].mi.dwFlags = ch == 0 ? MOUSEEVENTF_WHEEL : MOUSEEVENTF_HWHEEL;
        inp[0].mi.extra = (UIntPtr)MAGIC;
        uint ok = SendInput(1, inp, Marshal.SizeOf(typeof(INPUT)));
        eventsOut++; outTotal += delta;
        if (ok == 0) Log("SendInput falló: " + Marshal.GetLastWin32Error());
        else if (verbose) Log((ch == 0 ? "emite V " : "emite H ") + delta);
    }

    static void Pump()
    {
        double frame = 1000.0 / hz;
        var sw = Stopwatch.StartNew();
        double next = frame;
        long lastPtCheck = Stopwatch.GetTimestamp();
        while (running)
        {
            double wait = next - sw.Elapsed.TotalMilliseconds;
            if (wait > 2) Thread.Sleep((int)(wait - 1.5));
            while (sw.Elapsed.TotalMilliseconds < next) Thread.SpinWait(50);
            double now = sw.Elapsed.TotalMilliseconds;
            next += frame;
            if (next < now) next = now + frame;

            // vaciar la cola del gancho y asignar cada evento a su canal
            Evt e;
            while (queue.TryDequeue(out e))
            {
                int ch = (horizontalOnList && OverModelList(e.x, e.y)) ? 1 : 0;
                double d = e.delta * gain;
                // vertical: igual que la rueda; horizontal: rueda hacia abajo = avanzar a la derecha (hwheel positivo)
                pending[ch] += (ch == 1) ? -d : d;
                eventsIn++;
                if (verbose) Log((ch == 0 ? "entra V " : "entra H ") + e.delta);
            }

            double k = 1.0 - Math.Exp(-frame / tauMs);
            for (int ch = 0; ch < 2; ch++)
            {
                double take = 0;
                if (Math.Abs(pending[ch]) > 0)
                {
                    take = pending[ch] * k;
                    if (Math.Abs(pending[ch]) < 3) take = pending[ch];
                    pending[ch] -= take;
                    if (Math.Abs(pending[ch]) < 0.5) { take += pending[ch]; pending[ch] = 0; }
                }
                // PT es exacto con deltas >= 2 pero redondea mal los de 1 (medido): se acumula hasta 2 como mínimo
                if (take != 0) carry[ch] += take;
                if (Math.Abs(carry[ch]) >= 2)
                {
                    int whole = (int)Math.Truncate(carry[ch]);
                    carry[ch] -= whole; Send(ch, whole);
                }
                else if (take == 0)
                {
                    int rest = (int)Math.Round(carry[ch]);   // al terminar se entrega el resto: recorrido total exacto
                    carry[ch] = 0;
                    if (rest != 0) Send(ch, rest);
                }
            }

            if (follow && (Stopwatch.GetTimestamp() - lastPtCheck) > Stopwatch.Frequency * 5)
            {
                lastPtCheck = Stopwatch.GetTimestamp();
                if (Process.GetProcessesByName("PacketTracer").Length == 0) { Log("PT cerrado, saliendo"); running = false; PostThreadMessage(mainTid, 0x0012, UIntPtr.Zero, IntPtr.Zero); }
            }
        }
    }

    [STAThread]
    static void Main(string[] a)
    {
        for (int i = 0; i < a.Length; i++)
        {
            var inv = System.Globalization.CultureInfo.InvariantCulture;
            switch (a[i])
            {
                case "--hz": hz = double.Parse(a[++i], inv); break;
                case "--tau": tauMs = double.Parse(a[++i], inv); break;
                case "--gain": gain = double.Parse(a[++i], inv); break;
                case "--follow": follow = true; break;
                case "--accept-injected": acceptInjected = true; break;
                case "--no-horizontal": horizontalOnList = false; break;
                case "--log": logPath = a[++i]; break;
                case "--verbose": verbose = true; break;
            }
        }
        bool created;
        using (var mx = new Mutex(true, "Global\\SuavizadorRuedaPT", out created))
        {
            if (!created) return;
            SetProcessDPIAware();
            mainTid = GetCurrentThreadId();
            timeBeginPeriod(1);
            proc = Hook;
            IntPtr h = SetWindowsHookEx(WH_MOUSE_LL, proc, GetModuleHandle(null), 0);
            if (h == IntPtr.Zero) { Log("no se pudo instalar el gancho: " + Marshal.GetLastWin32Error()); return; }
            Log(string.Format("activo hz={0} tau={1} gain={2} follow={3} horizontal={4}", hz, tauMs, gain, follow, horizontalOnList));
            var t = new Thread(Pump) { IsBackground = true, Priority = ThreadPriority.AboveNormal };
            t.SetApartmentState(ApartmentState.MTA);
            t.Start();
            MSG m;
            while (GetMessage(out m, IntPtr.Zero, 0, 0) > 0) { TranslateMessage(ref m); DispatchMessage(ref m); }
            running = false;
            UnhookWindowsHookEx(h);
            timeEndPeriod(1);
            Log(string.Format("fin: eventos entrada={0} salida={1} delta total salida={2}", eventsIn, eventsOut, outTotal));
        }
    }
}
