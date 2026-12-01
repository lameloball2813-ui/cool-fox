# Pelican Setup: a window that walks through getting Pelican ready, one step at a time.
#   1. System check     what this PC has, and what is missing (Rust, the C++ build tools, Smart App Control)
#   2. Install           builds Pelican (cargo build), its output shown as it goes
#   3. Game folder       where your own dump of the game is (game_dir.txt, which the launcher reads)
#   4. Before you play   the steps only you can do (each explained, with the command to copy)
#   5. Requirements      minimum and recommended PCs, from measurements on a Ryzen 5 5600X / RTX 5060 Ti / 16 GB
#   6. Precompile        every shader and pipeline made ahead (the launcher's own preload, with the same switches,
#                        so the game finds them), with a progress bar, the time it took and an estimate of what is left
#   7. Done              Play starts the game through the launcher (PLAY_FRAMEGEN.cmd)
# Started by Pelican-Setup.cmd. Windows PowerShell 5.1, nothing to install: WPF is part of Windows.
param()
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase, System.Windows.Forms

$repo = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path
$exe = Join-Path $repo 'target\release\victory.exe'
$home_ = if ($env:VICTORY_HOME) { $env:VICTORY_HOME } else { Join-Path $env:LOCALAPPDATA 'victory' }
$stateFile = Join-Path $home_ 'pelican-setup.json'
New-Item -ItemType Directory -Force $home_ | Out-Null

# ---------------------------------------------------------------------------------------------------------------
# The window
# ---------------------------------------------------------------------------------------------------------------
[xml]$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="Pelican Setup" Width="980" Height="680" MinWidth="860" MinHeight="600"
        WindowStartupLocation="CenterScreen" Background="#101418" Foreground="#E8ECF0" FontFamily="Segoe UI">
  <Window.Resources>
    <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/></Style>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Background" Value="#2A3340"/><Setter Property="Foreground" Value="#E8ECF0"/>
      <Setter Property="BorderBrush" Value="#3A4656"/><Setter Property="Padding" Value="16,7"/>
      <Setter Property="Margin" Value="0,0,8,0"/><Setter Property="FontSize" Value="13"/><Setter Property="Cursor" Value="Hand"/>
    </Style>
    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Background" Value="#F2A33A"/><Setter Property="Foreground" Value="#14110C"/>
      <Setter Property="BorderBrush" Value="#F2A33A"/><Setter Property="FontWeight" Value="SemiBold"/>
    </Style>
  </Window.Resources>
  <Grid>
    <Grid.ColumnDefinitions><ColumnDefinition Width="240"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
    <Border Grid.Column="0" Background="#0B0E11">
      <StackPanel Margin="22,26,16,16">
        <TextBlock Text="PELICAN" FontSize="28" FontWeight="Bold" Foreground="#F2A33A"/>
        <TextBlock Text="Grand Theft Auto VI on PC" FontSize="12" Foreground="#8A96A3" Margin="0,2,0,26"/>
        <StackPanel x:Name="Steps"/>
      </StackPanel>
    </Border>
    <Grid Grid.Column="1" Margin="34,28,30,22">
      <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
      <StackPanel Grid.Row="0">
        <TextBlock x:Name="Title" FontSize="24" FontWeight="SemiBold"/>
        <TextBlock x:Name="Subtitle" FontSize="13" Foreground="#9AA6B2" Margin="0,6,0,16"/>
      </StackPanel>
      <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto">
        <StackPanel x:Name="Body"/>
      </ScrollViewer>
      <DockPanel Grid.Row="2" Margin="0,16,0,0" LastChildFill="False">
        <Button x:Name="Back" Content="Back" Style="{StaticResource Btn}" DockPanel.Dock="Left"/>
        <Button x:Name="Next" Content="Next" Style="{StaticResource Primary}" DockPanel.Dock="Right" Margin="0"/>
      </DockPanel>
    </Grid>
  </Grid>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
$ui = @{}
foreach ($n in 'Steps', 'Title', 'Subtitle', 'Body', 'Back', 'Next') { $ui[$n] = $win.FindName($n) }

$brush = { param($hex) [Windows.Media.BrushConverter]::new().ConvertFromString($hex) }
$green = & $brush '#5BD08A'; $amber = & $brush '#F2C14E'; $red = & $brush '#F0686B'; $dim = & $brush '#8A96A3'

