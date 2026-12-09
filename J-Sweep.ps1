Add-Type -AssemblyName PresentationFramework, PresentationCore, WindowsBase

# --- Unified Native Helpers: Dark Title Bar, Smooth F11 Fullscreen & Zero-Latency Audio ---
if (-not ("JSweepAudio" -as [type])) {
    try {
        Add-Type -TypeDefinition @"
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;

public class DarkTitleBar {
    [DllImport("dwmapi.dll", PreserveSig = true)]
    public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);
    public static void Apply(IntPtr hwnd) {
        int useDark = 1;
        if (DwmSetWindowAttribute(hwnd, 20, ref useDark, sizeof(int)) != 0) {
            DwmSetWindowAttribute(hwnd, 19, ref useDark, sizeof(int));
        }
    }
}

public class Win32FullScreen {
    private const int GWL_STYLE = -16;
    private const int WS_OVERLAPPEDWINDOW = 0x00CF0000;
    private const int WS_MAXIMIZE = 0x01000000;
    private const uint MONITOR_DEFAULTTONEAREST = 2;
    private const uint SWP_FRAMECHANGED = 0x0020;
    private const uint SWP_NOOWNERZORDER = 0x0200;
    private const int DWMWA_TRANSITIONS_FORCEDISABLED = 3;

    [StructLayout(LayoutKind.Sequential)]
    public struct POINT { public int X; public int Y; }

    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int Left; public int Top; public int Right; public int Bottom; }

    [StructLayout(LayoutKind.Sequential)]
    public struct WINDOWPLACEMENT {
        public int length;
        public int flags;
        public int showCmd;
        public POINT ptMinPosition;
        public POINT ptMaxPosition;
        public RECT rcNormalPosition;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MONITORINFO {
        public int cbSize;
        public RECT rcMonitor;
        public RECT rcWork;
        public uint dwFlags;
    }

    [DllImport("user32.dll")]
    private static extern int GetWindowLong(IntPtr hWnd, int nIndex);

    [DllImport("user32.dll")]
    private static extern int SetWindowLong(IntPtr hWnd, int nIndex, int dwNewLong);

    [DllImport("user32.dll")]
    private static extern bool GetWindowRect(IntPtr hWnd, out RECT lpRect);

    [DllImport("user32.dll")]
    private static extern bool GetWindowPlacement(IntPtr hWnd, ref WINDOWPLACEMENT lpwndpl);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPlacement(IntPtr hWnd, ref WINDOWPLACEMENT lpwndpl);

    [DllImport("user32.dll")]
    private static extern IntPtr MonitorFromWindow(IntPtr hwnd, uint dwFlags);

    [DllImport("user32.dll")]
    private static extern bool GetMonitorInfo(IntPtr hMonitor, ref MONITORINFO lpmi);

    [DllImport("user32.dll")]
    private static extern bool SetWindowPos(IntPtr hWnd, IntPtr hWndInsertAfter, int X, int Y, int cx, int cy, uint uFlags);

    [DllImport("user32.dll")]
    private static extern bool SetForegroundWindow(IntPtr hWnd);

    [DllImport("dwmapi.dll", PreserveSig = true)]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    private static int savedStyle;
    private static RECT savedRect;
    private static WINDOWPLACEMENT savedPlacement;
    private static bool isFull = false;

    public static void SetTransitionsDisabled(IntPtr hwnd, bool disable) {
        int val = disable ? 1 : 0;
        DwmSetWindowAttribute(hwnd, DWMWA_TRANSITIONS_FORCEDISABLED, ref val, sizeof(int));
    }

    private static void ApplyDarkFrame(IntPtr hwnd) {
        int useDark = 1;
        if (DwmSetWindowAttribute(hwnd, 20, ref useDark, sizeof(int)) != 0) {
            DwmSetWindowAttribute(hwnd, 19, ref useDark, sizeof(int));
        }
    }

    public static bool Toggle(IntPtr hwnd) {
        SetTransitionsDisabled(hwnd, true);
        if (!isFull) {
            savedStyle = GetWindowLong(hwnd, GWL_STYLE);
            GetWindowRect(hwnd, out savedRect);
            savedPlacement = new WINDOWPLACEMENT();
            savedPlacement.length = Marshal.SizeOf(typeof(WINDOWPLACEMENT));
            GetWindowPlacement(hwnd, ref savedPlacement);

            IntPtr monitor = MonitorFromWindow(hwnd, MONITOR_DEFAULTTONEAREST);
            MONITORINFO mi = new MONITORINFO();
            mi.cbSize = Marshal.SizeOf(typeof(MONITORINFO));
            GetMonitorInfo(monitor, ref mi);

            SetWindowLong(hwnd, GWL_STYLE, savedStyle & ~(WS_OVERLAPPEDWINDOW | WS_MAXIMIZE));
            SetWindowPos(hwnd, IntPtr.Zero,
                mi.rcMonitor.Left, mi.rcMonitor.Top,
                mi.rcMonitor.Right - mi.rcMonitor.Left,
                mi.rcMonitor.Bottom - mi.rcMonitor.Top,
                SWP_NOOWNERZORDER | SWP_FRAMECHANGED);

            isFull = true;
        } else {
            ApplyDarkFrame(hwnd);
            SetWindowLong(hwnd, GWL_STYLE, savedStyle);
            SetWindowPos(hwnd, IntPtr.Zero,
                savedRect.Left, savedRect.Top,
                savedRect.Right - savedRect.Left,
                savedRect.Bottom - savedRect.Top,
                SWP_NOOWNERZORDER | SWP_FRAMECHANGED);

            if ((savedStyle & WS_MAXIMIZE) != 0) {
                SetWindowPlacement(hwnd, ref savedPlacement);
            }
            SetForegroundWindow(hwnd);

            isFull = false;
        }
        return isFull;
    }
}

public class JSweepAudio {
    private const uint SND_ASYNC = 0x0001;
    private const uint SND_NODEFAULT = 0x0002;
    private const uint SND_MEMORY = 0x0004;
    private const int SR = 44100;

    [DllImport("winmm.dll", SetLastError = true)]
    private static extern bool PlaySound(IntPtr pszSound, IntPtr hmod, uint fdwSound);

    private static Dictionary<string, IntPtr> buffers = new Dictionary<string, IntPtr>();
    private static bool initialized = false;

    public static void Init() {
        if (initialized) return;
        Store("check",    BuildTick(820.0, 1260.0, 0.050, 0.82, 60.0, 0.25));
        Store("uncheck",  BuildTick(620.0, 410.0,  0.044, 0.72, 70.0, 0.15));
        Store("scan",     BuildTwoNote(659.25, 987.77, 0.052, 0.180, 0.72, 24.0));
        Store("clean",    BuildSweep(0.195, 0.85));
        Store("optimize", BuildTwoNote(587.33, 880.00, 0.056, 0.190, 0.72, 22.0));
        Store("done",     BuildSuccessChord());
        Store("warn",     BuildTwoNote(340.0, 270.0, 0.060, 0.165, 0.70, 28.0));
        Store("notify",   BuildTwoNote(523.25, 659.25, 0.045, 0.145, 0.50, 28.0));
        initialized = true;
    }

    public static void Play(string name) {
        IntPtr ptr;
        if (initialized && buffers.TryGetValue(name, out ptr) && ptr != IntPtr.Zero) {
            PlaySound(ptr, IntPtr.Zero, SND_MEMORY | SND_ASYNC | SND_NODEFAULT);
        }
    }

    public static void Dispose() {
        PlaySound(IntPtr.Zero, IntPtr.Zero, 0);
        foreach (var kv in buffers) {
            if (kv.Value != IntPtr.Zero) Marshal.FreeHGlobal(kv.Value);
        }
        buffers.Clear();
        initialized = false;
    }

    private static void Store(string key, double[] samples) {
        byte[] wav = EncodeWav(samples);
        IntPtr ptr = Marshal.AllocHGlobal(wav.Length);
        Marshal.Copy(wav, 0, ptr, wav.Length);
        buffers[key] = ptr;
    }

    private static double[] BuildTick(double fStart, double fEnd, double dur, double amp, double decay, double harmonic) {
        int n = (int)(SR * dur);
        double[] s = new double[n];
        double phase = 0.0;
        for (int i = 0; i < n; i++) {
            double t = (double)i / SR;
            double p = (double)i / n;
            double freq = fStart + (fEnd - fStart) * p;
            phase += 2.0 * Math.PI * freq / SR;
            double attack = Math.Min(1.0, t / 0.0018);
            double tail = Math.Min(1.0, (dur - t) / 0.003);
            double env = attack * tail * Math.Exp(-t * decay);
            double wave = Math.Sin(phase) + harmonic * Math.Sin(phase * 2.0);
            s[i] = wave * env * amp;
        }
        return s;
    }

    private static double[] BuildTwoNote(double f1, double f2, double offset2, double dur, double amp, double decay) {
        int n = (int)(SR * dur);
        double[] s = new double[n];
        for (int i = 0; i < n; i++) {
            double t = (double)i / SR;
            double v = 0.0;

            double a1 = Math.Min(1.0, t / 0.003);
            double e1 = a1 * Math.Exp(-t * decay);
            v += (Math.Sin(2.0 * Math.PI * f1 * t) + 0.16 * Math.Sin(4.0 * Math.PI * f1 * t)) * e1 * 0.72;

            if (t >= offset2) {
                double t2 = t - offset2;
                double a2 = Math.Min(1.0, t2 / 0.003);
                double e2 = a2 * Math.Exp(-t2 * (decay * 0.85));
                v += (Math.Sin(2.0 * Math.PI * f2 * t2) + 0.14 * Math.Sin(4.0 * Math.PI * f2 * t2)) * e2;
            }

            double tail = Math.Min(1.0, (dur - t) / 0.008);
            s[i] = v * tail * amp;
        }
        return s;
    }

    private static double[] BuildSweep(double dur, double amp) {
        int n = (int)(SR * dur);
        double[] s = new double[n];
        Random rng = new Random(42);
        double lp = 0.0;
        double phase = 0.0;
        for (int i = 0; i < n; i++) {
            double t = (double)i / SR;
            double p = (double)i / n;

            double raw = rng.NextDouble() * 2.0 - 1.0;
            double cutoff = 0.04 + 0.14 * Math.Sin(Math.PI * p);
            lp += cutoff * (raw - lp);
            double brushEnv = Math.Sin(Math.PI * p) * Math.Exp(-t * 10.0);

            double freq = 523.25 + (783.99 - 523.25) * Math.Pow(p, 0.75);
            phase += 2.0 * Math.PI * freq / SR;
            double toneEnv = Math.Min(1.0, t / 0.004) * Math.Exp(-t * 22.0);
            double tone = (Math.Sin(phase) + 0.15 * Math.Sin(phase * 2.0)) * toneEnv;

            double tail = Math.Min(1.0, (dur - t) / 0.008);
            s[i] = (lp * brushEnv * 0.65 + tone * 0.85) * tail * amp;
        }
        return s;
    }

    private static double[] BuildSuccessChord() {
        double dur = 0.34;
        int n = (int)(SR * dur);
        double[] s = new double[n];
        double[] freqs = { 523.25, 659.25, 783.99, 1046.50 };
        double[] starts = { 0.0, 0.048, 0.096, 0.144 };
        double[] weights = { 0.55, 0.60, 0.65, 0.45 };

        for (int i = 0; i < n; i++) {
            double t = (double)i / SR;
            double v = 0.0;
            for (int k = 0; k < freqs.Length; k++) {
                if (t >= starts[k]) {
                    double dt = t - starts[k];
                    double att = Math.Min(1.0, dt / 0.004);
                    double env = att * Math.Exp(-dt * 14.5);
                    v += (Math.Sin(2.0 * Math.PI * freqs[k] * dt) + 0.12 * Math.Sin(4.0 * Math.PI * freqs[k] * dt)) * env * weights[k];
                }
            }
            double tail = Math.Min(1.0, (dur - t) / 0.015);
            s[i] = v * tail * 0.58;
        }
        return s;
    }

    private static byte[] EncodeWav(double[] samples) {
        int dataLen = samples.Length * 2;
        byte[] wav = new byte[44 + dataLen];
        WriteAscii(wav, 0, "RIFF");
        WriteInt32(wav, 4, 36 + dataLen);
        WriteAscii(wav, 8, "WAVE");
        WriteAscii(wav, 12, "fmt ");
        WriteInt32(wav, 16, 16);
        WriteInt16(wav, 20, 1);
        WriteInt16(wav, 22, 1);
        WriteInt32(wav, 24, SR);
        WriteInt32(wav, 28, SR * 2);
        WriteInt16(wav, 32, 2);
        WriteInt16(wav, 34, 16);
        WriteAscii(wav, 36, "data");
        WriteInt32(wav, 40, dataLen);

        int idx = 44;
        for (int i = 0; i < samples.Length; i++) {
            double clamped = Math.Max(-1.0, Math.Min(1.0, samples[i]));
            short val = (short)(clamped * 32767.0);
            wav[idx++] = (byte)(val & 0xFF);
            wav[idx++] = (byte)((val >> 8) & 0xFF);
        }
        return wav;
    }

    private static void WriteAscii(byte[] b, int offset, string text) {
        for (int i = 0; i < text.Length; i++) b[offset + i] = (byte)text[i];
    }
    private static void WriteInt32(byte[] b, int offset, int v) {
        b[offset]     = (byte)(v & 0xFF);
        b[offset + 1] = (byte)((v >> 8) & 0xFF);
        b[offset + 2] = (byte)((v >> 16) & 0xFF);
        b[offset + 3] = (byte)((v >> 24) & 0xFF);
    }
    private static void WriteInt16(byte[] b, int offset, short v) {
        b[offset]     = (byte)(v & 0xFF);
        b[offset + 1] = (byte)((v >> 8) & 0xFF);
    }
}
"@
    } catch {}
}

