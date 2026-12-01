// Pelican.exe and "Pelican Setup.exe": two small starters in the Pelican folder, built from this one file by
// tools\pelican-launcher\build.cmd with the C# compiler that is part of Windows (.NET Framework 4).
//
//   Pelican Setup.exe  opens the guided setup (scripts\pelican-setup.ps1).
//   Pelican.exe        starts the game through the launcher (scripts\play-gta6-framegen.ps1, PLAY_FRAMEGEN.cmd's
//                      script, in a minimized window that shows its lines), or the setup first when Pelican is not
//                      built, has no game folder, or was never precompiled.
//
// Both only start PowerShell with the scripts beside them: everything they do is in those scripts, to read.
//
// "Pelican Setup.exe" on its own (the release download, outside a Pelican folder) installs Pelican first: it asks
// for a folder, downloads Pelican's main branch from GitHub (github.com/lameloball2813-ui/pelican), unpacks it there,
// puts Pelican and Pelican Setup on the desktop, and opens the setup from that folder.
using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.IO.Compression;
using System.Net;
using System.Windows.Forms;

static class PelicanLauncher
{
    const string Zip = "https://github.com/lameloball2813-ui/pelican/archive/refs/heads/main.zip";

    [STAThread]
    static int Main(string[] args)
    {
        string repo = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
        string setup = Path.Combine(repo, @"scripts\pelican-setup.ps1");
        string play = Path.Combine(repo, @"scripts\play-gta6-framegen.ps1");
        if (!File.Exists(setup) || !File.Exists(play))
        {
#if SETUP
            // (Tests: --install-to <folder> installs there without the window and without starting the setup.)
            if (args.Length == 2 && args[0] == "--install-to")
            {
                ServicePointManager.SecurityProtocol |= (SecurityProtocolType)3072;
                string zipFile = Path.Combine(Path.GetTempPath(), "pelican-main.zip");
                using (var w = new WebClient()) { w.Headers.Add("User-Agent", "Pelican-Setup"); w.DownloadFile(Zip, zipFile); }
                Unpack(zipFile, args[1]);
                return File.Exists(Path.Combine(args[1], @"scripts\pelican-setup.ps1")) ? 0 : 2;
            }
            string installed = Install();
            if (installed == null) return 1;
            return RunSetup(Path.Combine(installed, @"scripts\pelican-setup.ps1"));
#else
            MessageBox.Show("Put this program in the Pelican folder (the one with the scripts folder in it), or run Pelican Setup.exe to install Pelican.",
                "Pelican", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
#endif
        }
#if SETUP
        return RunSetup(setup);
#else
        if (!Ready(repo))
        {
            return RunSetup(setup);
        }
        return Run(play, "-Mode 1", false);
#endif
    }

    // Built, a game folder chosen, and precompiled once (what the setup saves in pelican-setup.json).
    static bool Ready(string repo)
    {
        if (!File.Exists(Path.Combine(repo, @"target\release\victory.exe"))) return false;
        string gameTxt = Path.Combine(repo, "game_dir.txt");
        if (!File.Exists(gameTxt)) return false;
        string home = Environment.GetEnvironmentVariable("VICTORY_HOME");
        if (string.IsNullOrEmpty(home))
            home = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "victory");
        string state = Path.Combine(home, "pelican-setup.json");
        if (!File.Exists(state)) return false;
        string text = File.ReadAllText(state);
        return text.Replace(" ", "").Contains("\"Precompiled\":true");
    }

#if SETUP
    // Asks for a folder, downloads and unpacks Pelican there, puts the shortcuts on the desktop. The folder, or null.
    static string Install()
    {
        string folder = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.UserProfile), "Pelican");
        var ask = new Form
        {
            Text = "Install Pelican", Width = 560, Height = 250, FormBorderStyle = FormBorderStyle.FixedDialog,
            StartPosition = FormStartPosition.CenterScreen, MaximizeBox = false, MinimizeBox = false,
            BackColor = Color.FromArgb(14, 17, 23), ForeColor = Color.FromArgb(237, 239, 243), Font = new Font("Segoe UI", 10f)
        };
        var title = new Label { Text = "PELICAN", Left = 24, Top = 16, Width = 500, Height = 40, Font = new Font("Segoe UI", 20f, FontStyle.Bold), ForeColor = Color.FromArgb(255, 140, 110) };
        var text = new Label { Text = "Pelican will be downloaded from GitHub (about 5 MB) into this folder. It needs about 40 GB free there later (build and shader cache).", Left = 26, Top = 62, Width = 500, Height = 42, ForeColor = Color.FromArgb(154, 163, 178) };
        var path = new TextBox { Text = folder, Left = 26, Top = 112, Width = 390, BackColor = Color.FromArgb(21, 26, 34), ForeColor = Color.White, BorderStyle = BorderStyle.FixedSingle };
        var browse = new Button { Text = "Change...", Left = 424, Top = 110, Width = 96, FlatStyle = FlatStyle.Flat };
        var progress = new ProgressBar { Left = 26, Top = 148, Width = 494, Height = 10, Visible = false };
        var ok = new Button { Text = "Install", Left = 424, Top = 168, Width = 96, Height = 32, FlatStyle = FlatStyle.Flat, BackColor = Color.FromArgb(255, 140, 110), ForeColor = Color.FromArgb(26, 15, 20) };
        var cancel = new Button { Text = "Cancel", Left = 318, Top = 168, Width = 96, Height = 32, FlatStyle = FlatStyle.Flat, DialogResult = DialogResult.Cancel };
        browse.Click += (s, e) =>
        {
            using (var d = new FolderBrowserDialog { Description = "Where Pelican goes (a Pelican folder is made inside)" })
                if (d.ShowDialog() == DialogResult.OK) path.Text = Path.Combine(d.SelectedPath, "Pelican");
        };
        string result = null;
        ok.Click += (s, e) =>
        {
            string dest = path.Text.Trim();
            if (dest.Length == 0) return;
            ok.Enabled = false; cancel.Enabled = false; browse.Enabled = false; path.Enabled = false; progress.Visible = true;
            text.Text = "Downloading Pelican...";
            ServicePointManager.SecurityProtocol |= (SecurityProtocolType)3072;   // TLS 1.2
            string zip = Path.Combine(Path.GetTempPath(), "pelican-main.zip");
            var web = new WebClient();
            web.Headers.Add("User-Agent", "Pelican-Setup");
            web.DownloadProgressChanged += (s2, e2) =>
            {
                if (e2.TotalBytesToReceive > 0) progress.Value = Math.Min(100, e2.ProgressPercentage);
                text.Text = string.Format("Downloading Pelican... {0:N1} MB", e2.BytesReceived / 1048576.0);
            };
            web.DownloadFileCompleted += (s2, e2) =>
            {
                try
                {
                    if (e2.Error != null) throw e2.Error;
                    text.Text = "Unpacking...";
                    Unpack(zip, dest);
                    Shortcut(dest, "Pelican");
                    Shortcut(dest, "Pelican Setup");
                    result = dest;
                    ask.Close();
                }
                catch (Exception ex)
                {
                    text.Text = "The download did not finish: " + ex.Message;
                    ok.Enabled = true; cancel.Enabled = true; browse.Enabled = true; path.Enabled = true; progress.Visible = false;
                }
            };
            web.DownloadFileAsync(new Uri(Zip), zip);
        };
        ask.Controls.AddRange(new Control[] { title, text, path, browse, progress, ok, cancel });
        ask.CancelButton = cancel;
        ask.ShowDialog();
        return result;
    }

    // The downloaded ZIP's files (under its one top folder) into dest; the ZIP and the unpacked copy are removed.
    static void Unpack(string zip, string dest)
    {
        string unpack = Path.Combine(Path.GetTempPath(), "pelican-main");
        if (Directory.Exists(unpack)) Directory.Delete(unpack, true);
        ZipFile.ExtractToDirectory(zip, unpack);
        string top = Directory.GetDirectories(unpack)[0];
        Directory.CreateDirectory(dest);
        foreach (string file in Directory.GetFiles(top, "*", SearchOption.AllDirectories))
        {
            string target = Path.Combine(dest, file.Substring(top.Length + 1));
            Directory.CreateDirectory(Path.GetDirectoryName(target));
            File.Copy(file, target, true);
        }
        Directory.Delete(unpack, true);
        File.Delete(zip);
    }

    // A desktop shortcut to <folder>\<name>.exe (through Windows Script Host, part of Windows).
    static void Shortcut(string folder, string name)
    {
        try
        {
            Type shellType = Type.GetTypeFromProgID("WScript.Shell");
            dynamic shell = Activator.CreateInstance(shellType);
            string desktop = Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory);
            dynamic link = shell.CreateShortcut(Path.Combine(desktop, name + ".lnk"));
            link.TargetPath = Path.Combine(folder, name + ".exe");
            link.WorkingDirectory = folder;
            link.Save();
        }
        catch { }
    }
