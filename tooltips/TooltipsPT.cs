// TooltipsPT: tooltips modernos para Packet Tracer, sin tocar el programa.
// Detecta la ventana del tooltip de Qt (clase Qt*ToolTip*), copia su texto ya dibujado, la oculta y muestra en su lugar
// una tarjeta con esquinas redondeadas, sombra suave y aparición animada a la tasa de la pantalla.
//
// Uso: TooltipsPT.exe [--follow] [--hz 144] [--demo x y w h]     (--demo: prueba visual con los píxeles de esa zona)
using System;
using System.Collections.Generic;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Drawing2D;
using System.Drawing.Imaging;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Windows.Forms;

static class TooltipsPT
{
    // ---- Win32 ----
    delegate void WinEventProc(IntPtr hook, uint ev, IntPtr hwnd, int idObj, int idChild, uint thread, uint time);
    [DllImport("user32.dll")] static extern IntPtr SetWinEventHook(uint min, uint max, IntPtr mod, WinEventProc cb, uint pid, uint tid, uint flags);
    [DllImport("user32.dll")] static extern bool UnhookWinEvent(IntPtr h);
    [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int n);
    [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
    [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
    [DllImport("user32.dll")] static extern int GetWindowLong(IntPtr h, int i);
    [DllImport("user32.dll")] static extern int SetWindowLong(IntPtr h, int i, int v);
    [DllImport("user32.dll")] static extern bool SetLayeredWindowAttributes(IntPtr h, uint key, byte alpha, uint flags);
    [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
    [DllImport("user32.dll")] static extern bool UpdateLayeredWindow(IntPtr h, IntPtr hdcDst, ref POINT dst, ref SIZE size, IntPtr hdcSrc, ref POINT src, int key, ref BLEND blend, int flags);
    [DllImport("user32.dll")] static extern IntPtr GetDC(IntPtr h);
    [DllImport("user32.dll")] static extern int ReleaseDC(IntPtr h, IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
    [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr obj);
    [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr obj);
    [DllImport("winmm.dll")] static extern uint timeBeginPeriod(uint ms);
    [DllImport("user32.dll")] static extern bool SetWindowPos(IntPtr h, IntPtr after, int x, int y, int cx, int cy, uint flags);
    [DllImport("user32.dll")] static extern bool PrintWindow(IntPtr h, IntPtr hdc, uint flags);
    [StructLayout(LayoutKind.Sequential)] struct RECT { public int L, T, R, B; }
    [StructLayout(LayoutKind.Sequential)] struct POINT { public int X, Y; public POINT(int x, int y) { X = x; Y = y; } }
    [StructLayout(LayoutKind.Sequential)] struct SIZE { public int W, H; public SIZE(int w, int h) { W = w; H = h; } }
    [StructLayout(LayoutKind.Sequential)] struct BLEND { public byte Op, Flags, Alpha, Format; }

    const uint EVENT_OBJECT_DESTROY = 0x8001, EVENT_OBJECT_SHOW = 0x8002, EVENT_OBJECT_HIDE = 0x8003;
    const int GWL_EXSTYLE = -20, WS_EX_LAYERED = 0x80000;
    const uint LWA_ALPHA = 2;

    // ---- estilo (contraste comprobado en contraste\verificar.ps1) ----
    static readonly Color Card   = Color.FromArgb(255, 0x14, 0x20, 0x2E);   // fondo
    static readonly Color Ink    = Color.FromArgb(255, 0xE7, 0xEE, 0xF5);   // texto   (13.6:1 sobre la tarjeta)
    static readonly Color Accent = Color.FromArgb(255, 0x4C, 0xC3, 0xE0);   // borde

    static double hz = 144;
    static bool follow;
    static Overlay overlay;
    static IntPtr currentTip = IntPtr.Zero;
    static WinEventProc cb;
    static HashSet<uint> ptPids = new HashSet<uint>();
    static long pidStamp;

    static bool IsPt(uint pid)
    {
        long now = Stopwatch.GetTimestamp();
        if (ptPids.Count == 0 || now - pidStamp > Stopwatch.Frequency * 2)
        {
            var s = new HashSet<uint>(); foreach (var p in Process.GetProcessesByName("PacketTracer")) s.Add((uint)p.Id);
            ptPids = s; pidStamp = now;
        }
        return ptPids.Contains(pid);
    }
    static string ClassOf(IntPtr h) { var sb = new StringBuilder(128); GetClassName(h, sb, 128); return sb.ToString(); }

    // ---- la tarjeta ----
    sealed class Overlay : Form
    {
        Bitmap art; Point target; int pad = 10, padY = 6, radius = 9, shadow = 14;
        public double Alpha, Rise;
        protected override bool ShowWithoutActivation { get { return true; } }
        protected override CreateParams CreateParams
        {
            get { var cp = base.CreateParams; cp.ExStyle |= 0x80000 | 0x20 | 0x80 | 0x8000000 | 0x8; return cp; }   // layered, transparent, toolwindow, noactivate, topmost
        }
        public Overlay() { FormBorderStyle = FormBorderStyle.None; ShowInTaskbar = false; StartPosition = FormStartPosition.Manual; Size = new Size(1, 1); }

        // `src`: píxeles del tooltip original; se convierte en texto claro sobre la tarjeta
        public void Prepare(Bitmap src, Point screenPos)
        {
            int inset = 3; int cw = src.Width - 2 * inset, ch = src.Height - 2 * inset;   // se descarta el marco original (y su margen interior)
            int w = cw + pad * 2, h = ch + padY * 2;
            art = new Bitmap(w + shadow * 2, h + shadow * 2, PixelFormat.Format32bppPArgb);
            using (var g = Graphics.FromImage(art))
            {
                g.SmoothingMode = SmoothingMode.AntiAlias; g.Clear(Color.Transparent);
                // sombra: capas de rectángulos redondeados con alfa decreciente
                for (int i = shadow; i >= 1; i--)
                {
                    int a = (int)(2.2 * (shadow - i + 1) * 0.55);
                    using (var p = RoundRect(new Rectangle(shadow - i, shadow - i + 3, w + i * 2, h + i * 2), radius + i))
                    using (var b = new SolidBrush(Color.FromArgb(Math.Min(a, 255) / 3, 0, 0, 0))) g.FillPath(b, p);
                }
                var card = new Rectangle(shadow, shadow, w, h);
                using (var p = RoundRect(card, radius))
                {
                    using (var b = new SolidBrush(Card)) g.FillPath(b, p);
                    using (var pen = new Pen(Color.FromArgb(150, Accent), 1.2f)) g.DrawPath(pen, p);
                }
            }
            // texto: oscuridad del original -> alfa del texto claro
            var data = src.LockBits(new Rectangle(inset, inset, cw, ch), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
            try
            {
                var buf = new byte[data.Stride * ch]; Marshal.Copy(data.Scan0, buf, 0, buf.Length);
                for (int y = 0; y < ch; y++)
                    for (int x = 0; x < cw; x++)
                    {
                        int o = y * data.Stride + x * 4; int lum = (buf[o] + buf[o + 1] + buf[o + 2]) / 3;
                        int a = Math.Max(0, Math.Min(255, (255 - lum) * 255 / 215));      // fondo claro -> transparente
                        if (a < 8) continue;
                        var c = art.GetPixel(shadow + pad + x, shadow + padY + y);
                        // mezcla (premultiplicada) del texto claro sobre la tarjeta ya pintada
                        int r = (Ink.R * a + c.R * (255 - a)) / 255, gg = (Ink.G * a + c.G * (255 - a)) / 255, bb = (Ink.B * a + c.B * (255 - a)) / 255;
                        art.SetPixel(shadow + pad + x, shadow + padY + y, Color.FromArgb(255, r, gg, bb));
                    }
            }
            finally { src.UnlockBits(data); }
            Size = art.Size;
            target = new Point(screenPos.X + inset - pad - shadow, screenPos.Y + inset - padY - shadow);
        }

        public void Draw()
        {
            if (art == null || !IsHandleCreated) return;
            double e = 1 - Math.Pow(1 - Math.Max(0, Math.Min(1, Alpha)), 3);        // ease-out
            byte a = (byte)(255 * e);
            var dst = new POINT(target.X, target.Y + (int)Math.Round((1 - e) * 6));  // sube 6 px mientras aparece
            var size = new SIZE(art.Width, art.Height); var src = new POINT(0, 0);
            var blend = new BLEND { Op = 0, Flags = 0, Alpha = a, Format = 1 };
            IntPtr scr = GetDC(IntPtr.Zero), mem = CreateCompatibleDC(scr), hb = art.GetHbitmap(Color.FromArgb(0)), old = SelectObject(mem, hb);
            UpdateLayeredWindow(Handle, scr, ref dst, ref size, mem, ref src, 0, ref blend, 2);
            SelectObject(mem, old); DeleteObject(hb); DeleteDC(mem); ReleaseDC(IntPtr.Zero, scr);
        }
        static GraphicsPath RoundRect(Rectangle r, int rad)
        {
            var p = new GraphicsPath(); int d = rad * 2;
            p.AddArc(r.X, r.Y, d, d, 180, 90); p.AddArc(r.Right - d, r.Y, d, d, 270, 90);
            p.AddArc(r.Right - d, r.Bottom - d, d, d, 0, 90); p.AddArc(r.X, r.Bottom - d, d, d, 90, 90); p.CloseFigure(); return p;
        }
    }

    // ---- animación a la tasa de la pantalla ----
    static volatile int animToken;
    static void Animate(double from, double to, double ms, Action done)
    {
        int token = ++animToken;
        var t = new Thread(() =>
        {
            var sw = Stopwatch.StartNew(); double frame = 1000.0 / hz;
            while (token == animToken)
            {
                double p = Math.Min(1.0, sw.Elapsed.TotalMilliseconds / ms);
                double v = from + (to - from) * p;
                try { overlay.BeginInvoke((Action)(() => { if (token == animToken) { overlay.Alpha = v; overlay.Draw(); } })); } catch { return; }
                if (p >= 1.0) { if (done != null) try { overlay.BeginInvoke(done); } catch { } return; }
                double wait = frame - (sw.Elapsed.TotalMilliseconds % frame);
                Thread.Sleep((int)Math.Max(1, wait - 1));
            }
        }) { IsBackground = true };
        t.Start();
    }

    static Bitmap Grab(Rectangle r)
    {
        var b = new Bitmap(r.Width, r.Height, PixelFormat.Format32bppArgb);
        using (var g = Graphics.FromImage(b)) g.CopyFromScreen(r.Location, Point.Empty, r.Size);
        return b;
    }

    // ¿la captura está vacía/uniforme? (si PrintWindow no devolvió contenido)
    static bool IsBlank(Bitmap b)
    {
        int lo = 255, hi = 0, dark = 0;
        for (int y = 2; y < b.Height - 2; y += 2) for (int x = 2; x < b.Width - 2; x += 2)
        { var c = b.GetPixel(x, y); int l = (c.R + c.G + c.B) / 3; if (l < lo) lo = l; if (l > hi) hi = l; if (l < 120) dark++; }
        return (hi - lo) < 90 || dark < 6;      // uniforme (todo negro o todo blanco) = no se pudo leer
    }
    static void ShowFor(Rectangle rect, Bitmap bmp)
    {
        if (!overlay.Visible) { overlay.Show(); }
        overlay.Prepare(bmp, rect.Location);
        overlay.Alpha = 0; overlay.Draw();
        Animate(0, 1, 140, null);
    }

    static void OnEvent(IntPtr hook, uint ev, IntPtr hwnd, int idObj, int idChild, uint thread, uint time)
    {
        if (idObj != 0 || hwnd == IntPtr.Zero) return;
        if (ev == EVENT_OBJECT_SHOW)
        {
            uint pid; GetWindowThreadProcessId(hwnd, out pid);
            if (!IsPt(pid)) return;
            string cls = ClassOf(hwnd);
            if (!(cls.StartsWith("Qt") && cls.Contains("ToolTip"))) return;
            RECT r; if (!GetWindowRect(hwnd, out r)) return;
            var rect = new Rectangle(r.L, r.T, r.R - r.L, r.B - r.T);
            if (rect.Width < 8 || rect.Height < 8 || rect.Width > 900) return;
            currentTip = hwnd;
            // 1) el original se saca de pantalla YA, antes de que se llegue a ver (Qt lo anima con su propio fundido, así que
            //    el alfa no basta); la ventana sigue existiendo y Qt la sigue pintando fuera de pantalla.
            { int ex0 = GetWindowLong(hwnd, GWL_EXSTYLE); SetWindowLong(hwnd, GWL_EXSTYLE, ex0 | WS_EX_LAYERED); SetLayeredWindowAttributes(hwnd, 0, 1, LWA_ALPHA); }   // alfa 1/255: DWM lo compone y PrintWindow lo lee
            var th = new Thread(() =>
            {
                Thread.Sleep(45);                        // dejar que Qt termine de pintar
                try
                {
                    Bitmap bmp = new Bitmap(rect.Width, rect.Height, PixelFormat.Format32bppArgb);
                    using (var g = Graphics.FromImage(bmp)) { IntPtr dc = g.GetHdc(); PrintWindow(hwnd, dc, 2); g.ReleaseHdc(dc); }   // PW_RENDERFULLCONTENT
                    SetWindowPos(hwnd, IntPtr.Zero, -32000, -32000, 0, 0, 0x0001 | 0x0004 | 0x0010);   // capturado: se saca de pantalla
                    overlay.BeginInvoke((Action)(() =>
                    {
                        if (currentTip != hwnd) return;
                        if (IsBlank(bmp)) { SetWindowPos(hwnd, IntPtr.Zero, rect.X, rect.Y, 0, 0, 0x0001 | 0x0004 | 0x0010); return; }   // no se pudo leer: se devuelve el original
                        ShowFor(rect, bmp);
                    }));
                }
                catch { }
            }) { IsBackground = true };
            th.Start();
        }        else if ((ev == EVENT_OBJECT_HIDE || ev == EVENT_OBJECT_DESTROY) && hwnd == currentTip)
        {
            currentTip = IntPtr.Zero;
            try { overlay.BeginInvoke((Action)(() => Animate(overlay.Alpha, 0, 90, () => { if (currentTip == IntPtr.Zero) overlay.Hide(); }))); } catch { }
        }
    }

    [STAThread]
    static void Main(string[] a)
    {
        int[] demo = null;
        for (int i = 0; i < a.Length; i++)
        {
            if (a[i] == "--follow") follow = true;
            else if (a[i] == "--hz") hz = double.Parse(a[++i], System.Globalization.CultureInfo.InvariantCulture);
            else if (a[i] == "--demo") { demo = new[] { int.Parse(a[i + 1]), int.Parse(a[i + 2]), int.Parse(a[i + 3]), int.Parse(a[i + 4]) }; i += 4; }
        }
        bool created;
        using (var mx = new Mutex(true, demo != null ? "Global\\TooltipsPTDemo" : "Global\\TooltipsPT", out created))
        {
            if (!created) return;
            SetProcessDPIAware(); timeBeginPeriod(1);
            Application.EnableVisualStyles();
            overlay = new Overlay();
            overlay.Show(); overlay.Hide();
            if (demo != null)
            {
                var rect = new Rectangle(demo[0], demo[1], demo[2], demo[3]);
                var st = new System.Windows.Forms.Timer { Interval = 300 }; st.Tick += (s, e) => { st.Stop(); ShowFor(rect, Grab(rect)); };
                var end = new System.Windows.Forms.Timer { Interval = 6000 }; end.Tick += (s, e) => Application.Exit();
                st.Start(); end.Start();
                Application.Run(); return;
            }
            cb = OnEvent;
            IntPtr h = SetWinEventHook(EVENT_OBJECT_DESTROY, EVENT_OBJECT_HIDE, IntPtr.Zero, cb, 0, 0, 0);   // fuera de contexto
            if (follow)
            {
                var t = new System.Windows.Forms.Timer { Interval = 5000 };
                t.Tick += (s, e) => { if (Process.GetProcessesByName("PacketTracer").Length == 0) Application.Exit(); };
                t.Start();
            }
            Application.Run();
            UnhookWinEvent(h);
        }
    }
}