try { [JSweepAudio]::Init() } catch {}

# --- Helper Functions ---
function Format-Size {
    param([long]$Bytes)
    if ($Bytes -ge 1GB) { return "{0:N2} GB" -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return "{0:N1} MB" -f ($Bytes / 1MB) }
    if ($Bytes -ge 1KB) { return "{0:N0} KB" -f ($Bytes / 1KB) }
    return "$Bytes B"
}

function Get-FolderSize {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return [long]0 }
    try {
        $sum = (Get-ChildItem -LiteralPath $Path -File -Recurse -Force -ErrorAction SilentlyContinue | Measure-Object -Property Length -Sum).Sum
        if ($null -eq $sum) { return [long]0 }
        return [long]$sum
    } catch { return [long]0 }
}

function Clear-FolderSafe {
    param([string]$Path)
    if (-not (Test-Path -LiteralPath $Path)) { return }
    Get-ChildItem -LiteralPath $Path -Force -ErrorAction SilentlyContinue | ForEach-Object {
        Remove-Item -LiteralPath $_.FullName -Recurse -Force -ErrorAction SilentlyContinue
    }
}

function Get-BrowserCachePaths {
    $paths = @()
    $browsers = @(
        "$env:LOCALAPPDATA\Google\Chrome\User Data",
        "$env:LOCALAPPDATA\Microsoft\Edge\User Data",
        "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"
    )
    foreach ($base in $browsers) {
        if (Test-Path -LiteralPath $base) {
            $profiles = Get-ChildItem -LiteralPath $base -Directory -ErrorAction SilentlyContinue |
                Where-Object { $_.Name -eq "Default" -or $_.Name -like "Profile *" }
            foreach ($prof in $profiles) {
                foreach ($sub in @("Cache", "Code Cache", "GPUCache")) {
                    $target = Join-Path $prof.FullName $sub
                    if (Test-Path -LiteralPath $target) { $paths += $target }
                }
            }
        }
    }
    return $paths
}