function New-Text([string]$Text, [double]$Size = 13, $Color = $null, [string]$Weight = 'Normal', [string]$Margin = '0,0,0,8') {
    $t = [Windows.Controls.TextBlock]::new()
    $t.Text = $Text; $t.FontSize = $Size; $t.Margin = $Margin; $t.FontWeight = $Weight; $t.TextWrapping = 'Wrap'
    if ($Color) { $t.Foreground = $Color }
    $t
}
function New-Button([string]$Text, [scriptblock]$OnClick, [bool]$Primary = $false) {
    $b = [Windows.Controls.Button]::new()
    $b.Content = $Text
    $b.Style = $win.FindResource($(if ($Primary) { 'Primary' } else { 'Btn' }))
    $b.Add_Click($OnClick)
    $b
}
function New-Row([object[]]$Items, [string]$Margin = '0,4,0,12') {
    $p = [Windows.Controls.WrapPanel]::new(); $p.Margin = $Margin
    foreach ($i in $Items) { [void]$p.Children.Add($i) }
    $p
}
function New-Card([string]$Heading, [string]$Text, [string]$Command = '', [object[]]$Buttons = @()) {
    $b = [Windows.Controls.Border]::new()
    $b.Background = & $brush '#161C22'; $b.BorderBrush = & $brush '#263039'; $b.BorderThickness = '1'
    $b.CornerRadius = '6'; $b.Padding = '16,12'; $b.Margin = '0,0,0,10'
    $s = [Windows.Controls.StackPanel]::new()
    [void]$s.Children.Add((New-Text $Heading 15 $null 'SemiBold' '0,0,0,4'))
    [void]$s.Children.Add((New-Text $Text 13 $dim))
    if ($Command) {
        $box = [Windows.Controls.TextBox]::new()
        $box.Text = $Command; $box.IsReadOnly = $true; $box.FontFamily = 'Consolas'; $box.FontSize = 12
        $box.Background = & $brush '#0B0E11'; $box.Foreground = & $brush '#CFE3FF'; $box.BorderThickness = '0'
        $box.Padding = '8,6'; $box.TextWrapping = 'Wrap'; $box.Margin = '0,2,0,6'
        [void]$s.Children.Add($box)
        $copy = New-Button 'Copy command' { [Windows.Clipboard]::SetText($Command) }.GetNewClosure()
        $Buttons = @($copy) + $Buttons
    }
    if ($Buttons.Count) { [void]$s.Children.Add((New-Row $Buttons '0,2,0,0')) }
    $b.Child = $s
    $b
}

