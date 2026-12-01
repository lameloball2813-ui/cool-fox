# Pelican Setup: a window that walks through getting Pelican ready, one step at a time.
#   1. System check     what this PC has, and what is missing (Rust, the C++ build tools, Smart App Control)
#   2. Install           builds Pelican (cargo build), its output shown as it goes
#   3. Game folder       where your own dump of the game is (game_dir.txt, which the launcher reads)
#   4. Before you play   the steps only you can do (each explained, with the command to copy)
#   5. Requirements      minimum and recommended PCs, from measurements on a Ryzen 5 5600X / RTX 5060 Ti / 16 GB
#   6. Precompile        every shader and pipeline made ahead (the launcher's own preload, with the same switches,
#                        so the game finds them), with a progress bar, the time it took and an estimate of what is left
#   7. Done              Play starts the game through the launcher (PLAY_FRAMEGEN.cmd)
# Started by Pelican Setup.exe (or Pelican-Setup.cmd). Windows PowerShell 5.1, nothing to install: WPF is part of Windows.
# Run in the global scope (`powershell -STA -Command ". '<this file>'"`): the buttons' handlers are closures, and a
# closure sees the global scope, not a script's, so the window's state and functions live there.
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
        Title="Pelican Setup" Width="1060" Height="720" MinWidth="920" MinHeight="640"
        WindowStartupLocation="CenterScreen" WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ResizeMode="CanResizeWithGrip" Foreground="#EDEFF3" FontFamily="Segoe UI Variable Text, Segoe UI">
  <Window.Resources>
    <LinearGradientBrush x:Key="Sunset" StartPoint="0,0" EndPoint="1,1">
      <GradientStop Color="#FFB347" Offset="0"/><GradientStop Color="#FF5F8A" Offset="0.55"/><GradientStop Color="#B46CFF" Offset="1"/>
    </LinearGradientBrush>
    <Style TargetType="TextBlock"><Setter Property="TextWrapping" Value="Wrap"/></Style>
    <Style x:Key="Btn" TargetType="Button">
      <Setter Property="Foreground" Value="#EDEFF3"/><Setter Property="Background" Value="#1F2530"/>
      <Setter Property="BorderBrush" Value="#2E3644"/><Setter Property="FontSize" Value="13.5"/>
      <Setter Property="Padding" Value="18,9"/><Setter Property="Margin" Value="0,0,10,0"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="B" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}"
                    BorderThickness="1" CornerRadius="10" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="#2A3240"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Background" Value="#171C24"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.4"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Primary" TargetType="Button" BasedOn="{StaticResource Btn}">
      <Setter Property="Foreground" Value="#1A0F14"/><Setter Property="FontWeight" Value="SemiBold"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Grid>
              <Border x:Name="Glow" CornerRadius="10" Background="{StaticResource Sunset}" Opacity="0.35" Margin="-2">
                <Border.Effect><BlurEffect Radius="14"/></Border.Effect>
              </Border>
              <Border x:Name="B" CornerRadius="10" Background="{StaticResource Sunset}" Padding="{TemplateBinding Padding}">
                <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
              </Border>
            </Grid>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Glow" Property="Opacity" Value="0.7"/></Trigger>
              <Trigger Property="IsPressed" Value="True"><Setter TargetName="B" Property="Opacity" Value="0.85"/></Trigger>
              <Trigger Property="IsEnabled" Value="False"><Setter TargetName="B" Property="Opacity" Value="0.35"/><Setter TargetName="Glow" Property="Opacity" Value="0"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Chrome" TargetType="Button">
      <Setter Property="Foreground" Value="#9AA3B2"/><Setter Property="FontFamily" Value="Segoe MDL2 Assets"/><Setter Property="FontSize" Value="10"/>
      <Setter Property="Width" Value="46"/><Setter Property="Height" Value="34"/><Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border x:Name="B" Background="Transparent" CornerRadius="8"><ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/></Border>
            <ControlTemplate.Triggers>
              <Trigger Property="IsMouseOver" Value="True"><Setter TargetName="B" Property="Background" Value="#2A3240"/></Trigger>
            </ControlTemplate.Triggers>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style TargetType="ScrollBar">
      <Setter Property="Width" Value="8"/><Setter Property="MinWidth" Value="8"/><Setter Property="Background" Value="Transparent"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ScrollBar">
            <Track x:Name="PART_Track" IsDirectionReversed="True">
              <Track.Thumb>
                <Thumb>
                  <Thumb.Template>
                    <ControlTemplate TargetType="Thumb"><Border CornerRadius="4" Background="#2C3442" Margin="1,0"/></ControlTemplate>
                  </Thumb.Template>
                </Thumb>
              </Track.Thumb>
            </Track>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Bar" TargetType="ProgressBar">
      <Setter Property="Height" Value="10"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="ProgressBar">
            <Grid>
              <Border CornerRadius="5" Background="#1E2430"/>
              <Border x:Name="PART_Track" CornerRadius="5"/>
              <Border x:Name="PART_Indicator" CornerRadius="5" HorizontalAlignment="Left" Background="{StaticResource Sunset}"/>
            </Grid>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>
  <Border CornerRadius="16" Background="#0E1117" BorderBrush="#232A36" BorderThickness="1" Margin="10">
    <Border.Effect><DropShadowEffect BlurRadius="24" ShadowDepth="0" Opacity="0.6" Color="#000000"/></Border.Effect>
    <Grid>
      <Grid.ColumnDefinitions><ColumnDefinition Width="270"/><ColumnDefinition Width="*"/></Grid.ColumnDefinitions>
      <Border x:Name="Rail" Grid.Column="0" CornerRadius="16,0,0,16">
        <Border.Background>
          <LinearGradientBrush StartPoint="0,0" EndPoint="0,1">
            <GradientStop Color="#1E1230" Offset="0"/><GradientStop Color="#11131B" Offset="0.5"/><GradientStop Color="#0C0E13" Offset="1"/>
          </LinearGradientBrush>
        </Border.Background>
        <Grid Margin="26,28,22,22">
          <Grid.RowDefinitions><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
          <StackPanel>
            <TextBlock Text="PELICAN" FontSize="36" FontWeight="Black" Foreground="{StaticResource Sunset}"/>
            <TextBlock Text="GRAND THEFT AUTO VI  ·  PC" FontSize="11" FontWeight="SemiBold" Foreground="#8B93A3" Margin="3,0,0,36"/>
          </StackPanel>
          <StackPanel x:Name="Steps" Grid.Row="1"/>
          <TextBlock Grid.Row="2" Text="Built on TrustNo1's VIctory-NVIDIA. No game files included." FontSize="11" Foreground="#5D6575"/>
        </Grid>
      </Border>
      <Grid Grid.Column="1">
        <Grid.RowDefinitions><RowDefinition Height="40"/><RowDefinition Height="Auto"/><RowDefinition Height="*"/><RowDefinition Height="Auto"/></Grid.RowDefinitions>
        <Border x:Name="TitleBar" Grid.Row="0" Background="Transparent" CornerRadius="0,16,0,0">
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" Margin="0,4,6,0">
            <Button x:Name="Min" Style="{StaticResource Chrome}" Content="&#xE921;"/>
            <Button x:Name="Close" Style="{StaticResource Chrome}" Content="&#xE8BB;"/>
          </StackPanel>
        </Border>
        <StackPanel Grid.Row="1" Margin="42,0,42,20">
          <TextBlock x:Name="Kicker" FontSize="12" FontWeight="Bold" Foreground="#FF8A6B"/>
          <TextBlock x:Name="Title" FontSize="30" FontWeight="SemiBold" Margin="0,4,0,0"/>
          <TextBlock x:Name="Subtitle" FontSize="14" Foreground="#9AA3B2" Margin="0,8,0,0" MaxWidth="660" HorizontalAlignment="Left"/>
        </StackPanel>
        <ScrollViewer Grid.Row="2" VerticalScrollBarVisibility="Auto" Margin="42,0,28,0" Padding="0,0,14,0">
          <StackPanel x:Name="Body"/>
        </ScrollViewer>
        <Border Grid.Row="3" BorderBrush="#1C222C" BorderThickness="0,1,0,0" Padding="42,16,42,20">
          <DockPanel LastChildFill="False">
            <Button x:Name="Back" Content="Back" Style="{StaticResource Btn}" DockPanel.Dock="Left"/>
            <Button x:Name="Next" Content="Next" Style="{StaticResource Primary}" DockPanel.Dock="Right" Margin="0" MinWidth="130"/>
          </DockPanel>
        </Border>
      </Grid>
    </Grid>
  </Border>