function Get-RunningBrowsers {
    $map = [ordered]@{
        "chrome" = "Chrome"
        "msedge" = "Edge"
        "brave"  = "Brave"
    }
    $found = @()
    foreach ($proc in $map.Keys) {
        if (Get-Process -Name $proc -ErrorAction SilentlyContinue) {
            $found += $map[$proc]
        }
    }
    return $found
}

function Get-AppCachePaths {
    $candidates = @(
        "$env:APPDATA\discord\Cache",
        "$env:APPDATA\discord\Code Cache",
        "$env:APPDATA\discord\GPUCache",
        "$env:APPDATA\Code\Cache",
        "$env:APPDATA\Code\CachedData",
        "$env:APPDATA\Code\GPUCache",
        "$env:APPDATA\Microsoft\Teams\Cache",
        "$env:APPDATA\Microsoft\Teams\GPUCache",
        "$env:LOCALAPPDATA\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\EBWebView\Default\Cache"
    )
    return $candidates | Where-Object { Test-Path -LiteralPath $_ }
}

function Get-RecycleBinBytes {
    [long]$total = 0
    $drives = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction SilentlyContinue
    foreach ($d in $drives) {
        $rbPath = $d.DeviceID + '\$Recycle.Bin'
        $total += Get-FolderSize -Path $rbPath
    }
    return $total
}