# ---------------------------------------------------------------------------------------------------------------
# What this PC has
# ---------------------------------------------------------------------------------------------------------------
function Get-Machine {
    $m = @{}
    $os = Get-CimInstance Win32_OperatingSystem
    $m.Os = "$($os.Caption) (build $($os.BuildNumber))"; $m.Build = [int]$os.BuildNumber
    $cpu = Get-CimInstance Win32_Processor | Select-Object -First 1
    $m.Cpu = $cpu.Name.Trim(); $m.Cores = [int]$cpu.NumberOfCores; $m.Threads = [int]$cpu.NumberOfLogicalProcessors
    $m.RamGb = [math]::Round((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
    $m.Gpu = ''; $m.VramGb = 0
    # The card's own memory: the driver's 64-bit value (Win32_VideoController stops at 4 GB).
    $class = 'HKLM:\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
    Get-ChildItem $class -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -match '^\d{4}$' } | ForEach-Object {
        $p = Get-ItemProperty $_.PSPath -ErrorAction SilentlyContinue
        $mem = $p.'HardwareInformation.qwMemorySize'
        if ($mem -and [uint64]$mem / 1GB -gt $m.VramGb) { $m.VramGb = [math]::Round([uint64]$mem / 1GB); $m.Gpu = $p.DriverDesc }
    }
    if (-not $m.Gpu) { $m.Gpu = (Get-CimInstance Win32_VideoController | Select-Object -First 1).Name }
    $m.Nvidia = $m.Gpu -match 'NVIDIA'
    $m.Rtx = $m.Gpu -match 'RTX'
    $drive = Get-PSDrive ($repo.Substring(0, 1)) -ErrorAction SilentlyContinue
    $m.FreeGb = if ($drive) { [math]::Round($drive.Free / 1GB) } else { 0 }
    $m.Sac = try { (Get-MpComputerStatus -ErrorAction Stop).SmartAppControlState } catch { 'Unknown' }
    $m.Cargo = [bool](Get-Command cargo -ErrorAction SilentlyContinue)
    if (-not $m.Cargo) { $m.Cargo = Test-Path (Join-Path $env:USERPROFILE '.cargo\bin\cargo.exe') }
    $vswhere = Join-Path ${env:ProgramFiles(x86)} 'Microsoft Visual Studio\Installer\vswhere.exe'
    $m.Msvc = (Test-Path $vswhere) -and [bool](& $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath 2>$null)
    $m.Built = Test-Path $exe
    $m
}

# ---------------------------------------------------------------------------------------------------------------
# Long jobs: a process whose output goes to a file, read as it grows (the window stays responsive)
# ---------------------------------------------------------------------------------------------------------------
$job = @{ Proc = $null; File = ''; Pos = 0; OnLine = $null; OnExit = $null; Timer = $null }
function Start-Job2([string]$CommandLine, [hashtable]$Env, [scriptblock]$OnLine, [scriptblock]$OnExit) {
    $job.File = Join-Path $env:TEMP ("pelican-setup-{0}.log" -f [guid]::NewGuid().ToString('N').Substring(0, 8))
    Set-Content -LiteralPath $job.File -Value '' -Encoding utf8
    $psi = [Diagnostics.ProcessStartInfo]::new('cmd.exe', ('/d /s /c "{0} > "{1}" 2>&1"' -f $CommandLine, $job.File))
    $psi.UseShellExecute = $false; $psi.CreateNoWindow = $true; $psi.WorkingDirectory = $repo
    foreach ($k in $Env.Keys) { $psi.EnvironmentVariables[$k] = $Env[$k] }
    $job.Pos = 0; $job.OnLine = $OnLine; $job.OnExit = $OnExit
    $job.Proc = [Diagnostics.Process]::Start($psi)
    if (-not $job.Timer) {
        $job.Timer = [Windows.Threading.DispatcherTimer]::new()
        $job.Timer.Interval = [TimeSpan]::FromMilliseconds(400)
        $job.Timer.Add_Tick({ Read-Job })
    }
    $job.Timer.Start()
}
function Read-Job {
    if (-not $job.File) { return }
    try {
        $fs = [IO.FileStream]::new($job.File, 'Open', 'Read', 'ReadWrite')
        try {
            [void]$fs.Seek($job.Pos, 'Begin')
            $sr = [IO.StreamReader]::new($fs)
            $text = $sr.ReadToEnd(); $job.Pos = $fs.Position
        } finally { $fs.Dispose() }
    } catch { return }
    if ($text) { foreach ($l in ($text -split "`r?`n")) { if ($l.Trim()) { & $job.OnLine $l } } }
    if ($job.Proc -and $job.Proc.HasExited) {
        $job.Timer.Stop()
        $code = $job.Proc.ExitCode; $job.Proc = $null
        & $job.OnExit $code
    }
}
function Stop-Job2 {
    if ($job.Proc -and -not $job.Proc.HasExited) {
        & taskkill.exe /T /F /PID $job.Proc.Id 2>$null | Out-Null
    }
}

# ---------------------------------------------------------------------------------------------------------------
# Saved progress
# ---------------------------------------------------------------------------------------------------------------
$state = @{ Built = $false; GameDir = ''; Precompiled = $false }
if (Test-Path $stateFile) {
    try { $saved = Get-Content $stateFile -Raw | ConvertFrom-Json; foreach ($p in $saved.PSObject.Properties) { $state[$p.Name] = $p.Value } } catch { }
}
$gameTxt = Join-Path $repo 'game_dir.txt'
if (-not $state.GameDir -and (Test-Path $gameTxt)) { $state.GameDir = (Get-Content $gameTxt -TotalCount 1).Trim() }
function Save-State { $state | ConvertTo-Json | Set-Content -LiteralPath $stateFile -Encoding utf8 }

# ---------------------------------------------------------------------------------------------------------------
# The pages
# ---------------------------------------------------------------------------------------------------------------
$pages = @(
    @{ Name = 'System check'; Title = 'Welcome to Pelican'; Sub = 'First, a look at this PC: what it has, and what Pelican still needs.' },
    @{ Name = 'Install'; Title = 'Install Pelican'; Sub = 'Pelican is built from its source on this PC (a few minutes the first time), then NVIDIA''s DLSS files are fetched for you.' },
    @{ Name = 'Game folder'; Title = 'Point Pelican to your game'; Sub = 'The folder of your own dump of the game: the one with game_scarlett_master.exe in it.' },
    @{ Name = 'Before you play'; Title = 'Steps only you can do'; Sub = 'Optional, but each one helps on PCs like the one Pelican was tuned on. Each needs you (most need an administrator window), so Pelican never does them itself.' },
    @{ Name = 'Requirements'; Title = 'What your PC needs'; Sub = 'From measurements on a Ryzen 5 5600X, RTX 5060 Ti 16 GB and 16 GB of RAM (native frames, before frame generation).' },
    @{ Name = 'Precompile'; Title = 'Precompile everything'; Sub = 'Every shader and pipeline made now, so the game does not stop to make them while you play.' },
    @{ Name = 'Done'; Title = 'Setup is finished'; Sub = 'Pelican is ready.' }
)
$current = 0
$stepLabels = @()
foreach ($i in 0..($pages.Count - 1)) {
    $t = New-Text ("{0}   {1}" -f ($i + 1), $pages[$i].Name) 14 $dim 'Normal' '0,0,0,12'
    [void]$ui.Steps.Children.Add($t); $stepLabels += $t
}

$precompile = @{ Running = $false; Began = $null; Step = 0; Done = 0; Total = 0; Bar = $null; Status = $null; Times = $null; Log = $null; Button = $null }

function Show-Page([int]$i) {
    Stop-Job2
    $script:current = $i
    $p = $pages[$i]
    $ui.Title.Text = $p.Title; $ui.Subtitle.Text = $p.Sub
    $ui.Body.Children.Clear()
    for ($k = 0; $k -lt $stepLabels.Count; $k++) {
        $stepLabels[$k].Foreground = if ($k -eq $i) { & $brush '#F2A33A' } elseif ($k -lt $i) { $green } else { $dim }
        $stepLabels[$k].FontWeight = if ($k -eq $i) { 'SemiBold' } else { 'Normal' }
    }
    $ui.Back.IsEnabled = $i -gt 0
    $ui.Next.Content = if ($i -eq $pages.Count - 1) { 'Close' } else { 'Next' }
    $ui.Next.IsEnabled = $true
    & ("Page$i")
}

function Page0 {
    $m = Get-Machine; $script:machine = $m
    $line = { param($ok, $label, $value, $hint)
        $g = [Windows.Controls.Grid]::new(); $g.Margin = '0,0,0,8'
        foreach ($w in 26, 170, 1) { $c = [Windows.Controls.ColumnDefinition]::new(); $c.Width = if ($w -eq 1) { [Windows.GridLength]::new(1, 'Star') } else { [Windows.GridLength]::new($w) }; $g.ColumnDefinitions.Add($c) }
        $mark = New-Text $(if ($ok -eq $true) { [char]0x2714 } elseif ($ok -eq $false) { [char]0x2716 } else { '!' }) 14 $(if ($ok -eq $true) { $green } elseif ($ok -eq $false) { $red } else { $amber }) 'Bold' '0'
        $l = New-Text $label 13 $dim 'Normal' '0'; [Windows.Controls.Grid]::SetColumn($l, 1)
        $v = New-Text $(if ($hint) { "$value  -  $hint" } else { $value }) 13 $null 'Normal' '0'; [Windows.Controls.Grid]::SetColumn($v, 2)
        [void]$g.Children.Add($mark); [void]$g.Children.Add($l); [void]$g.Children.Add($v)
        [void]$ui.Body.Children.Add($g)
    }
    & $line $true 'Windows' $m.Os ''
    & $line $(if ($m.Cores -ge 8) { $true } elseif ($m.Cores -ge 6) { 'warn' } else { $false }) 'Processor' "$($m.Cpu) ($($m.Cores) cores, $($m.Threads) threads)" $(if ($m.Cores -lt 8) { 'the processor sets the frame rate: 8 cores or more do better' } else { '' })
    & $line $(if ($m.RamGb -ge 32) { $true } elseif ($m.RamGb -ge 16) { 'warn' } else { $false }) 'Memory' "$($m.RamGb) GB" $(if ($m.RamGb -lt 32) { 'the game commits 20-23 GB: with less, Windows pages and cutscenes stutter' } else { '' })
    & $line $(if ($m.Rtx -and $m.VramGb -ge 12) { $true } elseif ($m.VramGb -ge 8) { 'warn' } else { $false }) 'Graphics card' "$($m.Gpu) ($($m.VramGb) GB)" $(if (-not $m.Nvidia) { 'Pelican is tuned for NVIDIA RTX cards' } elseif (-not $m.Rtx) { 'no DLSS without an RTX card' } else { '' })
    & $line $(if ($m.FreeGb -ge 30) { $true } elseif ($m.FreeGb -ge 15) { 'warn' } else { $false }) 'Free disk space' "$($m.FreeGb) GB" 'the shader cache takes 5-10 GB, the build about 5 GB'
    & $line $(if ($m.Sac -eq 'Off') { $true } elseif ($m.Sac -eq 'Unknown') { 'warn' } else { $false }) 'Smart App Control' $m.Sac $(if ($m.Sac -ne 'Off') { 'it blocks programs built on this PC, Pelican too: see Before you play' } else { '' })
    & $line $m.Cargo 'Rust' $(if ($m.Cargo) { 'installed' } else { 'not found' }) $(if (-not $m.Cargo) { 'needed to build Pelican: rustup.rs' } else { '' })
    & $line $m.Msvc 'C++ build tools' $(if ($m.Msvc) { 'installed' } else { 'not found' }) $(if (-not $m.Msvc) { 'Visual Studio Build Tools with "Desktop development with C++"' } else { '' })
    if (-not $m.Cargo -or -not $m.Msvc) {
        [void]$ui.Body.Children.Add((New-Text 'To build Pelican, install what is missing, then start this setup again:' 13 $amber 'SemiBold' '0,12,0,6'))
        $btns = @()
        if (-not $m.Cargo) { $btns += New-Button 'Get Rust (rustup.rs)' { Start-Process 'https://rustup.rs' } }
        if (-not $m.Msvc) { $btns += New-Button 'Get the C++ Build Tools' { Start-Process 'https://visualstudio.microsoft.com/visual-cpp-build-tools/' } }
        [void]$ui.Body.Children.Add((New-Row $btns))
    }
}

function Page1 {
    $m = if ($script:machine) { $script:machine } else { Get-Machine }
    $status = New-Text $(if (Test-Path $exe) { "Pelican is built: $exe" } else { 'Pelican is not built yet.' }) 14 $(if (Test-Path $exe) { $green } else { $amber }) 'SemiBold'
    [void]$ui.Body.Children.Add($status)
    $bar = [Windows.Controls.ProgressBar]::new(); $bar.Height = 8; $bar.Margin = '0,4,0,10'; $bar.Visibility = 'Collapsed'; $bar.IsIndeterminate = $true
    [void]$ui.Body.Children.Add($bar)
    $log = [Windows.Controls.TextBox]::new(); $log.Height = 300; $log.IsReadOnly = $true; $log.FontFamily = 'Consolas'; $log.FontSize = 11
    $log.Background = & $brush '#0B0E11'; $log.Foreground = & $brush '#9FB3C8'; $log.BorderThickness = '0'; $log.VerticalScrollBarVisibility = 'Auto'
    $log.Visibility = 'Collapsed'
    $go = New-Button $(if (Test-Path $exe) { 'Build again (after an update)' } else { 'Build Pelican' }) {
        if (-not $m.Cargo) { [Windows.MessageBox]::Show('Rust is not installed (see System check).', 'Pelican'); return }
        $go.IsEnabled = $false; $bar.Visibility = 'Visible'; $log.Visibility = 'Visible'; $log.Clear(); $ui.Next.IsEnabled = $false
        $status.Text = 'Building Pelican... (5-10 minutes the first time)'; $status.Foreground = $amber
        $crates = 0
        Start-Job2 'cargo build --release --locked -p victory' @{} {
            param($l)
            if ($l -match '^\s*Compiling ') { $crates++ }
            $log.AppendText($l + "`n"); $log.ScrollToEnd()
            $status.Text = "Building Pelican... $crates parts compiled"
        }.GetNewClosure() {
            param($code)
            $bar.Visibility = 'Collapsed'; $go.IsEnabled = $true; $ui.Next.IsEnabled = $true
            if ($code -eq 0 -and (Test-Path $exe)) {
                $status.Text = 'Pelican is built.'; $status.Foreground = $green; $state.Built = $true; Save-State
                if ($script:fetchDlss) { & $script:fetchDlss }
            } else { $status.Text = "The build stopped (code $code): the lines above say why."; $status.Foreground = $red }
        }.GetNewClosure()
    }.GetNewClosure() $true
    # NVIDIA's DLSS and frame generation files: fetched from NVIDIA's GitHub (scripts\get-nvidia-sdks.ps1, about
    # 70 MB, NVIDIA's signatures checked), never carried by Pelican; nobody has to look for them.
    $dlssDir = Join-Path $repo 'nvidia-sdk\Streamline\bin\x64'
    $dlssStatus = New-Text '' 14 $null 'SemiBold' '0,18,0,6'
    $showDlss = {
        $have = Test-Path (Join-Path $dlssDir 'sl.interposer.dll')
        $dlssStatus.Text = if ($have) { 'DLSS files: ready (NVIDIA Streamline, DLSS, frame generation).' } else { 'DLSS files: not fetched yet. They come from NVIDIA directly (about 70 MB).' }
        $dlssStatus.Foreground = if ($have) { $green } else { $amber }
        $have
    }.GetNewClosure()
    $getDlss = New-Button 'Get DLSS files' {
        $getDlss.IsEnabled = $false; $go.IsEnabled = $false; $ui.Next.IsEnabled = $false
        $bar.Visibility = 'Visible'; $log.Visibility = 'Visible'
        $dlssStatus.Text = 'Fetching the DLSS files from NVIDIA...'; $dlssStatus.Foreground = $amber
        $cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File "{0}"' -f (Join-Path $repo 'scripts\get-nvidia-sdks.ps1')
        Start-Job2 $cmd @{} { param($l) $log.AppendText($l + "`n"); $log.ScrollToEnd() }.GetNewClosure() {
            param($code)
            $bar.Visibility = 'Collapsed'; $getDlss.IsEnabled = $true; $go.IsEnabled = $true; $ui.Next.IsEnabled = $true
            if (-not (& $showDlss)) { $dlssStatus.Text = "The DLSS files did not arrive (code $code): the lines above say why. Get DLSS files tries again."; $dlssStatus.Foreground = $red }
        }.GetNewClosure()
    }.GetNewClosure()
    $script:fetchDlss = { if (-not (& $showDlss)) { $getDlss.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent)) } }.GetNewClosure()
    [void]$ui.Body.Children.Add((New-Row @($go)))
    [void]$ui.Body.Children.Add($dlssStatus)
    [void]$ui.Body.Children.Add((New-Row @($getDlss)))
    [void]$ui.Body.Children.Add($log)
    [void](& $showDlss)
}

