// Pelican.exe and "Pelican Setup.exe": two small starters in the Pelican folder, built from this one file by
// tools\pelican-launcher\build.cmd with the C# compiler that is part of Windows (.NET Framework 4).
//
//   Pelican Setup.exe  opens the guided setup (scripts\pelican-setup.ps1).
//   Pelican.exe        starts the game through the launcher (scripts\play-gta6-framegen.ps1, PLAY_FRAMEGEN.cmd's
//                      script, in a minimized window that shows its lines), or the setup first when Pelican is not
//                      built, has no game folder, or was never precompiled.
//
// Both only start PowerShell with the scripts beside them: everything they do is in those scripts, to read.
using System;
using System.Diagnostics;
using System.IO;
using System.Windows.Forms;

static class PelicanLauncher
{
    [STAThread]
    static int Main(string[] args)
    {
        string repo = AppDomain.CurrentDomain.BaseDirectory.TrimEnd('\\');
        string setup = Path.Combine(repo, @"scripts\pelican-setup.ps1");
        string play = Path.Combine(repo, @"scripts\play-gta6-framegen.ps1");
        if (!File.Exists(setup) || !File.Exists(play))
        {
            MessageBox.Show("Put this program in the Pelican folder (the one with the scripts folder in it).",
                "Pelican", MessageBoxButtons.OK, MessageBoxIcon.Warning);
            return 1;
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