# --- Dark Mode XAML UI (Win 10 & Win 11 Compatible) ---
[xml]$xaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="J-Sweep - Drive &amp; Cache Utility" Height="650" Width="980"
        MinHeight="540" MinWidth="840"
        WindowStartupLocation="CenterScreen" WindowState="Maximized" ResizeMode="CanResize"
        Background="#111114" Foreground="#F4F4F5" FontFamily="Segoe UI">

    <Window.Resources>
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E4E4E7"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="HorizontalAlignment" Value="Stretch"/>
            <Setter Property="HorizontalContentAlignment" Value="Stretch"/>
            <Setter Property="VerticalContentAlignment" Value="Center"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <Border x:Name="rowBg" Background="Transparent" CornerRadius="6" Padding="10,8" Margin="0,2,0,2">
                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="Auto"/>
                                    <ColumnDefinition Width="*"/>
                                </Grid.ColumnDefinitions>
                                <Border x:Name="box" Grid.Column="0" Width="16" Height="16" CornerRadius="4"
                                        Background="#141419" BorderBrush="#52525B" BorderThickness="1.5"
                                        VerticalAlignment="Center" Margin="0,0,10,0">
                                    <Path x:Name="checkMark" Data="M 0,4 L 3,7 L 8.5,1"
                                          Stroke="#FFFFFF" StrokeThickness="2"
                                          StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round"
                                          Stretch="None" HorizontalAlignment="Center" VerticalAlignment="Center"
                                          Visibility="Collapsed"/>
                                </Border>
                                <ContentPresenter Grid.Column="1" VerticalAlignment="Center" HorizontalAlignment="Stretch"/>
                            </Grid>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="rowBg" Property="Background" Value="#23232C"/>
                                <Setter TargetName="box" Property="BorderBrush" Value="#71717A"/>
                            </Trigger>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="box" Property="Background" Value="#2563EB"/>
                                <Setter TargetName="box" Property="BorderBrush" Value="#38BDF8"/>
                                <Setter TargetName="checkMark" Property="Visibility" Value="Visible"/>
                            </Trigger>
                            <MultiTrigger>
                                <MultiTrigger.Conditions>
                                    <Condition Property="IsChecked" Value="True"/>
                                    <Condition Property="IsMouseOver" Value="True"/>
                                </MultiTrigger.Conditions>
                                <Setter TargetName="box" Property="Background" Value="#3B82F6"/>
                                <Setter TargetName="box" Property="BorderBrush" Value="#7DD3FC"/>
                            </MultiTrigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="SizePill" TargetType="Border">
            <Setter Property="Background" Value="#121216"/>
            <Setter Property="BorderBrush" Value="#27272A"/>
            <Setter Property="BorderThickness" Value="1"/>
            <Setter Property="CornerRadius" Value="4"/>
            <Setter Property="Padding" Value="8,2"/>
            <Setter Property="Margin" Value="10,0,0,0"/>
            <Setter Property="VerticalAlignment" Value="Center"/>
            <Setter Property="MinWidth" Value="70"/>
        </Style>

        <Style x:Key="SizeText" TargetType="TextBlock">
            <Setter Property="FontFamily" Value="Consolas"/>
            <Setter Property="FontSize" Value="11.5"/>
            <Setter Property="Foreground" Value="#71717A"/>
            <Setter Property="HorizontalAlignment" Value="Center"/>
            <Setter Property="VerticalAlignment" Value="Center"/>
        </Style>

        <Style TargetType="Button">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontSize" Value="13"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="10,9"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="border" Background="{TemplateBinding Background}"
                                CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.86"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.72"/>
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="border" Property="Opacity" Value="0.55"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ProgressBar">
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ProgressBar">
                        <Grid>
                            <Border x:Name="PART_Track" Background="{TemplateBinding Background}" CornerRadius="6"/>
                            <Border x:Name="PART_Indicator" HorizontalAlignment="Left" Background="{TemplateBinding Foreground}" CornerRadius="6"/>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ScrollBar">
            <Setter Property="Background" Value="Transparent"/>
            <Style.Triggers>
                <Trigger Property="Orientation" Value="Vertical">
                    <Setter Property="Width" Value="8"/>
                    <Setter Property="MinWidth" Value="8"/>
                    <Setter Property="Template">
                        <Setter.Value>
                            <ControlTemplate TargetType="ScrollBar">
                                <Grid Background="Transparent" Margin="0,2,0,2">
                                    <Track x:Name="PART_Track" IsDirectionReversed="True">
                                        <Track.DecreaseRepeatButton>
                                            <RepeatButton Command="ScrollBar.PageUpCommand" Opacity="0" Focusable="False"/>
                                        </Track.DecreaseRepeatButton>
                                        <Track.Thumb>
                                            <Thumb>
                                                <Thumb.Template>
                                                    <ControlTemplate TargetType="Thumb">
                                                        <Border x:Name="thumbBorder" Background="#3F3F46" CornerRadius="3" Margin="1,0,1,0"/>
                                                        <ControlTemplate.Triggers>
                                                            <Trigger Property="IsMouseOver" Value="True">
                                                                <Setter TargetName="thumbBorder" Property="Background" Value="#71717A"/>
                                                            </Trigger>
                                                            <Trigger Property="IsDragging" Value="True">
                                                                <Setter TargetName="thumbBorder" Property="Background" Value="#38BDF8"/>
                                                            </Trigger>
                                                        </ControlTemplate.Triggers>
                                                    </ControlTemplate>
                                                </Thumb.Template>
                                            </Thumb>
                                        </Track.Thumb>
                                        <Track.IncreaseRepeatButton>
                                            <RepeatButton Command="ScrollBar.PageDownCommand" Opacity="0" Focusable="False"/>
                                        </Track.IncreaseRepeatButton>
                                    </Track>
                                </Grid>
                            </ControlTemplate>
                        </Setter.Value>
                    </Setter>
                </Trigger>
            </Style.Triggers>
        </Style>
    </Window.Resources>

    <Grid x:Name="RootGrid" Margin="18,14,18,16">
        <Grid.LayoutTransform>
            <ScaleTransform x:Name="RootScale" ScaleX="1" ScaleY="1"/>
        </Grid.LayoutTransform>
        <Grid.RowDefinitions>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="Auto"/>
            <RowDefinition Height="*"/>
        </Grid.RowDefinitions>

        <!-- J-Sweep Header -->
        <Grid Grid.Row="0" Margin="2,0,2,12">
            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                <TextBlock Text="J-SWEEP" FontSize="20" FontWeight="Bold" Foreground="#38BDF8"/>
                <TextBlock Text="  |  Smart Drive &amp; Cache Utility" FontSize="13" Foreground="#A1A1AA" VerticalAlignment="Center"/>
            </StackPanel>
            <TextBlock Text="by Jay" HorizontalAlignment="Right" VerticalAlignment="Center" FontSize="12" Foreground="#71717A"/>
        </Grid>

        <!-- Storage Card -->
        <Border Grid.Row="1" Background="#1A1A20" BorderBrush="#27272A" BorderThickness="1" CornerRadius="8" Padding="14,12" Margin="0,0,0,12">
            <StackPanel>
                <Grid Margin="0,0,0,7">
                    <TextBlock Text="Local Disk (C:) Storage Usage" FontSize="14" FontWeight="Bold" Foreground="#FFFFFF"/>
                    <TextBlock x:Name="TxtDriveInfo" HorizontalAlignment="Right" FontSize="13" Foreground="#D4D4D8" Text="Loading..."/>
                </Grid>
                <ProgressBar x:Name="BarDrive" Height="13" Minimum="0" Maximum="100" Value="0" Background="#27272A" Foreground="#22C55E"/>
                <TextBlock x:Name="TxtDriveStatus" Margin="0,7,0,0" FontSize="12" Foreground="#A1A1AA" Text="Checking system drive..."/>
            </StackPanel>
        </Border>

        <!-- 2-Column Workspace -->
        <Grid Grid.Row="2">
            <Grid.ColumnDefinitions>
                <ColumnDefinition Width="1.22*"/>
                <ColumnDefinition Width="12"/>
                <ColumnDefinition Width="1*"/>
            </Grid.ColumnDefinitions>

            <!-- Left Column: Cleanup Targets + 3 Actions -->
            <Grid Grid.Column="0">
                <Grid.RowDefinitions>
                    <RowDefinition Height="*"/>
                    <RowDefinition Height="Auto"/>
                    <RowDefinition Height="Auto"/>
                </Grid.RowDefinitions>

                <!-- Checkboxes Card -->
                <Border Grid.Row="0" Background="#1A1A20" BorderBrush="#27272A" BorderThickness="1" CornerRadius="8" Padding="14,12">
                    <Grid>
                        <Grid.RowDefinitions>
                            <RowDefinition Height="Auto"/>
                            <RowDefinition Height="*"/>
                        </Grid.RowDefinitions>

                        <Grid Grid.Row="0" Margin="2,0,2,8">
                            <TextBlock Text="Cleanup Targets" FontSize="14" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center"/>
                            <TextBlock x:Name="TxtSelSummary" HorizontalAlignment="Right" VerticalAlignment="Center" FontSize="11.5" Foreground="#71717A" Text="None selected"/>
                        </Grid>

                        <ScrollViewer Grid.Row="1" VerticalScrollBarVisibility="Auto" HorizontalScrollBarVisibility="Disabled">
                            <StackPanel>
                                <CheckBox x:Name="ChkRecycle" IsChecked="False">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Text="Clean Recycle Bin" VerticalAlignment="Center"/>
                                        <Border Grid.Column="1" Style="{StaticResource SizePill}"><TextBlock x:Name="LblRecycle" Style="{StaticResource SizeText}" Text="--"/></Border>
                                    </Grid>
                                </CheckBox>

                                <CheckBox x:Name="ChkBrowser" IsChecked="False">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Text="Clean Browser Cache" VerticalAlignment="Center"/>
                                        <Border Grid.Column="1" Style="{StaticResource SizePill}"><TextBlock x:Name="LblBrowser" Style="{StaticResource SizeText}" Text="--"/></Border>
                                    </Grid>
                                </CheckBox>

                                <CheckBox x:Name="ChkTemp" IsChecked="False">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Text="Clean Temporary Files" VerticalAlignment="Center"/>
                                        <Border Grid.Column="1" Style="{StaticResource SizePill}"><TextBlock x:Name="LblTemp" Style="{StaticResource SizeText}" Text="--"/></Border>
                                    </Grid>
                                </CheckBox>

                                <CheckBox x:Name="ChkApps" IsChecked="False">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Text="Clean Application Caches" VerticalAlignment="Center"/>
                                        <Border Grid.Column="1" Style="{StaticResource SizePill}"><TextBlock x:Name="LblApps" Style="{StaticResource SizeText}" Text="--"/></Border>
                                    </Grid>
                                </CheckBox>

                                <CheckBox x:Name="ChkGPU" IsChecked="False">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Text="Clean GPU Driver Installer Leftovers" VerticalAlignment="Center"/>
                                        <Border Grid.Column="1" Style="{StaticResource SizePill}"><TextBlock x:Name="LblGPU" Style="{StaticResource SizeText}" Text="--"/></Border>
                                    </Grid>
                                </CheckBox>

                                <CheckBox x:Name="ChkShader" IsChecked="False">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Text="Clean DirectX Shader Cache &amp; System Crash Dumps" VerticalAlignment="Center"/>
                                        <Border Grid.Column="1" Style="{StaticResource SizePill}"><TextBlock x:Name="LblShader" Style="{StaticResource SizeText}" Text="--"/></Border>
                                    </Grid>
                                </CheckBox>

                                <CheckBox x:Name="ChkUpdate" IsChecked="False">
                                    <Grid>
                                        <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                                        <TextBlock Grid.Column="0" Text="Clean Windows Update &amp; Delivery Optimization Cache" VerticalAlignment="Center"/>
                                        <Border Grid.Column="1" Style="{StaticResource SizePill}"><TextBlock x:Name="LblUpdate" Style="{StaticResource SizeText}" Text="--"/></Border>
                                    </Grid>
                                </CheckBox>
                            </StackPanel>
                        </ScrollViewer>
                    </Grid>
                </Border>

                <!-- Primary Actions -->
                <Grid Grid.Row="1" Margin="0,10,0,0">
                    <Grid.ColumnDefinitions>
                        <ColumnDefinition Width="*"/>
                        <ColumnDefinition Width="10"/>
                        <ColumnDefinition Width="*"/>
                    </Grid.ColumnDefinitions>
                    <Button x:Name="BtnScan" Grid.Column="0" Content="Analyze &amp; Scan Space" Background="#2563EB"/>
                    <Button x:Name="BtnClean" Grid.Column="2" Content="Clean Selected Items" Background="#16A34A"/>
                </Grid>

                <!-- Drive Optimization Action -->
                <Button x:Name="BtnTrim" Grid.Row="2" Margin="0,8,0,0" Content="Optimize Drive" Background="#27272A" FontSize="12.5" Padding="8,8"/>
            </Grid>

            <!-- Right Column: Activity Log -->
            <Border Grid.Column="2" Background="#0B0B0E" CornerRadius="8" Padding="12" BorderBrush="#27272A" BorderThickness="1">
                <Grid>
                    <Grid.RowDefinitions>
                        <RowDefinition Height="Auto"/>
                        <RowDefinition Height="*"/>
                    </Grid.RowDefinitions>

                    <TextBlock Grid.Row="0" Text="ACTIVITY LOG" FontSize="11" FontWeight="Bold" Foreground="#71717A" Margin="2,0,0,8"/>

                    <TextBox x:Name="TxtLog" Grid.Row="1" Background="Transparent" Foreground="#D4D4D8" BorderThickness="0"
                             FontFamily="Consolas" FontSize="11.5" IsReadOnly="True" TextWrapping="Wrap"
                             VerticalScrollBarVisibility="Auto"/>
                </Grid>
            </Border>
        </Grid>
    </Grid>