function Page2 {
    $label = New-Text $(if ($state.GameDir) { $state.GameDir } else { 'No folder chosen yet.' }) 14 $null 'SemiBold'
    $check = New-Text '' 13
    $validate = {
        $ok = $state.GameDir -and (Test-Path -LiteralPath (Join-Path $state.GameDir 'game_scarlett_master.exe'))
        $check.Text = if ($ok) { 'Found game_scarlett_master.exe: this is the right folder.' } elseif ($state.GameDir) { 'game_scarlett_master.exe is not in this folder: choose the folder of your dump that holds it.' } else { '' }
        $check.Foreground = if ($ok) { $green } else { $red }
        $ok
    }.GetNewClosure()
    $pick = New-Button 'Choose folder...' {
        $d = [Windows.Forms.FolderBrowserDialog]::new()
        $d.Description = 'The folder with game_scarlett_master.exe in it'
        if ($state.GameDir -and (Test-Path $state.GameDir)) { $d.SelectedPath = $state.GameDir }
        if ($d.ShowDialog() -eq 'OK') {
            $state.GameDir = $d.SelectedPath; $label.Text = $d.SelectedPath
            if (& $validate) { Set-Content -LiteralPath $gameTxt -Value $state.GameDir -Encoding utf8; Save-State }
        }
    }.GetNewClosure() $true
    [void]$ui.Body.Children.Add($label)
    [void]$ui.Body.Children.Add((New-Row @($pick)))
    [void]$ui.Body.Children.Add($check)
    [void]$ui.Body.Children.Add((New-Text 'Pelican contains no game files: it runs your own copy. The launcher reads this folder from game_dir.txt in the Pelican folder; your saves are backed up at every start.' 12 $dim 'Normal' '0,16,0,0'))
    [void](& $validate)
}