</Window>
'@
$win = [Windows.Markup.XamlReader]::Load([Xml.XmlNodeReader]::new($xaml))
$ui = @{}
foreach ($n in 'Steps', 'Kicker', 'Title', 'Subtitle', 'Body', 'Back', 'Next', 'TitleBar', 'Min', 'Close', 'Rail') { $ui[$n] = $win.FindName($n) }
$ui.TitleBar.Add_MouseLeftButtonDown({ $win.DragMove() })
$ui.Rail.Add_MouseLeftButtonDown({ $win.DragMove() })
$ui.Min.Add_Click({ $win.WindowState = 'Minimized' })
$ui.Close.Add_Click({ $win.Close() })

$brush = { param($hex) [Windows.Media.BrushConverter]::new().ConvertFromString($hex) }
$green = & $brush '#5EE0A0'; $amber = & $brush '#FFC163'; $red = & $brush '#FF6B7D'; $dim = & $brush '#9AA3B2'
$sunset = $win.FindResource('Sunset')

function New-Text([string]$Text, [double]$Size = 13.5, $Color = $null, [string]$Weight = 'Normal', [string]$Margin = '0,0,0,8') {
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
function New-Row([object[]]$Items, [string]$Margin = '0,6,0,14') {
    $p = [Windows.Controls.WrapPanel]::new(); $p.Margin = $Margin
    foreach ($i in $Items) { [void]$p.Children.Add($i) }
    $p
}
function New-Bar {
    $b = [Windows.Controls.ProgressBar]::new(); $b.Style = $win.FindResource('Bar'); $b.Margin = '0,6,0,10'
    $b
}
function New-Panel([string]$Padding = '20,16', [string]$Margin = '0,0,0,12') {
    $b = [Windows.Controls.Border]::new()
    $b.Background = & $brush '#151A22'; $b.BorderBrush = & $brush '#222A36'; $b.BorderThickness = '1'
    $b.CornerRadius = '14'; $b.Padding = $Padding; $b.Margin = $Margin
    $b
}
# A glyph of Segoe MDL2 Assets in a round badge.
function New-Badge([string]$Glyph, $Color, [double]$Size = 34) {
    $b = [Windows.Controls.Border]::new()
    $b.Width = $Size; $b.Height = $Size; $b.CornerRadius = [Windows.CornerRadius]::new($Size / 2)
    $b.Background = & $brush '#1E2531'; $b.VerticalAlignment = 'Top'
    $t = [Windows.Controls.TextBlock]::new()
    $t.Text = $Glyph; $t.FontFamily = 'Segoe MDL2 Assets'; $t.FontSize = $Size * 0.42; $t.Foreground = $Color
    $t.HorizontalAlignment = 'Center'; $t.VerticalAlignment = 'Center'
    $b.Child = $t
    $b
}
function New-Card([string]$Heading, [string]$Text, [string]$Command = '', [object[]]$Buttons = @(), [string]$Glyph = [string][char]0xE946) {
    $b = New-Panel
    $g = [Windows.Controls.Grid]::new()
    foreach ($w in 52, 1) { $c = [Windows.Controls.ColumnDefinition]::new(); $c.Width = if ($w -eq 1) { [Windows.GridLength]::new(1, 'Star') } else { [Windows.GridLength]::new($w) }; $g.ColumnDefinitions.Add($c) }
    [void]$g.Children.Add((New-Badge $Glyph (& $brush '#FF9A6B')))
    $s = [Windows.Controls.StackPanel]::new(); [Windows.Controls.Grid]::SetColumn($s, 1)
    [void]$s.Children.Add((New-Text $Heading 16 $null 'SemiBold' '0,4,0,6'))
    [void]$s.Children.Add((New-Text $Text 13.5 $dim 'Normal' '0,0,0,10'))
    if ($Command) {
        $box = [Windows.Controls.TextBox]::new()
        $box.Text = $Command; $box.IsReadOnly = $true; $box.FontFamily = 'Cascadia Mono, Consolas'; $box.FontSize = 12
        $box.Background = & $brush '#0B0E13'; $box.Foreground = & $brush '#FFD3B0'; $box.BorderThickness = '0'
        $box.Padding = '12,9'; $box.TextWrapping = 'Wrap'
        $wrap = [Windows.Controls.Border]::new(); $wrap.CornerRadius = '10'; $wrap.Background = $box.Background; $wrap.Child = $box; $wrap.Margin = '0,0,0,10'
        [void]$s.Children.Add($wrap)
        $copy = New-Button 'Copy command' { [Windows.Clipboard]::SetText($Command) }.GetNewClosure()
        $Buttons = @($copy) + $Buttons
    }
    if ($Buttons.Count) { [void]$s.Children.Add((New-Row $Buttons '0,0,0,0')) }
    [void]$g.Children.Add($s)
    $b.Child = $g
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
# Updates: Pelican's GitHub repository holds a VERSION file (version=, date=, victory-nvidia=); the one in this folder
# says what is here. The check runs in the background when the Install step opens; Update downloads Pelican's main
# branch as a ZIP from GitHub, puts its files over this folder's (keeping the game folder, the settings, the build and
# NVIDIA's files), then builds again and asks for a new precompile.
# ---------------------------------------------------------------------------------------------------------------
$pelicanRepo = 'lameloball2813-ui/pelican'
$upstreamRepo = 'trustno1-coder/VIctory-NVIDIA'
function Read-Version([string]$Text) {
    $v = @{}
    foreach ($l in ($Text -split "`r?`n")) { if ($l -match '^\s*([a-z-]+)\s*=\s*(.+?)\s*$') { $v[$Matches[1]] = $Matches[2] } }
    $v
}
function Compare-Version([string]$A, [string]$B) {
    try { return ([version]$A).CompareTo([version]$B) } catch { return [string]::Compare($A, $B) }
}
$localVersion = Read-Version $(if (Test-Path (Join-Path $repo 'VERSION')) { Get-Content (Join-Path $repo 'VERSION') -Raw } else { '' })
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

function Start-UpdateCheck($title, $text, $btn) {
    $wc1 = [Net.WebClient]::new(); $wc1.Headers.Add('User-Agent', 'Pelican-Setup')
    $wc2 = [Net.WebClient]::new(); $wc2.Headers.Add('User-Agent', 'Pelican-Setup')
    $t1 = $wc1.DownloadStringTaskAsync("https://raw.githubusercontent.com/$pelicanRepo/main/VERSION")
    $t2 = $wc2.DownloadStringTaskAsync("https://api.github.com/repos/$upstreamRepo/commits/main")
    $timer = [Windows.Threading.DispatcherTimer]::new(); $timer.Interval = [TimeSpan]::FromMilliseconds(300)
    $began = Get-Date
    $timer.Add_Tick({
        if (-not ($t1.IsCompleted -and $t2.IsCompleted) -and ((Get-Date) - $began).TotalSeconds -lt 15) { return }
        $timer.Stop()
        $here = if ($localVersion.version) { $localVersion.version } else { 'unknown' }
        if (-not $t1.IsCompleted -or $t1.IsFaulted) {
            $title.Text = "Pelican $here"; $title.Foreground = $dim
            $text.Text = 'Could not check for updates (no connection to GitHub). Pelican works without it.'
            return
        }
        $remote = Read-Version $t1.Result
        $newer = $remote.version -and (Compare-Version $remote.version $here) -gt 0
        if ($newer) {
            $title.Text = "Update available: Pelican $here  >  $($remote.version)"; $title.Foreground = $amber
            $text.Text = "Released $($remote.date). Update downloads it from GitHub, keeps your game folder, settings and DLSS files, builds Pelican again and then asks for a new precompile."
            $btn.Visibility = 'Visible'
        } else {
            $title.Text = "Pelican $here is up to date"; $title.Foreground = $green
            $text.Text = "Based on VIctory-NVIDIA $($localVersion.'victory-nvidia')."
        }
        if ($t2.IsCompleted -and -not $t2.IsFaulted -and $localVersion.'victory-nvidia') {
            $sha = ''
            if ($t2.Result -match '"sha"\s*:\s*"([0-9a-f]{7,40})"') { $sha = $Matches[1] }
            if ($sha -and -not $sha.StartsWith($localVersion.'victory-nvidia')) {
                $text.Text += " TrustNo1's VIctory-NVIDIA has newer changes ($($sha.Substring(0, 8))) that are not in this Pelican yet; a later Pelican update brings them."
            }
        }
    }.GetNewClosure())
    $timer.Start()
}

function Start-PelicanUpdate($title, $text, $btn, $buildBtn, $bar, $log) {
    $btn.IsEnabled = $false; $buildBtn.IsEnabled = $false; $ui.Next.IsEnabled = $false; $ui.Back.IsEnabled = $false
    $bar.Visibility = 'Visible'; $log.Visibility = 'Visible'
    $title.Text = 'Downloading the update...'; $title.Foreground = $amber
    $zip = Join-Path $env:TEMP 'pelican-update.zip'
    $wc = [Net.WebClient]::new(); $wc.Headers.Add('User-Agent', 'Pelican-Setup')
    $task = $wc.DownloadFileTaskAsync("https://github.com/$pelicanRepo/archive/refs/heads/main.zip", $zip)
    $timer = [Windows.Threading.DispatcherTimer]::new(); $timer.Interval = [TimeSpan]::FromMilliseconds(400)
    $timer.Add_Tick({
        if (-not $task.IsCompleted) { return }
        $timer.Stop()
        try {
            if ($task.IsFaulted) { throw $task.Exception.InnerException }
            $title.Text = 'Putting the new files in place...'
            $unpack = Join-Path $env:TEMP 'pelican-update'
            if (Test-Path $unpack) { Remove-Item $unpack -Recurse -Force }
            Add-Type -AssemblyName System.IO.Compression.FileSystem
            [IO.Compression.ZipFile]::ExtractToDirectory($zip, $unpack)
            $top = Get-ChildItem $unpack -Directory | Select-Object -First 1
            # Kept as they are here: the game folder, the F1 settings, the build, NVIDIA's and AMD's files, and the
            # running starters (they are replaced at the next update of their own folder).
            $keep = @('game_dir.txt', 'victory-settings.txt', 'target', 'nvidia-sdk', 'amd-sdk', '.git')
            $copied = 0
            Get-ChildItem $top.FullName -Recurse -File | ForEach-Object {
                $rel = $_.FullName.Substring($top.FullName.Length + 1)
                if ($keep | Where-Object { $rel -eq $_ -or $rel.StartsWith("$_\") }) { return }
                $dest = Join-Path $repo $rel
                New-Item -ItemType Directory -Force (Split-Path $dest) | Out-Null
                try { Copy-Item -LiteralPath $_.FullName -Destination $dest -Force; $copied++ } catch { $log.AppendText("kept (in use): $rel`n") }
            }
            Remove-Item $zip, $unpack -Recurse -Force -ErrorAction SilentlyContinue
            $log.AppendText("$copied files updated from GitHub.`n")
            $global:localVersion = Read-Version (Get-Content (Join-Path $repo 'VERSION') -Raw)
            $state.Precompiled = $false; Save-State
            $title.Text = "Updated to Pelican $($localVersion.version). Building it..."; $title.Foreground = $green
            $text.Text = 'Then precompile again (step 6): a new Pelican translates shaders differently.'
            $btn.Visibility = 'Collapsed'
            $buildBtn.IsEnabled = $true
            $buildBtn.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent))
        } catch {
            $title.Text = 'The update did not finish'; $title.Foreground = $red
            $text.Text = "$($_.Exception.Message) Nothing was built; try again later."
            $btn.IsEnabled = $true; $buildBtn.IsEnabled = $true; $ui.Next.IsEnabled = $true; $ui.Back.IsEnabled = $true
            $bar.Visibility = 'Collapsed'
        }
    }.GetNewClosure())
    $timer.Start()
}

# ---------------------------------------------------------------------------------------------------------------
# Pelican's measured settings: written to victory-settings.txt (the file the launcher and the F1 menu use) when there
# is none yet, before the first precompile, so the shaders are made for the settings the game starts with.
# ---------------------------------------------------------------------------------------------------------------
function Write-PelicanSettings {
    $file = Join-Path $repo 'victory-settings.txt'
    if (Test-Path $file) { return }
    @(
        '# Saved by the F1 menu; applied over the play settings at every start (an empty value: unset).',
        '# Pelican''s settings, measured on a Ryzen 5 5600X / RTX 5060 Ti 16 GB / 16 GB RAM (README):',
        '# folding on (no GPU hangs), only changed bytes sent up (+2 fps), streaming workers first (sooner pop-in),',
        '# 80 % of the card for textures, DLSS Balanced with frame generation.',
        'VICTORY_WAVE_FOLDED=1',
        'VICTORY_SEND_CHANGED=1',
        'VICTORY_DSTORAGE_PRIORITY=1',
        'VICTORY_TEXTURE_ROOM_PERCENT=80',
        'VICTORY_MENU_DLSS=balanced',
        'VICTORY_MENU_FG_TYPE=dlss',
        'VICTORY_MENU_FRAMEGEN=2',
        '# Draws go on without a pipeline that is still being made (it shows a moment later) instead of the frame',
        '# waiting for it: with an empty pipeline list (a first install) the wait held frames 2-6 s (0.2 fps).',
        'VICTORY_PIPELINE_WAIT_ALL=0'
    ) | Set-Content -LiteralPath $file -Encoding ascii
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
$stepItems = @()
foreach ($i in 0..($pages.Count - 1)) {
    $row = [Windows.Controls.Grid]::new(); $row.Margin = '0,0,0,6'
    foreach ($w in 40, 1) { $c = [Windows.Controls.ColumnDefinition]::new(); $c.Width = if ($w -eq 1) { [Windows.GridLength]::new(1, 'Star') } else { [Windows.GridLength]::new($w) }; $row.ColumnDefinitions.Add($c) }
    $circle = [Windows.Controls.Border]::new(); $circle.Width = 28; $circle.Height = 28; $circle.CornerRadius = '14'
    $circle.BorderThickness = '1.5'; $circle.VerticalAlignment = 'Center'; $circle.HorizontalAlignment = 'Left'
    $num = [Windows.Controls.TextBlock]::new(); $num.HorizontalAlignment = 'Center'; $num.VerticalAlignment = 'Center'; $num.FontSize = 12; $num.FontWeight = 'SemiBold'
    $circle.Child = $num
    $label = New-Text $pages[$i].Name 14 $dim 'Normal' '0'; $label.VerticalAlignment = 'Center'
    [Windows.Controls.Grid]::SetColumn($label, 1)
    $pill = [Windows.Controls.Border]::new(); $pill.CornerRadius = '12'; $pill.Padding = '10,8'; $pill.Child = $row
    [void]$row.Children.Add($circle); [void]$row.Children.Add($label)
    [void]$ui.Steps.Children.Add($pill)
    $stepItems += @{ Pill = $pill; Circle = $circle; Num = $num; Label = $label }
}

$precompile = @{ Running = $false; Began = $null; Step = 0; Done = 0; Total = 0; Bar = $null; Status = $null; Times = $null; Log = $null; Button = $null }

function Show-Page([int]$i) {
    Stop-Job2
    $global:current = $i
    $p = $pages[$i]
    $ui.Kicker.Text = ('STEP {0} OF {1}' -f ($i + 1), $pages.Count)
    $ui.Title.Text = $p.Title; $ui.Subtitle.Text = $p.Sub
    $ui.Body.Children.Clear()
    for ($k = 0; $k -lt $stepItems.Count; $k++) {
        $it = $stepItems[$k]
        if ($k -lt $i) {
            $it.Circle.Background = & $brush '#1D3B2E'; $it.Circle.BorderBrush = $green
            $it.Num.Text = [string][char]0xE73E; $it.Num.FontFamily = 'Segoe MDL2 Assets'; $it.Num.Foreground = $green
            $it.Label.Foreground = & $brush '#C9D0DA'; $it.Label.FontWeight = 'Normal'; $it.Pill.Background = $null
        } elseif ($k -eq $i) {
            $it.Circle.Background = $sunset; $it.Circle.BorderBrush = $sunset
            $it.Num.Text = [string]($k + 1); $it.Num.FontFamily = 'Segoe UI'; $it.Num.Foreground = & $brush '#1A0F14'
            $it.Label.Foreground = & $brush '#FFFFFF'; $it.Label.FontWeight = 'SemiBold'; $it.Pill.Background = & $brush '#1F1A2C'
        } else {
            $it.Circle.Background = $null; $it.Circle.BorderBrush = & $brush '#3A4252'
            $it.Num.Text = [string]($k + 1); $it.Num.FontFamily = 'Segoe UI'; $it.Num.Foreground = $dim
            $it.Label.Foreground = $dim; $it.Label.FontWeight = 'Normal'; $it.Pill.Background = $null
        }
    }
    $ui.Back.IsEnabled = $i -gt 0
    $ui.Next.Content = if ($i -eq $pages.Count - 1) { 'Close' } else { 'Next' }
    $ui.Next.IsEnabled = $true
    & ("Page$i")
}

function Page0 {
    $m = Get-Machine; $global:machine = $m
    $tiles = [Windows.Controls.Primitives.UniformGrid]::new(); $tiles.Columns = 2; $tiles.Margin = '0,0,0,6'
    [void]$ui.Body.Children.Add($tiles)
    $line = { param($ok, $label, $value, $hint)
        $color = if ($ok -eq $true) { $green } elseif ($ok -eq $false) { $red } else { $amber }
        $glyph = if ($ok -eq $true) { [char]0xE73E } elseif ($ok -eq $false) { [char]0xE711 } else { [char]0xE7BA }
        $panel = New-Panel '16,14' '0,0,12,12'
        $g = [Windows.Controls.Grid]::new()
        foreach ($w in 48, 1) { $c = [Windows.Controls.ColumnDefinition]::new(); $c.Width = if ($w -eq 1) { [Windows.GridLength]::new(1, 'Star') } else { [Windows.GridLength]::new($w) }; $g.ColumnDefinitions.Add($c) }
        [void]$g.Children.Add((New-Badge ([string]$glyph) $color 32))
        $s2 = [Windows.Controls.StackPanel]::new(); [Windows.Controls.Grid]::SetColumn($s2, 1)
        [void]$s2.Children.Add((New-Text $label.ToUpper() 11 $dim 'SemiBold' '0,0,0,2'))
        [void]$s2.Children.Add((New-Text $value 14 $null 'SemiBold' '0,0,0,2'))
        if ($hint) { [void]$s2.Children.Add((New-Text $hint 12 $color 'Normal' '0,2,0,0')) }
        [void]$g.Children.Add($s2)
        $panel.Child = $g
        [void]$tiles.Children.Add($panel)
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
    $m = if ($global:machine) { $global:machine } else { Get-Machine }
    $status = New-Text $(if (Test-Path $exe) { "Pelican is built: $exe" } else { 'Pelican is not built yet.' }) 14 $(if (Test-Path $exe) { $green } else { $amber }) 'SemiBold'
    [void]$ui.Body.Children.Add($status)
    $bar = New-Bar; $bar.Visibility = 'Collapsed'; $bar.IsIndeterminate = $true
    [void]$ui.Body.Children.Add($bar)
    $log = [Windows.Controls.TextBox]::new(); $log.Height = 260; $log.IsReadOnly = $true; $log.FontFamily = 'Cascadia Mono, Consolas'; $log.FontSize = 11
    $log.Background = & $brush '#0B0E13'; $log.Foreground = & $brush '#9FB3C8'; $log.BorderThickness = '0'; $log.Padding = '12,10'; $log.VerticalScrollBarVisibility = 'Auto'
    $log.Visibility = 'Collapsed'
    $go = New-Button $(if (Test-Path $exe) { 'Build again (after an update)' } else { 'Build Pelican' }) {
        if (-not $m.Cargo) { [Windows.MessageBox]::Show('Rust is not installed (see System check).', 'Pelican'); return }
        # (Locals for the closures made below: a closure keeps only the variables of the scope it is made in, and a
        # button is not yet in its variable while its handler is made: it is $this.)
        $go = $this; $bar = $bar; $log = $log; $status = $status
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
                if ($global:fetchDlss) { & $global:fetchDlss }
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
        $getDlss = $this; $go = $go; $bar = $bar; $log = $log; $showDlss = $showDlss; $dlssStatus = $dlssStatus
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
    $global:fetchDlss = { if (-not (& $showDlss)) { $getDlss.RaiseEvent([Windows.RoutedEventArgs]::new([Windows.Controls.Button]::ClickEvent)) } }.GetNewClosure()
    [void]$ui.Body.Children.Add((New-Row @($go)))
    [void]$ui.Body.Children.Add($dlssStatus)
    [void]$ui.Body.Children.Add((New-Row @($getDlss)))
    [void]$ui.Body.Children.Add($log)
    [void](& $showDlss)
    # Updates: Pelican's VERSION on GitHub against this folder's, and whether VIctory-NVIDIA moved on since.
    $updPanel = New-Panel '20,16' '0,6,0,12'
    $updStack = [Windows.Controls.StackPanel]::new()
    $updTitle = New-Text 'Checking for updates...' 15 $dim 'SemiBold' '0,0,0,4'
    $updText = New-Text '' 13 $dim 'Normal' '0,0,0,6'
    $updBtn = New-Button 'Update Pelican' { Start-PelicanUpdate $updTitle $updText $this $go $bar $log }.GetNewClosure() $true
    $updBtn.Visibility = 'Collapsed'
    [void]$updStack.Children.Add($updTitle); [void]$updStack.Children.Add($updText); [void]$updStack.Children.Add((New-Row @($updBtn) '0,4,0,0'))
    $updPanel.Child = $updStack
    [void]$ui.Body.Children.Insert(0, $updPanel)
    Start-UpdateCheck $updTitle $updText $updBtn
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
        (New-Card 'Turn off Smart App Control (needed)' "Windows 11's Smart App Control blocks programs it has no reputation for, and a Pelican built on your PC has none: the game does not start. Turn it off in Windows Security > App & browser control > Smart App Control. Note: once off, Windows can only turn it on again by resetting the PC." '' @((New-Button 'Open Windows Security' { Start-Process 'windowsdefender://appbrowser' })) ([string][char]0xE83D)),
        (New-Card 'Give the graphics card longer than 2 seconds' "When the card takes more than 2 seconds on one piece of work, Windows resets it and the game closes (a 'device removed' crash). 10 seconds turns those rare moments into a short freeze. In an administrator PowerShell window, then restart the PC:" 'New-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\GraphicsDrivers" -Name TdrDelay -PropertyType DWord -Value 10 -Force' @() ([string][char]0xE7F4)),
        (New-Card 'Let Windows Defender skip the shader cache' "Every shader the game needs is read from Pelican's cache; Defender scans each file on its first read (7-80 ms each, about 240 per session, most where a cutscene starts). Excluding the cache folder removes those stalls. In an administrator PowerShell window:" "Add-MpPreference -ExclusionPath '$cache'" @() ([string][char]0xEA18)),
        (New-Card 'A large page file (16 GB of RAM)' 'The game commits 20-23 GB of memory. With 16 GB of RAM, Windows needs a page file of at least 32 GB on your fastest SSD, or the game can run out of memory. System > About > Advanced system settings > Performance > Advanced > Virtual memory.' '' @((New-Button 'Open Performance options' { Start-Process 'SystemPropertiesPerformance.exe' })) ([string][char]0xE950)),
        (New-Card 'Close what you do not need' 'The frame rate is set by the processor: browsers, Discord, overlays, recording and RGB tools all take time from it. Close them before you play.' '' @() ([string][char]0xE8BB)),
        (New-Card 'A current NVIDIA driver' 'Pelican uses DLSS and frame generation through NVIDIA Streamline: keep the driver current (the NVIDIA app or nvidia.com).' '' @((New-Button 'Open nvidia.com drivers' { Start-Process 'https://www.nvidia.com/Download/index.aspx' })) ([string][char]0xE895))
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
    if ($global:machine) {
        $m = $global:machine
        $verdict = if ($m.Cores -ge 6 -and $m.RamGb -ge 16 -and $m.Rtx -and $m.VramGb -ge 8) { 'This PC meets the minimum.' } else { 'This PC is below the minimum in at least one part (see System check): Pelican may run, slowly.' }
        [void]$ui.Body.Children.Add((New-Text $verdict 14 $(if ($verdict -like 'This PC meets*') { $green } else { $amber }) 'SemiBold' '0,10,0,0'))
    }
}

function Page5 {
    $p = $precompile
    $p.Status = New-Text $(if ($state.Precompiled) { 'Precompiled already. Again after an update of Pelican or of the graphics driver.' } else { 'Not done yet. It takes 15-30 minutes the first time (the processor above all); it can be stopped and goes on where it was.' }) 14 $(if ($state.Precompiled) { $green } else { $null }) 'SemiBold'
    $p.Bar = New-Bar; $p.Bar.Height = 14; $p.Bar.Maximum = 1000
    $p.Times = New-Text '' 13 $dim
    $p.Log = New-Text '' 12 $dim 'Normal' '0,8,0,0'; $p.Log.FontFamily = 'Consolas'
    $stages = @('Shaders translated', 'Pipelines made', 'Stored for loading')
    # (The shader count from the last preload, for the first stage's share.)
    $last = Join-Path $home_ 'preload-last.txt'
    $knownShaders = 0
    if (Test-Path $last) { $txt = Get-Content $last -Raw; if ($txt -match 'shaders=(\d+)') { $knownShaders = [int]$Matches[1] } }
    $update = {
        if (-not $p.Began) { return }
        # The stages' shares of the time on a 6-core PC: shaders 2.5 min, pipelines 5.5, the library 17.
        $in = if ($p.Total -gt 0) { [math]::Min(1.0, $p.Done / $p.Total) } else { 0 }
        $frac = switch ($p.Step) {
            1 { [math]::Max(0.01, $in * 0.15) }
            2 { 0.15 + $in * 0.30 }
            3 { 0.45 + $in * 0.55 }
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
        $p = $p; $update = $update
        if (Get-Process victory -ErrorAction SilentlyContinue) {
            [Windows.MessageBox]::Show('The game or another precompile is running. Close it (or let it finish), then start precompiling.', 'Pelican') | Out-Null
            return
        }
        if (-not ($state.GameDir -and (Test-Path -LiteralPath (Join-Path $state.GameDir 'game_scarlett_master.exe')))) { [Windows.MessageBox]::Show('Choose the game folder first.', 'Pelican'); return }
        $p.Button.IsEnabled = $false; $ui.Next.IsEnabled = $false; $ui.Back.IsEnabled = $false
        Write-PelicanSettings
        $p.Began = Get-Date; $p.Step = 1; $p.Done = 0; $p.Total = $knownShaders
        # The time shown goes on between the preload's lines (one per 1,000 pipelines, about a minute and a half).
        $p.Tick = [Windows.Threading.DispatcherTimer]::new(); $p.Tick.Interval = [TimeSpan]::FromSeconds(1)
        $p.Tick.Add_Tick({ & $update }.GetNewClosure()); $p.Tick.Start()
        $p.Status.Text = 'Precompiling... you can leave the PC; the game is not started.'; $p.Status.Foreground = $amber
        $cmd = 'powershell -NoProfile -ExecutionPolicy Bypass -File "{0}" -Mode 1' -f (Join-Path $repo 'scripts\play-gta6-framegen.ps1')
        Start-Job2 $cmd @{ VICTORY_PRELOAD_ONLY = '1' } {
            param($l)
            $t = $l.Trim() -replace '^#\s*preload:\s*', ''
            switch -regex ($t) {
                '^(\d+) shaders in the cache, (\d+) do not translate' { $p.Done = [int]$Matches[1]; $p.Total = [int]$Matches[1]; break }
                '^(\d+) shaders in the cache, file (\d+) of (\d+) \((\d+) %' { $p.Done = [int]$Matches[1]; if ($p.Total -lt $p.Done) { $p.Total = [int]($p.Done / [math]::Max(0.01, [int]$Matches[4] / 100.0)) }; break }
                '^(\d+) shaders in the cache, \d+ s$' { $p.Done = [int]$Matches[1]; if ($p.Total -lt $p.Done) { $p.Total = $p.Done }; break }
                '^Pipeline warm-up' { $p.Step = 2; $p.Done = 0; $p.Total = 0; break }
                '^\d+ pipelines known, (\d+) to (make|warm)' { $p.Step = 2; $p.Done = 0; $p.Total = [int]$Matches[1]; break }
                '^(\d+) of (\d+), \d+ s$' { $p.Done = [int]$Matches[1]; $p.Total = [int]$Matches[2]; break }
                '^(\d+) made in \d+ s' { if ($p.Step -eq 2) { $p.Done = $p.Total }; break }
                '^into the pipeline library: (\d+) pipelines' { $p.Step = 3; $p.Done = 0; $p.Total = [int]$Matches[1]; break }
                '^(\d+) of (\d+) in the library, ' { $p.Done = [int]$Matches[1]; $p.Total = [int]$Matches[2]; break }
                '^(\d+) of (\d+) in the pipeline library in' { $p.Step = 3; $p.Done = $p.Total; break }
            }
            if ($t -notmatch '^\d{4}-\d\d-\d\dT') { $p.Log.Text = $t.Substring(0, [math]::Min(140, $t.Length)) }
            & $update
        }.GetNewClosure() {
            param($code)
            if ($p.Tick) { $p.Tick.Stop() }
            $p.Button.IsEnabled = $true; $ui.Next.IsEnabled = $true; $ui.Back.IsEnabled = $true
            $mins = ((Get-Date) - $p.Began).TotalMinutes
            if ($code -eq 0) {
                $p.Bar.Value = 1000; $p.Status.Text = ('Precompiled in {0:N0} minutes.' -f $mins); $p.Status.Foreground = $green
                $state.Precompiled = $true; Save-State
            } else { $p.Status.Text = "The precompile stopped (code $code). Start it again: it goes on where it was."; $p.Status.Foreground = $red }
            $p.Began = $null
        }.GetNewClosure()
    }.GetNewClosure() $true
    $card = New-Panel '24,20' '0,0,0,14'
    $inner = [Windows.Controls.StackPanel]::new()
    [void]$inner.Children.Add($p.Status)
    $chips = [Windows.Controls.WrapPanel]::new(); $chips.Margin = '0,6,0,8'
    foreach ($k in 0..2) {
        $chip = [Windows.Controls.Border]::new(); $chip.CornerRadius = '12'; $chip.Padding = '12,5'; $chip.Margin = '0,0,8,0'
        $chip.Background = & $brush '#1E2430'
        $chip.Child = New-Text ('{0}. {1}' -f ($k + 1), $stages[$k]) 12 $dim 'SemiBold' '0'
        [void]$chips.Children.Add($chip)
    }
    [void]$inner.Children.Add($chips)
    [void]$inner.Children.Add($p.Bar)
    [void]$inner.Children.Add($p.Times)
    [void]$inner.Children.Add((New-Row @($p.Button) '0,10,0,0'))
    $card.Child = $inner
    [void]$ui.Body.Children.Add($card)
    $p.Log.Margin = '4,0,0,0'
    [void]$ui.Body.Children.Add($p.Log)
    [void]$ui.Body.Children.Add((New-Text 'Pelican makes every shader the game has (step 1), then the pipelines the game uses (step 2), and stores those it needs while loading where it loads them from (step 3). What is done is kept: stopped, it goes on where it was.' 12.5 $dim 'Normal' '4,14,0,0'))
}

function Page6 {
    [void]$ui.Body.Children.Add((New-Text 'Pelican starts your game with DLSS and frame generation, the settings measured for a 6-core PC. In the game, F1 opens Pelican''s settings menu (DLSS, frame generation and more); what it saves is used at every start.' 14))
    $global:mode = 1
    $choices = @(
        @(1, 'Recommended', 'Series X, 1440p, DLSS Quality, frame generation'),
        @(4, 'More frames', 'Series X, 1440p, DLSS Performance, frame generation'),
        @(2, 'No frame generation', 'Series X, 1440p, DLSS Quality: lowest latency'),
        @(3, 'Series S', 'Lighter scenes, softer picture, frame generation')
    )
    $grid = [Windows.Controls.Primitives.UniformGrid]::new(); $grid.Columns = 2; $grid.Margin = '0,8,0,8'
    $tilesList = @()
    foreach ($c in $choices) {
        $t = New-Panel '18,14' '0,0,12,12'; $t.Cursor = 'Hand'; $t.Tag = $c[0]
        $st = [Windows.Controls.StackPanel]::new()
        [void]$st.Children.Add((New-Text $c[1] 15 $null 'SemiBold' '0,0,0,4'))
        [void]$st.Children.Add((New-Text $c[2] 12.5 $dim 'Normal' '0'))
        $t.Child = $st
        [void]$grid.Children.Add($t); $tilesList += $t
    }
    $paint = {
        foreach ($t in $tilesList) {
            if ($t.Tag -eq $global:mode) { $t.BorderBrush = $sunset; $t.BorderThickness = '2'; $t.Background = & $brush '#1D1826' }
            else { $t.BorderBrush = & $brush '#222A36'; $t.BorderThickness = '1'; $t.Background = & $brush '#151A22' }
        }
    }.GetNewClosure()
    foreach ($t in $tilesList) {
        $t.Add_MouseLeftButtonUp({ param($sender, $e) $global:mode = $sender.Tag; & $paint }.GetNewClosure())
    }
    & $paint
    [void]$ui.Body.Children.Add((New-Text 'START WITH' 11 $dim 'SemiBold' '2,10,0,0'))
    [void]$ui.Body.Children.Add($grid)
    $play = New-Button '  Play  ' {
        $mode = $global:mode
        Start-Process powershell.exe -ArgumentList @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', (Join-Path $repo 'scripts\play-gta6-framegen.ps1'), '-Mode', $mode) -WorkingDirectory $repo
        $win.Close()
    }.GetNewClosure() $true
    $play.FontSize = 18; $play.Padding = '48,12'
    [void]$ui.Body.Children.Add((New-Row @($play)))
    [void]$ui.Body.Children.Add((New-Text 'From now on, Pelican.exe in the Pelican folder starts the game. Run Pelican Setup.exe again after an update of Pelican or of the graphics driver.' 12 $dim 'Normal' '0,12,0,0'))
}

$ui.Back.Add_Click({ if ($current -gt 0) { Show-Page ($current - 1) } })
$ui.Next.Add_Click({ if ($current -lt $pages.Count - 1) { Show-Page ($current + 1) } else { $win.Close() } })
$win.Add_Closing({ Stop-Job2 })
# An error in a button's work is logged and shown; the window stays (an error in a handler ended the process before).
$errorLog = Join-Path $home_ 'logs\pelican-setup-errors.log'
$win.Dispatcher.Add_UnhandledException({
    param($sender, $e)
    $e.Handled = $true
    $err = $e.Exception
    while ($err.InnerException) { $err = $err.InnerException }
    $where = if ($err -is [Management.Automation.RuntimeException] -and $err.ErrorRecord.InvocationInfo) { ' (line ' + $err.ErrorRecord.InvocationInfo.ScriptLineNumber + ')' } else { '' }
    try {
        New-Item -ItemType Directory -Force (Split-Path $errorLog) | Out-Null
        Add-Content -LiteralPath $errorLog -Value ('{0:yyyy-MM-dd HH:mm:ss} page {1}: {2}{3}' -f (Get-Date), ($current + 1), $err.Message, $where)
    } catch { }
    [Windows.MessageBox]::Show("Something went wrong: $($err.Message)$where`n`nThe setup stays open. Details: $errorLog", 'Pelican Setup') | Out-Null
    $ui.Next.IsEnabled = $true; $ui.Back.IsEnabled = $true
})
Show-Page 0
[void]$win.ShowDialog()