</Window>
"@

$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)

# Global crash guard so unexpected errors never silently close the app
$window.Dispatcher.Add_UnhandledException({
    param($sender, $e)
    $e.Handled = $true
    try {
        if ($null -ne $TxtLog) {
            $time = (Get-Date).ToString("hh:mm:ss tt")
            $TxtLog.AppendText("[$time] Handled error: $($e.Exception.Message)`r`n")
            $TxtLog.ScrollToEnd()
        }
    } catch {}
})

# Apply Native Dark Title Bar & Clean Up Audio on Close
$window.Add_SourceInitialized({
    try {
        $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($window)).Handle
        [DarkTitleBar]::Apply($hwnd)
    } catch {}
})
$window.Add_Closed({
    try { [JSweepAudio]::Dispose() } catch {}
})

# Grab UI Controls
$RootGrid       = $window.FindName("RootGrid")
$RootScale      = $window.FindName("RootScale")
$TxtDriveInfo   = $window.FindName("TxtDriveInfo")
$BarDrive       = $window.FindName("BarDrive")
$TxtDriveStatus = $window.FindName("TxtDriveStatus")
$TxtSelSummary  = $window.FindName("TxtSelSummary")
$ChkTemp        = $window.FindName("ChkTemp")
$ChkBrowser     = $window.FindName("ChkBrowser")
$ChkUpdate      = $window.FindName("ChkUpdate")
$ChkShader      = $window.FindName("ChkShader")
$ChkApps        = $window.FindName("ChkApps")
$ChkRecycle     = $window.FindName("ChkRecycle")
$ChkGPU         = $window.FindName("ChkGPU")
$LblTemp        = $window.FindName("LblTemp")
$LblBrowser     = $window.FindName("LblBrowser")
$LblUpdate      = $window.FindName("LblUpdate")
$LblShader      = $window.FindName("LblShader")
$LblApps        = $window.FindName("LblApps")
$LblRecycle     = $window.FindName("LblRecycle")
$LblGPU         = $window.FindName("LblGPU")
$BtnScan        = $window.FindName("BtnScan")
$BtnClean       = $window.FindName("BtnClean")
$BtnTrim        = $window.FindName("BtnTrim")
$TxtLog         = $window.FindName("TxtLog")

$script:hasScanned = $false
$script:sizes = @{
    Temp    = [long]0
    Browser = [long]0
    Update  = [long]0
    Shader  = [long]0
    Apps    = [long]0
    Recycle = [long]0
    GPU     = [long]0
}

function Play-Sfx {
    param([string]$Name)
    try { [JSweepAudio]::Play($Name) } catch {}
}

# Custom J-Sweep Dark Modal Dialog (Zero Windows Error Beep)
$script:dlgResult = $false
$script:activeDlg = $null