function Page3 {
    $cache = Join-Path $home_ 'cache'
    $cards = @(
        (New-Card 'Turn off Smart App Control (needed)' "Windows 11's Smart App Control blocks programs it has no reputation for, and a Pelican built on your PC has none: the game does not start. Turn it off in Windows Security > App & browser control > Smart App Control. Note: once off, Windows can only turn it on again by resetting the PC." '' @((New-Button 'Open Windows Security' { Start-Process 'windowsdefender://appbrowser' }))),
        (New-Card 'Give the graphics card longer than 2 seconds' "When the card takes more than 2 seconds on one piece of work, Windows resets it and the game closes (a 'device removed' crash). 10 seconds turns those rare moments into a short freeze. In an administrator PowerShell window, then restart the PC:" 'New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" -Name TdrDelay -PropertyType DWord -Value 10 -Force'),
        (New-Card 'Let Windows Defender skip the shader cache' "Every shader the game needs is read from Pelican's cache; Defender scans each file on its first read (7-80 ms each, about 240 per session, most where a cutscene starts). Excluding the cache folder removes those stalls. In an administrator PowerShell window:" "Add-MpPreference -ExclusionPath '$cache'"),
        (New-Card 'A large page file (16 GB of RAM)' 'The game commits 20-23 GB of memory. With 16 GB of RAM, Windows needs a page file of at least 32 GB on your fastest SSD, or the game can run out of memory. System > About > Advanced system settings > Performance > Advanced > Virtual memory.' '' @((New-Button 'Open Performance options' { Start-Process 'SystemPropertiesPerformance.exe' }))),
        (New-Card 'Close what you do not need' 'The frame rate is set by the processor: browsers, Discord, overlays, recording and RGB tools all take time from it. Close them before you play.'),
        (New-Card 'A current NVIDIA driver' 'Pelican uses DLSS and frame generation through NVIDIA Streamline: keep the driver current (the NVIDIA app or nvidia.com).' '' @((New-Button 'Open nvidia.com drivers' { Start-Process 'https://www.nvidia.com/Download/index.aspx' })))
    )
    foreach ($c in $cards) { [void]$ui.Body.Children.Add($c) }
}