#endif

    // The setup runs in PowerShell's global scope (its buttons' handlers are closures, which see that scope).
    static int RunSetup(string script)
    {
        var psi = new ProcessStartInfo("powershell.exe",
            "-NoProfile -STA -ExecutionPolicy Bypass -Command \". '" + script.Replace("'", "''") + "'\"");
        psi.WorkingDirectory = Path.GetDirectoryName(Path.GetDirectoryName(script));
        psi.UseShellExecute = false;
        psi.CreateNoWindow = true;
        try { Process.Start(psi); return 0; }
        catch (Exception e)
        {
            MessageBox.Show("Windows PowerShell could not be started: " + e.Message, "Pelican",
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }

    static int Run(string script, string arguments, bool hidden)
    {
        var psi = new ProcessStartInfo("powershell.exe",
            "-NoProfile -STA -ExecutionPolicy Bypass -File \"" + script + "\" " + arguments);
        psi.WorkingDirectory = Path.GetDirectoryName(Path.GetDirectoryName(script));
        if (hidden)
        {
            psi.UseShellExecute = false;
            psi.CreateNoWindow = true;
        }
        else
        {
            psi.UseShellExecute = true;
            psi.WindowStyle = ProcessWindowStyle.Minimized;
        }
        try
        {
            Process.Start(psi);
            return 0;
        }
        catch (Exception e)
        {
            MessageBox.Show("Windows PowerShell could not be started: " + e.Message, "Pelican",
                MessageBoxButtons.OK, MessageBoxIcon.Error);
            return 1;
        }
    }
}
