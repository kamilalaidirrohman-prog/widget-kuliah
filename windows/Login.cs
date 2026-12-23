using System;
using System.Drawing;
using System.Linq;
using System.Runtime.InteropServices;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Windows.Forms;
using Microsoft.Web.WebView2.Core;
using Microsoft.Web.WebView2.WinForms;

namespace WidgetKuliah
{
    // Jendela login: halaman SIX atau Edunex, lalu Microsoft, yang asli. Widget nggak lihat password,
    // cuma ngambil kunci sesinya setelah lu berhasil masuk. Profilnya InPrivate, dibuang pas jendela ditutup. Kembarannya login.swift.
    sealed class Login
    {
        public Form Jendela { get; private set; }
        public WebView2 Web { get; private set; }
        public Func<string, Task> Berhasil;
        readonly bool edunex;
        readonly string nama, awal, asal;
        readonly Func<CoreWebView2Environment> mesin;
        bool ngecek;

        public Login(bool edunex, Func<CoreWebView2Environment> mesin)
        {
            this.edunex = edunex; this.mesin = mesin;
            nama = edunex ? "Login Edunex" : "Login ITB";
            awal = edunex ? Edunex.Sso : Six.Asal + "/login/MS365";
            asal = (edunex ? Edunex.Api : Six.Asal) + "/";
        }

        public async void Buka()
        {
            if (Jendela != null) { Jendela.Activate(); return; }
            var e = mesin(); if (e == null) return;   // halaman widgetnya belum siap
            var j = new Form { Text = nama, StartPosition = FormStartPosition.CenterScreen, AutoScaleMode = AutoScaleMode.None, Icon = Program.Ikon };
            var w = new WebView2 { Dock = DockStyle.Fill };
            j.Controls.Add(w);
            var k = j.DeviceDpi / 96.0;
            j.ClientSize = new Size((int)(500 * k), (int)Math.Min(700 * k, Screen.PrimaryScreen.WorkingArea.Height - 60 * k));
            j.MinimumSize = new Size((int)(380 * k), (int)(420 * k));
            Jendela = j; Web = w;
            var jam = new Timer { Interval = 500 };
            jam.Tick += async (_, __) => await Cek(w);
            j.FormClosed += (_, __) => { jam.Dispose(); Web = null; Jendela = null; w.Dispose(); j.Dispose(); };
            j.Show(); j.Activate();
            try
            {
                var o = e.CreateCoreWebView2ControllerOptions();
                o.ProfileName = edunex ? "login-edunex" : "login-six"; o.IsInPrivateModeEnabled = true;
                await w.EnsureCoreWebView2Async(e, o);
                if (Web != w) return;
                Siapin(w, j);
                w.CoreWebView2.Navigate(awal);
                jam.Start();
            }
            catch (Exception x) when (Hilang(x)) { }
        }

        void Siapin(WebView2 w, Form j)
        {
            var c = w.CoreWebView2;
            c.Settings.IsPasswordAutosaveEnabled = false; c.Settings.IsGeneralAutofillEnabled = false; c.Settings.AreDevToolsEnabled = false; c.Settings.IsStatusBarEnabled = false;
            c.NavigationStarting += (_, e) => { if (!(e.Uri.StartsWith("https://") || e.Uri.StartsWith(asal) || e.Uri.StartsWith("data:") || e.Uri == "about:blank")) e.Cancel = true; };
            c.NewWindowRequested += (_, e) => { e.Handled = true; if (e.Uri.StartsWith("https://")) c.Navigate(e.Uri); };
            c.DownloadStarting += (_, e) => e.Cancel = true;
            // Alamat yang lagi kebuka selalu kelihatan di judul jendela.
            c.SourceChanged += (_, __) => j.Text = nama + ", " + (Uri.TryCreate(c.Source, UriKind.Absolute, out var u) ? u.Host : "");
            c.NavigationCompleted += (_, e) =>
            {
                if (e.IsSuccess) return;
                // SIX nolak alamat langsungnya: pakai halaman login biasa, tombolnya ada di situ.
                if (e.HttpStatusCode >= 400) { if (c.Source.StartsWith(Six.Asal + "/login/MS365")) c.Navigate(Six.Asal + "/login"); return; }
                if (e.WebErrorStatus == CoreWebView2WebErrorStatus.OperationCanceled || e.WebErrorStatus == CoreWebView2WebErrorStatus.ConnectionAborted) return;
                c.NavigateToString("<body style='font:15px Segoe UI;padding:40px'><p>" + (edunex ? "Edunex tidak merespons. Tutup jendela ini, lalu coba lagi nanti." : "Tidak dapat terhubung. Periksa sambungan internet kamu, tutup jendela ini, lalu coba lagi.") + "</p></body>");
            };
        }

        /// Jendelanya keburu ditutup pas lagi nunggu jawaban WebView2.
        static bool Hilang(Exception e) => e is ObjectDisposedException || e is InvalidOperationException || e is COMException || e is OperationCanceledException;

        async Task Cek(WebView2 w)
        {
            if (ngecek || Web != w) return;
            ngecek = true;
            string kunci = null;
            try { kunci = edunex ? await Token(w) : await Kuki(w); }
            catch (Exception e) when (Hilang(e)) { }
            finally { ngecek = false; }
            if (kunci == null || Web != w) return;
            Jendela.Close();
            await Berhasil(kunci);
        }

        // website Edunex nyimpen sesinya sendiri setelah lu masuk: yang diambil cuma accessToken
        static async Task<string> Token(WebView2 w)
        {
            if (!w.CoreWebView2.Source.StartsWith(Edunex.Web + "/")) return null;
            var s = Json.Baca<string>(await w.CoreWebView2.ExecuteScriptAsync("localStorage.getItem('auth')"));
            if (s == null) return null;
            string t;
            try { t = (Json.Bebas(s) as System.Collections.Generic.Dictionary<string, object>).Ambil("accessToken") as string; } catch (ArgumentException) { return null; }
            return t != null && Regex.IsMatch(t, @"^[\w-]+\.[\w-]+\.[\w-]+$") ? t : null;
        }

        static async Task<string> Kuki(WebView2 w)
        {
            var c = w.CoreWebView2;
            if (!c.Source.StartsWith(Six.Asal + "/")) return null;
            var jalur = new Uri(c.Source).AbsolutePath;
            if (new[] { "/login", "/logout", "/pub" }.Any(jalur.StartsWith)) return null;
            if (await c.ExecuteScriptAsync("!!document.querySelector('a[href^=\"/logout\"]')") != "true") return null;
            var k = (await c.CookieManager.GetCookiesAsync(Six.Asal + "/")).FirstOrDefault(x => x.Name == "khongguan");
            return k != null && Regex.IsMatch(k.Value, @"^[\w%+/=.-]+$") ? "khongguan=" + k.Value : null;
        }
    }
}