function Page4 {
    $grid = [Windows.Controls.Grid]::new(); $grid.Margin = '0,0,0,14'
    foreach ($w in 170, 1, 1, 1) { $c = [Windows.Controls.ColumnDefinition]::new(); $c.Width = if ($w -eq 1) { [Windows.GridLength]::new(1, 'Star') } else { [Windows.GridLength]::new($w) }; $grid.ColumnDefinitions.Add($c) }
    $rows = @(
        @('', 'Minimum', 'Recommended', 'Measured on'),
        @('Processor', '6 cores (Ryzen 5 5600X, Core i5-12400)', '8 cores or more, recent', 'Ryzen 5 5600X'),
        @('Memory', '16 GB + 32 GB page file', '32 GB', '16 GB'),
        @('Graphics card', 'NVIDIA RTX, 8 GB', 'RTX 40/50 series, 12-16 GB', 'RTX 5060 Ti 16 GB'),
        @('Storage', 'NVMe SSD, 40 GB free', 'NVMe SSD', 'Samsung 990 EVO Plus'),
        @('Windows', '10 or 11, 64-bit', '11, current', '11'),
        @('Frame rate', '12-18 fps native (Series X)', '20+ fps native', '15-18 fps native; 45-55 with 3x frame generation')
    )
    for ($r = 0; $r -lt $rows.Count; $r++) {
        $grid.RowDefinitions.Add([Windows.Controls.RowDefinition]::new())
        for ($c = 0; $c -lt 4; $c++) {
            $t = New-Text $rows[$r][$c] 13 $(if ($r -eq 0 -or $c -eq 0) { $dim } else { $null }) $(if ($r -eq 0) { 'SemiBold' } else { 'Normal' }) '0,0,12,10'
            [Windows.Controls.Grid]::SetRow($t, $r); [Windows.Controls.Grid]::SetColumn($t, $c); [void]$grid.Children.Add($t)
        }
    }
    [void]$ui.Body.Children.Add($grid)
    [void]$ui.Body.Children.Add((New-Text 'What sets the frame rate: one processor thread prepares every frame for the card (about 45-50 ms on a 5600X), most of it copying what the game changed in memory to the card. A faster processor with more cache raises the frame rate most; a faster card changes little. Frame generation (2x-4x, RTX 40/50) multiplies what you see, not how fast the game answers.' 13 $dim))
    if ($script:machine) {
        $m = $script:machine
        $verdict = if ($m.Cores -ge 6 -and $m.RamGb -ge 16 -and $m.Rtx -and $m.VramGb -ge 8) { 'This PC meets the minimum.' } else { 'This PC is below the minimum in at least one part (see System check): Pelican may run, slowly.' }
        [void]$ui.Body.Children.Add((New-Text $verdict 14 $(if ($verdict -like 'This PC meets*') { $green } else { $amber }) 'SemiBold' '0,10,0,0'))
    }
}