function Show-DarkDialog {
    param(
        [string]$Title,
        [string]$Message,
        [string]$PrimaryText = "Continue",
        [string]$SecondaryText = "",
        [string]$AccentColor = "#38BDF8",
        [string]$PrimaryBg = "#2563EB"
    )

    [xml]$dlgXaml = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        WindowStyle="None" AllowsTransparency="True" Background="Transparent"
        ShowInTaskbar="False" ResizeMode="NoResize" SizeToContent="WidthAndHeight"
        WindowStartupLocation="CenterOwner" FontFamily="Segoe UI">
    <Window.Resources>
        <Style TargetType="Button">
            <Setter Property="Foreground" Value="#FFFFFF"/>
            <Setter Property="FontSize" Value="12.5"/>
            <Setter Property="FontWeight" Value="SemiBold"/>
            <Setter Property="Padding" Value="16,8"/>
            <Setter Property="BorderThickness" Value="0"/>
            <Setter Property="Cursor" Value="Hand"/>
            <Setter Property="FocusVisualStyle" Value="{x:Null}"/>
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="border" Background="{TemplateBinding Background}"
                                CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.86"/>
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="border" Property="Opacity" Value="0.72"/>
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
    </Window.Resources>

    <Border Margin="18" Width="420" Background="#18181D" BorderBrush="#2E2E38" BorderThickness="1" CornerRadius="10" Padding="20,18">
        <Border.LayoutTransform>
            <ScaleTransform x:Name="DlgScale" ScaleX="1" ScaleY="1"/>
        </Border.LayoutTransform>
        <Border.Effect>
            <DropShadowEffect BlurRadius="22" ShadowDepth="6" Opacity="0.65" Color="#000000"/>
        </Border.Effect>
        <StackPanel>
            <Grid Margin="0,0,0,10">
                <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                    <Ellipse x:Name="DlgDot" Width="8" Height="8" Fill="#38BDF8" VerticalAlignment="Center" Margin="0,1,9,0"/>
                    <TextBlock x:Name="DlgTitle" FontSize="15" FontWeight="Bold" Foreground="#FFFFFF" VerticalAlignment="Center"/>
                </StackPanel>
                <TextBlock Text="J-SWEEP" HorizontalAlignment="Right" VerticalAlignment="Center" FontSize="10.5" FontWeight="Bold" Foreground="#52525B"/>
            </Grid>

            <TextBlock x:Name="DlgMessage" FontSize="13" Foreground="#D4D4D8" TextWrapping="Wrap" LineHeight="20" Margin="0,2,0,18"/>

            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                <Button x:Name="BtnDlgSecondary" Background="#27272A" Foreground="#E4E4E7" Margin="0,0,8,0" Visibility="Collapsed"/>
                <Button x:Name="BtnDlgPrimary" Background="#2563EB"/>
            </StackPanel>
        </StackPanel>
    </Border>
</Window>
"@

    $dlgReader = New-Object System.Xml.XmlNodeReader $dlgXaml
    $script:activeDlg = [Windows.Markup.XamlReader]::Load($dlgReader)
    $script:activeDlg.Owner = $window
    $script:dlgResult = $false

    $bc = New-Object System.Windows.Media.BrushConverter
    $script:activeDlg.FindName("DlgDot").Fill = $bc.ConvertFromString($AccentColor)
    $script:activeDlg.FindName("DlgTitle").Text = $Title
    $script:activeDlg.FindName("DlgMessage").Text = $Message

    $btnPrimary   = $script:activeDlg.FindName("BtnDlgPrimary")
    $btnSecondary = $script:activeDlg.FindName("BtnDlgSecondary")
    $btnPrimary.Content    = $PrimaryText
    $btnPrimary.Background = $bc.ConvertFromString($PrimaryBg)

    if (-not [string]::IsNullOrEmpty($SecondaryText)) {
        $btnSecondary.Content = $SecondaryText
        $btnSecondary.Visibility = [System.Windows.Visibility]::Visible
    }

    $dlgScale = $script:activeDlg.FindName("DlgScale")
    if ($null -ne $RootScale -and $RootScale.ScaleX -gt 0) {
        $sv = [math]::Max(0.95, [math]::Min(1.35, $RootScale.ScaleX))
        $dlgScale.ScaleX = $sv
        $dlgScale.ScaleY = $sv
    }

    $btnPrimary.Add_Click({
        $script:dlgResult = $true
        $script:activeDlg.Close()
    })
    $btnSecondary.Add_Click({
        Play-Sfx "uncheck"
        $script:dlgResult = $false
        $script:activeDlg.Close()
    })
    $script:activeDlg.Add_PreviewKeyDown({
        param($sender, $e)
        if ($e.Key -eq [System.Windows.Input.Key]::Escape) {
            Play-Sfx "uncheck"
            $script:dlgResult = $false
            $script:activeDlg.Close()
            $e.Handled = $true
        } elseif ($e.Key -eq [System.Windows.Input.Key]::Enter) {
            $script:dlgResult = $true
            $script:activeDlg.Close()
            $e.Handled = $true
        }
    })
    $script:activeDlg.Add_MouseLeftButtonDown({
        try { $script:activeDlg.DragMove() } catch {}
    })

    if ($null -ne $RootGrid) { $RootGrid.Opacity = 0.42 }
    try {
        Play-Sfx "notify"
        $script:activeDlg.ShowDialog() | Out-Null
    } finally {
        if ($null -ne $RootGrid) { $RootGrid.Opacity = 1.0 }
        $script:activeDlg = $null
    }
    return $script:dlgResult
}

function Update-UI {
    [System.Windows.Threading.Dispatcher]::CurrentDispatcher.Invoke([Action]{}, [System.Windows.Threading.DispatcherPriority]::Background)
}

function Write-Log {
    param([string]$Msg)
    $time = (Get-Date).ToString("hh:mm:ss tt")
    $TxtLog.AppendText("[$time] $Msg`r`n")
    $TxtLog.ScrollToEnd()
    Update-UI
}

function Set-SizeLabel {
    param($Label, [long]$Bytes)
    $Label.Text = Format-Size $Bytes
    if ($Bytes -gt 0) {
        $Label.Foreground = "#38BDF8"
    } else {
        $Label.Foreground = "#71717A"
    }
    Update-UI
}

function Set-CleanedLabel {
    param($Label, [string]$Text = "Cleaned")
    $Label.Text = $Text
    $Label.Foreground = "#4ADE80"
    Update-UI
}

function Update-SelectionSummary {
    $count = 0
    [long]$bytes = 0
    if ($ChkTemp.IsChecked)    { $count++; $bytes += $script:sizes.Temp }
    if ($ChkBrowser.IsChecked) { $count++; $bytes += $script:sizes.Browser }
    if ($ChkUpdate.IsChecked)  { $count++; $bytes += $script:sizes.Update }
    if ($ChkShader.IsChecked)  { $count++; $bytes += $script:sizes.Shader }
    if ($ChkApps.IsChecked)    { $count++; $bytes += $script:sizes.Apps }
    if ($ChkRecycle.IsChecked) { $count++; $bytes += $script:sizes.Recycle }
    if ($ChkGPU.IsChecked)     { $count++; $bytes += $script:sizes.GPU }

    if ($count -eq 0) {
        $TxtSelSummary.Text = "None selected"
        $TxtSelSummary.Foreground = "#71717A"
    } elseif ($script:hasScanned) {
        $TxtSelSummary.Text = "$count selected ($(Format-Size $bytes))"
        $TxtSelSummary.Foreground = "#38BDF8"
    } else {
        $TxtSelSummary.Text = "$count selected"
        $TxtSelSummary.Foreground = "#38BDF8"
    }
    Update-UI
}

# Distinct tactile sound for checkbox tick vs untick
foreach ($cb in @($ChkTemp, $ChkBrowser, $ChkUpdate, $ChkShader, $ChkApps, $ChkRecycle, $ChkGPU)) {
    $cb.Add_Checked({
        Play-Sfx "check"
        Update-SelectionSummary
    })
    $cb.Add_Unchecked({
        Play-Sfx "uncheck"
        Update-SelectionSummary
    })
}

function Set-ButtonsEnabled {
    param([bool]$State)
    $BtnScan.IsEnabled  = $State
    $BtnClean.IsEnabled = $State
    $BtnTrim.IsEnabled  = $State
    Update-UI
}