function Page5 {
    $p = $precompile
    $p.Status = New-Text $(if ($state.Precompiled) { 'Precompiled already. Again after an update of Pelican or of the graphics driver.' } else { 'Not done yet. It takes 8-20 minutes (the processor above all); it can be stopped and goes on where it was.' }) 14 $(if ($state.Precompiled) { $green } else { $null }) 'SemiBold'
    $p.Bar = [Windows.Controls.ProgressBar]::new(); $p.Bar.Height = 14; $p.Bar.Maximum = 1000; $p.Bar.Margin = '0,8,0,8'
    $p.Bar.Foreground = & $brush '#F2A33A'; $p.Bar.Background = & $brush '#1C232B'; $p.Bar.BorderThickness = '0'
    $p.Times = New-Text '' 13 $dim
    $p.Log = New-Text '' 12 $dim 'Normal' '0,8,0,0'; $p.Log.FontFamily = 'Consolas'
    $stages = @('Shaders translated', 'Pipelines made', 'Stored for loading')
    # (The shader count from the last preload, for the first stage's share.)
    $last = Join-Path $home_ 'preload-last.txt'
    $knownShaders = 0
    if (Test-Path $last) { $txt = Get-Content $last -Raw; if ($txt -match 'shaders=(\d+)') { $knownShaders = [int]$Matches[1] } }
    $update = {
        if (-not $p.Began) { return }
        $frac = switch ($p.Step) {
            1 { if ($p.Total -gt 0) { [math]::Min(1, $p.Done / $p.Total) * 0.45 } else { 0.05 } }
            2 { 0.45 + $(if ($p.Total -gt 0) { [math]::Min(1, $p.Done / $p.Total) * 0.45 } else { 0 }) }
            3 { 0.9 + $(if ($p.Total -gt 0) { [math]::Min(1, $p.Done / $p.Total) * 0.1 } else { 0 }) }
            default { 0 }
        }
        $p.Bar.Value = [int]($frac * 1000)
        $el = (Get-Date) - $p.Began
        $left = if ($frac -gt 0.03) { [TimeSpan]::FromSeconds($el.TotalSeconds / $frac * (1 - $frac)) } else { $null }
        $p.Times.Text = 'Step {0} of 3: {1}  ({2:N0} of {3:N0})     {4:P0} done     elapsed {5:mm\:ss}     about {6} left' -f `
            [math]::Max(1, $p.Step), $stages[[math]::Max(0, $p.Step - 1)], $p.Done, $p.Total, $frac, $el, $(if ($left) { '{0:N0} min' -f [math]::Ceiling($left.TotalMinutes) } else { '...' })
    }.GetNewClosure()
    $p.Button = New-Button 'Start precompiling' {
        if (-not (Test-Path $exe)) { [Windows.MessageBox]::Show('Build Pelican first (Install).', 'Pelican'); return }
        if (-not ($state.GameDir -and (Test-Path -LiteralPath (Join-Path $state.GameDir 'game_scarlett_master.exe')))) { [Windows.MessageBox]::Show('Choose the game folder first.', 'Pelican'); return }
        $p.Button.IsEnabled = $false; $ui.Next.IsEnabled = $false; $ui.Back.IsEnabled = $false
        $p.Began = Get-Date; $p.Step = 1; $p.Done = 0; $p.Total = $knownShaders
        $p.Status.Text = 'Precompiling... you can leave the PC; the game is not started.'; $p.Status.Foreground = $amber
        $cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File "{0}" -Mode 1' -f (Join-Path $repo 'scripts\play-gta6-framegen.ps1')
        Start-Job2 $cmd @{ VICTORY_PRELOAD_ONLY = '1' } {
            param($l)
            $t = $l.Trim() -replace '^#\s*preload:\s*', ''
            switch -regex ($t) {
                '^(\d+) shaders in the cache, (\d+) do not translate' { $p.Done = [int]$Matches[1]; $p.Total = [int]$Matches[1]; break }
                '^(\d+) shaders in the cache, file (\d+) of (\d+) \((\d+) %' { $p.Done = [int]$Matches[1]; if ($p.Total -lt $p.Done) { $p.Total = [int]($p.Done / [math]::Max(0.01, [int]$Matches[4] / 100.0)) }; break }
                '^(\d+) shaders in the cache, \d+ s$' { $p.Done = [int]$Matches[1]; if ($p.Total -lt $p.Done) { $p.Total = $p.Done }; break }
                '^\d+ pipelines known, .*; (\d+) to make' { $p.Step = 2; $p.Done = 0; $p.Total = [int]$Matches[1]; break }
                '^(\d+) of (\d+), \d+ s$' { $p.Done = [int]$Matches[1]; $p.Total = [int]$Matches[2]; break }
                '^into the pipeline library: (\d+) pipelines' { $p.Step = 3; $p.Done = 0; $p.Total = [int]$Matches[1]; break }
                '^(\d+) of (\d+) in the library, ' { $p.Done = [int]$Matches[1]; $p.Total = [int]$Matches[2]; break }
                '^(\d+) of (\d+) in the pipeline library in' { $p.Step = 3; $p.Done = $p.Total; break }
            }
            if ($t -notmatch '^\d{4}-\d\d-\d\dT') { $p.Log.Text = $t.Substring(0, [math]::Min(140, $t.Length)) }
            & $update
        }.GetNewClosure() {
            param($code)
            $p.Button.IsEnabled = $true; $ui.Next.IsEnabled = $true; $ui.Back.IsEnabled = $true
            $mins = ((Get-Date) - $p.Began).TotalMinutes
            if ($code -eq 0) {
                $p.Bar.Value = 1000; $p.Status.Text = ('Precompiled in {0:N0} minutes.' -f $mins); $p.Status.Foreground = $green
                $state.Precompiled = $true; Save-State
            } else { $p.Status.Text = "The precompile stopped (code $code). Start it again: it goes on where it was."; $p.Status.Foreground = $red }
            $p.Began = $null
        }.GetNewClosure()
    }.GetNewClosure() $true
    [void]$ui.Body.Children.Add($p.Status)
    [void]$ui.Body.Children.Add($p.Bar)
    [void]$ui.Body.Children.Add($p.Times)
    [void]$ui.Body.Children.Add((New-Row @($p.Button)))
    [void]$ui.Body.Children.Add($p.Log)
}

function Page6 {
    [void]$ui.Body.Children.Add((New-Text 'Pelican starts your game with DLSS and frame generation, the settings measured for a 6-core PC. In the game, F1 opens Pelican''s settings menu (DLSS, frame generation and more); what it saves is used at every start.' 14))
    $modes = [Windows.Controls.ComboBox]::new(); $modes.Width = 420; $modes.Margin = '0,6,0,12'; $modes.HorizontalAlignment = 'Left'
    foreach ($m in 'Series X, 1440p, DLSS Quality, frame generation (recommended)', 'Series X, 1440p, DLSS Quality, no frame generation', 'Series S, DLSS Quality, frame generation (faster, softer)', 'Series X, 1440p, DLSS Performance, frame generation') { [void]$modes.Items.Add($m) }
    $modes.SelectedIndex = 0
    [void]$ui.Body.Children.Add((New-Text 'Start with:' 13 $dim 'Normal' '0,8,0,0'))
    [void]$ui.Body.Children.Add($modes)
    $play = New-Button '  Play  ' {
        $mode = $modes.SelectedIndex + 1
        Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $repo 'scripts\play-gta6-framegen.ps1'), '-Mode', $mode) -WorkingDirectory $repo
        $win.Close()
    }.GetNewClosure() $true
    $play.FontSize = 18; $play.Padding = '28,10'
    [void]$ui.Body.Children.Add((New-Row @($play)))
    [void]$ui.Body.Children.Add((New-Text 'Later you can start the game with PLAY_FRAMEGEN.cmd in the Pelican folder, or run this setup again (Pelican-Setup.cmd) after an update.' 12 $dim 'Normal' '0,12,0,0'))
}

$ui.Back.Add_Click({ if ($current -gt 0) { Show-Page ($current - 1) } })
$ui.Next.Add_Click({ if ($current -lt $pages.Count - 1) { Show-Page ($current + 1) } else { $win.Close() } })
$win.Add_Closing({ Stop-Job2 })
Show-Page 0
[void]$win.ShowDialog()