function Update-DriveBar {
    param([switch]$Animate)
    $c = Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'"
    $total = [double]$c.Size
    $free  = [double]$c.FreeSpace
    $used  = $total - $free
    $pct   = [math]::Round(($used / $total) * 100, 1)

    $TxtDriveInfo.Text = "$(Format-Size $used) used / $(Format-Size $total) ($pct%)"

    if ($pct -ge 75) {
        $BarDrive.Foreground = "#EF4444"
        $TxtDriveStatus.Text = "Free: $(Format-Size $free) - High usage. Cleanup is recommended to keep your system fast."
        $TxtDriveStatus.Foreground = "#FCA5A5"
    } elseif ($pct -ge 60) {
        $BarDrive.Foreground = "#F59E0B"
        $TxtDriveStatus.Text = "Free: $(Format-Size $free) - Moderate usage. Regular cleanup keeps Windows responsive."
        $TxtDriveStatus.Foreground = "#FCD34D"
    } else {
        $BarDrive.Foreground = "#22C55E"
        $TxtDriveStatus.Text = "Free: $(Format-Size $free) - Healthy free space."
        $TxtDriveStatus.Foreground = "#86EFAC"
    }

    if ($Animate) {
        $anim = New-Object System.Windows.Media.Animation.DoubleAnimation
        $anim.To = $pct
        $anim.Duration = New-Object System.Windows.Duration ([TimeSpan]::FromMilliseconds(650))
        $ease = New-Object System.Windows.Media.Animation.CubicEase
        $ease.EasingMode = [System.Windows.Media.Animation.EasingMode]::EaseOut
        $anim.EasingFunction = $ease
        $BarDrive.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, $anim)
    } else {
        $BarDrive.BeginAnimation([System.Windows.Controls.Primitives.RangeBase]::ValueProperty, $null)
        $BarDrive.Value = $pct
    }
    Update-UI
}

# --- Action 1: Analyze & Scan Space ---
$BtnScan.Add_Click({
    Play-Sfx "scan"
    $BtnScan.Content = "Scanning..."
    Set-ButtonsEnabled $false
    try {
        Write-Log "Analyzing cleanup targets on Local Disk (C:)..."

        foreach ($lbl in @($LblRecycle, $LblBrowser, $LblTemp, $LblApps, $LblGPU, $LblShader, $LblUpdate)) {
            $lbl.Text = "..."
            $lbl.Foreground = "#71717A"
        }
        Update-UI

        $sRecycle = Get-RecycleBinBytes
        $script:sizes.Recycle = $sRecycle
        Set-SizeLabel $LblRecycle $sRecycle

        [long]$sBrowser = 0
        foreach ($p in (Get-BrowserCachePaths)) { $sBrowser += Get-FolderSize $p }
        $script:sizes.Browser = $sBrowser
        Set-SizeLabel $LblBrowser $sBrowser

        $sTemp = (Get-FolderSize $env:TEMP) + (Get-FolderSize "$env:SystemRoot\Temp")
        $script:sizes.Temp = $sTemp
        Set-SizeLabel $LblTemp $sTemp

        [long]$sApps = 0
        foreach ($p in (Get-AppCachePaths)) { $sApps += Get-FolderSize $p }
        $script:sizes.Apps = $sApps
        Set-SizeLabel $LblApps $sApps

        $sGPU = (Get-FolderSize "C:\NVIDIA") + (Get-FolderSize "C:\AMD")
        $script:sizes.GPU = $sGPU
        Set-SizeLabel $LblGPU $sGPU

        $sShader = (Get-FolderSize "$env:LOCALAPPDATA\D3DSCache") +
                   (Get-FolderSize "$env:LOCALAPPDATA\CrashDumps") +
                   (Get-FolderSize "$env:SystemRoot\Minidump")
        $script:sizes.Shader = $sShader
        Set-SizeLabel $LblShader $sShader

        $sUpdate = (Get-FolderSize "$env:SystemRoot\SoftwareDistribution\Download") +
                   (Get-FolderSize "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache")
        $script:sizes.Update = $sUpdate
        Set-SizeLabel $LblUpdate $sUpdate

        $script:hasScanned = $true
        Update-SelectionSummary

        [long]$totalFound = $sTemp + $sBrowser + $sUpdate + $sShader + $sApps + $sRecycle + $sGPU
        [long]$selectedTotal = 0
        if ($ChkTemp.IsChecked)    { $selectedTotal += $sTemp }
        if ($ChkBrowser.IsChecked) { $selectedTotal += $sBrowser }
        if ($ChkUpdate.IsChecked)  { $selectedTotal += $sUpdate }
        if ($ChkShader.IsChecked)  { $selectedTotal += $sShader }
        if ($ChkApps.IsChecked)    { $selectedTotal += $sApps }
        if ($ChkRecycle.IsChecked) { $selectedTotal += $sRecycle }
        if ($ChkGPU.IsChecked)     { $selectedTotal += $sGPU }

        if ($totalFound -eq 0) {
            Write-Log "Scan complete. No significant temporary files or caches were found."
        } elseif ($selectedTotal -eq 0) {
            Write-Log "Scan complete. Found $(Format-Size $totalFound) of reclaimable space. Tick the checkboxes on the left to choose what to remove, then click 'Clean Selected Items'."
        } else {
            Write-Log "Scan complete. Found $(Format-Size $totalFound) total ($(Format-Size $selectedTotal) selected). Review your checkboxes and click 'Clean Selected Items' to proceed."
        }
        Play-Sfx "done"
    } catch {
        Write-Log "Scan warning: $($_.Exception.Message)"
        Play-Sfx "warn"
    } finally {
        $BtnScan.Content = "Analyze & Scan Space"
        Set-ButtonsEnabled $true
    }
})

# --- Action 2: Clean Selected Items ---
$BtnClean.Add_Click({
    if (-not ($ChkTemp.IsChecked -or $ChkBrowser.IsChecked -or $ChkUpdate.IsChecked -or
              $ChkShader.IsChecked -or $ChkApps.IsChecked -or $ChkRecycle.IsChecked -or $ChkGPU.IsChecked)) {
        Show-DarkDialog -Title "No Items Selected" `
            -Message "Please tick at least one cleanup target on the left before cleaning." `
            -PrimaryText "Got it" | Out-Null
        return
    }

    # Open Browser Detector
    if ($ChkBrowser.IsChecked) {
        $running = Get-RunningBrowsers
        if ($running.Count -gt 0) {
            $bList = $running -join "/"
            Write-Log "Open browser detected ($bList). Close $bList for maximum cache cleanup."
            $goAhead = Show-DarkDialog -Title "Browser Currently Open" `
                -Message "$bList is currently running. Close it for maximum cache cleanup, or continue now and active files will be safely skipped." `
                -PrimaryText "Continue Anyway" `
                -SecondaryText "Cancel"
            if (-not $goAhead) {
                Write-Log "Cleanup paused. Close $bList and click 'Clean Selected Items' again."
                return
            }
        }
    }

    if ($ChkRecycle.IsChecked) {
        $goRecycle = Show-DarkDialog -Title "Empty Recycle Bin" `
            -Message "Files inside the Recycle Bin will be permanently deleted and cannot be recovered.`n`nDo you want to continue?" `
            -PrimaryText "Empty Recycle Bin" `
            -SecondaryText "Cancel" `
            -AccentColor "#F59E0B" `
            -PrimaryBg "#D97706"
        if (-not $goRecycle) { return }
    }

    Play-Sfx "clean"
    $BtnClean.Content = "Cleaning..."
    Set-ButtonsEnabled $false
    try {
        $beforeFree = [double](Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace
        Write-Log "Starting cleanup (files currently in use will be safely skipped)..."

        if ($ChkRecycle.IsChecked) {
            Write-Log "Emptying Recycle Bin..."
            Clear-RecycleBin -Force -ErrorAction SilentlyContinue
            $script:sizes.Recycle = 0
            Set-CleanedLabel $LblRecycle "Emptied"
        }

        if ($ChkBrowser.IsChecked) {
            Write-Log "Cleaning browser cache..."
            foreach ($p in (Get-BrowserCachePaths)) { Clear-FolderSafe $p }
            $script:sizes.Browser = 0
            Set-CleanedLabel $LblBrowser
        }

        if ($ChkTemp.IsChecked) {
            Write-Log "Cleaning User and Windows temporary files..."
            Clear-FolderSafe $env:TEMP
            Clear-FolderSafe "$env:SystemRoot\Temp"
            $script:sizes.Temp = 0
            Set-CleanedLabel $LblTemp
        }

        if ($ChkApps.IsChecked) {
            Write-Log "Cleaning application caches..."
            foreach ($p in (Get-AppCachePaths)) { Clear-FolderSafe $p }
            $script:sizes.Apps = 0
            Set-CleanedLabel $LblApps
        }

        if ($ChkGPU.IsChecked) {
            Write-Log "Removing GPU driver installer leftovers..."
            if (Test-Path "C:\NVIDIA") { Remove-Item "C:\NVIDIA" -Recurse -Force -ErrorAction SilentlyContinue }
            if (Test-Path "C:\AMD")    { Remove-Item "C:\AMD" -Recurse -Force -ErrorAction SilentlyContinue }
            $script:sizes.GPU = 0
            Set-CleanedLabel $LblGPU
        }

        if ($ChkShader.IsChecked) {
            Write-Log "Cleaning DirectX shader cache and system crash dumps..."
            Clear-FolderSafe "$env:LOCALAPPDATA\D3DSCache"
            Clear-FolderSafe "$env:LOCALAPPDATA\CrashDumps"
            Clear-FolderSafe "$env:SystemRoot\Minidump"
            $script:sizes.Shader = 0
            Set-CleanedLabel $LblShader
        }

        if ($ChkUpdate.IsChecked) {
            Write-Log "Cleaning Windows Update and Delivery Optimization cache..."
            $wu = Get-Service -Name wuauserv -ErrorAction SilentlyContinue
            $wasRunning = ($null -ne $wu -and $wu.Status -eq "Running")
            if ($wasRunning) { Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue }
            Clear-FolderSafe "$env:SystemRoot\SoftwareDistribution\Download"
            if ($wasRunning) { Start-Service -Name wuauserv -ErrorAction SilentlyContinue }
            Clear-FolderSafe "$env:SystemRoot\ServiceProfiles\NetworkService\AppData\Local\Microsoft\Windows\DeliveryOptimization\Cache"
            $script:sizes.Update = 0
            Set-CleanedLabel $LblUpdate
        }

        Update-SelectionSummary
        Update-DriveBar -Animate
        $afterFree = [double](Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='C:'").FreeSpace
        $gained = [long]($afterFree - $beforeFree)
        if ($gained -gt 0) {
            Write-Log "Cleanup complete! Reclaimed $(Format-Size $gained) on Local Disk (C:)."
        } else {
            Write-Log "Cleanup complete. Selected targets were already clean or locked by active apps."
        }
        Play-Sfx "done"
    } catch {
        Write-Log "Cleanup warning: $($_.Exception.Message)"
        Play-Sfx "warn"
    } finally {
        $BtnClean.Content = "Clean Selected Items"
        Set-ButtonsEnabled $true
    }
})

# --- Action 3: Optimize Drive ---
$BtnTrim.Add_Click({
    Play-Sfx "optimize"
    $BtnTrim.Content = "Optimizing..."
    Set-ButtonsEnabled $false
    try {
        Write-Log "Running drive optimization (TRIM) on Local Disk (C:)..."
        Optimize-Volume -DriveLetter C -ReTrim -ErrorAction Stop
        Write-Log "Drive optimization completed successfully."
        Play-Sfx "done"
    } catch {
        Write-Log "Optimization skipped (drive may not support TRIM): $($_.Exception.Message)"
        Play-Sfx "warn"
    } finally {
        $BtnTrim.Content = "Optimize Drive"
        Set-ButtonsEnabled $true
    }
})

# --- Responsive Auto-Scaling & F11 Fullscreen ---
$script:isFullScreen = $false

$UpdateScale = {
    if ($null -eq $RootScale -or $window.ActualWidth -le 0 -or $window.ActualHeight -le 0) { return }
    $raw = [math]::Min($window.ActualWidth / 960.0, $window.ActualHeight / 600.0)
    if ($raw -gt 1.0) {
        $scale = 1.0 + (($raw - 1.0) * 0.55)
    } else {
        $scale = $raw
    }
    $scale = [math]::Max(0.82, [math]::Min(1.65, $scale))
    if ([math]::Abs($RootScale.ScaleX - $scale) -gt 0.01) {
        $RootScale.ScaleX = $scale
        $RootScale.ScaleY = $scale
    }
}

$window.Add_SizeChanged($UpdateScale)
$window.Add_StateChanged($UpdateScale)

$ToggleFullScreen = {
    try {
        $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($window)).Handle
        $script:isFullScreen = [Win32FullScreen]::Toggle($hwnd)
        if (-not $script:isFullScreen) {
            try { [DarkTitleBar]::Apply($hwnd) } catch {}
        }
        $window.Dispatcher.BeginInvoke([Action]{
            try { [Win32FullScreen]::SetTransitionsDisabled($hwnd, $false) } catch {}
        }, [System.Windows.Threading.DispatcherPriority]::ApplicationIdle) | Out-Null
    } catch {}
}

$window.Add_PreviewKeyDown({
    param($sender, $e)
    if ($e.Key -eq [System.Windows.Input.Key]::F11) {
        & $ToggleFullScreen
        $e.Handled = $true
    } elseif ($e.Key -eq [System.Windows.Input.Key]::Escape -and $script:isFullScreen) {
        & $ToggleFullScreen
        $e.Handled = $true
    }
})

# --- Startup: Smooth Bar Intro ---
$window.Add_ContentRendered({
    & $UpdateScale
    Update-DriveBar -Animate
})

Write-Log "J-Sweep ready. Click 'Analyze & Scan Space' to inspect your drive, or press F11 for fullscreen."
$window.ShowDialog() | Out-Null

