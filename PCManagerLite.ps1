<#
.SYNOPSIS
    Nilly PC Manager & Tools v4.0 — Ultra-Light On-Demand System, Design & SEO Suite
    0 MB background RAM | 15 Modular QuickTools + Ultra-Light Win32 Keyboard Chatter Blocker

.DESCRIPTION
    created by Nilly graphics
    https://nillygraphics.com/

    Modular Architecture (15 lazy-loaded modules under .\tools\ — 0 KB RAM until clicked!):
      - System: Boost, My Hub (RAM/Firefox/Auto-Detected Tools), Chatter Blocker (~0.5 MB Win32 daemon), On-Demand Apps, Deep Cleaner, RAM Processes, Hardware (CPU/GPU-Z), Security & Update Check
      - Design & SEO: Color Picker Pro, QR & Barcode Pro (9 GS1/ISO), Print & DPI Calc, Pixel Ruler & Capture, Image Resizer, Images -> PDF, Batch Renamer SEO, SEO & Text Tools, SVG/Base64 & Hash
      - Utilities: Notes & Snippets, File Locksmith, Always On Top

    Safe Guarantee: NEVER touches Docker, Documents, Xbox, WebView2,
    Phone Link, cookies, passwords, or personal files.
#>

param(
    [switch]$LightGuest,
    [switch]$TestOnly,
    [string]$StartPage = "Home"
)

$ErrorActionPreference = "SilentlyContinue"
$AppVersion = "4.8.6"
$AppAuthor  = "created by Nilly graphics"
$AppWebsite = "https://nillygraphics.com/"
$AppRepoApi = "https://api.github.com/repos/nillynp/nilly-pc-manager-tools/releases/latest"
$AppRelUrl  = "https://github.com/nillynp/nilly-pc-manager-tools/releases/latest"

Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase

# Ultra-fast native Win32 & .NET helpers (no slow WMI/CIM, no external DLLs)
Add-Type -TypeDefinition @"
using System;
using System.IO;
using System.Runtime.InteropServices;

public static class NillyNative {
    [DllImport("psapi.dll")]
    public static extern bool EmptyWorkingSet(IntPtr hProcess);

    [DllImport("kernel32.dll")]
    public static extern ulong GetTickCount64();

    [DllImport("user32.dll")]
    public static extern bool SetProcessDPIAware();

    [DllImport("user32.dll", CharSet = CharSet.Unicode)]
    public static extern IntPtr FindWindowW(string lpClassName, string lpWindowName);

    [DllImport("user32.dll")]
    public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);

    [DllImport("user32.dll")]
    public static extern bool IsIconic(IntPtr hWnd);

    [DllImport("user32.dll")]
    public static extern bool SetForegroundWindow(IntPtr hWnd);

    public static void FocusExistingWindow(string exactTitle) {
        IntPtr hw = FindWindowW(null, exactTitle);
        if (hw != IntPtr.Zero) {
            if (IsIconic(hw)) ShowWindow(hw, 9);
            else ShowWindow(hw, 5);
            SetForegroundWindow(hw);
        }
    }

    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Auto)]
    public struct MEMORYSTATUSEX {
        public uint dwLength;
        public uint dwMemoryLoad;
        public ulong ullTotalPhys;
        public ulong ullAvailPhys;
        public ulong ullTotalPageFile;
        public ulong ullAvailPageFile;
        public ulong ullTotalVirtual;
        public ulong ullAvailVirtual;
        public ulong ullAvailExtendedVirtual;
    }

    [DllImport("kernel32.dll", CharSet = CharSet.Auto, SetLastError = true)]
    [return: MarshalAs(UnmanagedType.Bool)]
    public static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX lpBuffer);

    public static MEMORYSTATUSEX GetMemory() {
        var m = new MEMORYSTATUSEX();
        m.dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
        GlobalMemoryStatusEx(ref m);
        return m;
    }

    [DllImport("dwmapi.dll")]
    private static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int attrValue, int attrSize);

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    public static extern int SetCurrentProcessExplicitAppUserModelID(string AppID);

    [DllImport("user32.dll")]
    private static extern IntPtr SendMessage(IntPtr hWnd, int msg, IntPtr wParam, IntPtr lParam);

    [DllImport("user32.dll", SetLastError = true)]
    private static extern IntPtr CreateIconFromResourceEx(byte[] pbIconBits, uint cbIconBits, bool fIcon, uint dwVersion, int cxDesired, int cyDesired, uint uFlags);

    public static bool ApplyTaskbarIconFromIcoBytes(IntPtr hwnd, byte[] icoData) {
        if (hwnd == IntPtr.Zero || icoData == null || icoData.Length < 22) return false;
        try {
            int count = BitConverter.ToUInt16(icoData, 4);
            int bestOff = -1, bestLen = 0, bestDim = -1;
            for (int i = 0; i < count; i++) {
                int e = 6 + i * 16;
                if (e + 16 > icoData.Length) break;
                int w = icoData[e] == 0 ? 256 : icoData[e];
                int len = BitConverter.ToInt32(icoData, e + 8);
                int off = BitConverter.ToInt32(icoData, e + 12);
                if (off < 0 || len <= 8 || off + len > icoData.Length) continue;
                bool isPng = (icoData[off] == 0x89 && icoData[off + 1] == 0x50 && icoData[off + 2] == 0x4E && icoData[off + 3] == 0x47);
                if (isPng && w > bestDim) { bestDim = w; bestOff = off; bestLen = len; }
            }
            if (bestOff < 0) return false;
            byte[] png = new byte[bestLen];
            Buffer.BlockCopy(icoData, bestOff, png, 0, bestLen);
            IntPtr hBig = CreateIconFromResourceEx(png, (uint)png.Length, true, 0x00030000, 48, 48, 0);
            IntPtr hSmall = CreateIconFromResourceEx(png, (uint)png.Length, true, 0x00030000, 16, 16, 0);
            if (hBig != IntPtr.Zero) SendMessage(hwnd, 0x0080, (IntPtr)1, hBig);
            if (hSmall != IntPtr.Zero) SendMessage(hwnd, 0x0080, (IntPtr)0, hSmall);
            return (hBig != IntPtr.Zero);
        } catch { return false; }
    }

    public static void SetTitleBar(IntPtr hwnd,bool dark) {
        if (hwnd == IntPtr.Zero) return;
        int useDark = dark ? 1 : 0;
        if (DwmSetWindowAttribute(hwnd, 20, ref useDark, sizeof(int)) != 0) {
            DwmSetWindowAttribute(hwnd, 19, ref useDark, sizeof(int));
        }
    }

    [StructLayout(LayoutKind.Sequential, Pack = 4)]
    public struct SHQUERYRBINFO {
        public int cbSize;
        public long i64Size;
        public long i64NumItems;
    }

    [DllImport("shell32.dll", CharSet = CharSet.Unicode)]
    private static extern int SHQueryRecycleBin(string pszRootPath, ref SHQUERYRBINFO pSHQueryRBInfo);

    public static long GetRecycleBinBytes() {
        var info = new SHQUERYRBINFO();
        info.cbSize = Marshal.SizeOf(typeof(SHQUERYRBINFO));
        if (SHQueryRecycleBin(null, ref info) == 0) return info.i64Size;
        return 0;
    }

    public static long GetDirSize(string rootPath) {
        if (string.IsNullOrEmpty(rootPath) || !Directory.Exists(rootPath)) return 0;
        long total = 0;
        var stack = new System.Collections.Generic.Stack<string>();
        stack.Push(rootPath);
        while (stack.Count > 0) {
            string dir = stack.Pop();
            try {
                foreach (string file in Directory.EnumerateFiles(dir)) {
                    try { total += new FileInfo(file).Length; } catch {}
                }
                foreach (string sub in Directory.EnumerateDirectories(dir)) {
                    try {
                        var attrs = File.GetAttributes(sub);
                        if ((attrs & FileAttributes.ReparsePoint) == 0) stack.Push(sub);
                    } catch {}
                }
            } catch {}
        }
        return total;
    }
}
"@ -ErrorAction SilentlyContinue

[void][NillyNative]::SetProcessDPIAware()
try { [void][NillyNative]::SetCurrentProcessExplicitAppUserModelID("NillyGraphics.PCManagerLite") } catch {}

$script:WindowTitle = "Nilly PC Manager   ·   v$AppVersion"
$script:SingleInstanceMutex = $null
if (-not $TestOnly) {
    $gate = [Threading.Mutex]::new($false,'Local\NillyPCManagerUpdate')
    try {$entered=$gate.WaitOne(15000)} catch [Threading.AbandonedMutexException] {$entered=$true}
    if (!$entered) { [Windows.MessageBox]::Show("Η ενημέρωση είναι ακόμη σε εξέλιξη."); exit 1 }
    $createdNew = $false
    $script:SingleInstanceMutex = New-Object System.Threading.Mutex($true, "Local\NillyPCManagerLite_SingleInstance", [ref]$createdNew)
    $gate.ReleaseMutex()
    $gate.Dispose()
    if (-not $createdNew) {
        [NillyNative]::FocusExistingWindow($script:WindowTitle)
        exit 0
    }
}

$accountDll = Join-Path $PSScriptRoot "PCAccount.dll"
if(Test-Path -LiteralPath $accountDll) {Add-Type -Path $accountDll -ErrorAction Stop} else {
    $cs = @('AccountScope.cs','SharedAccount.cs','PCProfile.cs') | ForEach-Object {Join-Path "$PSScriptRoot\desktop" $_}
    Add-Type -Path $cs -ReferencedAssemblies System.dll,System.Core.dll,System.Drawing.dll,System.Windows.Forms.dll,System.Security.dll -ErrorAction Stop
}
$script:session = [NillyPC.PCProfile]::new()
$script:light = if ($script:session.Member) { !$script:session.Dark } else { [bool]$LightGuest }
if ($script:light -and !$script:session.Member) {$script:session.ChangeTheme()}
$script:relaunch = $false
$script:storageLabel = if ($script:session.Member) {"Συνδεδεμένος   ·   Αποθήκευση σε αυτόν τον υπολογιστή, μόνο στο προφίλ σου."} else {"Επισκέπτης   ·   Οι σημειώσεις και οι κωδικοί QR διατηρούνται μέχρι να κλείσεις την εφαρμογή."}

$xamlText = @"
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation" xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml" Title="Nilly PC Manager &amp; Tools v$AppVersion — created by Nilly graphics" Height="790" Width="1110" MinHeight="580" MinWidth="740" WindowStartupLocation="CenterScreen" Background="#141519" Foreground="#F2F4F7" FontFamily="Segoe UI" UseLayoutRounding="True" SnapsToDevicePixels="True" TextOptions.TextFormattingMode="Display">

    <Window.Resources>
        <SolidColorBrush x:Key="ControlHover" Color="#323538" />
        <SolidColorBrush x:Key="ControlPressed" Color="#202225" />
        <SolidColorBrush x:Key="ControlHoverBorder" Color="#54595F" />
        <Style x:Key="SuiteFocus">
            <Setter Property="Control.Template">
                <Setter.Value>
                    <ControlTemplate>
                        <Border BorderBrush="#FC961F" BorderThickness="2" CornerRadius="6" Margin="-2" IsHitTestVisible="False" />
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>
        <Style x:Key="SuiteButton" TargetType="Button">
            <Setter Property="FocusVisualStyle" Value="{StaticResource SuiteFocus}" />
            <Setter Property="ToolTipService.ShowsToolTipOnKeyboardFocus" Value="True" />
            <Setter Property="ToolTipService.InitialShowDelay" Value="400" />
            <Setter Property="ToolTipService.ShowDuration" Value="5000" />
            <Setter Property="ToolTipService.Placement" Value="Bottom" />
            <Setter Property="ToolTipService.VerticalOffset" Value="4" />
            <Style.Triggers>
                <Trigger Property="IsEnabled" Value="False">
                    <Setter Property="Opacity" Value="0.45" />
                    <Setter Property="Cursor" Value="Arrow" />
                </Trigger>
            </Style.Triggers>
        </Style>
        <Style TargetType="Button" BasedOn="{StaticResource SuiteButton}" />
        <Style TargetType="ToolTip">
            <Setter Property="Background" Value="#1E2027" />
            <Setter Property="Foreground" Value="#F2F4F7" />
            <Setter Property="BorderBrush" Value="#3A3E42" />
            <Setter Property="Padding" Value="8,4" />
        </Style>
        <!-- Authentic Ariakit-inspired Navigation Item (left accent rail + subtle dark pill) -->
        <Style x:Key="NavButton" TargetType="Button" BasedOn="{StaticResource SuiteButton}">
            <Setter Property="Background" Value="Transparent" />
            <Setter Property="Foreground" Value="#9AA0A8" />
            <Setter Property="BorderBrush" Value="Transparent" />
            <Setter Property="BorderThickness" Value="1" />
            <Setter Property="HorizontalContentAlignment" Value="Left" />
            <Setter Property="Padding" Value="10,6.5" />
            <Setter Property="Margin" Value="8,1" />
            <Setter Property="FontSize" Value="12.5" />
            <Setter Property="FontWeight" Value="Normal" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Grid>
                            <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                                <ContentPresenter VerticalAlignment="Center" HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" />
                            </Border>
                            <Border x:Name="rail" Width="2.5" Height="16" CornerRadius="1.5" Background="Transparent" HorizontalAlignment="Left" VerticalAlignment="Center" Margin="1,0,0,0" />
                        </Grid>
                        <ControlTemplate.Triggers>
                            <Trigger Property="Tag" Value="Active">
                                <Setter TargetName="bd" Property="Background" Value="#252831" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="#36393D" />
                                <Setter TargetName="rail" Property="Background" Value="#FC961F" />
                                <Setter Property="Foreground" Value="#F2F4F7" />
                                <Setter Property="FontWeight" Value="SemiBold" />
                            </Trigger>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlHover}" />
                                <Setter Property="Foreground" Value="#F2F4F7" />
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlPressed}" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Minimal Ariakit 32x32 Vector Icon Button -->
        <Style x:Key="IconButton" TargetType="Button" BasedOn="{StaticResource SuiteButton}">
            <Setter Property="AutomationProperties.Name" Value="{Binding ToolTip, RelativeSource={RelativeSource Self}}" />
            <Setter Property="Width" Value="32" />
            <Setter Property="Height" Value="32" />
            <Setter Property="Background" Value="#252831" />
            <Setter Property="Foreground" Value="#9AA0A8" />
            <Setter Property="BorderBrush" Value="#36393D" />
            <Setter Property="BorderThickness" Value="1" />
            <Setter Property="Padding" Value="0" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlHover}" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="{StaticResource ControlHoverBorder}" />
                                <Setter Property="Foreground" Value="#F2F4F7" />
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlPressed}" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="#FC961F" />
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.45" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Primary Nilly Orange Action Button -->
        <Style x:Key="PrimaryButton" TargetType="Button" BasedOn="{StaticResource SuiteButton}">
            <Setter Property="Background" Value="#FC961F" />
            <Setter Property="Foreground" Value="#161819" />
            <Setter Property="FontWeight" Value="SemiBold" />
            <Setter Property="FontSize" Value="12.5" />
            <Setter Property="Padding" Value="14,7" />
            <Setter Property="MinHeight" Value="32" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#FFA940" />
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#E58414" />
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter TargetName="bd" Property="Background" Value="#2F3236" />
                                <Setter Property="Foreground" Value="#95A0B4" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Calm Ariakit Positive/Accent Action Button -->
        <Style x:Key="EmeraldButton" TargetType="Button" BasedOn="{StaticResource SuiteButton}">
            <Setter Property="Background" Value="#1D2E24" />
            <Setter Property="Foreground" Value="#4ADE80" />
            <Setter Property="BorderBrush" Value="#2C523B" />
            <Setter Property="FontWeight" Value="SemiBold" />
            <Setter Property="FontSize" Value="12.5" />
            <Setter Property="Padding" Value="13,7" />
            <Setter Property="MinHeight" Value="32" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#243B2D" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="#4ADE80" />
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#18261E" />
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.45" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Ariakit Secondary Hairline Button -->
        <Style x:Key="SecondaryButton" TargetType="Button" BasedOn="{StaticResource SuiteButton}">
            <Setter Property="Background" Value="#252831" />
            <Setter Property="Foreground" Value="#E5E7EB" />
            <Setter Property="BorderBrush" Value="#36393D" />
            <Setter Property="FontSize" Value="12.5" />
            <Setter Property="FontWeight" Value="Medium" />
            <Setter Property="Padding" Value="12,7" />
            <Setter Property="MinHeight" Value="32" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlHover}" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="{StaticResource ControlHoverBorder}" />
                                <Setter Property="Foreground" Value="#F2F4F7" />
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlPressed}" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="#FC961F" />
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.45" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Ariakit Destructive Action Button -->
        <Style x:Key="DangerButton" TargetType="Button" BasedOn="{StaticResource SecondaryButton}">
            <Setter Property="Background" Value="#2C1D20" />
            <Setter Property="Foreground" Value="#F87171" />
            <Setter Property="BorderBrush" Value="#5F2B33" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="6" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center" />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#3A2226" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="#F87171" />
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#25181B" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Subtle Ariakit Interactive Card Button -->
        <Style x:Key="CardButton" TargetType="Button" BasedOn="{StaticResource SuiteButton}">
            <Setter Property="Background" Value="#1E2027" />
            <Setter Property="Foreground" Value="#F2F4F7" />
            <Setter Property="BorderBrush" Value="#343945" />
            <Setter Property="HorizontalContentAlignment" Value="Stretch" />
            <Setter Property="VerticalContentAlignment" Value="Top" />
            <Setter Property="Padding" Value="13,12" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="1" CornerRadius="8" Padding="{TemplateBinding Padding}">
                            <ContentPresenter />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlHover}" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="{StaticResource ControlHoverBorder}" />
                            </Trigger>
                            <Trigger Property="IsPressed" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="{StaticResource ControlPressed}" />
                                <Setter TargetName="bd" Property="BorderBrush" Value="#FC961F" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style x:Key="LinkButton" TargetType="Button" BasedOn="{StaticResource SuiteButton}">
            <Setter Property="Background" Value="Transparent" />
            <Setter Property="Foreground" Value="#FC961F" />
            <Setter Property="BorderThickness" Value="0" />
            <Setter Property="Padding" Value="0" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="HorizontalContentAlignment" Value="Left" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="Button">
                        <TextBlock x:Name="tb" Text="{TemplateBinding Content}" Foreground="{TemplateBinding Foreground}" FontSize="{TemplateBinding FontSize}" FontWeight="{TemplateBinding FontWeight}" />
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="tb" Property="TextDecorations" Value="Underline" />
                                <Setter Property="Foreground" Value="#FFA940" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Clean Ariakit Dark Input Style -->
        <Style TargetType="TextBox">
            <Setter Property="Background" Value="#181A20" />
            <Setter Property="Foreground" Value="#F2F4F7" />
            <Setter Property="CaretBrush" Value="#FC961F" />
            <Setter Property="SelectionBrush" Value="#FC961F" />
            <Setter Property="BorderBrush" Value="#36393D" />
            <Setter Property="BorderThickness" Value="1" />
            <Setter Property="Padding" Value="9,6" />
            <Setter Property="VerticalContentAlignment" Value="Center" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="TextBox">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" CornerRadius="6">
                            <ScrollViewer x:Name="PART_ContentHost" Margin="0" VerticalAlignment="{TemplateBinding VerticalContentAlignment}" />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="bd" Property="BorderBrush" Value="#4B5056" />
                            </Trigger>
                            <Trigger Property="IsKeyboardFocused" Value="True">
                                <Setter TargetName="bd" Property="BorderBrush" Value="#FC961F" />
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.5" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Clean Ariakit Rounded ProgressBar -->
        <Style TargetType="ProgressBar">
            <Setter Property="Background" Value="#343945" />
            <Setter Property="Foreground" Value="#FC961F" />
            <Setter Property="BorderThickness" Value="0" />
            <Setter Property="Height" Value="5" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ProgressBar">
                        <Grid x:Name="TemplateRoot" SnapsToDevicePixels="True">
                            <Border x:Name="PART_Track" Background="{TemplateBinding Background}" CornerRadius="3" />
                            <Border x:Name="PART_Indicator" Background="{TemplateBinding Foreground}" CornerRadius="3" HorizontalAlignment="Left" />
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Clean Ariakit Dark CheckBox -->
        <Style TargetType="CheckBox">
            <Setter Property="Foreground" Value="#E5E7EB" />
            <Setter Property="FontSize" Value="12.5" />
            <Setter Property="VerticalContentAlignment" Value="Center" />
            <Setter Property="Margin" Value="0,5" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="CheckBox">
                        <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                            <Border x:Name="box" Width="16" Height="16" CornerRadius="4" Background="#181A20" BorderBrush="#484C52" BorderThickness="1" VerticalAlignment="Center" Margin="0,0,8,0">
                                <Path x:Name="chk" Data="M 3 8 L 6.2 11.2 L 12.2 4.5" Stroke="#161819" StrokeThickness="2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Visibility="Collapsed" />
                            </Border>
                            <ContentPresenter VerticalAlignment="Center" RecognizesAccessKey="True" />
                        </StackPanel>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsMouseOver" Value="True">
                                <Setter TargetName="box" Property="BorderBrush" Value="#FC961F" />
                            </Trigger>
                            <Trigger Property="IsChecked" Value="True">
                                <Setter TargetName="box" Property="Background" Value="#FC961F" />
                                <Setter TargetName="box" Property="BorderBrush" Value="#FC961F" />
                                <Setter TargetName="chk" Property="Visibility" Value="Visible" />
                            </Trigger>
                            <Trigger Property="IsEnabled" Value="False">
                                <Setter Property="Opacity" Value="0.45" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="GridViewColumnHeader">
            <Setter Property="Background" Value="#141519" />
            <Setter Property="Foreground" Value="#9AA0A8" />
            <Setter Property="FontWeight" Value="SemiBold" />
            <Setter Property="FontSize" Value="11.5" />
            <Setter Property="Padding" Value="10,7" />
            <Setter Property="HorizontalContentAlignment" Value="Left" />
            <Setter Property="BorderBrush" Value="#343945" />
            <Setter Property="BorderThickness" Value="0,0,1,1" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="GridViewColumnHeader">
                        <Border Background="{TemplateBinding Background}" BorderBrush="{TemplateBinding BorderBrush}" BorderThickness="{TemplateBinding BorderThickness}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter HorizontalAlignment="{TemplateBinding HorizontalContentAlignment}" VerticalAlignment="Center" />
                        </Border>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ListViewItem">
            <Setter Property="Padding" Value="4,5" />
            <Setter Property="Background" Value="Transparent" />
            <Setter Property="Foreground" Value="#E5E7EB" />
            <Style.Triggers>
                <Trigger Property="IsSelected" Value="True">
                    <Setter Property="Background" Value="#2C251D" />
                    <Setter Property="Foreground" Value="#F2F4F7" />
                </Trigger>
                <Trigger Property="IsMouseOver" Value="True">
                    <Setter Property="Background" Value="#252831" />
                </Trigger>
            </Style.Triggers>
        </Style>

        <!-- Full Dark-Theme Ariakit ComboBox & ComboBoxItem -->
        <Style TargetType="ComboBoxItem">
            <Setter Property="Background" Value="#1E2022" />
            <Setter Property="Foreground" Value="#E5E7EB" />
            <Setter Property="Padding" Value="10,6.5" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBoxItem">
                        <Border x:Name="bd" Background="{TemplateBinding Background}" Padding="{TemplateBinding Padding}">
                            <ContentPresenter />
                        </Border>
                        <ControlTemplate.Triggers>
                            <Trigger Property="IsHighlighted" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#343945" />
                                <Setter Property="Foreground" Value="#F2F4F7" />
                            </Trigger>
                            <Trigger Property="IsSelected" Value="True">
                                <Setter TargetName="bd" Property="Background" Value="#2C251D" />
                                <Setter Property="Foreground" Value="#FC961F" />
                            </Trigger>
                        </ControlTemplate.Triggers>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <Style TargetType="ComboBox">
            <Setter Property="Background" Value="#181A20" />
            <Setter Property="Foreground" Value="#F2F4F7" />
            <Setter Property="BorderBrush" Value="#36393D" />
            <Setter Property="BorderThickness" Value="1" />
            <Setter Property="Padding" Value="8,6" />
            <Setter Property="Cursor" Value="Hand" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ComboBox">
                        <Grid>
                            <ToggleButton x:Name="ToggleButton" Focusable="False" ClickMode="Press" IsChecked="{Binding IsDropDownOpen, Mode=TwoWay, RelativeSource={RelativeSource TemplatedParent}}">
                                <ToggleButton.Template>
                                    <ControlTemplate TargetType="ToggleButton">
                                        <Border x:Name="tbBd" Background="#181A20" BorderBrush="#36393D" BorderThickness="1" CornerRadius="6">
                                            <Grid>
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*" />
                                                    <ColumnDefinition Width="26" />
                                                </Grid.ColumnDefinitions>
                                                <Path Grid.Column="1" Data="M 0 0 L 4 4.5 L 8 0" Stroke="#9AA0A8" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" HorizontalAlignment="Center" VerticalAlignment="Center" />
                                            </Grid>
                                        </Border>
                                        <ControlTemplate.Triggers>
                                            <Trigger Property="IsMouseOver" Value="True">
                                                <Setter TargetName="tbBd" Property="BorderBrush" Value="#4B5056" />
                                                <Setter TargetName="tbBd" Property="Background" Value="#1E2027" />
                                            </Trigger>
                                        </ControlTemplate.Triggers>
                                    </ControlTemplate>
                                </ToggleButton.Template>
                            </ToggleButton>
                            <ContentPresenter IsHitTestVisible="False" Content="{TemplateBinding SelectionBoxItem}" ContentTemplate="{TemplateBinding SelectionBoxItemTemplate}" Margin="10,5,28,5" VerticalAlignment="Center" HorizontalAlignment="Left" />
                            <Popup x:Name="Popup" Placement="Bottom" IsOpen="{TemplateBinding IsDropDownOpen}" AllowsTransparency="True" Focusable="False" PopupAnimation="Fade">
                                <Border MinWidth="{TemplateBinding ActualWidth}" MaxHeight="{TemplateBinding MaxDropDownHeight}" Background="#1E2022" BorderBrush="#3E4247" BorderThickness="1" CornerRadius="6" Margin="0,3,0,0">
                                    <ScrollViewer SnapsToDevicePixels="True" VerticalScrollBarVisibility="Auto">
                                        <StackPanel IsItemsHost="True" KeyboardNavigation.DirectionalNavigation="Contained" />
                                    </ScrollViewer>
                                </Border>
                            </Popup>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
        </Style>

        <!-- Sleek Minimal Dark ScrollBar -->
        <Style TargetType="ScrollBar">
            <Setter Property="Width" Value="7" />
            <Setter Property="MinWidth" Value="7" />
            <Setter Property="Background" Value="Transparent" />
            <Setter Property="Template">
                <Setter.Value>
                    <ControlTemplate TargetType="ScrollBar">
                        <Grid Background="Transparent">
                            <Track x:Name="PART_Track" IsDirectionReversed="True">
                                <Track.Thumb>
                                    <Thumb>
                                        <Thumb.Template>
                                            <ControlTemplate TargetType="Thumb">
                                                <Border x:Name="th" Background="#343945" CornerRadius="3.5" Margin="1,2" />
                                                <ControlTemplate.Triggers>
                                                    <Trigger Property="IsMouseOver" Value="True">
                                                        <Setter TargetName="th" Property="Background" Value="#52575E" />
                                                    </Trigger>
                                                </ControlTemplate.Triggers>
                                            </ControlTemplate>
                                        </Thumb.Template>
                                    </Thumb>
                                </Track.Thumb>
                            </Track>
                        </Grid>
                    </ControlTemplate>
                </Setter.Value>
            </Setter>
            <Style.Triggers>
                <Trigger Property="Orientation" Value="Horizontal">
                    <Setter Property="Width" Value="Auto" />
                    <Setter Property="MinWidth" Value="0" />
                    <Setter Property="Height" Value="7" />
                    <Setter Property="MinHeight" Value="7" />
                    <Setter Property="Template">
                        <Setter.Value>
                            <ControlTemplate TargetType="ScrollBar">
                                <Grid Background="Transparent">
                                    <Track x:Name="PART_Track" IsDirectionReversed="False">
                                        <Track.Thumb>
                                            <Thumb>
                                                <Thumb.Template>
                                                    <ControlTemplate TargetType="Thumb">
                                                        <Border x:Name="th" Background="#343945" CornerRadius="3.5" Margin="2,1" />
                                                        <ControlTemplate.Triggers>
                                                            <Trigger Property="IsMouseOver" Value="True">
                                                                <Setter TargetName="th" Property="Background" Value="#52575E" />
                                                            </Trigger>
                                                        </ControlTemplate.Triggers>
                                                    </ControlTemplate>
                                                </Thumb.Template>
                                            </Thumb>
                                        </Track.Thumb>
                                    </Track>
                                </Grid>
                            </ControlTemplate>
                        </Setter.Value>
                    </Setter>
                </Trigger>
            </Style.Triggers>
        </Style>
    </Window.Resources>

    <DockPanel Background="#141519">
      <Border DockPanel.Dock="Bottom" Background="#1E2027" Padding="15,8" BorderThickness="0,1,0,0" BorderBrush="#343945"><TextBlock x:Name="PcFooter" Foreground="#A6B1C4" FontSize="11.5" HorizontalAlignment="Center" Text="$script:storageLabel" TextWrapping="Wrap"/></Border><Border DockPanel.Dock="Top" Background="#1E2027" Height="60" BorderBrush="#383E4A" BorderThickness="0,0,0,1" Padding="18,0">
        <Grid>
          <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
            <Viewbox Width="25" Height="25"><Grid Width="30" Height="30">
<Rectangle RadiusX="7" RadiusY="7" Stroke="#FC961F" StrokeThickness="2" Fill="#17191F" Margin="1"/>
<Path Stroke="#59DAF0" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeThickness="2.4" Data="M 7,20 A 9,9 0 1 1 23,20"/>
<Path Stroke="#BEF150" StrokeThickness="2" StrokeEndLineCap="Round" Data="M 15,16 L 21,11"/>
<Ellipse Height="4.5" Width="4.5" Fill="#BEF150" Margin="0,2,0,0"/></Grid></Viewbox>
            <TextBlock Text="Nilly PC Manager" FontSize="17" VerticalAlignment="Center" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="12,0"/>
            <Border CornerRadius="6" Background="#191B21" VerticalAlignment="Center" Padding="8,4"><TextBlock Text="v$AppVersion" FontSize="11" Foreground="#A6B1C4"/></Border>
          </StackPanel>
          <StackPanel Orientation="Horizontal" HorizontalAlignment="Right" VerticalAlignment="Center">
            <Button x:Name="SwitchTheme" Style="{StaticResource SecondaryButton}" Height="37" Width="40" Padding="0" Margin="0,0,14,0" ToolTip="Αλλαγή θέματος" AutomationProperties.Name="Αλλαγή θέματος">
              <TextBlock x:Name="ThemeIcon" FontFamily="Segoe MDL2 Assets" FontSize="16" Text="&#xE706;"/>
            </Button>
            <Button x:Name="SuiteAccount" Background="Transparent" BorderThickness="0" Height="39" Padding="4,0" Cursor="Hand" ToolTip="Λογαριασμός Nilly Graphics" AutomationProperties.Name="Λογαριασμός Nilly Graphics">
              <Button.Template><ControlTemplate TargetType="Button"><Border x:Name="Tile" CornerRadius="10" Background="Transparent" Padding="5,0"><ContentPresenter VerticalAlignment="Center"/></Border><ControlTemplate.Triggers><Trigger Property="IsMouseOver" Value="True"><Setter TargetName="Tile" Property="Background" Value="#30FC961F"/></Trigger></ControlTemplate.Triggers></ControlTemplate></Button.Template><StackPanel Orientation="Horizontal">
                <Viewbox Width="32" Height="32"><Grid Width="26" Height="26">
                  <Ellipse Stroke="#A6B1C4" StrokeThickness="0.9"/>
                  <Path Stroke="#C6CCD4" StrokeThickness="1.2" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Data="M 9.5,9.5 A 3.5,3.5 0 1 1 16.5,9.5 A 3.5,3.5 0 1 1 9.5,9.5 M 6.5,19 C 7,12.8 19,12.8 19.5,19"/>
                </Grid></Viewbox>
                <TextBlock Visibility="Collapsed" x:Name="SuiteStatus" VerticalAlignment="Center" Margin="9,0,11,0" Text="Επισκέπτης" FontWeight="SemiBold"/>
                <Path Margin="6,0,0,0" VerticalAlignment="Center" Stroke="#A6B1C4" StrokeThickness="1.6" Data="M 0 0 L 4 4 L 8 0"/>
              </StackPanel>
            </Button>
          </StackPanel>
          <Popup x:Name="SuitePopup" Placement="Bottom" PlacementTarget="{Binding ElementName=SuiteAccount}" StaysOpen="True" AllowsTransparency="True" VerticalOffset="8">
            <Border Width="280" CornerRadius="18" Padding="9,9,9,13" Background="#252831" BorderBrush="#4B5567" BorderThickness="1">
              <StackPanel KeyboardNavigation.TabNavigation="Cycle">
                <StackPanel.Resources>
                  <Style x:Key="AccountRow" TargetType="Button">
                    <Setter Property="Height" Value="44"/><Setter Property="Margin" Value="0,2"/><Setter Property="Cursor" Value="Hand"/>
                    <Setter Property="Foreground" Value="#BCC5D4"/><Setter Property="FontSize" Value="15"/>
                    <Setter Property="Template">
                      <Setter.Value><ControlTemplate TargetType="Button">
                        <Border x:Name="BackgroundPanel" CornerRadius="12" Background="Transparent" Padding="14,0">
                          <ContentPresenter VerticalAlignment="Center"/>
                        </Border>
                        <ControlTemplate.Triggers>
                          <Trigger Property="IsMouseOver" Value="True">
                            <Setter TargetName="BackgroundPanel" Property="Background" Value="#323538"/>
                            <Setter Property="Foreground" Value="#FC961F"/>
                          </Trigger>
                          <Trigger Property="IsKeyboardFocused" Value="True">
                            <Setter TargetName="BackgroundPanel" Property="Background" Value="#323538"/>
                          </Trigger>
                        </ControlTemplate.Triggers>
                      </ControlTemplate></Setter.Value>
                    </Setter>
                  </Style>
                </StackPanel.Resources>
                <Grid Margin="12,0" Height="36">
                  <TextBlock x:Name="AccountHeading" Width="140" HorizontalAlignment="Left" TextTrimming="CharacterEllipsis" Text="Λογαριασμός" FontSize="16" FontWeight="Bold" Foreground="#F2F4F7" VerticalAlignment="Center"/>
                  <TextBlock x:Name="AccountState" Text="Επισκέπτης" HorizontalAlignment="Right" FontSize="12" VerticalAlignment="Center" Foreground="#A6B1C4"/>
                </Grid>
                <Border Height="1" Background="#383E4A" Margin="8,6,8,4"/>
                <Button x:Name="AccountGoogle" AutomationProperties.Name="Σύνδεση με Google" Style="{StaticResource AccountRow}" Tag="google">
                  <StackPanel Orientation="Horizontal" IsHitTestVisible="False">
                    <Image x:Name="GoogleMark" Width="20" Height="20"/>
                    <TextBlock x:Name="AccountGoogleLabel" Foreground="#F2F4F7" Text="Σύνδεση με Google" VerticalAlignment="Center" Margin="14,0,0,0"/>
                  </StackPanel>
                </Button>
                <Button x:Name="AccountEmail" AutomationProperties.Name="Σύνδεση με email" Style="{StaticResource AccountRow}" Tag="email">
                  <StackPanel Orientation="Horizontal" IsHitTestVisible="False">
                     <Path Width="20" Height="20" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.6" StrokeLineJoin="Round" Data="M1,4 H19 V17 H1 Z M1,4 L10,11 L19,4"/>
                    <TextBlock x:Name="AccountEmailLabel" Foreground="#F2F4F7" Text="Σύνδεση με email" VerticalAlignment="Center" Margin="14,0,0,0"/>
                  </StackPanel>
                </Button>
                <Button x:Name="AccountRegister" AutomationProperties.Name="Δημιουργία λογαριασμού" Style="{StaticResource AccountRow}" Tag="register">
                  <StackPanel Orientation="Horizontal" IsHitTestVisible="False">
                     <Path Width="20" Height="20" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.6" StrokeLineJoin="Round" Data="M10,5 A3.5,3.5 0 1 1 3,5 A3.5,3.5 0 1 1 10,5 M0,18 C0,11 13,11 13,18 M14,7 H20 M17,4 V10"/>
                    <TextBlock x:Name="AccountRegisterLabel" Foreground="#F2F4F7" Text="Δημιουργία λογαριασμού" VerticalAlignment="Center" Margin="14,0,0,0"/>
                  </StackPanel>
                </Button>
                <Button x:Name="AccountProfile" AutomationProperties.Name="Ο λογαριασμός μου" Style="{StaticResource AccountRow}" Tag="profile">
                  <StackPanel Orientation="Horizontal" IsHitTestVisible="False">
                     <Path Width="20" Height="20" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.6" StrokeLineJoin="Round" Data="M14,6 A4,4 0 1 1 6,6 A4,4 0 1 1 14,6 M2,18 C2,11 18,11 18,18"/>
                    <TextBlock x:Name="AccountProfileLabel" Foreground="#F2F4F7" Text="Ο λογαριασμός μου" VerticalAlignment="Center" Margin="14,0,0,0"/>
                  </StackPanel>
                </Button>
                <Button x:Name="AccountSettings" AutomationProperties.Name="Ρυθμίσεις" Style="{StaticResource AccountRow}" Tag="settings">
                  <StackPanel Orientation="Horizontal" IsHitTestVisible="False">
                     <Path Width="20" Height="20" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.6" StrokeLineJoin="Round" Data="M17,10 A7,7 0 1 1 3,10 A7,7 0 1 1 17,10 M13,10 A3,3 0 1 1 7,10 A3,3 0 1 1 13,10 M10,0 V3 M10,17 V20 M0,10 H3 M17,10 H20 M3,3 L5,5 M15,15 L17,17 M3,17 L5,15 M15,5 L17,3"/>
                    <TextBlock x:Name="AccountSettingsLabel" Foreground="#F2F4F7" Text="Ρυθμίσεις" VerticalAlignment="Center" Margin="14,0,0,0"/>
                  </StackPanel>
                </Button>
                <Button x:Name="AccountLogout" AutomationProperties.Name="Αποσύνδεση…" Style="{StaticResource AccountRow}" Tag="logout">
                  <StackPanel Orientation="Horizontal" IsHitTestVisible="False">
                     <Path Width="20" Height="20" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.6" StrokeLineJoin="Round" Data="M10,2 H2 V18 H10 M8,10 H19 M15,6 L19,10 L15,14"/>
                    <TextBlock x:Name="AccountLogoutLabel" Foreground="#F2F4F7" Text="Αποσύνδεση…" VerticalAlignment="Center" Margin="14,0,0,0"/>
                  </StackPanel>
                </Button>
              </StackPanel>
            </Border>
          </Popup>
        </Grid>
      </Border>
    <Grid>
        <Grid.ColumnDefinitions>
            <ColumnDefinition x:Name="ColSidebar" Width="222" />
            <ColumnDefinition Width="*" />
        </Grid.ColumnDefinitions>

        <!-- SIDEBAR (Authentic Ariakit Minimal Navigation) -->
        <Border Grid.Column="0" Background="#181A20" BorderBrush="#343945" BorderThickness="0,0,1,0">
            <DockPanel LastChildFill="True">




















                <!-- Sleek Single-Piece Compact Footer (frees ~140px for Design & SEO nav!) -->
                <Border DockPanel.Dock="Bottom" BorderBrush="#343945" BorderThickness="0,1,0,0" Padding="14,10,14,11" Background="#181A20" ToolTip="Ασφαλής λειτουργία: Δεν αγγίζει Docker, Documents, Xbox, Phone Link ή WebView2.">
                    <StackPanel>
                        <StackPanel Orientation="Horizontal" Margin="0,0,0,3">
                            <Ellipse Width="6" Height="6" Fill="#4ADE80" VerticalAlignment="Center" Margin="0,0,6,0" />
                            <TextBlock Text="Nilly Suite" FontSize="10.5" Foreground="#9AA0A8" />
                        </StackPanel>
                        <StackPanel Orientation="Horizontal">
                            <TextBlock Text="Nilly graphics · " FontSize="10.2" Foreground="#95A0B4" VerticalAlignment="Center" />
                            <Button x:Name="BtnSidebarSite" Content="nillygraphics.com" Style="{StaticResource LinkButton}" FontSize="10.2" FontWeight="SemiBold" VerticalAlignment="Center" />
                        </StackPanel>
                    </StackPanel>
                </Border>

                <!-- Navigation List (scrollable cleanly on small screens) -->
                <ScrollViewer VerticalScrollBarVisibility="Auto" Padding="0,6,0,6">
                    <StackPanel>
                        <TextBlock Text="ΣΥΣΤΗΜΑ" FontSize="9.8" FontWeight="SemiBold" Foreground="#95A0B4" Margin="18,4,0,4" />

                        <Button x:Name="BtnNavHome" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Αρχική" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavMyHub" Style="{StaticResource NavButton}" ToolTip="My Hub (RAM / Firefox)">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="My Hub" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavChatter" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Chatter Blocker" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavOnDemand" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="On-Demand Apps" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavStartup" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Startup Manager" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavClean" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Καθαρισμός δίσκου" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavProcs" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Διεργασίες (RAM)" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavHardware" Style="{StaticResource NavButton}" ToolTip="Hardware (CPU-Z / GPU-Z)">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Hardware Specs" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavTools" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Προστασία &amp; About" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>

                        <Border Height="1" Background="#343945" Margin="14,8,14,6" />
                        <TextBlock Text="DESIGN &amp; SEO" FontSize="9.8" FontWeight="SemiBold" Foreground="#95A0B4" Margin="18,2,0,4" />

                        <Button x:Name="BtnNavColorPicker" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Color Picker Pro" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavQrBarcode" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="QR &amp; Barcode Pro" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavPrintDpi" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Print &amp; DPI Calc" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavPixelRuler" Style="{StaticResource NavButton}" ToolTip="Nilly QuickSnap &amp; Pixel Ruler">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Pixel Ruler &amp; Snap" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavImageResizer" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Image Resizer" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnLaunchNillyDoc" Style="{StaticResource NavButton}" ToolTip="NillyDoc Pro — Πανάλαφρος PDF Editor (~2 MB, 0 MB RAM)">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /><ColumnDefinition Width="Auto" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" Foreground="#FC961F" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="NillyDoc Pro" Foreground="#E5E7EB" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                                <Path Grid.Column="2" Data="M 2 8 L 8 2 M 4 2 L 8 2 L 8 6" Stroke="#95A0B4" StrokeThickness="1.3" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Width="10" Height="10" VerticalAlignment="Center" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnLaunchNillyView" Style="{StaticResource NavButton}" ToolTip="NillyView Pro — 65-Format Image, Camera RAW, SVG &amp; PSD Studio">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /><ColumnDefinition Width="Auto" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" Foreground="#FC961F" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="NillyView Pro" Foreground="#E5E7EB" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                                <Path Grid.Column="2" Data="M 2 8 L 8 2 M 4 2 L 8 2 L 8 6" Stroke="#95A0B4" StrokeThickness="1.3" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Width="10" Height="10" VerticalAlignment="Center" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavImgPdf" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Images to PDF" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavBatchRenamer" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Batch Renamer" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavSeoText" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="SEO &amp; Text Tools" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavBase64Hash" Style="{StaticResource NavButton}" ToolTip="SVG / Image to Base64 &amp; File Hash">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="SVG, Base64 &amp; Hash" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>

                        <Border Height="1" Background="#343945" Margin="14,8,14,6" />
                        <TextBlock Text="UTILITIES" FontSize="9.8" FontWeight="SemiBold" Foreground="#95A0B4" Margin="18,2,0,4" />

                        <Button x:Name="BtnNavNotes" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Notes &amp; Snippets" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavFileLocksmith" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="File Locksmith" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavAlwaysOnTop" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Always On Top" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                        <Button x:Name="BtnNavGamepad" Style="{StaticResource NavButton}">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="22" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <TextBlock Grid.Column="0" FontFamily="Segoe MDL2 Assets" Text="" FontSize="13.5" VerticalAlignment="Center" />
                                <TextBlock Grid.Column="1" Text="Gamepad Tester" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                            </Grid>
                        </Button>
                    </StackPanel>
                </ScrollViewer>
            </DockPanel>
        </Border>

        <!-- MAIN CONTENT AREA (Responsive Container) -->
        <Grid Grid.Column="1" Margin="22,16,18,14">

            <!-- PAGE 1: HOME -->
            <ScrollViewer x:Name="PageHome" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040" Margin="0,0,6,0">
                    <!-- Clean 2-Column Page Header (Zero Collision!) -->
                    <Grid Margin="0,0,0,12">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*" />
                            <ColumnDefinition Width="12" />
                            <ColumnDefinition Width="Auto" />
                        </Grid.ColumnDefinitions>
                        <StackPanel Grid.Column="0" VerticalAlignment="Center">
                            <TextBlock Text="Επισκόπηση συστήματος" FontSize="23" FontWeight="SemiBold" Foreground="#F2F4F7" />
                            <TextBlock x:Name="TxtSysSpec" Text="Φόρτωση στοιχείων..." FontSize="12.5" Foreground="#A6B1C4" Margin="0,2,0,0" TextTrimming="CharacterEllipsis" />
                        </StackPanel>
                        <Button x:Name="BtnRefreshHome" Grid.Column="2" Style="{StaticResource IconButton}" ToolTip="Ανανέωση" VerticalAlignment="Center">
                            <Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" />
                        </Button>
                    </Grid>

                    <!-- PC Boost Card (Ariakit Surface & Restrained Hierarchy) -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="12" Padding="19,16" Margin="0,0,0,10">
                        <StackPanel>
                            <Grid Margin="0,0,0,10">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*" />
                                    <ColumnDefinition Width="12" />
                                    <ColumnDefinition Width="Auto" />
                                </Grid.ColumnDefinitions>
                                <StackPanel Grid.Column="0">
                                    <TextBlock Text="PC Boost" FontSize="16" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                    <TextBlock Text="Απελευθέρωση μνήμης RAM" FontSize="12.5" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                                </StackPanel>
                                <Border Grid.Column="2" Background="#181A20" BorderBrush="#343945" BorderThickness="1" CornerRadius="5" Padding="8,3" VerticalAlignment="Top">
                                    <TextBlock x:Name="TxtUptime" Text="Uptime: --" FontSize="12" FontFamily="Consolas" Foreground="#9AA0A8" />
                                </Border>
                            </Grid>

                            <Grid Margin="0,0,0,11">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*" />
                                    <ColumnDefinition Width="12" />
                                    <ColumnDefinition Width="*" />
                                </Grid.ColumnDefinitions>

                                <!-- Metric Well 1: RAM -->
                                <Border Grid.Column="0" Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="6" Padding="15,13">
                                    <StackPanel>
                                        <Grid Margin="0,0,0,3">
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*" />
                                                <ColumnDefinition Width="8" />
                                                <ColumnDefinition Width="Auto" />
                                            </Grid.ColumnDefinitions>
                                            <TextBlock Grid.Column="0" Text="Μνήμη (RAM)" FontSize="12" Foreground="#A6B1C4" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                                            <TextBlock x:Name="TxtRamDetail" Grid.Column="2" Text="-- / -- GB" FontSize="12" FontFamily="Consolas" Foreground="#9AA0A8" VerticalAlignment="Center" />
                                        </Grid>
                                        <TextBlock x:Name="TxtRamPct" Text="--%" FontSize="25" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,0,0,6" />
                                        <ProgressBar x:Name="BarRam" Height="6" Minimum="0" Maximum="100" Value="0" Background="#343945" Foreground="#FC961F" />
                                    </StackPanel>
                                </Border>

                                <!-- Metric Well 2: User Temp -->
                                <Border Grid.Column="2" Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="6" Padding="15,13">
                                    <StackPanel>
                                        <Grid Margin="0,0,0,3">
                                            <Grid.ColumnDefinitions>
                                                <ColumnDefinition Width="*" />
                                                <ColumnDefinition Width="8" />
                                                <ColumnDefinition Width="Auto" />
                                            </Grid.ColumnDefinitions>
                                            <TextBlock Grid.Column="0" Text="Προσωρινά αρχεία" FontSize="12" Foreground="#A6B1C4" VerticalAlignment="Center" TextTrimming="CharacterEllipsis" />
                                            <TextBlock x:Name="TxtBgHeavy" Grid.Column="2" Text="" FontSize="12" FontFamily="Consolas" Foreground="#9AA0A8" VerticalAlignment="Center" />
                                        </Grid>
                                        <TextBlock x:Name="TxtTempSize" Text="-- MB" FontSize="25" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,0,0,6" />
                                        <ProgressBar x:Name="BarTemp" Height="6" Minimum="0" Maximum="2048" Value="0" Background="#343945" Foreground="#60A5FA" />
                                    </StackPanel>
                                </Border>
                            </Grid>

                            <!-- Clean Ariakit Action Toolbar (Compact, Properly Proportioned!) -->
                            <WrapPanel Orientation="Horizontal">
                                <Button x:Name="BtnBoost" Style="{StaticResource PrimaryButton}" Height="37" Padding="14,0" Margin="0,0,8,0">
                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                        <Path Data="M 7.5 1 L 2.2 8 L 6.5 8 L 5.5 13 L 10.8 6 L 6.5 6 Z" Fill="#161819" Width="13" Height="14" VerticalAlignment="Center" Margin="0,0,7,0" />
                                        <TextBlock Text="Εκτέλεση Boost" VerticalAlignment="Center" />
                                    </StackPanel>
                                </Button>
                                <Button x:Name="BtnHomeColorPicker" Style="{StaticResource SecondaryButton}" Height="37" Padding="12,0" Margin="0,0,8,0">
                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                        <Ellipse Width="8" Height="8" Fill="#FC961F" VerticalAlignment="Center" Margin="0,0,7,0" />
                                        <TextBlock Text="Color Picker" VerticalAlignment="Center" />
                                    </StackPanel>
                                </Button>
                                <Button x:Name="BtnHomeOnDemand" Style="{StaticResource SecondaryButton}" Height="37" Padding="12,0">
                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                        <TextBlock Text="On-Demand Apps" VerticalAlignment="Center" Margin="0,0,7,0" />
                                        <Path Data="M 1 5.5 L 9 5.5 M 5.5 2 L 9 5.5 L 5.5 9" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="11" Height="11" VerticalAlignment="Center" />
                                    </StackPanel>
                                </Button>
                            </WrapPanel>
                            <TextBlock x:Name="TxtBoostStatus" Text="" FontSize="12.5" Foreground="#4ADE80" Margin="0,4,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                    </Border>

                    <!-- Multi-Disk Card -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="12" Padding="19,16" Margin="0,0,0,9">
                        <StackPanel>
                            <TextBlock Text="Χώρος στους δίσκους" FontSize="15" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,0,0,9" />
                            <ItemsControl x:Name="ListDrives">
                                <ItemsControl.ItemTemplate>
                                    <DataTemplate>
                                        <StackPanel Margin="0,0,0,10">
                                            <Grid Margin="0,0,0,4">
                                                <Grid.ColumnDefinitions>
                                                    <ColumnDefinition Width="*" />
                                                    <ColumnDefinition Width="12" />
                                                    <ColumnDefinition Width="Auto" />
                                                </Grid.ColumnDefinitions>
                                                <TextBlock Grid.Column="0" Text="{Binding Label}" FontSize="12" FontWeight="Medium" Foreground="#E5E7EB" TextTrimming="CharacterEllipsis" />
                                                <TextBlock Grid.Column="2" Text="{Binding FreeText}" FontSize="12.5" FontFamily="Consolas" Foreground="#A6B1C4" />
                                            </Grid>
<Grid Height="6"><Border CornerRadius="3" Background="#343945"/><Border Background="{Binding AccentBrush}" CornerRadius="3" RenderTransformOrigin="0,0"><Border.RenderTransform><ScaleTransform ScaleX="{Binding UsedFraction}" /></Border.RenderTransform></Border></Grid>
                                        </StackPanel>
                                    </DataTemplate>
                                </ItemsControl.ItemTemplate>
                            </ItemsControl>
                        </StackPanel>
                    </Border>

                    <!-- Responsive 2x2 Quick Actions (With Crisp Vector Icons) -->
                    <UniformGrid Columns="2" Margin="-5,0,-5,0">
                        <Button x:Name="BtnQuickClean" Style="{StaticResource CardButton}" Padding="14,13" Margin="5">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="30" /><ColumnDefinition Width="10" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Width="30" Height="30" CornerRadius="6" Background="#2A2D30" BorderBrush="#36393D" BorderThickness="1" VerticalAlignment="Top">
                                    <Path Data="M 2 3.5 L 12 3.5 M 5 3.5 L 5 2 L 9 2 L 9 3.5 M 3.5 3.5 L 4.2 12 L 9.8 12 L 10.5 3.5" Stroke="#FC961F" StrokeThickness="1.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" HorizontalAlignment="Center" VerticalAlignment="Center" />
                                </Border>
                                <StackPanel Grid.Column="2" VerticalAlignment="Center">
                                    <TextBlock Text="Καθαρισμός δίσκου" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                    <TextBlock Text="Έλεγχος χώρου και επιλογή αρχείων" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                                </StackPanel>
                            </Grid>
                        </Button>

                        <Button x:Name="BtnQuickProcs" Style="{StaticResource CardButton}" Padding="14,13" Margin="5">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="30" /><ColumnDefinition Width="10" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Width="30" Height="30" CornerRadius="6" Background="#2A2D30" BorderBrush="#36393D" BorderThickness="1" VerticalAlignment="Top">
                                    <Path Data="M 1 7.5 L 3.8 7.5 L 5.6 2.5 L 8.4 11.5 L 10.2 7.5 L 13 7.5" Stroke="#FC961F" StrokeThickness="1.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" HorizontalAlignment="Center" VerticalAlignment="Center" />
                                </Border>
                                <StackPanel Grid.Column="2" VerticalAlignment="Center">
                                    <TextBlock Text="Διεργασίες (RAM)" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                    <TextBlock x:Name="TxtProcCount" Text="Δες τι καταναλώνει μνήμη τώρα" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                                </StackPanel>
                            </Grid>
                        </Button>

                        <Button x:Name="BtnQuickStartup" Style="{StaticResource CardButton}" Padding="14,13" Margin="5">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="30" /><ColumnDefinition Width="10" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Width="30" Height="30" CornerRadius="6" Background="#2A2D30" BorderBrush="#36393D" BorderThickness="1" VerticalAlignment="Top">
                                    <Path Data="M 7 1.5 L 7 7 M 3.8 3.2 A 5 5 0 1 0 10.2 3.2" Stroke="#FC961F" StrokeThickness="1.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" Width="14" Height="14" HorizontalAlignment="Center" VerticalAlignment="Center" />
                                </Border>
                                <StackPanel Grid.Column="2" VerticalAlignment="Center">
                                    <TextBlock Text="Εκκίνηση (Startup)" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                    <TextBlock Text="Διαχείριση εφαρμογών εκκίνησης Windows" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                                </StackPanel>
                            </Grid>
                        </Button>

                        <Button x:Name="BtnQuickTaskbar" Style="{StaticResource CardButton}" Padding="14,13" Margin="5">
                            <Grid>
                                <Grid.ColumnDefinitions><ColumnDefinition Width="30" /><ColumnDefinition Width="10" /><ColumnDefinition Width="*" /></Grid.ColumnDefinitions>
                                <Border Grid.Column="0" Width="30" Height="30" CornerRadius="6" Background="#2A2D30" BorderBrush="#36393D" BorderThickness="1" VerticalAlignment="Top">
                                    <Path Data="M 1.5 2.5 L 12.5 2.5 L 12.5 11.5 L 1.5 11.5 Z M 1.5 9 L 12.5 9" Stroke="#FC961F" StrokeThickness="1.4" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" HorizontalAlignment="Center" VerticalAlignment="Center" />
                                </Border>
                                <StackPanel Grid.Column="2" VerticalAlignment="Center">
                                    <TextBlock Text="Επισκευή γραμμής εργασιών" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                    <TextBlock Text="Καθαρή επανεκκίνηση του Explorer" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                                </StackPanel>
                            </Grid>
                        </Button>
                    </UniformGrid>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 2: ON-DEMAND APPS -->
            <ScrollViewer x:Name="PageOnDemand" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,8">
                        <Button x:Name="BtnRefreshOD" Style="{StaticResource IconButton}" DockPanel.Dock="Right" Margin="12,0,0,0" ToolTip="Ανανέωση" VerticalAlignment="Center"><Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" /></Button><TextBlock Text="Εφαρμογές Κατά Ζήτηση (On-Demand)" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                        
                    </DockPanel>
                    <TextBlock Text="Κλείσε προσωρινά βαριές background εφαρμογές όταν δουλεύεις ή παίζεις και ξανάνοιξέ τες με 1 κλικ όποτε τις χρειαστείς. Δεν απεγκαθιστά τίποτα!" FontSize="12" Foreground="#A6B1C4" Margin="0,0,0,14" TextWrapping="Wrap" />

                    <Border Background="#24211D" BorderBrush="#3A3022" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,14">
                        <DockPanel>
                            <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                                <Button x:Name="BtnFocusMode" Content="Focus / Game Mode" Style="{StaticResource EmeraldButton}" Padding="14,8" FontSize="12.5" Margin="0,0,8,0" />
                                <Button x:Name="BtnRestoreOD" Content="Άνοιγμα Όλων" Style="{StaticResource SecondaryButton}" Padding="12,8" FontSize="12" />
                            </StackPanel>
                            <StackPanel Margin="0,0,12,0">
                                <TextBlock x:Name="TxtODTotal" Text="Συνολική RAM των ανιχνευμένων εφαρμογών: -- MB" FontSize="13.5" FontWeight="SemiBold" Foreground="#FC961F" />
                                <TextBlock Text="Focus Mode: κλείνει προσωρινά βαριές background εφαρμογές (Dropbox, Razer Synapse, Logi Options+) και κάνει RAM Trim." FontSize="11" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border x:Name="CardODDropbox" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10">
                        <DockPanel>
                            <Button x:Name="BtnToggleDropbox" Content="..." Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" MinWidth="135" VerticalAlignment="Center" />
                            <StackPanel Margin="0,0,12,0">
                                <TextBlock Text="Dropbox Sync" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                <TextBlock x:Name="TxtDropboxInfo" Text="Έλεγχος..." FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border x:Name="CardODRazer" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10">
                        <DockPanel>
                            <Button x:Name="BtnToggleRazer" Content="..." Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" MinWidth="135" VerticalAlignment="Center" />
                            <StackPanel Margin="0,0,12,0">
                                <TextBlock Text="Razer Synapse" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                <TextBlock x:Name="TxtRazerInfo" Text="Έλεγχος..." FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border x:Name="CardODLogiOpt" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10">
                        <DockPanel>
                            <Button x:Name="BtnToggleLogiOpt" Content="..." Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" MinWidth="135" VerticalAlignment="Center" />
                            <StackPanel Margin="0,0,12,0">
                                <TextBlock Text="Logi Options+" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                <TextBlock x:Name="TxtLogiOptInfo" Text="Έλεγχος..." FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border x:Name="CardODGHUB" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10">
                        <DockPanel>
                            <Button x:Name="BtnToggleGHUB" Content="..." Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" MinWidth="135" VerticalAlignment="Center" />
                            <StackPanel Margin="0,0,12,0">
                                <TextBlock Text="Logitech G HUB" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                <TextBlock x:Name="TxtGHUBInfo" Text="Έλεγχος..." FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="11">
                        <TextBlock x:Name="TxtODStatus" Text="Tip: Τα περισσότερα περιφερειακά κρατούν βασικά DPI / On-Board profiles στη μνήμη τους ακόμα κι όταν το software είναι κλειστό." FontSize="11.5" Foreground="#A6B1C4" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 3: DEEP CLEANUP -->
            <ScrollViewer x:Name="PageClean" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnScanClean" Content="Σάρωση" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="14,6" FontSize="12" Margin="12,0,0,0" /><TextBlock Text="Καθαρισμός δίσκου" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                        
                    </DockPanel>

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="10" Padding="16" Margin="0,0,0,12">
                      <StackPanel>
                        <TextBlock x:Name="UsageLabel" Foreground="#F2F4F7" FontWeight="SemiBold" FontSize="14"/>
                        <ProgressBar x:Name="DiskUsageBar" Height="7" Margin="0,10,0,10" Maximum="100" Background="#343945" Foreground="#FC961F"/>
                        <TextBlock x:Name="TxtCleanLog" Foreground="#C6CCD4" TextWrapping="Wrap" FontSize="12"/>
                        <ProgressBar x:Name="ScanProgress" IsIndeterminate="True" Height="3" Margin="0,8,0,0" Visibility="Collapsed"/>
                      </StackPanel>
                    </Border>
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="10" Padding="16,8" Margin="0,0,0,12">
                        <StackPanel>
                            <Grid Margin="0,6">
                              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                              <StackPanel>
                                <CheckBox x:Name="ChkTemp" Content="Προσωρινά αρχεία Windows" IsChecked="True" />
                                <TextBlock Text="Αρχεία .tmp, .temp, .log και .dmp παλαιότερα από 7 ημέρες" TextWrapping="Wrap" FontSize="11.5" Foreground="#A6B1C4" Margin="25,2,8,2"/>
                              </StackPanel>
                              <TextBlock x:Name="LblTemp" Grid.Column="1" Foreground="#FC961F" FontWeight="SemiBold" VerticalAlignment="Center"/>
                            </Grid>
                            <Grid Margin="0,6">
                              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                              <StackPanel>
                                <CheckBox x:Name="ChkBrowsers" Content="Προσωρινή μνήμη περιήγησης" IsChecked="False" />
                                <TextBlock Text="Chrome, Edge, Firefox και Brave. Διατηρούνται οι κωδικοί και τα cookies." TextWrapping="Wrap" FontSize="11.5" Foreground="#A6B1C4" Margin="25,2,8,2"/>
                              </StackPanel>
                              <TextBlock x:Name="LblBrowsers" Grid.Column="1" Foreground="#FC961F" FontWeight="SemiBold" VerticalAlignment="Center"/>
                            </Grid>
                            <Grid Margin="0,6">
                              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                              <StackPanel>
                                <CheckBox x:Name="ChkChromeAI" Content="Τοπικό μοντέλο AI του Chrome" IsChecked="False" />
                                <TextBlock Text="Ο Chrome ενδέχεται να κατεβάσει ξανά το μοντέλο." TextWrapping="Wrap" FontSize="11.5" Foreground="#A6B1C4" Margin="25,2,8,2"/>
                              </StackPanel>
                              <TextBlock x:Name="LblChromeAI" Grid.Column="1" Foreground="#FC961F" FontWeight="SemiBold" VerticalAlignment="Center"/>
                            </Grid>
                            <Grid Margin="0,6">
                              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                              <StackPanel>
                                <CheckBox x:Name="ChkDev" Content="Εργαλεία ανάπτυξης και διαγνωστικά" IsChecked="False" />
                                <TextBlock Text="Προσωρινή μνήμη npm και pip, αρχεία σφαλμάτων και ενημερώσεων" TextWrapping="Wrap" FontSize="11.5" Foreground="#A6B1C4" Margin="25,2,8,2"/>
                              </StackPanel>
                              <TextBlock x:Name="LblDev" Grid.Column="1" Foreground="#FC961F" FontWeight="SemiBold" VerticalAlignment="Center"/>
                            </Grid>
                            <Grid Margin="0,6">
                              <Grid.ColumnDefinitions><ColumnDefinition Width="*"/><ColumnDefinition Width="Auto"/></Grid.ColumnDefinitions>
                              <StackPanel>
                                <CheckBox x:Name="ChkSpotify" Content="Προσωρινή μνήμη Spotify" IsChecked="False" />
                                <TextBlock Text="Μόνο η προσωρινή μνήμη του προγράμματος περιήγησης. Διατηρούνται οι λήψεις." TextWrapping="Wrap" FontSize="11.5" Foreground="#A6B1C4" Margin="25,2,8,2"/>
                              </StackPanel>
                              <TextBlock x:Name="LblSpotify" Grid.Column="1" Foreground="#FC961F" FontWeight="SemiBold" VerticalAlignment="Center"/>
                            </Grid>
                            <Separator Background="#343945" Margin="0,10" />

                            <DockPanel>
                                <TextBlock Text="Σύνολο επιλεγμένων:" FontSize="13.5" FontWeight="SemiBold" Foreground="#F2F4F7" VerticalAlignment="Center" />
                                <TextBlock x:Name="LblCleanTotal" Text="0 MB" FontSize="16" FontWeight="Bold" Foreground="#4ADE80" HorizontalAlignment="Right" />
                            </DockPanel>
                        </StackPanel>
                    </Border>

                    <WrapPanel Margin="0,0,0,12">
                        <Button x:Name="BtnRunClean" Content="Καθαρισμός επιλεγμένων" IsEnabled="False" Style="{StaticResource PrimaryButton}" Margin="0,0,10,6" />
                        <Button x:Name="ShowCleanFiles" Content="Προβολή αρχείων" IsEnabled="False" Style="{StaticResource SecondaryButton}" Margin="0,0,10,6"/>
                        <Button x:Name="BtnWinUpdateClean" Content="Χώρος αποθήκευσης Windows ↗" Style="{StaticResource SecondaryButton}" Margin="0,0,10,6"/>
                        <Button x:Name="OpenRecycle" Style="{StaticResource SecondaryButton}" Margin="0,0,0,6">
                            <StackPanel Orientation="Horizontal"><TextBlock Text="Κάδος ανακύκλωσης  "/><TextBlock x:Name="LblRecycle"/></StackPanel>
                        </Button>
                    </WrapPanel>
                    <TextBlock Text="Για τις εφαρμογές εμφανίζονται αρχεία παλαιότερα από 24 ώρες. Ο Κάδος ανοίγει χωριστά για έλεγχο." Foreground="#A6B1C4" FontSize="11.5" TextWrapping="Wrap"/>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 4: PROCESSES -->
            <Grid x:Name="PageProcs" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="*" />
                    <RowDefinition Height="Auto" />
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" Margin="0,0,0,10">
                    <Button x:Name="BtnRefreshProcs" Style="{StaticResource IconButton}" DockPanel.Dock="Right" Margin="12,0,0,0" ToolTip="Ανανέωση" VerticalAlignment="Center"><Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" /></Button><TextBlock Text="Κορυφαίες Διεργασίες (RAM)" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                    
                </DockPanel>

                <DockPanel Grid.Row="1" Margin="0,0,0,10">
                    <TextBlock Text="Φίλτρο:" Foreground="#A6B1C4" VerticalAlignment="Center" Margin="0,0,8,0" FontSize="12.5" />
                    <TextBox x:Name="TxtProcFilter" Background="#1E2027" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#343945" BorderThickness="1" Padding="8,6" FontSize="12.5" />
                </DockPanel>

                <ListView x:Name="ListProcs" Grid.Row="2" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12.5">
                    <ListView.View>
                        <GridView>
                            <GridViewColumn Header="Εφαρμογή" Width="260" DisplayMemberBinding="{Binding Name}" />
                            <GridViewColumn Header="Διεργασίες" Width="90" DisplayMemberBinding="{Binding Count}" />
                            <GridViewColumn Header="RAM (MB)" Width="110" DisplayMemberBinding="{Binding RAM_MB}" />
                            <GridViewColumn Header="Τύπος" Width="120" DisplayMemberBinding="{Binding Type}" />
                        </GridView>
                    </ListView.View>
                </ListView>

                <DockPanel Grid.Row="3" Margin="0,12,0,0">
                    <Button x:Name="BtnKillProc" Content="Τερματισμός Εφαρμογής" Style="{StaticResource DangerButton}" DockPanel.Dock="Right" Margin="12,0,0,0" /><TextBlock x:Name="TxtProcStatus" Text="Επίλεξε μια εφαρμογή χρήστη για τερματισμό (οι διεργασίες Windows, Docker &amp; FanControl προστατεύονται)." FontSize="11.5" Foreground="#A6B1C4" VerticalAlignment="Center" TextWrapping="Wrap" />
                    
                </DockPanel>
            </Grid>

            <!-- PAGE 5: PROTECTION & ABOUT -->
            <ScrollViewer x:Name="PageTools" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <TextBlock Text="Προστασία, Συντομεύσεις &amp; Πληροφορίες" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,0,0,14" />

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10">
                        <DockPanel>
                            <Button x:Name="BtnDefenderScan" Content="Quick Scan" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" Padding="16,8" FontSize="13" />
                            <StackPanel Margin="0,0,10,0">
                                <TextBlock Text="Windows Defender (Έλεγχος Ιών)" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                <TextBlock x:Name="TxtDefenderInfo" Text="Έλεγχος κατάστασης..." FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,12">
                        <DockPanel>
                            <Button x:Name="BtnNetCheck" Content="Έλεγχος &amp; Flush DNS" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" />
                            <StackPanel Margin="0,0,10,0">
                                <TextBlock Text="Έλεγχος Δικτύου &amp; DNS" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                <TextBlock x:Name="TxtNetInfo" Text="Έλεγχος σύνδεσης (ping 1.1.1.1) και καθαρισμός DNS cache" FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <UniformGrid Columns="2" Margin="-5,0,-5,10">
                        <Button x:Name="BtnWinUpdate" Style="{StaticResource CardButton}" Margin="5">
                            <StackPanel>
                                <TextBlock Text="Windows Update" FontSize="13.5" FontWeight="SemiBold" />
                                <TextBlock Text="Έλεγχος ενημερώσεων Windows" FontSize="11" Foreground="#A6B1C4" Margin="0,3,0,0" />
                            </StackPanel>
                        </Button>
                        <Button x:Name="BtnWinSecurity" Style="{StaticResource CardButton}" Margin="5">
                            <StackPanel>
                                <TextBlock Text="Windows Security" FontSize="13.5" FontWeight="SemiBold" />
                                <TextBlock Text="Άνοιγμα κέντρου ασφαλείας" FontSize="11" Foreground="#A6B1C4" Margin="0,3,0,0" />
                            </StackPanel>
                        </Button>
                        <Button x:Name="BtnInstalledApps" Style="{StaticResource CardButton}" Margin="5">
                            <StackPanel>
                                <TextBlock Text="Εγκατεστημένες Εφαρμογές" FontSize="13.5" FontWeight="SemiBold" />
                                <TextBlock Text="Απεγκατάσταση προγραμμάτων" FontSize="11" Foreground="#A6B1C4" Margin="0,3,0,0" />
                            </StackPanel>
                        </Button>
                        <Button x:Name="BtnStorageSense" Style="{StaticResource CardButton}" Margin="5">
                            <StackPanel>
                                <TextBlock Text="Storage Sense" FontSize="13.5" FontWeight="SemiBold" />
                                <TextBlock Text="Ρυθμίσεις αποθήκευσης Windows" FontSize="11" Foreground="#A6B1C4" Margin="0,3,0,0" />
                            </StackPanel>
                        </Button>
                        <Button x:Name="BtnOpenScripts" Style="{StaticResource CardButton}" Margin="5">
                            <StackPanel>
                                <TextBlock Text="Φάκελος Εφαρμογής" FontSize="13.5" FontWeight="SemiBold" />
                                <TextBlock Text="Άνοιγμα φακέλου PC Manager &amp; Tools" FontSize="11" Foreground="#A6B1C4" Margin="0,3,0,0" />
                            </StackPanel>
                        </Button>
                        <Button x:Name="BtnTaskbarRepair2" Style="{StaticResource CardButton}" Margin="5">
                            <StackPanel>
                                <TextBlock Text="Επισκευή Taskbar" FontSize="13.5" FontWeight="SemiBold" />
                                <TextBlock Text="Καθαρή επανεκκίνηση Explorer" FontSize="11" Foreground="#A6B1C4" Margin="0,3,0,0" />
                            </StackPanel>
                        </Button>
                    </UniformGrid>

                    <!-- SEO Branding About Card + On-Demand GitHub Update Checker -->
                    <Border Background="#17191F" BorderBrush="#3A3022" BorderThickness="1" CornerRadius="8" Padding="16">
                        <StackPanel>
                            <DockPanel>
                                <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                                    <Button x:Name="BtnCheckUpdate" Content="Έλεγχος Ενημερώσεων" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                    <Button x:Name="BtnAboutSite" Style="{StaticResource PrimaryButton}" Padding="13,7" FontSize="12"><StackPanel Orientation="Horizontal" VerticalAlignment="Center"><TextBlock Text="Επίσκεψη Site" VerticalAlignment="Center" Margin="0,0,6,0" /><Path Data="M 2 9 L 9 2 M 4.5 2 L 9 2 L 9 6.5" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="11" Height="11" VerticalAlignment="Center" /></StackPanel></Button>
                                </StackPanel>
                                <StackPanel Margin="0,0,12,0">
                                    <TextBlock Text="Nilly PC Manager &amp; Tools v$AppVersion" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                                    <TextBlock Text="created by Nilly graphics" FontSize="12.5" FontWeight="SemiBold" Foreground="#FC961F" Margin="0,4,0,2" />
                                    <TextBlock Text="https://nillygraphics.com/  •  0 MB RAM στο παρασκήνιο  •  17 Modular QuickTools" FontSize="11.5" Foreground="#A6B1C4" TextWrapping="Wrap" />
                                </StackPanel>
                            </DockPanel>
                            <TextBlock x:Name="TxtUpdateStatus" Text="" FontSize="11.5" Foreground="#4ADE80" Margin="0,8,0,0" TextWrapping="Wrap" Visibility="Collapsed" />
                        </StackPanel>
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 6: NILLY QUICKTOOLS #1 — COLOR PICKER PRO -->
            <ScrollViewer x:Name="PageColorPicker" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">
                            <Button x:Name="BtnCPPickScreen" Content="Επιλογή από Οθόνη (Loupe)" Style="{StaticResource PrimaryButton}" Padding="15,9" Margin="0,0,8,0" />
                            <Button x:Name="BtnCPLiveSpy" Content="Live Spy (Click/F2)" Style="{StaticResource SecondaryButton}" Padding="13,9" />
                        </StackPanel><StackPanel>
                            <TextBlock Text="Color Picker Pro" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Μεγεθυντικός φακός οθόνης (11×11 Loupe) · HEX / RGB / HSL / CMYK · WCAG Contrast" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <!-- Main Swatch Preview + Manual HEX Input -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="16" Margin="0,4,0,12">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="150" />
                                <ColumnDefinition Width="18" />
                                <ColumnDefinition Width="*" />
                            </Grid.ColumnDefinitions>

                            <Border x:Name="BoxCPPreview" Grid.Column="0" Height="96" CornerRadius="8" Background="#FC961F" BorderBrush="#36393D" BorderThickness="1">
                                <TextBlock x:Name="TxtCPPreviewHex" Text="#FC961F" FontFamily="Consolas" FontSize="16" FontWeight="Bold" Foreground="#181A20" HorizontalAlignment="Center" VerticalAlignment="Center" />
                            </Border>

                            <StackPanel Grid.Column="2" VerticalAlignment="Center">
                                <TextBlock Text="Εισαγωγή ή επικόλληση HEX (Enter για μετατροπή):" FontSize="12" Foreground="#A6B1C4" Margin="0,0,0,6" />
                                <DockPanel Margin="0,0,0,10">
                                    <Button x:Name="BtnCPApplyHex" Content="Εφαρμογή" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Margin="8,0,0,0" Padding="14,7" />
                                    <TextBox x:Name="TxtCPInputHex" Text="#FC961F" FontFamily="Consolas" FontSize="14" FontWeight="SemiBold" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="10,7" />
                                </DockPanel>
                                <TextBlock x:Name="TxtCPContrast" Text="WCAG Contrast..." FontSize="11.5" Foreground="#C6CCD4" TextWrapping="Wrap" />
                            </StackPanel>
                        </Grid>
                    </Border>

                    <!-- Responsive Copy Format Cards -->
                    <UniformGrid Columns="2" Margin="-5,0,-5,10">
                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="12" Margin="5">
                            <DockPanel>
                                <Button x:Name="BtnCopyHex" Content="Copy" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="11,5" FontSize="11.5" />
                                <StackPanel Margin="0,0,8,0">
                                    <TextBlock Text="HEX" FontSize="10.5" FontWeight="Bold" Foreground="#95A0B4" />
                                    <TextBlock x:Name="ValCPHex" Text="#FC961F" FontFamily="Consolas" FontSize="13.5" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,2,0,0" />
                                </StackPanel>
                            </DockPanel>
                        </Border>

                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="12" Margin="5">
                            <DockPanel>
                                <Button x:Name="BtnCopyRgb" Content="Copy" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="11,5" FontSize="11.5" />
                                <StackPanel Margin="0,0,8,0">
                                    <TextBlock Text="RGB" FontSize="10.5" FontWeight="Bold" Foreground="#95A0B4" />
                                    <TextBlock x:Name="ValCPRgb" Text="rgb(252, 150, 31)" FontFamily="Consolas" FontSize="13" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,2,0,0" />
                                </StackPanel>
                            </DockPanel>
                        </Border>

                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="12" Margin="5">
                            <DockPanel>
                                <Button x:Name="BtnCopyHsl" Content="Copy" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="11,5" FontSize="11.5" />
                                <StackPanel Margin="0,0,8,0">
                                    <TextBlock Text="HSL" FontSize="10.5" FontWeight="Bold" Foreground="#95A0B4" />
                                    <TextBlock x:Name="ValCPHsl" Text="hsl(198, 93%, 60%)" FontFamily="Consolas" FontSize="13" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,2,0,0" />
                                </StackPanel>
                            </DockPanel>
                        </Border>

                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="12" Margin="5">
                            <DockPanel>
                                <Button x:Name="BtnCopyCmyk" Content="Copy" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="11,5" FontSize="11.5" />
                                <StackPanel Margin="0,0,8,0">
                                    <TextBlock Text="CMYK (Εκτύπωση)" FontSize="10.5" FontWeight="Bold" Foreground="#FC961F" />
                                    <TextBlock x:Name="ValCPCmyk" Text="cmyk(77%, 24%, 0%, 3%)" FontFamily="Consolas" FontSize="12.5" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,2,0,0" />
                                </StackPanel>
                            </DockPanel>
                        </Border>
                    </UniformGrid>

                    <!-- CSS Variable Row -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,12">
                        <DockPanel>
                            <Button x:Name="BtnCopyCss" Content="Copy CSS" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="12,5" FontSize="11.5" />
                            <StackPanel Margin="0,0,8,0">
                                <TextBlock Text="CSS VARIABLE" FontSize="10.5" FontWeight="Bold" Foreground="#95A0B4" />
                                <TextBlock x:Name="ValCPCss" Text="--brand-color: #FC961F;" FontFamily="Consolas" FontSize="13" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,2,0,0" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <!-- Tints & Shades Strip -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,12">
                        <StackPanel>
                            <TextBlock Text="Αποχρώσεις (Tints &amp; Shades — κλικ σε οποιοδήποτε πλακίδιο για αντιγραφή)" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" Margin="0,0,0,8" />
                            <UniformGrid x:Name="PanelCPShades" Columns="7" />
                        </StackPanel>
                    </Border>

                    <!-- Recent Colors History -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,10">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,8">
                                <Button x:Name="BtnCPClearHist" Content="Καθαρισμός" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="10,4" FontSize="11" Margin="12,0,0,0" /><TextBlock Text="Πρόσφατα Χρώματα" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" VerticalAlignment="Center" TextWrapping="Wrap" />
                                
                            </DockPanel>
                            <WrapPanel x:Name="PanelCPHistory" />
                        </StackPanel>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtCPStatus" Text="Πάτα 'Επιλογή από Οθόνη (Loupe)' · Αριστερό κλικ = αντιγραφή HEX · Βελάκια = μετακίνηση 1 pixel · Esc = ακύρωση." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 7: NILLY QUICKTOOLS #2 — QR CODE & BARCODE PRO -->
            <ScrollViewer x:Name="PageQrBarcode" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">
                            <Button x:Name="BtnQRBatch" Content="Μαζική (CSV)" Style="{StaticResource SecondaryButton}" Padding="12,8" FontSize="12" Margin="0,0,8,0" />
                            <Button x:Name="BtnQRGenerate" Content="Δημιουργία" Style="{StaticResource PrimaryButton}" Padding="16,8" FontSize="12.5" />
                        </StackPanel>
                        <StackPanel>
                            <TextBlock Text="QR &amp; Barcode Pro" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" />
                            <TextBlock Text="Static · Outlined SVG · Print PDF (CMYK K100) · 300 DPI PNG" FontSize="11.5" Foreground="#A6B1C4" Margin="0,2,0,0" />
                        </StackPanel>
                    </DockPanel>

                    <!-- Clean 2-Column Split: Minimal Controls Left + Clean Preview Right -->
                    <Grid Margin="0,2,0,12">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1.28*" />
                            <ColumnDefinition Width="14" />
                            <ColumnDefinition Width="0.97*" />
                        </Grid.ColumnDefinitions>

                        <!-- LEFT: Minimal Context-Aware Controls -->
                        <Border Grid.Column="0" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="15">
                            <StackPanel>
                                <!-- Row 1: Type & Standard -->
                                <Grid Margin="0,0,0,10">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="0.95*" />
                                        <ColumnDefinition Width="10" />
                                        <ColumnDefinition Width="1.25*" />
                                    </Grid.ColumnDefinitions>
                                    <StackPanel Grid.Column="0">
                                        <TextBlock Text="Τύπος" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                        <ComboBox x:Name="CmbQRMode" SelectedIndex="0" FontSize="12.5" Padding="7,5">
                                            <ComboBoxItem Content="QR Code" Tag="QR" />
                                            <ComboBoxItem Content="Barcode" Tag="BARCODE" />
                                        </ComboBox>
                                    </StackPanel>

                                    <StackPanel x:Name="PanelQROptions" Grid.Column="2">
                                        <TextBlock Text="Περιεχόμενο" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                        <ComboBox x:Name="CmbQRTpl" SelectedIndex="0" FontSize="12.5" Padding="7,5">
                                            <ComboBoxItem Content="URL / Website" Tag="URL" />
                                            <ComboBoxItem Content="vCard (Επαφή)" Tag="VCARD" />
                                            <ComboBoxItem Content="Wi-Fi" Tag="WIFI" />
                                            <ComboBoxItem Content="Τηλέφωνο" Tag="PHONE" />
                                            <ComboBoxItem Content="WhatsApp" Tag="WHATSAPP" />
                                            <ComboBoxItem Content="Κείμενο" Tag="TEXT" />
                                        </ComboBox>
                                    </StackPanel>

                                    <StackPanel x:Name="PanelBCOptions" Grid.Column="2" Visibility="Collapsed">
                                        <TextBlock Text="Πρότυπο" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                        <ComboBox x:Name="CmbBCFormat" SelectedIndex="0" FontSize="12.5" Padding="7,5">
                                            <ComboBoxItem Content="EAN-13 (Προϊόντα 520...)" Tag="EAN13" />
                                            <ComboBoxItem Content="EAN-8 (Μικρές συσκευασίες)" Tag="EAN8" />
                                            <ComboBoxItem Content="GS1-128 (GTIN + Batch + Λήξη)" Tag="GS1128" />
                                            <ComboBoxItem Content="ITF-14 (Κούτες GS1)" Tag="ITF14" />
                                            <ComboBoxItem Content="UPC-A (ΗΠΑ / Amazon)" Tag="UPCA" />
                                            <ComboBoxItem Content="UPC-E (Μικρό ΗΠΑ)" Tag="UPCE" />
                                            <ComboBoxItem Content="ISBN-13 (Βιβλία)" Tag="ISBN13" />
                                            <ComboBoxItem Content="ISSN (Περιοδικά)" Tag="ISSN" />
                                            <ComboBoxItem Content="Code 128 (SKU / Courier)" Tag="CODE128" />
                                            <ComboBoxItem Content="Code 39 (Βιομηχανικά)" Tag="CODE39" />
                                        </ComboBox>
                                    </StackPanel>
                                </Grid>

                                <!-- Row 2: Main Code/URL Input + Clean +1 & Sample -->
                                <DockPanel Margin="0,0,0,4">
                                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Right">
                                        <Button x:Name="BtnQRNextCode" Content="+1" Style="{StaticResource LinkButton}" FontSize="11.5" FontWeight="Bold" Margin="0,0,10,0" Visibility="Collapsed" ToolTip="Επόμενος διαδοχικός κωδικός (+1 με αυτόματο check digit)" />
                                        <Button x:Name="BtnQRSample" Content="Δείγμα" Style="{StaticResource LinkButton}" FontSize="11" Visibility="Collapsed" />
                                    </StackPanel>
                                    <TextBlock x:Name="LblQRMain" Text="URL / Website:" FontSize="11" Foreground="#C6CCD4" TextTrimming="CharacterEllipsis" />
                                </DockPanel>
                                <TextBox x:Name="TxtQRMain" Text="https://nillygraphics.com/" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="9,7" FontSize="13" Margin="0,0,0,10" />

                                <!-- Extra dynamic fields (vCard / WiFi / WhatsApp) -->
                                <StackPanel x:Name="RowQRExtra1" Visibility="Collapsed" Margin="0,0,0,7">
                                    <TextBlock x:Name="LblQRExtra1" Text="Πεδίο 1:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                    <TextBox x:Name="TxtQRExtra1" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12" />
                                </StackPanel>
                                <StackPanel x:Name="RowQRExtra2" Visibility="Collapsed" Margin="0,0,0,7">
                                    <TextBlock x:Name="LblQRExtra2" Text="Πεδίο 2:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                    <TextBox x:Name="TxtQRExtra2" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12" />
                                </StackPanel>
                                <StackPanel x:Name="RowQRExtra3" Visibility="Collapsed" Margin="0,0,0,7">
                                    <TextBlock x:Name="LblQRExtra3" Text="Πεδίο 3:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                    <TextBox x:Name="TxtQRExtra3" Text="https://nillygraphics.com/" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12" />
                                </StackPanel>

                                <!-- Row 3A: QR Card Style & Labels -->
                                <StackPanel x:Name="PanelQRCardStyle" Margin="0,0,0,10">
                                    <Grid Margin="0,0,0,8">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="1*" />
                                            <ColumnDefinition Width="10" />
                                            <ColumnDefinition Width="1.25*" />
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0">
                                            <TextBlock Text="Στυλ QR" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                            <ComboBox x:Name="CmbQRStyle" SelectedIndex="1" FontSize="12" Padding="7,5">
                                                <ComboBoxItem Content="Απλό QR (Χωρίς πλαίσιο)" Tag="CLASSIC" />
                                                <ComboBoxItem Content="Κάτω κάρτα (Ίσια)" Tag="BOTTOM_CARD" />
                                                <ComboBoxItem Content="Πάνω κάρτα (Ίσια)" Tag="TOP_CARD" />
                                                <ComboBoxItem Content="Πλαϊνή δεξιά (Ίσια)" Tag="SIDE_RIGHT_STRAIGHT" />
                                                <ComboBoxItem Content="Πλαϊνή αριστερά (Ίσια)" Tag="SIDE_LEFT_STRAIGHT" />
                                                <ComboBoxItem Content="Πλαϊνή δεξιά (90°)" Tag="SIDE_CARD" />
                                                <ComboBoxItem Content="Περίγραμμα + Κάτω Badge" Tag="OUTLINE_BADGE" />
                                                <ComboBoxItem Content="Στρογγυλεμένο πλαίσιο" Tag="ROUNDED_FRAME" />
                                                <ComboBoxItem Content="Γωνίες σκόπευσης (Scan)" Tag="CORNERS_FRAME" />
                                            </ComboBox>
                                        </StackPanel>
                                        <StackPanel x:Name="PanelQRCaptionRow" Grid.Column="2" Visibility="Collapsed">
                                            <TextBlock Text="Λεζάντα (προαιρετικό)" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                            <TextBox x:Name="TxtQRCaption" Text="" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,5" FontSize="12" />
                                        </StackPanel>
                                        <StackPanel x:Name="PanelQRPresets" Grid.Column="2" VerticalAlignment="Bottom">
                                            <TextBlock Text="Έτοιμοι συνδυασμοί" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,6" />
                                            <StackPanel Orientation="Horizontal">
                                                <Button x:Name="BtnQRPresetNavy" ToolTip="Navy + Κόκκινο" Width="28" Height="22" Margin="0,0,6,0" Padding="0" Background="#142B5E" BorderBrush="#E31E24" BorderThickness="0,0,10,0" Cursor="Hand" />
                                                <Button x:Name="BtnQRPresetTerra" ToolTip="Terracotta" Width="28" Height="22" Margin="0,0,6,0" Padding="0" Background="#A95A58" BorderBrush="#A95A58" BorderThickness="1" Cursor="Hand" />
                                                <Button x:Name="BtnQRPresetBlack" ToolTip="Μαύρο K100" Width="28" Height="22" Margin="0,0,6,0" Padding="0" Background="#111111" BorderBrush="#525860" BorderThickness="1" Cursor="Hand" />
                                                <Button x:Name="BtnQRPresetForest" ToolTip="Πράσινο + Κεχριμπάρι" Width="28" Height="22" Padding="0" Background="#1B4332" BorderBrush="#D97706" BorderThickness="0,0,10,0" Cursor="Hand" />
                                            </StackPanel>
                                        </StackPanel>
                                    </Grid>
                                    <Grid x:Name="PanelQRCardLabels">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*" />
                                            <ColumnDefinition Width="10" />
                                            <ColumnDefinition Width="*" />
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0">
                                            <TextBlock Text="Κείμενο 1 (Bold)" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                            <TextBox x:Name="TxtQRLine1" Text="ΔΕΙΤΕ ΤΟ ΠΡΟΪΟΝ" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,5" FontSize="12" />
                                        </StackPanel>
                                        <StackPanel Grid.Column="2">
                                            <TextBlock Text="Κείμενο 2" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                            <TextBox x:Name="TxtQRLine2" Text="PRODUCT INFO" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,5" FontSize="12" />
                                        </StackPanel>
                                    </Grid>
                                </StackPanel>

                                <!-- Row 3B: Barcode Packaging & Print Options -->
                                <StackPanel x:Name="PanelBCPrintOptions" Visibility="Collapsed" Margin="0,0,0,10">
                                    <Grid Margin="0,0,0,8">
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="1.25*" />
                                            <ColumnDefinition Width="10" />
                                            <ColumnDefinition Width="0.95*" />
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0">
                                            <TextBlock Text="Στυλ" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                            <ComboBox x:Name="CmbBCStyle" SelectedIndex="0" FontSize="12" Padding="7,5">
                                                <ComboBoxItem Content="Πλαίσιο + Batch No:" Tag="PACKAGING_BATCH" />
                                                <ComboBoxItem Content="Πλαίσιο (χωρίς Batch)" Tag="PACKAGING_BOX" />
                                                <ComboBoxItem Content="Επίπεδες ράβδοι" Tag="FLAT" />
                                                <ComboBoxItem Content="Κλασικό GS1" Tag="CLASSIC" />
                                            </ComboBox>
                                        </StackPanel>
                                        <StackPanel x:Name="PanelBCBatchField" Grid.Column="2">
                                            <TextBlock Text="Κάτω πεδίο" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                            <TextBox x:Name="TxtBCBatchLabel" Text="Batch No:" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,5" FontSize="12" />
                                        </StackPanel>
                                    </Grid>
                                    <Grid>
                                        <Grid.ColumnDefinitions>
                                            <ColumnDefinition Width="*" />
                                            <ColumnDefinition Width="8" />
                                            <ColumnDefinition Width="*" />
                                            <ColumnDefinition Width="8" />
                                            <ColumnDefinition Width="*" />
                                        </Grid.ColumnDefinitions>
                                        <StackPanel Grid.Column="0">
                                            <TextBlock Text="Κλίμακα" FontSize="10.5" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                            <ComboBox x:Name="CmbBCScale" SelectedIndex="1" FontSize="11.5" Padding="6,4">
                                                <ComboBoxItem Content="80%" Tag="80" />
                                                <ComboBoxItem Content="100%" Tag="100" />
                                                <ComboBoxItem Content="120%" Tag="120" />
                                                <ComboBoxItem Content="150%" Tag="150" />
                                                <ComboBoxItem Content="200%" Tag="200" />
                                            </ComboBox>
                                        </StackPanel>
                                        <StackPanel Grid.Column="2">
                                            <TextBlock Text="Ύψος" FontSize="10.5" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                            <ComboBox x:Name="CmbBCHeight" SelectedIndex="0" FontSize="11.5" Padding="6,4">
                                                <ComboBoxItem Content="Συμπαγές" Tag="COMPACT" />
                                                <ComboBoxItem Content="Κανονικό" Tag="STANDARD" />
                                                <ComboBoxItem Content="Ψηλό" Tag="TALL" />
                                            </ComboBox>
                                        </StackPanel>
                                        <StackPanel Grid.Column="4">
                                            <TextBlock Text="BWR" FontSize="10.5" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                            <ComboBox x:Name="CmbBCBwr" SelectedIndex="0" FontSize="11.5" Padding="6,4">
                                                <ComboBoxItem Content="0.00 mm" Tag="0.00" />
                                                <ComboBoxItem Content="0.02 Offset" Tag="0.02" />
                                                <ComboBoxItem Content="0.04 Flexo" Tag="0.04" />
                                            </ComboBox>
                                        </StackPanel>
                                    </Grid>
                                </StackPanel>

                                <!-- Row 4: Clean Minimal Color Strip + Χωρίς φόντο -->
                                <WrapPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="0,0,0,8">
                                    <StackPanel Margin="0,0,8,4">
                                        <TextBlock Text="Χρώμα" FontSize="10.5" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                        <StackPanel Orientation="Horizontal">
                                            <Border x:Name="SwatchQRFg" Width="16" Height="26" CornerRadius="4,0,0,4" Background="#142B5E" BorderBrush="#36393D" BorderThickness="1,1,0,1" />
                                            <TextBox x:Name="TxtQRFg" Text="#142B5E" Width="68" FontFamily="Consolas" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="5,4" FontSize="11.5" />
                                        </StackPanel>
                                    </StackPanel>
                                    <StackPanel x:Name="PanelQRAccent" Margin="0,0,8,4">
                                        <TextBlock Text="Tab" FontSize="10.5" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                        <StackPanel Orientation="Horizontal">
                                            <Border x:Name="SwatchQRAccent" Width="16" Height="26" CornerRadius="4,0,0,4" Background="#E31E24" BorderBrush="#36393D" BorderThickness="1,1,0,1" />
                                            <TextBox x:Name="TxtQRAccent" Text="#E31E24" Width="68" FontFamily="Consolas" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="5,4" FontSize="11.5" />
                                        </StackPanel>
                                    </StackPanel>
                                    <StackPanel Margin="0,0,10,4">
                                        <TextBlock Text="Φόντο" FontSize="10.5" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                        <StackPanel Orientation="Horizontal">
                                            <Border x:Name="SwatchQRBg" Width="16" Height="26" CornerRadius="4,0,0,4" Background="#FFFFFF" BorderBrush="#36393D" BorderThickness="1,1,0,1" />
                                            <TextBox x:Name="TxtQRBg" Text="#FFFFFF" Width="68" FontFamily="Consolas" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="5,4" FontSize="11.5" />
                                        </StackPanel>
                                    </StackPanel>
                                    <CheckBox x:Name="ChkQRTransparent" Content="Χωρίς φόντο" FontSize="11.5" Foreground="#E5E7EB" VerticalAlignment="Bottom" Margin="0,0,0,8" />
                                </WrapPanel>

                                <!-- Row 5: Single-Line Compact QR Print Row (Size / ECC / Dots / Logo) -->
                                <WrapPanel x:Name="PanelQRExtras" Orientation="Horizontal" VerticalAlignment="Center">
                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="0,2,8,0">
                                        <TextBlock Text="Μέγεθος:" FontSize="11" Foreground="#A6B1C4" VerticalAlignment="Center" Margin="0,0,4,0" />
                                        <ComboBox x:Name="CmbQRSizeMm" SelectedIndex="1" Width="70" FontSize="11" Padding="5,3">
                                            <ComboBoxItem Content="25 mm" Tag="25" />
                                            <ComboBoxItem Content="30 mm" Tag="30" />
                                            <ComboBoxItem Content="40 mm" Tag="40" />
                                            <ComboBoxItem Content="50 mm" Tag="50" />
                                        </ComboBox>
                                    </StackPanel>
                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="0,2,8,0">
                                        <TextBlock Text="ECC:" FontSize="11" Foreground="#A6B1C4" VerticalAlignment="Center" Margin="0,0,4,0" />
                                        <ComboBox x:Name="CmbQREcc" SelectedIndex="2" Width="74" FontSize="11" Padding="5,3">
                                            <ComboBoxItem Content="L (7%)" Tag="0" />
                                            <ComboBoxItem Content="M (15%)" Tag="1" />
                                            <ComboBoxItem Content="Q (25%)" Tag="2" />
                                            <ComboBoxItem Content="H (30%)" Tag="3" />
                                        </ComboBox>
                                    </StackPanel>
                                    <CheckBox x:Name="ChkQRRounded" Content="Dots" FontSize="11" VerticalAlignment="Center" Margin="0,2,8,0" />
                                    <StackPanel Orientation="Horizontal" VerticalAlignment="Center" Margin="0,2,0,0">
                                        <Button x:Name="BtnQRPickLogo" Content="Logo..." Style="{StaticResource SecondaryButton}" Padding="8,3" FontSize="11" />
                                        <Button x:Name="BtnQRClearLogo" Content="×" Style="{StaticResource SecondaryButton}" Padding="6,3" FontSize="11" Margin="4,0,0,0" Visibility="Collapsed" ToolTip="Αφαίρεση Logo" />
                                    </StackPanel>
                                </WrapPanel>
                            </StackPanel>
                        </Border>

                        <!-- RIGHT: Minimal Preview & Clean Export Bar -->
                        <Border Grid.Column="2" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14">
                            <StackPanel>
                                <Border Background="#D8DCE2" CornerRadius="8" Padding="14" Height="225" Margin="0,0,0,10">
                                    <Image x:Name="ImgQRPreview" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality" />
                                </Border>
                                <TextBlock x:Name="TxtQRMeta" Text="..." FontSize="11" Foreground="#9EA4AE" TextWrapping="Wrap" Margin="0,0,0,10" TextAlignment="Center" />
                                <!-- Clean 3-format Save Row -->
                                <UniformGrid Columns="3" Margin="-3,0,-3,5">
                                    <Button x:Name="BtnQRSaveSvg" Content="SVG" Style="{StaticResource EmeraldButton}" Margin="3" Padding="6,7" FontSize="12" ToolTip="Εξαγωγή Outlined Vector SVG" />
                                    <Button x:Name="BtnQRSavePdf" Content="PDF CMYK" Style="{StaticResource PrimaryButton}" Margin="3" Padding="6,7" FontSize="12" ToolTip="Εξαγωγή Print-Ready PDF (CMYK / Pure K100)" />
                                    <Button x:Name="BtnQRSavePng" Content="PNG" Style="{StaticResource SecondaryButton}" Margin="3" Padding="6,7" FontSize="12" ToolTip="Εξαγωγή 300-DPI PNG" />
                                </UniformGrid>
                                <!-- Subtle 2-button Copy Row -->
                                <UniformGrid Columns="2" Margin="-3,0,-3,0">
                                    <Button x:Name="BtnQRCopySvg" Content="Copy SVG" Style="{StaticResource SecondaryButton}" Margin="3" Padding="6,6" FontSize="11.5" />
                                    <Button x:Name="BtnQRCopyImg" Content="Copy PNG" Style="{StaticResource SecondaryButton}" Margin="3" Padding="6,6" FontSize="11.5" />
                                </UniformGrid>



































































































































                            </StackPanel>
                        </Border>
                    </Grid>


                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,10">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,8">
                                <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" Margin="12,0,0,0">
                                    <TextBox x:Name="TxtQRClientName" Width="170" ToolTip="Όνομα πελάτη / project" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="7,4" FontSize="12" Margin="0,0,6,0" />
                                    <Button x:Name="BtnQRSaveClient" Content="Αποθήκευση Πελάτη" Style="{StaticResource SecondaryButton}" Padding="10,5" FontSize="11.5" />
                                </StackPanel><TextBlock Text="Αποθηκευμένοι κωδικοί · διπλό κλικ για φόρτωση" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" VerticalAlignment="Center" TextWrapping="Wrap" />
                                
                            </DockPanel>
                            <ListView x:Name="ListQRSaved" Height="105" Background="#181A20" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="11.5">
                                <ListView.View>
                                    <GridView>
                                        <GridViewColumn Header="Πελάτης / Project" Width="165" DisplayMemberBinding="{Binding Client}" />
                                        <GridViewColumn Header="Τύπος" Width="75" DisplayMemberBinding="{Binding Type}" />
                                        <GridViewColumn Header="Δεδομένα" Width="260" DisplayMemberBinding="{Binding Payload}" />
                                        <GridViewColumn Header="Ημερομηνία" Width="115" DisplayMemberBinding="{Binding Date}" />
                                    </GridView>
                                </ListView.View>
                            </ListView>
                        </StackPanel>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtQRStatus" Text="100% Static ISO κωδικοί — δεν λήγουν ποτέ και σκανάρονται ακαριαία σε iPhone &amp; Android!" FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 8: NILLY QUICKTOOLS #3 — IMAGE RESIZER & CONVERTER -->
            <ScrollViewer x:Name="PageImageResizer" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnIRRun" Content="Εκτέλεση Resize" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" VerticalAlignment="Center" Padding="16,9" Margin="12,0,0,0" /><StackPanel>
                            <TextBlock Text="Image Resizer &amp; Converter" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Drag &amp; Drop · EXIF-safe για iPhone φωτό · Σώζει πάντα σε νέο φάκελο '_resized' (0 πείραγμα στα πρωτότυπα)" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <Border x:Name="ZoneIRDrop" AllowDrop="True" Background="#24211D" BorderBrush="#FC961F" BorderThickness="1" CornerRadius="8" Padding="16" Margin="0,2,0,12">
                        <DockPanel>
                            <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                                <Button x:Name="BtnIRBrowse" Content="Επιλογή Εικόνων" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                <Button x:Name="BtnIRClear" Content="Καθαρισμός" Style="{StaticResource SecondaryButton}" />
                            </StackPanel>
                            <StackPanel VerticalAlignment="Center">
                                <TextBlock Text="Ρίξε εδώ εικόνες ή φάκελο (Drag &amp; Drop)" FontSize="13.5" FontWeight="SemiBold" Foreground="#FC961F" />
                                <TextBlock Text="Υποστηρίζει PNG, JPG, JPEG, BMP, GIF, TIFF" FontSize="11.5" Foreground="#A6B1C4" Margin="0,2,0,0" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <!-- Presets & Quality -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,12">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="1.3*" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="0.7*" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="0.9*" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="1*" />
                            </Grid.ColumnDefinitions>
                            <StackPanel Grid.Column="0">
                                <TextBlock Text="Μέγεθος (Preset):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                <ComboBox x:Name="CmbIRPreset" SelectedIndex="1" FontSize="12" Padding="6,5">
                                    <ComboBoxItem Content="Full HD (1920px max)" Tag="1920" />
                                    <ComboBoxItem Content="Web / Site (1200px max)" Tag="1200" />
                                    <ComboBoxItem Content="Social / Instagram (1080px)" Tag="1080" />
                                    <ComboBoxItem Content="Thumbnail (600px max)" Tag="600" />
                                    <ComboBoxItem Content="Μισό μέγεθος (50%)" Tag="PCT50" />
                                    <ComboBoxItem Content="Προσαρμοσμένο (Custom px)" Tag="CUSTOM" />
                                </ComboBox>
                            </StackPanel>
                            <StackPanel Grid.Column="2">
                                <TextBlock Text="Custom px:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                <TextBox x:Name="TxtIRCustomPx" Text="1600" IsEnabled="False" Background="#181A20" Foreground="#F2F4F7" BorderBrush="#36393D" BorderThickness="1" Padding="7,6" FontSize="12" />
                            </StackPanel>
                            <StackPanel Grid.Column="4">
                                <TextBlock Text="Μορφή Εξόδου:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                <ComboBox x:Name="CmbIRFormat" SelectedIndex="0" FontSize="12" Padding="6,5">
                                    <ComboBoxItem Content="Ίδια μορφή" Tag="ORIG" />
                                    <ComboBoxItem Content="JPG (Ελαφρύ)" Tag="JPG" />
                                    <ComboBoxItem Content="PNG (Lossless)" Tag="PNG" />
                                </ComboBox>
                            </StackPanel>
                            <StackPanel Grid.Column="6" VerticalAlignment="Center">
                                <DockPanel Margin="0,0,0,4">
                                    <TextBlock Text="Ποιότητα JPG:" FontSize="11" Foreground="#A6B1C4" />
                                    <TextBlock x:Name="LblIRQuality" Text="85%" FontSize="11" FontWeight="Bold" Foreground="#FC961F" HorizontalAlignment="Right" />
                                </DockPanel>
                                <Slider x:Name="SliderIRQuality" Minimum="50" Maximum="100" Value="85" TickFrequency="5" IsSnapToTickEnabled="True" />
                            </StackPanel>
                        </Grid>
                    </Border>

                    <ListView x:Name="ListIRFiles" AllowDrop="True" Height="215" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12" Margin="0,0,0,10">
                        <ListView.View>
                            <GridView>
                                <GridViewColumn Header="Αρχείο" Width="260" DisplayMemberBinding="{Binding Name}" />
                                <GridViewColumn Header="Μέγεθος" Width="90" DisplayMemberBinding="{Binding Size}" />
                                <GridViewColumn Header="Διαδρομή" Width="260" DisplayMemberBinding="{Binding Path}" />
                            </GridView>
                        </ListView.View>
                    </ListView>

                    <DockPanel>
                        <Button x:Name="BtnIROpenOut" Content="Άνοιγμα _resized" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Margin="10,0,0,0" />
                        <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                            <TextBlock x:Name="TxtIRStatus" Text="Ρίξε εικόνες και πάτα 'Εκτέλεση Resize'." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                        </Border>
                    </DockPanel>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 9: NILLY QUICKTOOLS #4 — BATCH RENAMER & SEO SLUG -->
            <ScrollViewer x:Name="PageBatchRenamer" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">
                            <Button x:Name="BtnBRUndo" Content="Undo" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" Padding="13,9" />
                            <Button x:Name="BtnBRApply" Content="Εφαρμογή" Style="{StaticResource PrimaryButton}" Padding="16,9" />
                        </StackPanel><StackPanel>
                            <TextBlock Text="Batch Renamer &amp; SEO Slug" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Μαζική μετονομασία · Ελληνικά → καθαρά SEO URLs · Live Preview &amp; 1-Click Undo" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <Border x:Name="ZoneBRDrop" AllowDrop="True" Background="#24211D" BorderBrush="#FC961F" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,2,0,12">
                        <DockPanel>
                            <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                                <Button x:Name="BtnBRBrowse" Content="Επιλογή Αρχείων" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                <Button x:Name="BtnBRClear" Content="Καθαρισμός" Style="{StaticResource SecondaryButton}" />
                            </StackPanel>
                            <TextBlock Text="Ρίξε εδώ αρχεία ή φάκελο για Live Preview μετονομασίας" FontSize="13" FontWeight="SemiBold" Foreground="#FC961F" VerticalAlignment="Center" />
                        </DockPanel>
                    </Border>

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,12">
                        <StackPanel>
                            <UniformGrid Columns="4" Margin="-4,0,-4,8">
                                <StackPanel Margin="4,0">
                                    <TextBlock Text="Αναζήτηση (Find):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                    <TextBox x:Name="TxtBRFind" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="7,5" FontSize="12" />
                                </StackPanel>
                                <StackPanel Margin="4,0">
                                    <TextBlock Text="Αντικατάσταση:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                    <TextBox x:Name="TxtBRReplace" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="7,5" FontSize="12" />
                                </StackPanel>
                                <StackPanel Margin="4,0">
                                    <TextBlock Text="Πρόθεμα (Prefix):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                    <TextBox x:Name="TxtBRPrefix" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="7,5" FontSize="12" />
                                </StackPanel>
                                <StackPanel Margin="4,0">
                                    <TextBlock Text="Επίθεμα (Suffix):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,3" />
                                    <TextBox x:Name="TxtBRSuffix" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="7,5" FontSize="12" />
                                </StackPanel>
                            </UniformGrid>
                            <WrapPanel>
                                <CheckBox x:Name="ChkBRSeoSlug" Content="Μετατροπή σε Clean SEO Slug (Ελληνικά → latin-kebab-case)" IsChecked="True" Margin="0,2,18,0" FontSize="12.5" />
                                <CheckBox x:Name="ChkBRNumbering" Content="Προσθήκη αρίθμησης (-001, -002...)" IsChecked="False" Margin="0,2,0,0" FontSize="12.5" />
                            </WrapPanel>
                        </StackPanel>
                    </Border>

                    <ListView x:Name="ListBRPreview" AllowDrop="True" Height="220" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12" Margin="0,0,0,10">
                        <ListView.View>
                            <GridView>
                                <GridViewColumn Header="Παλιό Όνομα" Width="255" DisplayMemberBinding="{Binding OldName}" />
                                <GridViewColumn Header="Νέο Όνομα (Preview)" Width="265" DisplayMemberBinding="{Binding NewName}" />
                                <GridViewColumn Header="Κατάσταση" Width="85" DisplayMemberBinding="{Binding Changed}" />
                            </GridView>
                        </ListView.View>
                    </ListView>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtBRStatus" Text="Παράδειγμα SEO Slug: 'Φωτογραφία Προϊόντος 01.JPG' → 'fotografia-proiontos-01.jpg'." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 10: NILLY QUICKTOOLS #5 — FILE LOCKSMITH -->
            <Grid x:Name="PageFileLocksmith" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="*" />
                    <RowDefinition Height="Auto" />
                </Grid.RowDefinitions>

                <StackPanel Grid.Row="0" Margin="0,0,0,10">
                    <TextBlock Text="File Locksmith" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" />
                    <TextBlock Text="Δες ποιο πρόγραμμα κρατάει κλειδωμένο ένα αρχείο που δεν σβήνεται (Windows Restart Manager API)" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" />
                </StackPanel>

                <Border x:Name="ZoneFLDrop" Grid.Row="1" AllowDrop="True" Background="#24211D" BorderBrush="#FC961F" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,10">
                    <DockPanel>
                        <Button x:Name="BtnFLBrowse" Content="Επιλογή Αρχείου" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" />
                        <TextBlock Text="Ρίξε εδώ ένα κλειδωμένο αρχείο (Drag &amp; Drop) για άμεσο έλεγχο" FontSize="13" FontWeight="SemiBold" Foreground="#FC961F" VerticalAlignment="Center" />
                    </DockPanel>
                </Border>

                <DockPanel Grid.Row="2" Margin="0,0,0,10">
                    <Button x:Name="BtnFLScan" Content="Έλεγχος" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" Margin="8,0,0,0" Padding="16,7" />
                    <TextBox x:Name="TxtFLPath" Background="#1E2027" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="9,7" FontSize="12.5" />
                </DockPanel>

                <ListView x:Name="ListFLLocks" Grid.Row="3" AllowDrop="True" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12.5">
                    <ListView.View>
                        <GridView>
                            <GridViewColumn Header="Διεργασία" Width="190" DisplayMemberBinding="{Binding ProcessName}" />
                            <GridViewColumn Header="PID" Width="80" DisplayMemberBinding="{Binding PID}" />
                            <GridViewColumn Header="Εφαρμογή" Width="220" DisplayMemberBinding="{Binding AppName}" />
                            <GridViewColumn Header="Τύπος" Width="95" DisplayMemberBinding="{Binding Protected}" />
                        </GridView>
                    </ListView.View>
                </ListView>

                <DockPanel Grid.Row="4" Margin="0,10,0,0">
                    <Button x:Name="BtnFLKill" Content="Τερματισμός &amp; Ξεκλείδωμα" Style="{StaticResource DangerButton}" DockPanel.Dock="Right" Margin="10,0,0,0" />
                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtFLStatus" Text="Επίλεξε ένα αρχείο για να δεις αν το κλειδώνει κάποια διεργασία." FontSize="11.5" Foreground="#A6B1C4" TextWrapping="Wrap" />
                    </Border>
                </DockPanel>
            </Grid>

            <!-- PAGE 11: NILLY QUICKTOOLS #6 — ALWAYS ON TOP -->
            <Grid x:Name="PageAlwaysOnTop" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="*" />
                    <RowDefinition Height="Auto" />
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" Margin="0,0,0,12">
                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">
                        <Button x:Name="BtnAOTUnpinAll" Content="Ξεκαρφίτσωμα Όλων" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                        <Button x:Name="BtnAOTRefresh" Style="{StaticResource IconButton}" ToolTip="Ανανέωση" VerticalAlignment="Center"><Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" /></Button>
                    </StackPanel><StackPanel>
                        <TextBlock Text="Always On Top (Καρφίτσωμα Παραθύρων)" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                        <TextBlock Text="Κράτησε οποιοδήποτε παράθυρο μόνιμα μπροστά από τα άλλα με 1 κλικ (0 MB στο παρασκήνιο)" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                    </StackPanel>
                    
                </DockPanel>

                <ListView x:Name="ListAOTWindows" Grid.Row="1" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12.5">
                    <ListView.View>
                        <GridView>
                            <GridViewColumn Header="Κατάσταση" Width="95" DisplayMemberBinding="{Binding Status}" />
                            <GridViewColumn Header="Εφαρμογή" Width="140" DisplayMemberBinding="{Binding Process}" />
                            <GridViewColumn Header="Τίτλος Παραθύρου" Width="360" DisplayMemberBinding="{Binding Title}" />
                        </GridView>
                    </ListView.View>
                </ListView>

                <DockPanel Grid.Row="2" Margin="0,12,0,0">
                    <Button x:Name="BtnAOTToggle" Content="Pin / Unpin Επιλεγμένου" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" Margin="10,0,0,0" />
                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtAOTStatus" Text="Επίλεξε ένα παράθυρο (ή διπλό κλικ) για Pin / Unpin." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </DockPanel>
            </Grid>

            <!-- PAGE 12: MY HUB (CLEAN RAM + FIREFOX CACHE + BACKUPS + G-PHONOR) -->
            <ScrollViewer x:Name="PageMyHub" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnHubRefresh" Style="{StaticResource IconButton}" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0" ToolTip="Ανανέωση"><Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" /></Button><StackPanel>
                            <TextBlock Text="My Hub — Γρήγορες Ενέργειες &amp; Εργαλεία" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Γρήγορος καθαρισμός RAM, Firefox Cache &amp; αυτόματος εντοπισμός προσωπικών scripts" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <!-- Card 1: Clean RAM Now -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="15" Margin="0,4,0,10">
                        <DockPanel>
                            <Button x:Name="BtnHubCleanRam" Content="Clean RAM Τώρα" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" MinWidth="165" VerticalAlignment="Center" />
                            <StackPanel Margin="0,0,12,0">
                                <TextBlock Text="Καθαρισμός RAM (Working Set Purge)" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" />
                                <TextBlock x:Name="TxtHubRamInfo" Text="Έλεγχος RAM..." FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>

                    <!-- Card 2: Firefox Cache Clean & Restart -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="15" Margin="0,0,0,10">
                        <DockPanel>
                            <Button x:Name="BtnHubCleanFF" Content="Clean &amp; Restart FF" Style="{StaticResource EmeraldButton}" DockPanel.Dock="Right" MinWidth="165" VerticalAlignment="Center" />
                            <StackPanel Margin="0,0,12,0">
                                <TextBlock Text="Καθαρισμός Firefox Cache &amp; Επανεκκίνηση" FontSize="14" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                                <TextBlock x:Name="TxtHubFFInfo" Text="Έλεγχος Firefox..." FontSize="11.5" Foreground="#A6B1C4" Margin="0,3,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </DockPanel>
                    </Border>























                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="11">
                        <TextBlock x:Name="TxtHubStatus" Text="Γρήγορες ενέργειες για τη μνήμη και τον Firefox." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 13: HARDWARE & SPECS (CPU-Z + GPU-Z REPLACEMENT) -->
            <Grid x:Name="PageHardware" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="*" />
                    <RowDefinition Height="Auto" />
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" Margin="0,0,0,10">
                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">
                        <Button x:Name="BtnHWCopy" Content="Copy Specs" Style="{StaticResource PrimaryButton}" Margin="0,0,8,0" Padding="14,8" />
                        <Button x:Name="BtnHWSendNote" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" Padding="12,8"><StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Path Data="M 2 9 L 9 2 M 4.5 2 L 9 2 L 9 6.5" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="11" Height="11" VerticalAlignment="Center" Margin="0,0,6,0" /><TextBlock Text="NillyNote" VerticalAlignment="Center" /></StackPanel></Button>
                        <Button x:Name="BtnHWRefresh" Style="{StaticResource IconButton}" ToolTip="Ανανέωση" VerticalAlignment="Center"><Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" /></Button>
                    </StackPanel><StackPanel>
                        <TextBlock Text="Hardware &amp; Specs (CPU-Z / GPU-Z)" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                        <TextBlock Text="Πλήρης αντικατάσταση CPU-Z &amp; GPU-Z · CPU/Cache/Stepping, RAM SPD &amp; Channels, GPU VRAM/VBIOS/PCIe, SSD SMART &amp; IP" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                    </StackPanel>
                    
                </DockPanel>

                <ListView x:Name="ListHWSpecs" Grid.Row="1" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12">
                    <ListView.View>
                        <GridView>
                            <GridViewColumn Header="Κατηγορία" Width="90" DisplayMemberBinding="{Binding Category}" />
                            <GridViewColumn Header="Στοιχείο" Width="175" DisplayMemberBinding="{Binding Item}" />
                            <GridViewColumn Header="Τιμή / Λεπτομέρειες" Width="390" DisplayMemberBinding="{Binding Value}" />
                        </GridView>
                    </ListView.View>
                </ListView>

                <Border Grid.Row="2" Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10" Margin="0,10,0,0">
                    <TextBlock x:Name="TxtHWStatus" Text="Ανάγνωση υλικού..." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                </Border>
            </Grid>

            <!-- PAGE 14: IMAGES TO PDF CREATOR (LIGHTWEIGHT PDF CREATION) -->
            <ScrollViewer x:Name="PageImgPdf" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnPdfBuild" Content="Δημιουργία PDF" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" VerticalAlignment="Center" Padding="16,9" Margin="12,0,0,0" /><StackPanel>
                            <TextBlock Text="Images → PDF Creator" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Φτιάξε πολυσέλιδα PDF από εικόνες/μακέτες (100% native — χωρίς βαρύ PDF editor)" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <Border x:Name="ZonePdfDrop" AllowDrop="True" Background="#24211D" BorderBrush="#FC961F" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,2,0,10">
                        <DockPanel>
                            <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                                <Button x:Name="BtnPdfBrowse" Content="Επιλογή Εικόνων" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                <Button x:Name="BtnPdfClear" Content="Καθαρισμός" Style="{StaticResource SecondaryButton}" />
                            </StackPanel>
                            <TextBlock Text="Ρίξε εδώ 1–100 εικόνες (Drag &amp; Drop) για ένωση σε ένα PDF" FontSize="13" FontWeight="SemiBold" Foreground="#FC961F" VerticalAlignment="Center" />
                        </DockPanel>
                    </Border>

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,10">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="*" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="Auto" />
                            </Grid.ColumnDefinitions>
                            <StackPanel Grid.Column="0">
                                <TextBlock Text="Μέγεθος Σελίδας:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                <ComboBox x:Name="CmbPdfPage" SelectedIndex="0" FontSize="12" Padding="6,5">
                                    <ComboBoxItem Content="A4 Κάθετο (Portrait)" Tag="A4P" />
                                    <ComboBoxItem Content="A4 Οριζόντιο (Landscape)" Tag="A4L" />
                                    <ComboBoxItem Content="Ακριβές μέγεθος εικόνας (Full Bleed)" Tag="FIT" />
                                </ComboBox>
                            </StackPanel>
                            <StackPanel Grid.Column="2">
                                <TextBlock Text="Ποιότητα PDF:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                <ComboBox x:Name="CmbPdfQuality" SelectedIndex="1" FontSize="12" Padding="6,5">
                                    <ComboBoxItem Content="Εκτύπωση (95% — Μεγαλύτερο)" Tag="95" />
                                    <ComboBoxItem Content="Ισορροπημένο (85% — Ιδανικό)" Tag="85" />
                                    <ComboBoxItem Content="Web / Email (72% — Ελαφρύ)" Tag="72" />
                                </ComboBox>
                            </StackPanel>
                            <StackPanel Grid.Column="4" Orientation="Horizontal" VerticalAlignment="Bottom">
                                <Button x:Name="BtnPdfUp" Style="{StaticResource SecondaryButton}" Margin="0,0,6,0" Padding="10,6"><StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Path Data="M 6 10 L 6 2 M 2.5 5.5 L 6 2 L 9.5 5.5" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="12" Height="12" VerticalAlignment="Center" Margin="0,0,6,0" /><TextBlock Text="Πάνω" VerticalAlignment="Center" /></StackPanel></Button>
                                <Button x:Name="BtnPdfDown" Style="{StaticResource SecondaryButton}" Padding="10,6"><StackPanel Orientation="Horizontal" VerticalAlignment="Center"><Path Data="M 6 2 L 6 10 M 2.5 6.5 L 6 10 L 9.5 6.5" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="12" Height="12" VerticalAlignment="Center" Margin="0,0,6,0" /><TextBlock Text="Κάτω" VerticalAlignment="Center" /></StackPanel></Button>
                            </StackPanel>
                        </Grid>
                    </Border>

                    <ListView x:Name="ListPdfFiles" AllowDrop="True" Height="220" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12" Margin="0,0,0,10">
                        <ListView.View>
                            <GridView>
                                <GridViewColumn Header="Σελίδα" Width="70" DisplayMemberBinding="{Binding Page}" />
                                <GridViewColumn Header="Εικόνα" Width="260" DisplayMemberBinding="{Binding Name}" />
                                <GridViewColumn Header="Μέγεθος" Width="90" DisplayMemberBinding="{Binding Size}" />
                                <GridViewColumn Header="Διαδρομή" Width="190" DisplayMemberBinding="{Binding Path}" />
                            </GridView>
                        </ListView.View>
                    </ListView>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtPdfStatus" Text="Ρίξε εικόνες, βάλε τες στη σειρά και πάτα 'Δημιουργία PDF'." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 15: QUICK NOTES & CLIENT SNIPPETS (STICKY NOTES REPLACEMENT) -->
            <ScrollViewer x:Name="PageNotes" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnQNSaveScratch" Content="Αποθήκευση Σημειώσεων" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" VerticalAlignment="Center" Padding="15,8" Margin="12,0,0,0" /><StackPanel>
                            <TextBlock Text="Quick Notes &amp; Client Snippets" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Κείμενα και αποσπάσματα για γρήγορη αντιγραφή" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <!-- Scratchpad -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,2,0,12">
                        <StackPanel>
                            <TextBlock Text="Γρήγορες Σημειώσεις (Scratchpad):" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" Margin="0,0,0,6" />
                            <TextBox x:Name="TxtQNScratch" Height="130" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="10,8" FontSize="12.5" />
                        </StackPanel>
                    </Border>

                    <!-- Reusable 1-Click Snippets -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,10">
                        <StackPanel>
                            <TextBlock Text="Έτοιμα Snippets (ΑΦΜ, IBAN, Υπογραφή, SEO — διπλό κλικ για Copy):" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" Margin="0,0,0,8" />
                            <Grid Margin="0,0,0,8">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="1*" />
                                    <ColumnDefinition Width="8" />
                                    <ColumnDefinition Width="2*" />
                                    <ColumnDefinition Width="8" />
                                    <ColumnDefinition Width="Auto" />
                                </Grid.ColumnDefinitions>
                                <TextBox x:Name="TxtQNSnipTitle" Grid.Column="0" ToolTip="Τίτλος (π.χ. IBAN / Υπογραφή)" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12" />
                                <TextBox x:Name="TxtQNSnipBody" Grid.Column="2" ToolTip="Κείμενο προς αντιγραφή" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12" />
                                <Button x:Name="BtnQNAddSnip" Grid.Column="4" Content="+ Προσθήκη" Style="{StaticResource EmeraldButton}" Padding="13,6" FontSize="12" />
                            </Grid>

                            <ListView x:Name="ListQNSnippets" Height="155" Background="#181A20" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12" Margin="0,0,0,8">
                                <ListView.View>
                                    <GridView>
                                        <GridViewColumn Header="Τίτλος" Width="180" DisplayMemberBinding="{Binding Title}" />
                                        <GridViewColumn Header="Περιεχόμενο" Width="410" DisplayMemberBinding="{Binding Body}" />
                                    </GridView>
                                </ListView.View>
                            </ListView>

                            <StackPanel Orientation="Horizontal" HorizontalAlignment="Right">
                                <Button x:Name="BtnQNCopySnip" Content="Copy Επιλεγμένου" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                <Button x:Name="BtnQNDelSnip" Content="Διαγραφή" Style="{StaticResource DangerButton}" />
                            </StackPanel>
                        </StackPanel>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtQNStatus" Text="$script:storageLabel" FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 15B: ULTRA-LIGHT XINPUT GAMEPAD / CONTROLLER TESTER -->
            <ScrollViewer x:Name="PageGamepad" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">
                            <ComboBox x:Name="CmbGPSlot" Width="96" FontSize="12" Padding="7,5" Margin="0,0,8,0" />
                            <Button x:Name="BtnGPRumble" Content="Δοκιμή Δόνησης" Style="{StaticResource PrimaryButton}" Padding="12,7" Margin="0,0,8,0" />
                            <Button x:Name="BtnGPResetCirc" Content="Μηδενισμός" Style="{StaticResource SecondaryButton}" Padding="10,7" />
                        </StackPanel><StackPanel>
                            <TextBlock Text="Gamepad / Controller Tester (Native XInput)" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Πανάλαφρος έλεγχος Stick Drift, Circularity %, Triggers (LT/RT), κουμπιών, μπαταρίας &amp; δόνησης (0% CPU όταν είναι κλειστό)" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,0,0,12">
                        <TextBlock x:Name="TxtGPStatus" Text="Αναζήτηση χειριστηρίου..." FontSize="12.5" FontWeight="SemiBold" Foreground="#60A5FA" TextWrapping="Wrap" />
                    </Border>

                    <!-- Sticks & Triggers -->
                    <Grid Margin="0,0,0,12">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="*" />
                            <ColumnDefinition Width="12" />
                            <ColumnDefinition Width="*" />
                            <ColumnDefinition Width="12" />
                            <ColumnDefinition Width="*" />
                        </Grid.ColumnDefinitions>

                        <!-- Left Stick Radar -->
                        <Border Grid.Column="0" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14">
                            <StackPanel HorizontalAlignment="Center">
                                <TextBlock Text="Left Stick (LS)" FontSize="12.5" FontWeight="SemiBold" Foreground="#E5E7EB" HorizontalAlignment="Center" Margin="0,0,0,8" />
                                <Canvas Width="150" Height="150" Background="#181A20">
                                    <Ellipse Width="124" Height="124" Canvas.Left="13" Canvas.Top="13" Stroke="#36393D" StrokeThickness="1.5" />
                                    <Line X1="75" Y1="10" X2="75" Y2="140" Stroke="#343945" StrokeThickness="1" />
                                    <Line X1="10" Y1="75" X2="140" Y2="75" Stroke="#343945" StrokeThickness="1" />
                                    <Polyline x:Name="PolyGPLeft" Stroke="#FC961F" StrokeThickness="1.5" Opacity="0.65" />
                                    <Ellipse x:Name="DotGPLeft" Width="12" Height="12" Canvas.Left="69" Canvas.Top="69" Fill="#FC961F" Stroke="#FFFFFF" StrokeThickness="1.5" />
                                </Canvas>
                                <TextBlock x:Name="TxtGPLeftXY" Text="X: 0.000   Y: 0.000" FontFamily="Consolas" FontSize="11.5" Foreground="#E5E7EB" HorizontalAlignment="Center" Margin="0,8,0,2" />
                                <TextBlock x:Name="TxtGPLeftDrift" Text="Κέντρο OK" FontSize="11" Foreground="#A6B1C4" HorizontalAlignment="Center" />
                            </StackPanel>
                        </Border>

                        <!-- Right Stick Radar -->
                        <Border Grid.Column="2" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14">
                            <StackPanel HorizontalAlignment="Center">
                                <TextBlock Text="Right Stick (RS)" FontSize="12.5" FontWeight="SemiBold" Foreground="#E5E7EB" HorizontalAlignment="Center" Margin="0,0,0,8" />
                                <Canvas Width="150" Height="150" Background="#181A20">
                                    <Ellipse Width="124" Height="124" Canvas.Left="13" Canvas.Top="13" Stroke="#36393D" StrokeThickness="1.5" />
                                    <Line X1="75" Y1="10" X2="75" Y2="140" Stroke="#343945" StrokeThickness="1" />
                                    <Line X1="10" Y1="75" X2="140" Y2="75" Stroke="#343945" StrokeThickness="1" />
                                    <Polyline x:Name="PolyGPRight" Stroke="#4ADE80" StrokeThickness="1.5" Opacity="0.65" />
                                    <Ellipse x:Name="DotGPRight" Width="12" Height="12" Canvas.Left="69" Canvas.Top="69" Fill="#4ADE80" Stroke="#FFFFFF" StrokeThickness="1.5" />
                                </Canvas>
                                <TextBlock x:Name="TxtGPRightXY" Text="X: 0.000   Y: 0.000" FontFamily="Consolas" FontSize="11.5" Foreground="#E5E7EB" HorizontalAlignment="Center" Margin="0,8,0,2" />
                                <TextBlock x:Name="TxtGPRightDrift" Text="Κέντρο OK" FontSize="11" Foreground="#A6B1C4" HorizontalAlignment="Center" />
                            </StackPanel>
                        </Border>

                        <!-- Analog Triggers -->
                        <Border Grid.Column="4" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14">
                            <StackPanel VerticalAlignment="Center">
                                <TextBlock Text="Αναλογικές Σκανδάλες" FontSize="12.5" FontWeight="SemiBold" Foreground="#E5E7EB" Margin="0,0,0,14" />
                                <DockPanel Margin="0,0,0,5">
                                    <TextBlock x:Name="TxtGPLT" Text="0 / 255" FontFamily="Consolas" FontSize="11.5" Foreground="#FC961F" DockPanel.Dock="Right" HorizontalAlignment="Right" Margin="12,0,0,0" /><TextBlock Text="Left Trigger (LT)" FontSize="11.5" Foreground="#A6B1C4" TextWrapping="Wrap" />
                                    
                                </DockPanel>
                                <ProgressBar x:Name="BarGPLT" Minimum="0" Maximum="255" Value="0" Height="14" Background="#181A20" Foreground="#FC961F" BorderBrush="#36393D" Margin="0,0,0,18" />

                                <DockPanel Margin="0,0,0,5">
                                    <TextBlock x:Name="TxtGPRT" Text="0 / 255" FontFamily="Consolas" FontSize="11.5" Foreground="#4ADE80" DockPanel.Dock="Right" HorizontalAlignment="Right" Margin="12,0,0,0" /><TextBlock Text="Right Trigger (RT)" FontSize="11.5" Foreground="#A6B1C4" TextWrapping="Wrap" />
                                    
                                </DockPanel>
                                <ProgressBar x:Name="BarGPRT" Minimum="0" Maximum="255" Value="0" Height="14" Background="#181A20" Foreground="#4ADE80" BorderBrush="#36393D" Margin="0,0,0,14" />
                                <TextBlock Text="Tip: Κάνε 1 πλήρη κύκλο με κάθε stick για μέτρηση Circularity %." FontSize="10.8" Foreground="#95A0B4" TextWrapping="Wrap" />
                            </StackPanel>
                        </Border>
                    </Grid>

                    <!-- 14 Digital Buttons Matrix -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14">
                        <StackPanel>
                            <TextBlock Text="Κουμπιά &amp; D-Pad (ανάβουν ζωντανά με κάθε πάτημα):" FontSize="12" Foreground="#A6B1C4" Margin="0,0,0,10" />
                            <WrapPanel x:Name="WrapGPButtons" />
                        </StackPanel>
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 16: PRINT, DPI & SOCIAL SIZES CALCULATOR -->
            <ScrollViewer x:Name="PagePrintDpi" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnPDCopy" Content="Copy Διαστάσεις" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" VerticalAlignment="Center" Padding="15,8" Margin="12,0,0,0" /><StackPanel>
                            <TextBlock Text="Print, DPI &amp; Social Sizes Calculator" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Άμεση μετατροπή mm / cm ↔ px (72 / 150 / 300 / 600 DPI) + Bleed (+3mm / +5mm) + Aspect Ratio" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,2,0,12">
                        <StackPanel>
                            <TextBlock Text="Έτοιμο Preset (Εκτύπωση &amp; Social Media):" FontSize="11.5" Foreground="#A6B1C4" Margin="0,0,0,5" />
                            <ComboBox x:Name="CmbPDPreset" FontSize="12.5" Padding="8,6" Margin="0,0,0,12" />

                            <Grid>
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*" />
                                    <ColumnDefinition Width="8" />
                                    <ColumnDefinition Width="Auto" />
                                    <ColumnDefinition Width="8" />
                                    <ColumnDefinition Width="*" />
                                    <ColumnDefinition Width="10" />
                                    <ColumnDefinition Width="84" />
                                    <ColumnDefinition Width="10" />
                                    <ColumnDefinition Width="108" />
                                    <ColumnDefinition Width="10" />
                                    <ColumnDefinition Width="118" />
                                </Grid.ColumnDefinitions>

                                <StackPanel Grid.Column="0">
                                    <TextBlock Text="Πλάτος (W):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <TextBox x:Name="TxtPDWidth" Text="210" FontFamily="Consolas" FontSize="13.5" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" />
                                </StackPanel>

                                <Button x:Name="BtnPDSwap" Grid.Column="2" ToolTip="Εναλλαγή Πλάτους / Ύψους" Style="{StaticResource IconButton}" VerticalAlignment="Bottom"><Path Data="M 2 4.5 L 12 4.5 M 9.5 2 L 12 4.5 L 9.5 7 M 12 9.5 L 2 9.5 M 4.5 7 L 2 9.5 L 4.5 12" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" VerticalAlignment="Center" /></Button>

                                <StackPanel Grid.Column="4">
                                    <TextBlock Text="Ύψος (H):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <TextBox x:Name="TxtPDHeight" Text="297" FontFamily="Consolas" FontSize="13.5" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" />
                                </StackPanel>

                                <StackPanel Grid.Column="6">
                                    <TextBlock Text="Μονάδα:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <ComboBox x:Name="CmbPDUnit" SelectedIndex="0" FontSize="12.5" Padding="6,6">
                                        <ComboBoxItem Content="mm" Tag="mm" />
                                        <ComboBoxItem Content="cm" Tag="cm" />
                                        <ComboBoxItem Content="px" Tag="px" />
                                    </ComboBox>
                                </StackPanel>

                                <StackPanel Grid.Column="8">
                                    <TextBlock Text="Ανάλυση (DPI):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <ComboBox x:Name="CmbPDDpi" SelectedIndex="2" FontSize="12.5" Padding="6,6">
                                        <ComboBoxItem Content="72 DPI" Tag="72" />
                                        <ComboBoxItem Content="150 DPI" Tag="150" />
                                        <ComboBoxItem Content="300 DPI" Tag="300" />
                                        <ComboBoxItem Content="600 DPI" Tag="600" />
                                    </ComboBox>
                                </StackPanel>

                                <StackPanel Grid.Column="10">
                                    <TextBlock Text="Bleed (Ξάκρισμα):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <ComboBox x:Name="CmbPDBleed" SelectedIndex="1" FontSize="12.5" Padding="6,6">
                                        <ComboBoxItem Content="0 mm" Tag="0" />
                                        <ComboBoxItem Content="+3 mm" Tag="3" />
                                        <ComboBoxItem Content="+5 mm" Tag="5" />
                                    </ComboBox>
                                </StackPanel>
                            </Grid>
                        </StackPanel>
                    </Border>

                    <!-- Live Output Cards -->
                    <UniformGrid Columns="2" Margin="-5,0,-5,12">
                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="5">
                            <StackPanel>
                                <TextBlock Text="ΤΕΛΙΚΕΣ ΔΙΑΣΤΑΣΕΙΣ PIXELS" FontSize="10.5" FontWeight="Bold" Foreground="#FC961F" />
                                <TextBlock x:Name="ValPDPixels" Text="--" FontFamily="Consolas" FontSize="15.5" FontWeight="Bold" Foreground="#F2F4F7" Margin="0,5,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </Border>
                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="5">
                            <StackPanel>
                                <TextBlock Text="ΦΥΣΙΚΟ ΜΕΓΕΘΟΣ ΕΚΤΥΠΩΣΗΣ" FontSize="10.5" FontWeight="Bold" Foreground="#4ADE80" />
                                <TextBlock x:Name="ValPDMm" Text="--" FontFamily="Consolas" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,5,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </Border>
                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="5">
                            <StackPanel>
                                <TextBlock Text="ΜΕ BLEED (ΓΙΑ ΤΥΠΟΓΡΑΦΕΙΟ)" FontSize="10.5" FontWeight="Bold" Foreground="#60A5FA" />
                                <TextBlock x:Name="ValPDBleed" Text="--" FontFamily="Consolas" FontSize="13.5" FontWeight="SemiBold" Foreground="#FDE68A" Margin="0,5,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </Border>
                        <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="5">
                            <StackPanel>
                                <TextBlock Text="ASPECT RATIO &amp; MEGAPIXELS" FontSize="10.5" FontWeight="Bold" Foreground="#A78BFA" />
                                <TextBlock x:Name="ValPDRatio" Text="--" FontFamily="Consolas" FontSize="14.5" FontWeight="SemiBold" Foreground="#F2F4F7" Margin="0,5,0,0" TextWrapping="Wrap" />
                            </StackPanel>
                        </Border>
                    </UniformGrid>

                    <!-- Proportional Resize Helper -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,10">
                        <DockPanel>
                            <StackPanel Orientation="Horizontal" VerticalAlignment="Center">
                                <TextBlock Text="Αναλογική κλίμακα — Αν το νέο Πλάτος είναι:" FontSize="12" Foreground="#C6CCD4" VerticalAlignment="Center" Margin="0,0,10,0" />
                                <TextBox x:Name="TxtPDScaleW" Width="90" Text="1080" FontFamily="Consolas" FontSize="13" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,5" />
                            </StackPanel>
                            <TextBlock x:Name="TxtPDScaleRes" Text="—" FontFamily="Consolas" FontSize="13.5" FontWeight="Bold" Foreground="#FC961F" HorizontalAlignment="Right" VerticalAlignment="Center" />
                        </DockPanel>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtPDStatus" Text="Tip: 300 DPI + 3mm Bleed είναι το στάνταρ για κάρτες, flyers &amp; έντυπα · 150 DPI για banners/roll-ups." FontSize="11.5" Foreground="#A6B1C4" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 17: SCREEN PIXEL RULER & NILLY QUICKSNAP (BACKUP SNIPPING TOOL) -->
            <ScrollViewer x:Name="PagePixelRuler" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="10,0,0,0">
                            <Button x:Name="BtnPRQuickSnap" Content="QuickSnap + Σχεδίαση" Style="{StaticResource PrimaryButton}" Padding="14,9" Margin="0,0,8,0" />
                            <Button x:Name="BtnPRDelay3" Content="3&quot; Delay" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                            <Button x:Name="BtnPRStart" Content="Μέτρηση Pixels" Style="{StaticResource SecondaryButton}" />
                        </StackPanel>
                        <StackPanel>
                            <TextBlock Text="Nilly QuickSnap &amp; Pixel Ruler" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" />
                            <TextBlock Text="Εφεδρικό Snipping Tool (Ctrl+Alt+S · 0 MB RAM) με Βέλος, Πλαίσιο, Στυλό, Marker, Blur &amp; Pixel Ruler — το Win+Shift+S μένει 100% ανέπαφο!" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                    </DockPanel>

                    <Border Background="#24211D" BorderBrush="#3A3022" BorderThickness="1" CornerRadius="8" Padding="12" Margin="0,2,0,12">
                        <StackPanel>
                            <TextBlock Text="Συντομεύσεις QuickSnap:  Ctrl+Alt+S (οποτεδήποτε στα Windows)  •  F = Ολόκληρη Οθόνη  •  A=Βέλος  R=Πλαίσιο  P=Στυλό  H=Marker  B=Blur  •  Enter = Copy &amp; Κλείσιμο  •  Ctrl+S = PNG" FontSize="11.5" Foreground="#C6CCD4" TextWrapping="Wrap" />
                            <CheckBox x:Name="ChkPRAutoCopy" Content="Αυτόματη αντιγραφή Screenshot στο Clipboard (έτοιμο για Ctrl+V σε Photoshop / Figma / Chat)" IsChecked="True" Margin="0,6,0,0" />
                        </StackPanel>
                    </Border>

                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,12">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,10">
                                <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" Margin="12,0,0,0">
                                    <Button x:Name="BtnPRCopyDims" Content="Copy W×H" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                    <Button x:Name="BtnPRCopyImg" Content="Copy PNG" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                    <Button x:Name="BtnPRSavePng" Content="Αποθήκευση PNG" Style="{StaticResource EmeraldButton}" Padding="13,7" FontSize="12.5" />
                                </StackPanel><TextBlock x:Name="TxtPRDims" Text="Καμία μέτρηση ακόμα — πάτα 'Μέτρηση &amp; Λήψη Οθόνης' και σύρε με το ποντίκι." FontFamily="Consolas" FontSize="13" FontWeight="SemiBold" Foreground="#FC961F" VerticalAlignment="Center" TextWrapping="Wrap" />
                                
                            </DockPanel>
                            <Border Background="#181A20" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" MinHeight="270" MaxHeight="360" Padding="8">
                                <Image x:Name="ImgPRPreview" Stretch="Uniform" RenderOptions.BitmapScalingMode="HighQuality" />
                            </Border>
                        </StackPanel>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtPRStatus" Text="0 MB background RAM · Esc ή Δεξί κλικ για ακύρωση κατά την επιλογή περιοχής." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 18: SEO, TEXT CLEANER & PASSWORD TOOLKIT -->
            <ScrollViewer x:Name="PageSeoText" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="12,0,0,0">
                            <Button x:Name="BtnSEOCopySlug" Content="Copy Slug" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                            <Button x:Name="BtnSEOCopyMeta" Content="Copy HTML Meta" Style="{StaticResource PrimaryButton}" Padding="14,8" />
                        </StackPanel><StackPanel>
                            <TextBlock Text="SEO, Text &amp; Password Toolkit" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Google SERP Title/Meta Checker · Greek → SEO Slug · Plain Text Cleaner · Crypto Password Generator" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <!-- Google SERP Checker Card -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,2,0,12">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,4">
                                <TextBlock Text="SEO Title (ιδανικά έως 60 χαρακτήρες):" FontSize="11.5" Foreground="#C6CCD4" />
                                <TextBlock x:Name="LblSEOTitleCount" Text="0 / 60 chars" FontFamily="Consolas" FontSize="11.5" FontWeight="Bold" HorizontalAlignment="Right" Foreground="#4ADE80" />
                            </DockPanel>
                            <TextBox x:Name="TxtSEOTitle" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12.5" />
                            <ProgressBar x:Name="BarSEOTitle" Height="4" Minimum="0" Maximum="80" Value="0" Background="#343945" Foreground="#FC961F" BorderThickness="0" Margin="0,4,0,10" />

                            <DockPanel Margin="0,0,0,4">
                                <TextBlock Text="Meta Description (ιδανικά έως 155 χαρακτήρες):" FontSize="11.5" Foreground="#C6CCD4" />
                                <TextBlock x:Name="LblSEODescCount" Text="0 / 155 chars" FontFamily="Consolas" FontSize="11.5" FontWeight="Bold" HorizontalAlignment="Right" Foreground="#4ADE80" />
                            </DockPanel>
                            <TextBox x:Name="TxtSEODesc" Height="54" AcceptsReturn="True" TextWrapping="Wrap" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12" />
                            <ProgressBar x:Name="BarSEODesc" Height="4" Minimum="0" Maximum="200" Value="0" Background="#343945" Foreground="#4ADE80" BorderThickness="0" Margin="0,4,0,10" />

                            <!-- Live Google SERP Preview -->
                            <Border Background="#181A20" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="11">
                                <StackPanel>
                                    <TextBlock x:Name="TxtSEOSlugOut" Text="https://nillygraphics.com/" FontSize="11" Foreground="#A6B1C4" TextTrimming="CharacterEllipsis" />
                                    <TextBlock x:Name="PrevSEOTitle" Text="Title Preview" FontSize="14.5" FontWeight="SemiBold" Foreground="#60A5FA" Margin="0,2,0,2" TextWrapping="Wrap" />
                                    <TextBlock x:Name="PrevSEODesc" Text="Description Preview" FontSize="11.5" Foreground="#C6CCD4" TextWrapping="Wrap" />
                                </StackPanel>
                            </Border>
                        </StackPanel>
                    </Border>

                    <!-- Plain Text Cleaner & Case Converter -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,12">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,6">
                                <TextBlock Text="Καθαρισμός Κειμένου &amp; Μετατροπή Κεφαλαίων / Πεζών:" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" />
                                <TextBlock x:Name="LblSEOTextStats" Text="0 λέξεις • 0 χαρακτήρες • 0 γραμμές" FontFamily="Consolas" FontSize="11" Foreground="#A6B1C4" HorizontalAlignment="Right" />
                            </DockPanel>
                            <TextBox x:Name="TxtSEOCleaner" Height="82" AcceptsReturn="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" FontSize="12" Margin="0,0,0,8" />
                            <WrapPanel>
                                <Button x:Name="BtnSEOCleanSpaces" Content="Καθαρισμός Κενών" Style="{StaticResource SecondaryButton}" Margin="0,0,8,4" />
                                <Button x:Name="BtnSEOUpper" Content="ΚΕΦΑΛΑΙΑ" Style="{StaticResource SecondaryButton}" Margin="0,0,8,4" />
                                <Button x:Name="BtnSEOLower" Content="πεζά" Style="{StaticResource SecondaryButton}" Margin="0,0,8,4" />
                                <Button x:Name="BtnSEOTitleCase" Content="Title Case" Style="{StaticResource SecondaryButton}" Margin="0,0,8,4" />
                                <Button x:Name="BtnSEOCopyPlain" Content="Copy Plain Text" Style="{StaticResource EmeraldButton}" Padding="13,7" FontSize="12" Margin="0,0,0,4" />
                            </WrapPanel>
                        </StackPanel>
                    </Border>

                    <!-- Crypto Password Generator -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,10">
                        <Grid>
                            <Grid.ColumnDefinitions>
                                <ColumnDefinition Width="*" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="95" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="Auto" />
                                <ColumnDefinition Width="10" />
                                <ColumnDefinition Width="Auto" />
                            </Grid.ColumnDefinitions>
                            <TextBox x:Name="TxtSEOPassOut" Grid.Column="0" IsReadOnly="True" FontFamily="Consolas" FontSize="13.5" FontWeight="Bold" Background="#181A20" Foreground="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="10,7" />
                            <ComboBox x:Name="CmbSEOPassLen" Grid.Column="2" SelectedIndex="1" FontSize="12" Padding="6,6" VerticalAlignment="Center">
                                <ComboBoxItem Content="12 chars" Tag="12" />
                                <ComboBoxItem Content="16 chars" Tag="16" />
                                <ComboBoxItem Content="24 chars" Tag="24" />
                            </ComboBox>
                            <CheckBox x:Name="ChkSEOPassSym" Grid.Column="4" Content="Σύμβολα" IsChecked="True" Margin="0" VerticalAlignment="Center" />
                            <Button x:Name="BtnSEOGenPass" Grid.Column="6" Content="Νέος &amp; Copy" Style="{StaticResource PrimaryButton}" Padding="13,7" FontSize="12.5" />
                        </Grid>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtSEOStatus" Text="100% offline · Ιδανικό για WordPress, WooCommerce, Elementor, Meta Tags &amp; πελάτες." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 19: SVG / IMAGE TO BASE64 DATA URI & FILE HASH -->
            <ScrollViewer x:Name="PageBase64Hash" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnB64Browse" Content="Επιλογή Αρχείου" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" VerticalAlignment="Center" Padding="15,8" Margin="12,0,0,0" /><StackPanel>
                            <TextBlock Text="SVG / Image → Base64 &amp; File Hash" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            <TextBlock Text="Μετατροπή SVG / PNG / JPG / ICO σε Data URI, HTML &lt;img&gt; &amp; CSS url() + SHA-256 &amp; MD5 έλεγχος αρχείων" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                        
                    </DockPanel>

                    <Border x:Name="ZoneB64Drop" AllowDrop="True" Background="#24211D" BorderBrush="#FC961F" BorderThickness="1" CornerRadius="8" Padding="16" Margin="0,2,0,12">
                        <StackPanel>
                            <TextBlock Text="Ρίξε εδώ SVG, Logo, PNG, WebP, ICO ή οποιοδήποτε αρχείο (Drag &amp; Drop)" FontSize="13.5" FontWeight="SemiBold" Foreground="#FC961F" />
                            <TextBlock x:Name="TxtB64Info" Text="Κανένα αρχείο επιλεγμένο ακόμα." FontSize="11.5" Foreground="#A6B1C4" Margin="0,4,0,0" />
                        </StackPanel>
                    </Border>

                    <!-- Hashes Card -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,12">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,8">
                                <Button x:Name="BtnB64CopySha" Content="Copy SHA-256" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="11,5" FontSize="11.5" />
                                <StackPanel Margin="0,0,10,0">
                                    <TextBlock Text="SHA-256:" FontSize="10.5" FontWeight="Bold" Foreground="#FC961F" />
                                    <TextBox x:Name="ValB64Sha" IsReadOnly="True" Text="—" FontFamily="Consolas" FontSize="11.5" Background="Transparent" Foreground="#E5E7EB" BorderThickness="0" />
                                </StackPanel>
                            </DockPanel>
                            <DockPanel>
                                <Button x:Name="BtnB64CopyMd5" Content="Copy MD5" Style="{StaticResource SecondaryButton}" DockPanel.Dock="Right" Padding="11,5" FontSize="11.5" />
                                <StackPanel Margin="0,0,10,0">
                                    <TextBlock Text="MD5:" FontSize="10.5" FontWeight="Bold" Foreground="#4ADE80" />
                                    <TextBox x:Name="ValB64Md5" IsReadOnly="True" Text="—" FontFamily="Consolas" FontSize="11.5" Background="Transparent" Foreground="#E5E7EB" BorderThickness="0" />
                                </StackPanel>
                            </DockPanel>
                        </StackPanel>
                    </Border>

                    <!-- Base64 Output + 1-Click Copy -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,10">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,8">
                                <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" Margin="12,0,0,0">
                                    <Button x:Name="BtnB64CopyUri" Content="Copy Data URI" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                    <Button x:Name="BtnB64CopyHtml" Content="Copy HTML &lt;img&gt;" Style="{StaticResource SecondaryButton}" Margin="0,0,8,0" />
                                    <Button x:Name="BtnB64CopyCss" Content="Copy CSS url()" Style="{StaticResource EmeraldButton}" Padding="13,7" FontSize="12" />
                                </StackPanel><TextBlock Text="Base64 Data URI Προεπισκόπηση:" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" VerticalAlignment="Center" TextWrapping="Wrap" />
                                
                            </DockPanel>
                            <TextBox x:Name="TxtB64Output" Height="115" IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto" FontFamily="Consolas" FontSize="11.5" Background="#181A20" Foreground="#C6CCD4" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" />
                        </StackPanel>
                    </Border>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtB64Status" Text="Tip: Ιδανικό για email υπογραφές, inline SVG icons στο CSS/WordPress &amp; έλεγχο ακεραιότητας αρχείων." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 20: KEYBOARD CHATTER BLOCKER (ULTRA-LIGHT WIN32 DAEMON MANAGER) -->
            <ScrollViewer x:Name="PageChatter" Visibility="Collapsed" VerticalScrollBarVisibility="Auto">
                <StackPanel MaxWidth="1040">
                    <DockPanel Margin="0,0,0,10">
                        <Button x:Name="BtnCBSaveApply" Content="Αποθήκευση &amp; Εφαρμογή Live" Style="{StaticResource PrimaryButton}" DockPanel.Dock="Right" VerticalAlignment="Center" Padding="14,8" Margin="12,0,0,0" />
                        <StackPanel>
                            <TextBlock Text="Keyboard Chatter Blocker (Ultra-Light)" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" />
                            <TextBlock Text="Καθαρό Win32 Tray Daemon (~33 KB · &lt;2 MB RAM αντί 47 MB) · Αναλυτικά στατιστικά όλων των πλήκτρων &amp; live log" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                        </StackPanel>
                    </DockPanel>

                    <!-- Live Daemon Status & Controls -->
                    <Border Background="#24211D" BorderBrush="#3A3022" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,2,0,12">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,8">
                                <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center">
                                    <Button x:Name="BtnCBToggleRun" Content="Εκκίνηση" Style="{StaticResource EmeraldButton}" Padding="13,7" FontSize="12" Margin="0,0,6,0" />
                                    <Button x:Name="BtnCBPause" Content="Παύση (Live)" Style="{StaticResource SecondaryButton}" Padding="11,7" Margin="0,0,6,0" />
                                    <Button x:Name="BtnCBRefresh" Style="{StaticResource IconButton}" Margin="0,0,6,0" ToolTip="Ανανέωση" VerticalAlignment="Center"><Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" /></Button>
                                    <Button x:Name="BtnCBResetStats" Content="Μηδενισμός" Style="{StaticResource SecondaryButton}" Padding="11,7" />
                                </StackPanel>
                                <TextBlock x:Name="TxtCBStatusBadge" Text="Έλεγχος κατάστασης..." FontSize="12.5" FontWeight="SemiBold" Foreground="#FC961F" VerticalAlignment="Center" TextWrapping="Wrap" Margin="0,0,10,0" />
                            </DockPanel>
                            <WrapPanel>
                                <CheckBox x:Name="ChkCBStartup" Content="Αυτόματη εκκίνηση με Windows (Startup)" Margin="0,2,18,0" />
                                <CheckBox x:Name="ChkCBStableCursor" Content="Σταθερός δείκτης ποντικιού (χωρίς αναβόσβημα όταν γράφεις)" Margin="0,2,18,0" />
                                <CheckBox x:Name="ChkCBLiveRefresh" Content="Live ανανέωση πίνακα (2s)" IsChecked="True" Margin="0,2,0,0" />
                            </WrapPanel>
                        </StackPanel>
                    </Border>

                    <!-- FULL-WIDTH ANALYTICS TABLE (ALL KEYS — FIND BROKEN SWITCHES INSTANTLY!) -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13" Margin="0,0,0,12">
                        <StackPanel>
                            <DockPanel Margin="0,0,0,8">
                                <TextBlock Text="Αναλυτικά Στατιστικά Όλων των Πλήκτρων (τα προβληματικά ανεβαίνουν πρώτα — διπλό κλικ για ρύθμιση ορίου):" FontSize="12.5" FontWeight="SemiBold" Foreground="#F2F4F7" TextWrapping="Wrap" />
                            </DockPanel>
                            <ListView x:Name="ListCBStats" Height="195" Background="#181A20" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12">
                                <ListView.View>
                                    <GridView>
                                        <GridViewColumn Header="Πλήκτρο" Width="88" DisplayMemberBinding="{Binding Key}" />
                                        <GridViewColumn Header="Πατήματα" Width="76" DisplayMemberBinding="{Binding Presses}" />
                                        <GridViewColumn Header="Blocked" Width="68" DisplayMemberBinding="{Binding Blocked}" />
                                        <GridViewColumn Header="% Chatter" Width="76" DisplayMemberBinding="{Binding PctText}" />
                                        <GridViewColumn Header="Χρόνοι (Min / Max)" Width="155" DisplayMemberBinding="{Binding Timing}" />
                                        <GridViewColumn Header="Όριο" Width="68" DisplayMemberBinding="{Binding LimitText}" />
                                        <GridViewColumn Header="Κατάσταση" Width="115" DisplayMemberBinding="{Binding StatusText}" />
                                    </GridView>
                                </ListView.View>
                            </ListView>
                        </StackPanel>
                    </Border>

                    <!-- Global Settings Card -->
                    <Border Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="14" Margin="0,0,0,12">
                        <StackPanel>
                            <TextBlock Text="Γενικές Ρυθμίσεις:" FontSize="12.5" FontWeight="SemiBold" Foreground="#C6CCD4" Margin="0,0,0,8" />
                            <Grid Margin="0,0,0,10">
                                <Grid.ColumnDefinitions>
                                    <ColumnDefinition Width="*" />
                                    <ColumnDefinition Width="10" />
                                    <ColumnDefinition Width="*" />
                                    <ColumnDefinition Width="10" />
                                    <ColumnDefinition Width="*" />
                                    <ColumnDefinition Width="10" />
                                    <ColumnDefinition Width="1.6*" />
                                </Grid.ColumnDefinitions>
                                <StackPanel Grid.Column="0">
                                    <TextBlock Text="Global Όριο (ms):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <TextBox x:Name="TxtCBGlobalMs" Text="50" FontFamily="Consolas" FontSize="13" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" />
                                </StackPanel>
                                <StackPanel Grid.Column="2">
                                    <TextBlock Text="Ελάχιστο (ms):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <TextBox x:Name="TxtCBMinMs" Text="0" FontFamily="Consolas" FontSize="13" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" />
                                </StackPanel>
                                <StackPanel Grid.Column="4">
                                    <TextBlock Text="Μέτρηση από:" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <ComboBox x:Name="CmbCBMeasure" SelectedIndex="0" FontSize="12.5" Padding="6,6">
                                        <ComboBoxItem Content="Press (Πάτημα)" />
                                        <ComboBoxItem Content="Release (Άφημα)" />
                                    </ComboBox>
                                </StackPanel>
                                <StackPanel Grid.Column="6">
                                    <TextBlock Text="Εξαίρεση προγραμμάτων (/ ή ,):" FontSize="11" Foreground="#A6B1C4" Margin="0,0,0,4" />
                                    <TextBox x:Name="TxtCBAutoProgs" Text="" FontFamily="Consolas" FontSize="12" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,6" />
                                </StackPanel>
                            </Grid>

                            <WrapPanel>
                                <CheckBox x:Name="ChkCBFullscreen" Content="Αυτόματη παύση σε Fullscreen παιχνίδια (D3D)" IsChecked="True" Margin="0,0,18,0" />
                                <CheckBox x:Name="ChkCBOtherResets" Content="Άλλο πλήκτρο μηδενίζει timer" Margin="0,0,18,0" />
                                <CheckBox x:Name="ChkCBExcludeInj" Content="Αγνόηση injected πλήκτρων" Margin="0" />
                            </WrapPanel>
                        </StackPanel>
                    </Border>

                    <!-- Per-Key Overrides + Live Blocked Log side by side -->
                    <Grid Margin="0,0,0,10">
                        <Grid.ColumnDefinitions>
                            <ColumnDefinition Width="1.1*" />
                            <ColumnDefinition Width="12" />
                            <ColumnDefinition Width="1*" />
                        </Grid.ColumnDefinitions>

                        <!-- Per-Key Overrides -->
                        <Border Grid.Column="0" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13">
                            <StackPanel>
                                <TextBlock Text="Ειδικά Όρια ανά Πλήκτρο (π.χ. I, E, M, Back, Space):" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" Margin="0,0,0,8" />
                                <Grid Margin="0,0,0,8">
                                    <Grid.ColumnDefinitions>
                                        <ColumnDefinition Width="*" />
                                        <ColumnDefinition Width="8" />
                                        <ColumnDefinition Width="72" />
                                        <ColumnDefinition Width="8" />
                                        <ColumnDefinition Width="Auto" />
                                    </Grid.ColumnDefinitions>
                                    <TextBox x:Name="TxtCBNewKey" Grid.Column="0" Text="I" ToolTip="Όνομα πλήκτρου (π.χ. I, E, M, Back, Space, OemPeriod)" FontFamily="Consolas" FontSize="12.5" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="8,5" />
                                    <TextBox x:Name="TxtCBNewKeyMs" Grid.Column="2" Text="125" FontFamily="Consolas" FontSize="12.5" Background="#181A20" Foreground="#F2F4F7" CaretBrush="#FC961F" BorderBrush="#36393D" BorderThickness="1" Padding="7,5" />
                                    <Button x:Name="BtnCBAddKey" Grid.Column="4" Content="+ Ορισμός" Style="{StaticResource EmeraldButton}" Padding="11,5" FontSize="12" />
                                </Grid>

                                <ListView x:Name="ListCBKeys" Height="165" Background="#181A20" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12" Margin="0,0,0,8">
                                    <ListView.View>
                                        <GridView>
                                            <GridViewColumn Header="Πλήκτρο" Width="115" DisplayMemberBinding="{Binding Key}" />
                                            <GridViewColumn Header="Όριο (ms)" Width="85" DisplayMemberBinding="{Binding ThresholdMs}" />
                                            <GridViewColumn Header="Blocked" Width="70" DisplayMemberBinding="{Binding BlockedCount}" />
                                        </GridView>
                                    </ListView.View>
                                </ListView>

                                <Button x:Name="BtnCBDelKey" Content="Διαγραφή Επιλεγμένου" Style="{StaticResource DangerButton}" HorizontalAlignment="Right" />
                            </StackPanel>
                        </Border>

                        <!-- Live Blocked Chatter Log -->
                        <Border Grid.Column="2" Background="#1E2027" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="13">
                            <StackPanel>
                                <TextBlock Text="Live Log Διπλοπατημάτων (Τελευταία 50):" FontSize="12" FontWeight="SemiBold" Foreground="#C6CCD4" Margin="0,0,0,8" />
                                <ListView x:Name="ListCBLog" Height="234" Background="#181A20" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="11.5">
                                    <ListView.View>
                                        <GridView>
                                            <GridViewColumn Header="Ώρα" Width="64" DisplayMemberBinding="{Binding Time}" />
                                            <GridViewColumn Header="Πλήκτρο" Width="72" DisplayMemberBinding="{Binding Key}" />
                                            <GridViewColumn Header="Χρόνος" Width="62" DisplayMemberBinding="{Binding BounceMs}" />
                                            <GridViewColumn Header="Όριο" Width="54" DisplayMemberBinding="{Binding LimitMs}" />
                                        </GridView>
                                    </ListView.View>
                                </ListView>
                            </StackPanel>
                        </Border>
                    </Grid>

                    <Border Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10">
                        <TextBlock x:Name="TxtCBFooterStatus" Text="Tip: Κάνε διπλό κλικ σε οποιοδήποτε πλήκτρο στον πίνακα στατιστικών για να σου προτείνει αυτόματα το ιδανικό όριο ms!" FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                    </Border>
                </StackPanel>
            </ScrollViewer>

            <!-- PAGE 21: WINDOWS STARTUP MANAGER (AUTORUNS / TASK MANAGER STARTUP REPLACEMENT) -->
            <Grid x:Name="PageStartup" Visibility="Collapsed">
                <Grid.RowDefinitions>
                    <RowDefinition Height="Auto" />
                    <RowDefinition Height="*" />
                    <RowDefinition Height="Auto" />
                </Grid.RowDefinitions>

                <DockPanel Grid.Row="0" Margin="0,0,0,10">
                    <StackPanel Orientation="Horizontal" DockPanel.Dock="Right" VerticalAlignment="Center" Margin="10,0,0,0">
                        <Button x:Name="BtnSMToggle" Content="Εναλλαγή On / Off" Style="{StaticResource PrimaryButton}" Margin="0,0,8,0" Padding="14,8" />
                        <Button x:Name="BtnSMRefresh" Style="{StaticResource IconButton}" Margin="0,0,8,0" ToolTip="Ανανέωση" VerticalAlignment="Center"><Path Data="M 12.2 7 A 5.2 5.2 0 1 1 10.6 3.3 M 11.2 1.2 L 11.2 4.4 L 8.0 4.4" Stroke="{Binding Foreground, RelativeSource={RelativeSource AncestorType=Button}}" StrokeThickness="1.5" StrokeStartLineCap="Round" StrokeEndLineCap="Round" StrokeLineJoin="Round" Width="14" Height="14" /></Button>
                        <Button x:Name="BtnSMOpenWin" Content="Windows Settings" Style="{StaticResource SecondaryButton}" />
                    </StackPanel>
                    <StackPanel>
                        <TextBlock Text="Startup Manager (Εκκίνηση Windows)" FontSize="19" FontWeight="SemiBold" Foreground="#F2F4F7" />
                        <TextBlock Text="1-κλικ Ενεργοποίηση / Απενεργοποίηση προγραμμάτων εκκίνησης (HKCU, HKLM, Startup Folder) · 100% αναστρέψιμο" FontSize="12" Foreground="#A6B1C4" Margin="0,2,0,0" TextWrapping="Wrap" />
                    </StackPanel>
                </DockPanel>

                <ListView x:Name="ListSMItems" Grid.Row="1" Background="#1E2027" Foreground="#E5E7EB" BorderBrush="#343945" BorderThickness="1" FontSize="12">
                    <ListView.View>
                        <GridView>
                            <GridViewColumn Header="Πρόγραμμα" Width="155" DisplayMemberBinding="{Binding Name}" />
                            <GridViewColumn Header="Κατάσταση" Width="115" DisplayMemberBinding="{Binding Status}" />
                            <GridViewColumn Header="RAM Τώρα" Width="76" DisplayMemberBinding="{Binding LiveRam}" />
                            <GridViewColumn Header="Θέση" Width="105" DisplayMemberBinding="{Binding Location}" />
                            <GridViewColumn Header="Εντολή / Αρχείο" Width="210" DisplayMemberBinding="{Binding Command}" />
                        </GridView>
                    </ListView.View>
                </ListView>

                <Border Grid.Row="2" Background="#17191F" BorderBrush="#343945" BorderThickness="1" CornerRadius="8" Padding="10" Margin="0,10,0,0">
                    <TextBlock x:Name="TxtSMStatus" Text="Σάρωση προγραμμάτων εκκίνησης..." FontSize="11.5" Foreground="#4ADE80" TextWrapping="Wrap" />
                </Border>
            </Grid>

        </Grid>
    </Grid>
    </DockPanel>
</Window>
"@
$tones=@{ 'E5E7EB'='212A37';'36393D'='CED5DE';'24211D'='FFF0DC';'2A2D30'='FFF5E7';'2C251D'='FFF0DC';'3A3022'='FBECD8';'1E2022'='FAFBFD';'FFFFFF'='1A2028';'141519'='F1F4F8';'181A20'='F9FAFC';'1E2027'='FFFFFF';'252831'='F2F4F8';'191B21'='FFFFFF';'17191F'='F8FAFC';'F2F4F7'='141820';'A6B1C4'='48526A';'95A0B4'='545E74';'BCC5D4'='445168';'343945'='D8DFE8';'383E4A'='D8DFE8';'323538'='E4EAF4';'202225'='D9E5FA';'9AA0A8'='465471';'C6CCD4'='253145';'4ADE80'='007F53';'F87171'='BD233D' }
# Theme brushes update in place. Keep all existing WPF controls, focus and unsaved content.
$tones['4B5567']='C3CADA'
$tones['54595F']='B8C2D0'
$tones['FC961F']='A04A00'
$xamlText=[regex]::Replace($xamlText,'(Background|Foreground|Stroke|Fill|BorderBrush|CaretBrush|Value)="#([A-Fa-f0-9]{6})"',{
    param($m)
    $k=$m.Groups[2].Value
    $attr=$m.Groups[1].Value
    if(!$tones.ContainsKey($k) -or ($k -eq 'FC961F' -and $attr -ne 'Foreground')){return $m.Value}
    return $attr+'="{DynamicResource PCBrush'+$k+'}"'
})
function Set-PCTheme {
    foreach ($k in $tones.Keys) {
        $hex=if($script:light){$tones[$k]}else{$k}
        $window.Resources["PCBrush$k"]=[Windows.Media.BrushConverter]::new().ConvertFromString("#$hex")
    }
    $window.FindName('ThemeIcon').Text=if($script:light){[char]0xE708}else{[char]0xE706}
    $h=[System.Windows.Interop.WindowInteropHelper]::new($window).Handle
    [NillyNative]::SetTitleBar($h,(!$script:light))
}
[xml]$xaml=$xamlText
$reader = New-Object System.Xml.XmlNodeReader $xaml
$window = [Windows.Markup.XamlReader]::Load($reader)
$window.Title = $script:WindowTitle
$accountButton = $window.FindName('SuiteAccount')
if ($script:session.Member) {$window.FindName('SuiteStatus').Text = "Συνδεδεμένος"}
Set-PCTheme
function Confirm-ProfileReload {
    if (!$script:LoadedTools["QuickNotes"] -and !$script:LoadedTools["QrBarcode"]) { return $true }
    return [Windows.MessageBox]::Show($window,"Η αλλαγή προφίλ ανοίγει ξανά την εφαρμογή. Θα χαθούν οι μη αποθηκευμένες αλλαγές και τα προσωρινά δεδομένα επισκέπτη. Συνέχεια;","Nilly PC Manager","YesNo","Warning","No") -eq 'Yes'
}
$accountMenu=$window.FindName('SuitePopup')
$googleImage=[Windows.Media.Imaging.BitmapImage]::new()
$googleImage.BeginInit()
$googleImage.CacheOption='OnLoad'
$googleImage.StreamSource=[IO.MemoryStream]::new([NillyPC.PCProfile]::GoogleImage())
$googleImage.EndInit()
$window.FindName("GoogleMark").Source=$googleImage
$accountButton.Add_Click({
    if ($accountMenu.IsOpen) {$accountMenu.IsOpen=$false;return}
    $member=[NillyPC.PCProfile]::SignedIn()
    foreach ($key in 'Google','Email','Register') {
        $window.FindName("Account$key").Visibility=if($member){'Collapsed'}else{'Visible'}
    }
    foreach ($key in 'Profile','Logout') {
        $window.FindName("Account$key").Visibility=if($member){'Visible'}else{'Collapsed'}
    }
    $window.FindName('AccountHeading').Text=if($member){[NillyHub.SuiteMenu]::DisplayName()}else{'Λογαριασμός'}
    $window.FindName('AccountState').Text=if($member){'Συνδεδεμένος'}else{'Επισκέπτης'}
    $window.FindName('AccountSettingsLabel').Text=if($member){'Ρυθμίσεις προφίλ'}else{'Ρυθμίσεις'}
    $logoutBrush=if($script:light){'#B62235'}else{'#FF8390'}
    $window.FindName('AccountLogout').Foreground=$logoutBrush
    $window.FindName('AccountLogoutLabel').Foreground=$logoutBrush
    $accountMenu.HorizontalOffset=$accountButton.ActualWidth-280
    $accountMenu.IsOpen=$true
})
$window.Add_PreviewMouseDown({
    if ($accountMenu.IsOpen -and !$accountButton.IsMouseOver -and !$accountMenu.Child.IsMouseOver){$accountMenu.IsOpen=$false}
})
$window.Add_LocationChanged({$accountMenu.IsOpen=$false})
$window.Add_Deactivated({$accountMenu.IsOpen=$false})
$window.Add_PreviewKeyDown({param($source,$keyEvent)
    if($keyEvent.Key -eq 'Escape' -and $accountMenu.IsOpen){$accountMenu.IsOpen=$false;$keyEvent.Handled=$true}
})
foreach ($name in 'Google','Email','Register','Profile','Settings','Logout') {
  $window.FindName("Account$name").Add_Click({
    param($source,$click)
    $intent=[string]$source.Tag
    $accountMenu.IsOpen=$false
    $hwnd=[System.Windows.Interop.WindowInteropHelper]::new($window).Handle
    if ($intent -eq 'settings') {
        $expiry.Stop()
        try {
            if([NillyHub.SuiteMenu]::Settings($hwnd,(!$script:light))){Switch-PCTheme}
        } finally {$expiry.Start()}
        return
    }
    if (!(Confirm-ProfileReload)){return}
    $expiry.Stop()
    try { $script:session.ManageAccount($hwnd,$intent) } finally { $expiry.Start() }
    if ($script:session.ReloadProfile) {$script:relaunch=$true;$script:light=$false;$window.Close()}
})
}
function Switch-PCTheme {
    $script:session.ChangeTheme()
    $script:light=!$script:light
    Set-PCTheme
}
$window.FindName("SwitchTheme").Add_Click({Switch-PCTheme})
$expiry=[Windows.Threading.DispatcherTimer]::new()
$expiry.Interval=[TimeSpan]::FromSeconds(5)
$expiry.Add_Tick({
    if ($script:session.Expired -or ($script:session.SignedInElsewhere -and !$script:LoadedTools["QuickNotes"] -and !$script:LoadedTools["QrBarcode"])) {
        $expiry.Stop()
        $script:relaunch=$true
        $script:light=$false
        $window.Close()
    }
})
$expiry.Start()

# Apply custom icon from RAM (0ms disk lock + crisp Windows 11 Taskbar & Titlebar icon!)
$icoPath = Join-Path $PSScriptRoot "PCManagerLite.ico"
$script:IcoBytes = $null
if (Test-Path $icoPath) {
    try {
        $script:IcoBytes = [System.IO.File]::ReadAllBytes($icoPath)
        $msIco = New-Object System.IO.MemoryStream(,$script:IcoBytes)
        $bmpIco = New-Object System.Windows.Media.Imaging.BitmapImage
        $bmpIco.BeginInit()
        $bmpIco.CacheOption = [System.Windows.Media.Imaging.BitmapCacheOption]::OnLoad
        $bmpIco.StreamSource = $msIco
        $bmpIco.EndInit()
        $bmpIco.Freeze()
        $msIco.Dispose()
        $window.Icon = $bmpIco
    } catch {}
}

# Native Windows 11 Dark Titlebar + Explicit Win32 Taskbar Icon (replaces blue PowerShell taskbar icon!)
$window.Add_SourceInitialized({
    $hwnd = (New-Object System.Windows.Interop.WindowInteropHelper($window)).Handle
    [NillyNative]::SetTitleBar($hwnd,(!$script:light))
    if ($script:IcoBytes) { [void][NillyNative]::ApplyTaskbarIconFromIcoBytes($hwnd, $script:IcoBytes) }
})

# Responsive sidebar adjustment on narrow vs wide windows
$window.Add_SizeChanged({
    if ($window.ActualWidth -lt 820) {
        $ui.ColSidebar.Width = [System.Windows.GridLength]::new(204)
    } else {
        $ui.ColSidebar.Width = [System.Windows.GridLength]::new(222)
    }
})

# Guarantee 0 MB footprint after closing
$window.Add_Closed({
    $script:updatePoll.Stop()
    if ($script:updateCache -and !$script:relaunch) {
        $apply = '-NoProfile -ExecutionPolicy Bypass -File "' + $script:updateFile + '" -Mode Apply -Target "' + $PSScriptRoot + '" -Cache "' + $script:updateCache + '" -WaitFor ' + $PID
        Start-Process -FilePath "$PSHOME\powershell.exe" -WindowStyle Hidden -WorkingDirectory $env:TEMP -ArgumentList $apply
    }
    try { if ($script:SingleInstanceMutex) { $script:SingleInstanceMutex.ReleaseMutex(); $script:SingleInstanceMutex.Dispose() } } catch {}
    $expiry.Stop()
    if ($script:LoadedTools["ChatterBlocker"]) {
        Stop-NillyChatterTimer
        if (-not $script:session.Member) {
            Stop-ChatterDaemon
        }
    }
    $script:session.Dispose()
    if ($script:relaunch) {
       $argsPC = '-NoProfile -STA -ExecutionPolicy Bypass -File "' + $PSCommandPath + '"'
       if ($script:light) { $argsPC += ' -LightGuest' }
       Start-Process -FilePath "$PSHOME\powershell.exe" -WindowStyle Hidden -ArgumentList $argsPC
    }
    [Environment]::Exit(0)
})

# Grab all named UI controls
$ctrlNames = @(
    'ColSidebar',
    'BtnNavHome','BtnNavMyHub','BtnNavChatter','BtnNavOnDemand','BtnNavStartup','BtnNavClean','BtnNavProcs','BtnNavTools','BtnNavColorPicker','BtnNavQrBarcode','BtnNavPrintDpi','BtnNavPixelRuler','BtnNavImageResizer','BtnNavBatchRenamer','BtnNavSeoText','BtnNavBase64Hash','BtnNavFileLocksmith','BtnNavAlwaysOnTop','BtnNavHardware','BtnNavImgPdf','BtnNavNotes','BtnNavGamepad','BtnLaunchNillyDoc','BtnLaunchNillyView','BtnSidebarSite',
    'PageHome','PageMyHub','PageChatter','PageOnDemand','PageStartup','PageClean','PageProcs','PageTools','PageColorPicker','PageQrBarcode','PagePrintDpi','PagePixelRuler','PageImageResizer','PageBatchRenamer','PageSeoText','PageBase64Hash','PageFileLocksmith','PageAlwaysOnTop','PageHardware','PageImgPdf','PageNotes','PageGamepad',
    'TxtSysSpec','TxtUptime','BtnRefreshHome','TxtRamPct','TxtRamDetail','BarRam','TxtTempSize','TxtBgHeavy','BarTemp',
    'BtnBoost','BtnHomeColorPicker','BtnHomeOnDemand','TxtBoostStatus','ListDrives',
    'BtnQuickClean','BtnQuickProcs','BtnQuickStartup','BtnQuickTaskbar','TxtProcCount',
    'BtnRefreshOD','BtnFocusMode','BtnRestoreOD','TxtODTotal',
    'CardODDropbox','BtnToggleDropbox','TxtDropboxInfo','CardODRazer','BtnToggleRazer','TxtRazerInfo',
    'CardODLogiOpt','BtnToggleLogiOpt','TxtLogiOptInfo','CardODGHUB','BtnToggleGHUB','TxtGHUBInfo','TxtODStatus',
    'BtnScanClean','ChkTemp','ChkBrowsers','ChkChromeAI','ChkDev','ChkSpotify',
    'LblTemp','LblBrowsers','LblChromeAI','LblDev','LblSpotify','LblRecycle','LblCleanTotal',
    'BtnRunClean','BtnWinUpdateClean','TxtCleanLog',
    'BtnRefreshProcs','TxtProcFilter','ListProcs','TxtProcStatus','BtnKillProc',
    'BtnDefenderScan','TxtDefenderInfo','BtnNetCheck','TxtNetInfo',
    'BtnWinUpdate','BtnWinSecurity','BtnInstalledApps','BtnStorageSense','BtnOpenScripts','BtnTaskbarRepair2','BtnAboutSite','BtnCheckUpdate','TxtUpdateStatus',
    'BtnCPPickScreen','BtnCPLiveSpy','BoxCPPreview','TxtCPPreviewHex','TxtCPInputHex','BtnCPApplyHex','TxtCPContrast',
    'ValCPHex','ValCPRgb','ValCPHsl','ValCPCmyk','ValCPCss',
    'BtnCopyHex','BtnCopyRgb','BtnCopyHsl','BtnCopyCmyk','BtnCopyCss',
    'PanelCPShades','PanelCPHistory','BtnCPClearHist','TxtCPStatus',
    'BtnQRBatch','BtnQRGenerate','BtnQRNextCode','BtnQRSample','CmbQRMode','PanelQROptions','PanelBCOptions','CmbQRTpl','CmbBCFormat',
    'PanelQRCardStyle','CmbQRStyle','PanelQRCaptionRow','PanelQRPresets','BtnQRPresetNavy','BtnQRPresetTerra','BtnQRPresetBlack','BtnQRPresetForest',
    'PanelQRCardLabels','TxtQRLine1','TxtQRLine2','PanelQRExtras','CmbQRSizeMm','BtnQRPickLogo','BtnQRClearLogo',
    'PanelBCPrintOptions','CmbBCStyle','PanelBCBatchField','TxtBCBatchLabel','CmbBCScale','CmbBCHeight','CmbBCBwr',
    'SwatchQRFg','PanelQRAccent','SwatchQRAccent','TxtQRAccent','SwatchQRBg','ChkQRTransparent',
    'LblQRMain','TxtQRMain','RowQRExtra1','LblQRExtra1','TxtQRExtra1','RowQRExtra2','LblQRExtra2','TxtQRExtra2','RowQRExtra3','LblQRExtra3','TxtQRExtra3',
    'TxtQRCaption','TxtQRFg','TxtQRBg','CmbQREcc','ChkQRRounded',
    'ImgQRPreview','TxtQRMeta','BtnQRSaveSvg','BtnQRSavePdf','BtnQRSavePng','BtnQRCopySvg','BtnQRCopyImg',



    'TxtQRClientName','BtnQRSaveClient','ListQRSaved','TxtQRStatus',
    'BtnIRRun','ZoneIRDrop','BtnIRBrowse','BtnIRClear','CmbIRPreset','TxtIRCustomPx','CmbIRFormat','SliderIRQuality','LblIRQuality','ListIRFiles','BtnIROpenOut','TxtIRStatus',
    'BtnBRUndo','BtnBRApply','ZoneBRDrop','BtnBRBrowse','BtnBRClear','TxtBRFind','TxtBRReplace','TxtBRPrefix','TxtBRSuffix','ChkBRSeoSlug','ChkBRNumbering','ListBRPreview','TxtBRStatus',
    'ZoneFLDrop','BtnFLBrowse','BtnFLScan','TxtFLPath','ListFLLocks','BtnFLKill','TxtFLStatus',
    'BtnAOTUnpinAll','BtnAOTRefresh','ListAOTWindows','BtnAOTToggle','TxtAOTStatus',
    'BtnHubRefresh','BtnHubCleanRam','TxtHubRamInfo','BtnHubCleanFF','TxtHubFFInfo','TxtHubStatus',
    'BtnHWCopy','BtnHWSendNote','BtnHWRefresh','ListHWSpecs','TxtHWStatus',
    'BtnPdfBuild','ZonePdfDrop','BtnPdfBrowse','BtnPdfClear','CmbPdfPage','CmbPdfQuality','BtnPdfUp','BtnPdfDown','ListPdfFiles','TxtPdfStatus',
    'BtnQNSaveScratch','TxtQNScratch','TxtQNSnipTitle','TxtQNSnipBody','BtnQNAddSnip','ListQNSnippets','BtnQNCopySnip','BtnQNDelSnip','TxtQNStatus',
    'CmbPDPreset','TxtPDWidth','TxtPDHeight','CmbPDUnit','CmbPDDpi','CmbPDBleed','BtnPDSwap','BtnPDCopy','ValPDPixels','ValPDMm','ValPDBleed','ValPDRatio','TxtPDScaleW','TxtPDScaleRes','TxtPDStatus',
    'BtnPRQuickSnap','BtnPRDelay3','BtnPRStart','ChkPRAutoCopy','ImgPRPreview','TxtPRDims','BtnPRCopyImg','BtnPRCopyDims','BtnPRSavePng','TxtPRStatus',
    'TxtSEOTitle','LblSEOTitleCount','BarSEOTitle','TxtSEODesc','LblSEODescCount','BarSEODesc','TxtSEOSlugOut','PrevSEOTitle','PrevSEODesc','BtnSEOCopySlug','BtnSEOCopyMeta','TxtSEOCleaner','LblSEOTextStats','BtnSEOCleanSpaces','BtnSEOUpper','BtnSEOLower','BtnSEOTitleCase','BtnSEOCopyPlain','CmbSEOPassLen','ChkSEOPassSym','TxtSEOPassOut','BtnSEOGenPass','TxtSEOStatus',
    'ZoneB64Drop','BtnB64Browse','TxtB64Info','ValB64Sha','ValB64Md5','TxtB64Output','BtnB64CopyUri','BtnB64CopyHtml','BtnB64CopyCss','BtnB64CopySha','BtnB64CopyMd5','TxtB64Status',
    'TxtCBStatusBadge','BtnCBToggleRun','BtnCBPause','BtnCBRefresh','BtnCBResetStats','ChkCBStartup','ChkCBStableCursor','ChkCBLiveRefresh','ListCBStats','TxtCBGlobalMs','TxtCBMinMs','CmbCBMeasure','ChkCBFullscreen','ChkCBOtherResets','ChkCBExcludeInj','TxtCBAutoProgs','BtnCBSaveApply','TxtCBNewKey','TxtCBNewKeyMs','BtnCBAddKey','BtnCBDelKey','ListCBKeys','ListCBLog','TxtCBFooterStatus',
    'BtnSMToggle','BtnSMRefresh','BtnSMOpenWin','ListSMItems','TxtSMStatus',
    'CmbGPSlot','BtnGPRumble','BtnGPResetCirc','TxtGPStatus','PolyGPLeft','DotGPLeft','TxtGPLeftXY','TxtGPLeftDrift','PolyGPRight','DotGPRight','TxtGPRightXY','TxtGPRightDrift','TxtGPLT','BarGPLT','TxtGPRT','BarGPRT','WrapGPButtons'
)
$ui = @{}
foreach ($n in $ctrlNames) {
    $c = $window.FindName($n)
    if ($null -eq $c) { throw "Missing XAML control: $n" }
    $ui[$n] = $c
}

# Lazy loader for QuickTools modules (0 ms startup cost until clicked!)
$script:LoadedTools = @{}
function Ensure-ToolLoaded([string]$ToolName) {
    if ($script:LoadedTools[$ToolName]) { return }
    $toolFile = Join-Path (Join-Path $PSScriptRoot "tools") "$ToolName.psm1"
    if (Test-Path $toolFile) {
        Import-Module $toolFile -Global -Force -DisableNameChecking
        $script:LoadedTools[$ToolName] = $true
    }
}

function Get-FolderBytes([string[]]$Paths) {
    [long]$sum = 0
    foreach ($p in $Paths) {
        if ($p -and (Test-Path $p)) { $sum += [NillyNative]::GetDirSize($p) }
    }
    return $sum
}

function Format-Size([long]$Bytes) {
    if ($Bytes -ge 1GB) { return ("{0:N2} GB" -f ($Bytes / 1GB)) }
    if ($Bytes -ge 1MB) { return ("{0:N1} MB" -f ($Bytes / 1MB)) }
    if ($Bytes -ge 1KB) { return ("{0:N0} KB" -f ($Bytes / 1KB)) }
    return "$Bytes B"
}

function Get-UptimeText {
    $ts = [TimeSpan]::FromMilliseconds([NillyNative]::GetTickCount64())
    if ($ts.Days -gt 0) { return "Uptime: $($ts.Days)η $($ts.Hours)ω $($ts.Minutes)λ" }
    return "Uptime: $($ts.Hours)ω $($ts.Minutes)λ"
}

function Get-BrowserCachePaths {
    $list = @()
    foreach ($r in @(
        "$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data",
        "$env:LOCALAPPDATA\Google\Chrome\User Data",
        "$env:LOCALAPPDATA\Microsoft\Edge\User Data"
    )) {
        if (Test-Path $r) {
            Get-ChildItem $r -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match '^(Default|Profile )' } | ForEach-Object {
                foreach ($sub in @('Cache','Code Cache','GPUCache')) {
                    $fp = Join-Path $_.FullName $sub
                    if (Test-Path $fp) { $list += $fp }
                }
            }
        }
    }
    $ffRoot = "$env:LOCALAPPDATA\Mozilla\Firefox\Profiles"
    if (Test-Path $ffRoot) {
        Get-ChildItem $ffRoot -Directory -ErrorAction SilentlyContinue | ForEach-Object {
            $c2 = Join-Path $_.FullName "cache2"
            if (Test-Path $c2) { $list += $c2 }
        }
    }
    return $list
}

function Get-SpotifyCachePaths {
    return @(
        "$env:LOCALAPPDATA\Spotify\Browser\Cache",
        "$env:LOCALAPPDATA\Spotify\Browser\Code Cache",
        "$env:LOCALAPPDATA\Spotify\Default\Cache",
        "$env:LOCALAPPDATA\Spotify\Default\Code Cache",
        "$env:LOCALAPPDATA\Spotify\Data",
        "$env:LOCALAPPDATA\Spotify\Storage"
    )
}

function Get-DevCachePaths {
    return @(
        "$env:LOCALAPPDATA\npm-cache",
        "$env:LOCALAPPDATA\pip\cache",
        "$env:LOCALAPPDATA\CrashDumps",
        "$env:LOCALAPPDATA\antigravity-updater"
    )
}

$script:CpuName = ((Get-ItemProperty 'HKLM:\HARDWARE\DESCRIPTION\System\CentralProcessor\0' -ErrorAction SilentlyContinue).ProcessorNameString) -replace '\s+', ' '
if ($script:CpuName) { $script:CpuName = $script:CpuName.Trim() } else { $script:CpuName = "Windows PC" }
$cv = Get-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion' -ErrorAction SilentlyContinue
$buildNum = 0; [void][int]::TryParse("$($cv.CurrentBuildNumber)", [ref]$buildNum)
$osVer = if ($buildNum -ge 22000) { "Windows 11" } else { "Windows 10" }
$osEd  = if ($cv.EditionID) { " $($cv.EditionID)" } else { "" }
$script:OsLabel = "$osVer$osEd"

$script:ODApps = @{
    Dropbox = @{ Procs = @('Dropbox','DropboxUpdate'); Exe = 'C:\Program Files (x86)\Dropbox\Client\Dropbox.exe'; Args = '' }
    Razer   = @{ Procs = @('RazerAppEngine'); Exe = 'C:\Program Files\Razer\RazerAppEngine\RazerAppEngine.exe'; Args = '--url-params=apps=synapse --launch-force-hidden=synapse' }
    LogiOpt = @{ Procs = @('logioptionsplus','logioptionsplus_agent','logioptionsplus_appbroker','LogiPluginService','LogiPluginServiceExt','logi_crashpad_handler'); Exe = 'C:\Program Files\LogiOptionsPlus\logioptionsplus_agent.exe'; Args = '' }
    GHUB    = @{ Procs = @('lghub_system_tray','lghub_agent','lghub','lghub_gl'); Exe = 'C:\Program Files\LGHUB\system_tray\lghub_system_tray.exe'; Args = '--minimized' }
}

function Get-AppRamMB([string[]]$ProcNames) {
    $procs = Get-Process -Name $ProcNames -ErrorAction SilentlyContinue
    if (-not $procs) { return @{ Running=$false; Count=0; MB=0.0 } }
    return @{ Running=$true; Count=$procs.Count; MB=[math]::Round((($procs | Measure-Object WorkingSet64 -Sum).Sum / 1MB), 1) }
}

function Refresh-OnDemandPage {
    $d = Get-AppRamMB $script:ODApps.Dropbox.Procs
    $r = Get-AppRamMB $script:ODApps.Razer.Procs
    $l = Get-AppRamMB $script:ODApps.LogiOpt.Procs
    $g = Get-AppRamMB $script:ODApps.GHUB.Procs
    $tot = [math]::Round($d.MB + $r.MB + $l.MB + $g.MB, 1)

    $installedCount = 0
    if ($d.Running -or (Test-Path $script:ODApps.Dropbox.Exe)) {
        $installedCount++; $ui.CardODDropbox.Visibility = 'Visible'
        if ($d.Running) { $ui.TxtDropboxInfo.Text = "ΑΝΟΙΧΤΟ — $($d.Count) διεργασίες, $($d.MB) MB RAM"; $ui.BtnToggleDropbox.Content = "Κλείσιμο (−$($d.MB) MB)"; $ui.BtnToggleDropbox.IsEnabled = $true }
        else { $ui.TxtDropboxInfo.Text = "ΚΛΕΙΣΤΟ — 0 MB RAM"; $ui.BtnToggleDropbox.Content = "Άνοιγμα Dropbox"; $ui.BtnToggleDropbox.IsEnabled = $true }
    } else { $ui.CardODDropbox.Visibility = 'Collapsed' }

    if ($r.Running -or (Test-Path $script:ODApps.Razer.Exe)) {
        $installedCount++; $ui.CardODRazer.Visibility = 'Visible'
        if ($r.Running) { $ui.TxtRazerInfo.Text = "ΑΝΟΙΧΤΟ — $($r.Count) διεργασίες, $($r.MB) MB RAM"; $ui.BtnToggleRazer.Content = "Κλείσιμο (−$($r.MB) MB)"; $ui.BtnToggleRazer.IsEnabled = $true }
        else { $ui.TxtRazerInfo.Text = "ΚΛΕΙΣΤΟ — 0 MB RAM (τα on-board DPI profiles παραμένουν ενεργά)"; $ui.BtnToggleRazer.Content = "Άνοιγμα Synapse"; $ui.BtnToggleRazer.IsEnabled = $true }
    } else { $ui.CardODRazer.Visibility = 'Collapsed' }

    if ($l.Running -or (Test-Path $script:ODApps.LogiOpt.Exe)) {
        $installedCount++; $ui.CardODLogiOpt.Visibility = 'Visible'
        if ($l.Running) { $ui.TxtLogiOptInfo.Text = "ΑΝΟΙΧΤΟ — $($l.Count) διεργασίες, $($l.MB) MB RAM"; $ui.BtnToggleLogiOpt.Content = "Κλείσιμο (−$($l.MB) MB)"; $ui.BtnToggleLogiOpt.IsEnabled = $true }
        else { $ui.TxtLogiOptInfo.Text = "ΚΛΕΙΣΤΟ — 0 MB RAM"; $ui.BtnToggleLogiOpt.Content = "Άνοιγμα Options+"; $ui.BtnToggleLogiOpt.IsEnabled = $true }
    } else { $ui.CardODLogiOpt.Visibility = 'Collapsed' }

    if ($g.Running -or (Test-Path $script:ODApps.GHUB.Exe)) {
        $installedCount++; $ui.CardODGHUB.Visibility = 'Visible'
        if ($g.Running) { $ui.TxtGHUBInfo.Text = "ΑΝΟΙΧΤΟ — $($g.Count) διεργασίες, $($g.MB) MB RAM"; $ui.BtnToggleGHUB.Content = "Κλείσιμο (−$($g.MB) MB)"; $ui.BtnToggleGHUB.IsEnabled = $true }
        else { $ui.TxtGHUBInfo.Text = "ΚΛΕΙΣΤΟ — 0 MB RAM"; $ui.BtnToggleGHUB.Content = "Άνοιγμα G HUB"; $ui.BtnToggleGHUB.IsEnabled = $true }
    } else { $ui.CardODGHUB.Visibility = 'Collapsed' }

    if ($installedCount -eq 0) {
        $ui.TxtODTotal.Text = "Δεν εντοπίστηκαν βαριές On-Demand εφαρμογές (Dropbox / Razer / Logitech) σε αυτό το PC!"
    } else {
        $ui.TxtODTotal.Text = "Συνολική RAM των $installedCount ανιχνευμένων εφαρμογών τώρα: $tot MB"
    }
}

function Toggle-OnDemandApp([string]$Key, [string]$Friendly) {
    $cfg = $script:ODApps[$Key]
    $st = Get-AppRamMB $cfg.Procs
    if ($st.Running) {
        foreach ($p in $cfg.Procs) { Get-Process -Name $p -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
        Start-Sleep -Milliseconds 450
        $ui.TxtODStatus.Text = "Έκλεισε το $Friendly (ελευθερώθηκαν ~$($st.MB) MB RAM)."
    } else {
        if (Test-Path $cfg.Exe) {
            if ($cfg.Args) { Start-Process -FilePath $cfg.Exe -ArgumentList $cfg.Args } else { Start-Process -FilePath $cfg.Exe }
            Start-Sleep -Milliseconds 700
            $ui.TxtODStatus.Text = "Ξεκίνησε το $Friendly."
        } else { $ui.TxtODStatus.Text = "Δεν βρέθηκε το $Friendly." }
    }
    Refresh-OnDemandPage
}

$script:cleanKeys=@('Temp','Browsers','ChromeAI','Dev','Spotify')
$script:cleanPoll=[Windows.Threading.DispatcherTimer]::new()
$script:cleanPoll.Interval=[TimeSpan]::FromMilliseconds(160)
function Update-CleanTotal {
    [long]$total=0
    $count=0
    foreach($key in $script:cleanKeys) {
        if($script:plan -and $ui["Chk$key"].IsChecked){
            $total+=$script:plan.Size($key)
            $count+=$script:plan.Count($key)
        }
    }
    $ui.LblCleanTotal.Text="$(Format-Size $total)  ·  $count αρχεία"
    $ui.BtnRunClean.IsEnabled=($count -gt 0 -and !$script:cleanTask)
    $window.FindName('ShowCleanFiles').IsEnabled=$ui.BtnRunClean.IsEnabled
}
function Set-CleanBusy([bool]$busy) {
    $ui.BtnScanClean.IsEnabled=!$busy
    foreach($key in $script:cleanKeys){$ui["Chk$key"].IsEnabled=!$busy}
    $window.FindName('ScanProgress').Visibility=if($busy){'Visible'}else{'Collapsed'}
    Update-CleanTotal
}
function Show-DiskUsage {
    $drive=[IO.DriveInfo]::new([IO.Path]::GetPathRoot($env:SystemRoot))
    $window.FindName('DiskUsageBar').Value=100*(1-$drive.AvailableFreeSpace/$drive.TotalSize)
    $window.FindName('UsageLabel').Text="Windows ($($drive.Name.TrimEnd('\')))   ·   $(Format-Size $drive.AvailableFreeSpace) ελεύθερα από $(Format-Size $drive.TotalSize)"
}
$script:cleanPoll.Add_Tick({
    if(!$script:cleanTask.IsCompleted){return}
    $script:cleanPoll.Stop()
    try {
        if($script:cleanTask.IsFaulted){throw $script:cleanTask.Exception}
        $script:plan=$script:cleanTask.Result
        foreach($key in $script:cleanKeys){
            $ui["Lbl$key"].Text="$($script:plan.Count($key)) αρχεία    ·    $(Format-Size ($script:plan.Size($key)))"
        }
        $ui.LblRecycle.Text=Format-Size ([NillyNative]::GetRecycleBinBytes())
        Show-DiskUsage
        if($script:deleting) {
            $ui.TxtCleanLog.Text="Διαγράφηκαν $($script:plan.Removed) αρχεία συνολικού μεγέθους $(Format-Size $script:plan.RemovedBytes). Παραλείφθηκαν $($script:plan.Skipped) κλειδωμένα ή τροποποιημένα αρχεία."
        }else{
            $ui.TxtCleanLog.Text="Η σάρωση ολοκληρώθηκε. Βρέθηκαν $($script:plan.Files.Count) αρχεία. Επίλεξε κατηγορίες και έλεγξε τη λίστα πριν από τον καθαρισμό."
        }
    } catch {
        $script:plan=$null
        $ui.TxtCleanLog.Text='Η εργασία δεν ολοκληρώθηκε. Κάνε νέα σάρωση.'
    } finally {
        $script:cleanTask=$null
        Set-CleanBusy $false
    }
})
function Scan-CleanupTargets {
    if($script:cleanTask){return}
    Show-DiskUsage
    $script:plan=$null
    $script:deleting=$false
    $ui.TxtCleanLog.Text='Ανάλυση προσωρινών αρχείων και προσωρινής μνήμης εφαρμογών…'
    foreach($key in $script:cleanKeys){$ui["Lbl$key"].Text='…'}
    $script:cleanTask=[NillyPC.CleanupPlan]::Scan($env:TEMP,[string[]]@(Get-BrowserCachePaths),"$env:LOCALAPPDATA\Google\Chrome\User Data\OptGuideOnDeviceModel",[string[]]@(Get-DevCachePaths),[string[]]@(Get-SpotifyCachePaths | Where-Object {$_ -match 'Cache$'}))
    Set-CleanBusy $true
    $script:cleanPoll.Start()
}



function Refresh-HomeStats {
    $mem = [NillyNative]::GetMemory()
    $totalGB = [math]::Round($mem.ullTotalPhys / 1GB, 1)
    $availGB = [math]::Round($mem.ullAvailPhys / 1GB, 1)
    $usedGB  = [math]::Round($totalGB - $availGB, 1)
    $pct     = [int]$mem.dwMemoryLoad

    $ui.TxtSysSpec.Text   = "$($script:CpuName)  •  $totalGB GB RAM  •  $($script:OsLabel)"
    $ui.TxtUptime.Text    = Get-UptimeText
    $ui.TxtRamPct.Text    = "$pct%"
    $ui.TxtRamDetail.Text = "$usedGB / $totalGB GB"
    $ui.BarRam.Value      = $pct

    $tempBytes = Get-FolderBytes @($env:TEMP)
    $ui.TxtTempSize.Text = Format-Size $tempBytes
    $ui.BarTemp.Value    = [math]::Min(2048, [math]::Round($tempBytes / 1MB, 0))

    $odRam = [math]::Round(
        (Get-AppRamMB $script:ODApps.Dropbox.Procs).MB +
        (Get-AppRamMB $script:ODApps.Razer.Procs).MB +
        (Get-AppRamMB $script:ODApps.LogiOpt.Procs).MB +
        (Get-AppRamMB $script:ODApps.GHUB.Procs).MB, 0
    )
    $ui.TxtBgHeavy.Text = "On-Demand: $odRam MB"

    $driveRows = @()
    foreach ($drv in ([System.IO.DriveInfo]::GetDrives() | Where-Object { $_.DriveType -eq 'Fixed' -and $_.IsReady })) {
        $totGB  = [math]::Round($drv.TotalSize / 1GB, 1)
        $freeGB = [math]::Round($drv.AvailableFreeSpace / 1GB, 1)
        $usedD  = [math]::Round($totGB - $freeGB, 1)
        $usedP  = if ($totGB -gt 0) { [math]::Round(($usedD / $totGB) * 100, 0) } else { 0 }
        $brush  = if ($usedP -ge 85) { "#F87171" } elseif ($drv.Name -eq "C:\") { "#FC961F" } else { "#4ADE80" }
        $freeBrush = if ($usedP -ge 85) { "#F87171" } elseif ($usedP -ge 70) { "#FC961F" } else { "#9AA0A8" }
        $vol    = if ($drv.VolumeLabel) { " ($($drv.VolumeLabel))" } else { "" }
        $driveRows += [PSCustomObject]@{
            Label       = "Δίσκος $($drv.Name.TrimEnd('\'))$vol  —  $usedD / $totGB GB ($usedP%)"
            FreeText    = "$freeGB GB ελεύθερα"
            UsedFraction = [double]($usedP/100.0)
            AccentBrush = $brush
            FreeBrush   = $freeBrush
        }
    }
    $ui.ListDrives.ItemsSource = $driveRows

    $appCount = (Get-Process | Where-Object { $_.MainWindowHandle -ne 0 }).Count
    $ui.TxtProcCount.Text = "$appCount ανοιχτές εφαρμογές — δες κατανάλωση RAM"
}

$script:ProtectedProcs = @(
    'System','Idle','Registry','smss','csrss','wininit','services','lsass','winlogon',
    'svchost','dwm','explorer','MsMpEng','MpDefenderCoreService','NisSrv','SecurityHealthService',
    'Memory Compression','Secure System','LsaIso','fontdrvhost','audiodg','spoolsv','powershell','pwsh',
    'Docker Desktop','com.docker.backend','com.docker.build','vmmemWSL','wslservice',
    'FanControl','FanControl.Service','KeyboardChatterBlocker','NillyChatterBlocker'
)
$script:AllProcRows = @()

function Apply-ProcFilter {
    $q = $ui.TxtProcFilter.Text.Trim()
    if ([string]::IsNullOrEmpty($q)) { $ui.ListProcs.ItemsSource = $script:AllProcRows }
    else { $ui.ListProcs.ItemsSource = @($script:AllProcRows | Where-Object { $_.Name -like "*$q*" }) }
}

function Refresh-Processes {
    $script:AllProcRows = @(Get-Process | Group-Object Name | ForEach-Object {
        $ram = [math]::Round((($_.Group | Measure-Object WorkingSet64 -Sum).Sum / 1MB), 1)
        $isProtected = $script:ProtectedProcs -contains $_.Name
        [PSCustomObject]@{
            Name   = $_.Name
            Count  = $_.Count
            RAM_MB = $ram
            Type   = if ($isProtected) { "Προστατευμένη" } else { "Εφαρμογή" }
        }
    } | Sort-Object RAM_MB -Descending | Select-Object -First 35)
    Apply-ProcFilter
}

function Refresh-DefenderInfo {
    $mp = Get-MpComputerStatus -ErrorAction SilentlyContinue
    if ($mp) {
        $rt = if ($mp.RealTimeProtectionEnabled) { "Ενεργή" } else { "Απενεργοποιημένη!" }
        $ui.TxtDefenderInfo.Text = "Real-Time: $rt  |  Τελευταίο Quick Scan: $($mp.QuickScanEndTime)"
    } else { $ui.TxtDefenderInfo.Text = "Άνοιξε το Windows Security για έλεγχο." }
}

function Set-ActivePage([string]$Page) {
    if ($Page -ne 'ColorPicker' -and (Get-Command Stop-NillyColorSpy -ErrorAction SilentlyContinue)) {
        Stop-NillyColorSpy
    }
    if ($Page -ne 'ChatterBlocker' -and (Get-Command Stop-NillyChatterTimer -ErrorAction SilentlyContinue)) {
        Stop-NillyChatterTimer
    }
    $pages = @{
        Home          = $ui.PageHome
        MyHub         = $ui.PageMyHub
        ChatterBlocker= $ui.PageChatter
        OnDemand      = $ui.PageOnDemand
        Startup       = $ui.PageStartup
        Clean         = $ui.PageClean
        Procs         = $ui.PageProcs
        Tools         = $ui.PageTools
        ColorPicker   = $ui.PageColorPicker
        QrBarcode     = $ui.PageQrBarcode
        PrintDpi      = $ui.PagePrintDpi
        PixelRuler    = $ui.PagePixelRuler
        ImageResizer  = $ui.PageImageResizer
        BatchRenamer  = $ui.PageBatchRenamer
        SeoText       = $ui.PageSeoText
        Base64Hash    = $ui.PageBase64Hash
        FileLocksmith = $ui.PageFileLocksmith
        AlwaysOnTop   = $ui.PageAlwaysOnTop
        Hardware      = $ui.PageHardware
        ImgPdf        = $ui.PageImgPdf
        Notes         = $ui.PageNotes
        Gamepad       = $ui.PageGamepad
    }
    if ($Page -ne 'Gamepad' -and (Get-Command Stop-GamepadTesterPolling -ErrorAction SilentlyContinue)) {
        Stop-GamepadTesterPolling
    }
    foreach ($k in $pages.Keys) {
        $pages[$k].Visibility = if ($k -eq $Page) { 'Visible' } else { 'Collapsed' }
    }

    $conv = [Windows.Media.BrushConverter]::new()
    $navMap = @{
        Home          = $ui.BtnNavHome
        MyHub         = $ui.BtnNavMyHub
        ChatterBlocker= $ui.BtnNavChatter
        OnDemand      = $ui.BtnNavOnDemand
        Startup       = $ui.BtnNavStartup
        Clean         = $ui.BtnNavClean
        Procs         = $ui.BtnNavProcs
        Tools         = $ui.BtnNavTools
        ColorPicker   = $ui.BtnNavColorPicker
        QrBarcode     = $ui.BtnNavQrBarcode
        PrintDpi      = $ui.BtnNavPrintDpi
        PixelRuler    = $ui.BtnNavPixelRuler
        ImageResizer  = $ui.BtnNavImageResizer
        BatchRenamer  = $ui.BtnNavBatchRenamer
        SeoText       = $ui.BtnNavSeoText
        Base64Hash    = $ui.BtnNavBase64Hash
        FileLocksmith = $ui.BtnNavFileLocksmith
        AlwaysOnTop   = $ui.BtnNavAlwaysOnTop
        Hardware      = $ui.BtnNavHardware
        ImgPdf        = $ui.BtnNavImgPdf
        Notes         = $ui.BtnNavNotes
        Gamepad       = $ui.BtnNavGamepad
    }
    foreach ($k in $navMap.Keys) {
        if ($k -eq $Page) {
            $navMap[$k].Tag = 'Active'
        } else {
            $navMap[$k].Tag = ''
        }
    }
}

function Open-ColorPickerPage {
    try {
        Ensure-ToolLoaded 'ColorPicker'
        Initialize-ColorPickerTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'ColorPicker'
    } catch {
        $errLine = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] ColorPicker load error: $($_.Exception.Message)"
        Write-Debug "Local tool error"
        $ui.TxtBoostStatus.Text = "Σφάλμα φόρτωσης Color Picker: $($_.Exception.Message)"
    }
}

function Open-QrBarcodePage {
    try {
        Ensure-ToolLoaded 'QrBarcode'
        Initialize-QrBarcodeTool -MainWindow $window -UiMap $ui -RootDir $PSScriptRoot
        Set-ActivePage 'QrBarcode'
    } catch {
        Write-Debug "Local tool error"
        $ui.TxtBoostStatus.Text = "Σφάλμα φόρτωσης QR & Barcode: $($_.Exception.Message)"
    }
}

function Open-ImageResizerPage {
    try {
        Ensure-ToolLoaded 'ImageResizer'
        Initialize-ImageResizerTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'ImageResizer'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-BatchRenamerPage {
    try {
        Ensure-ToolLoaded 'BatchRenamer'
        Initialize-BatchRenamerTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'BatchRenamer'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-FileLocksmithPage {
    try {
        Ensure-ToolLoaded 'FileLocksmith'
        Initialize-FileLocksmithTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'FileLocksmith'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-AlwaysOnTopPage {
    try {
        Ensure-ToolLoaded 'AlwaysOnTop'
        Initialize-AlwaysOnTopTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'AlwaysOnTop'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-MyHubPage {
    try {
        Ensure-ToolLoaded 'MyHub'
        Initialize-MyHubTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'MyHub'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-HardwarePage {
    try {
        Ensure-ToolLoaded 'HardwareSpecs'
        Initialize-HardwareSpecsTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'Hardware'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-ImgPdfPage {
    try {
        Ensure-ToolLoaded 'ImagesToPdf'
        Initialize-ImagesToPdfTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'ImgPdf'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-NotesPage {
    try {
        Ensure-ToolLoaded 'QuickNotes'
        Initialize-QuickNotesTool -MainWindow $window -UiMap $ui -RootDir $PSScriptRoot
        Set-ActivePage 'Notes'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-GamepadPage {
    try {
        Ensure-ToolLoaded 'GamepadTester'
        Initialize-GamepadTesterTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'Gamepad'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-PrintDpiPage {
    try {
        Ensure-ToolLoaded 'PrintDpi'
        Initialize-PrintDpiTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'PrintDpi'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-PixelRulerPage {
    try {
        Ensure-ToolLoaded 'PixelRuler'
        Initialize-PixelRulerTool -MainWindow $window -UiMap $ui -RootDir $PSScriptRoot
        Set-ActivePage 'PixelRuler'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-StartupPage {
    try {
        Ensure-ToolLoaded 'StartupManager'
        Initialize-StartupManagerTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'Startup'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-SeoTextPage {
    try {
        Ensure-ToolLoaded 'SeoText'
        Initialize-SeoTextTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'SeoText'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-Base64HashPage {
    try {
        Ensure-ToolLoaded 'Base64Hash'
        Initialize-Base64HashTool -MainWindow $window -UiMap $ui
        Set-ActivePage 'Base64Hash'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Open-ChatterPage {
    try {
        Ensure-ToolLoaded 'ChatterBlocker'
        Initialize-ChatterBlockerTool -MainWindow $window -UiMap $ui -RootDir $PSScriptRoot
        Set-ActivePage 'ChatterBlocker'
    } catch {
        Write-Debug "Local tool error"
    }
}

function Restart-TaskbarExplorer {
    Stop-Process -Name "explorer" -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 600
    if (-not (Get-Process -Name "explorer" -ErrorAction SilentlyContinue)) { Start-Process "explorer.exe" }
}

# Wire Navigation
$ui.BtnNavHome.Add_Click({ Set-ActivePage 'Home'; Refresh-HomeStats })
$ui.BtnNavMyHub.Add_Click({ Open-MyHubPage })
$ui.BtnNavChatter.Add_Click({ Open-ChatterPage })
$ui.BtnNavOnDemand.Add_Click({ Set-ActivePage 'OnDemand'; Refresh-OnDemandPage })
$ui.BtnNavStartup.Add_Click({ Open-StartupPage })
$ui.BtnNavClean.Add_Click({ Set-ActivePage 'Clean'; Scan-CleanupTargets })
$ui.BtnNavProcs.Add_Click({ Set-ActivePage 'Procs'; Refresh-Processes })
$ui.BtnNavTools.Add_Click({ Set-ActivePage 'Tools'; Refresh-DefenderInfo })
$ui.BtnNavColorPicker.Add_Click({ Open-ColorPickerPage })
$ui.BtnNavQrBarcode.Add_Click({ Open-QrBarcodePage })
$ui.BtnNavPrintDpi.Add_Click({ Open-PrintDpiPage })
$ui.BtnNavPixelRuler.Add_Click({ Open-PixelRulerPage })
$ui.BtnNavImageResizer.Add_Click({ Open-ImageResizerPage })
$ui.BtnNavBatchRenamer.Add_Click({ Open-BatchRenamerPage })
$ui.BtnNavSeoText.Add_Click({ Open-SeoTextPage })
$ui.BtnNavBase64Hash.Add_Click({ Open-Base64HashPage })
$ui.BtnNavFileLocksmith.Add_Click({ Open-FileLocksmithPage })
$ui.BtnNavAlwaysOnTop.Add_Click({ Open-AlwaysOnTopPage })
$ui.BtnNavHardware.Add_Click({ Open-HardwarePage })
$ui.BtnNavImgPdf.Add_Click({ Open-ImgPdfPage })
$ui.BtnNavNotes.Add_Click({ Open-NotesPage })
$ui.BtnNavGamepad.Add_Click({ Open-GamepadPage })
$ui.BtnLaunchNillyView.Add_Click({
    $exePath = $null
    try {
        $regCmd = (Get-ItemProperty -Path 'HKCU:\Software\Classes\Applications\NillyViewPro.exe\shell\open\command' -ErrorAction SilentlyContinue).'(Default)'
        if ($regCmd -match '"([^"]+NillyViewPro\.exe)"') {
            if (Test-Path $Matches[1]) { $exePath = $Matches[1] }
        }
    } catch {}
    if (-not $exePath) {
        $parentDir = Split-Path -Parent $PSScriptRoot
        foreach ($cand in @(
            (Join-Path $parentDir 'NillyViewPro\NillyViewPro.exe'),
            (Join-Path $PSScriptRoot 'NillyViewPro\NillyViewPro.exe'),
            (Join-Path $env:LOCALAPPDATA 'NillyViewPro\NillyViewPro.exe')
        )) {
            if (Test-Path $cand) { $exePath = $cand; break }
        }
    }
    if ($exePath) {
        Start-Process -FilePath $exePath -WorkingDirectory (Split-Path -Parent $exePath)
    } else {
        $ans = [System.Windows.MessageBox]::Show(
            "Το NillyView Pro (δωρεάν ~240 KB Image & Camera RAW Viewer της Nilly graphics) δεν βρέθηκε εγκατεστημένο σε αυτό το PC.`r`n`r`nΘες να ανοίξω τη σελίδα δωρεάν λήψης (GitHub Release);",
            "NillyView Pro — Nilly graphics",
            [System.Windows.MessageBoxButton]::YesNo,
            [System.Windows.MessageBoxImage]::Information
        )
        if ($ans -eq [System.Windows.MessageBoxResult]::Yes) {
            Start-Process "https://github.com/nillynp/nillyview-pro/releases/latest"
        }
    }
})
$ui.BtnLaunchNillyDoc.Add_Click({
    $exePath = $null
    try {
        $regCmd = (Get-ItemProperty -Path 'HKCU:\Software\Classes\Applications\NillyDocPro.exe\shell\open\command' -ErrorAction SilentlyContinue).'(Default)'
        if ($regCmd -match '"([^"]+NillyDocPro\.exe)"') {
            if (Test-Path $Matches[1]) { $exePath = $Matches[1] }
        }
    } catch {}
    if (-not $exePath) {
        $parentDir = Split-Path -Parent $PSScriptRoot
        foreach ($cand in @(
            (Join-Path $parentDir 'NillyDocPro\NillyDocPro.exe'),
            (Join-Path $PSScriptRoot 'NillyDocPro\NillyDocPro.exe'),
            (Join-Path $env:LOCALAPPDATA 'NillyDocPro\NillyDocPro.exe')
        )) {
            if (Test-Path $cand) { $exePath = $cand; break }
        }
    }
    if ($exePath) {
        Start-Process -FilePath $exePath -WorkingDirectory (Split-Path -Parent $exePath)
    } else {
        $ans = [System.Windows.MessageBox]::Show(
            "Το NillyDoc Pro (δωρεάν ~2 MB PDF Editor της Nilly graphics) δεν βρέθηκε εγκατεστημένο σε αυτό το PC.`r`n`r`nΘες να ανοίξω τη σελίδα δωρεάν λήψης (GitHub Release);",
            "NillyDoc Pro — Nilly graphics",
            [System.Windows.MessageBoxButton]::YesNo,
            [System.Windows.MessageBoxImage]::Information
        )
        if ($ans -eq [System.Windows.MessageBoxResult]::Yes) {
            Start-Process "https://github.com/nillynp/nillydoc-pro/releases/latest"
        }
    }
})

$ui.BtnSidebarSite.Add_Click({ Start-Process $AppWebsite })
$ui.BtnAboutSite.Add_Click({ Start-Process $AppWebsite })
# A PowerShell script block must run in a runspace. Poll only from the WPF dispatcher.
$script:updateFile = Join-Path $PSScriptRoot 'tools\PCUpdate.ps1'
$script:updatePoll = [Windows.Threading.DispatcherTimer]::new()
$script:updatePoll.Interval = [TimeSpan]::FromMilliseconds(500)
$script:updatePoll.Add_Tick({
    if (!$script:updateTask.IsCompleted) {return}
    $script:updatePoll.Stop()
    try {
        $result = @($script:updateWorker.EndInvoke($script:updateTask))
        if ($script:updateWorker.HadErrors -or $result.Count -ne 1) {throw 'Update check failed'}
        if ($result[0] -eq 'current') {
            $ui.TxtUpdateStatus.Text = "Έχεις την τελευταία έκδοση (v$AppVersion)."
        } else {
            $script:updateCache = [string]$result[0]
            $ui.TxtUpdateStatus.Visibility = 'Visible'
            $ui.TxtUpdateStatus.Text = 'Η ενημέρωση είναι έτοιμη και θα εγκατασταθεί αυτόματα όταν κλείσεις το PC Manager.'
        }
    } catch {
        $ui.TxtUpdateStatus.Text = 'Ο έλεγχος δεν ολοκληρώθηκε. Θα γίνει νέα προσπάθεια στην επόμενη εκκίνηση.'
    } finally {
        $script:updateWorker.Dispose()
        $script:updateWorker = $null
        $ui.BtnCheckUpdate.IsEnabled = !$script:updateCache
    }
})
function Start-PCUpdateCheck {
    if ($script:updateWorker -or $script:updateCache) {return}
    if (Test-Path -LiteralPath (Join-Path $PSScriptRoot '.git')) {
        $ui.TxtUpdateStatus.Text='Οι ενημερώσεις απενεργοποιούνται στον φάκελο του πηγαίου κώδικα.'
        return
    }
    try {
        $ui.BtnCheckUpdate.IsEnabled = $false
        $ui.TxtUpdateStatus.Text = 'Έλεγχος ενημερώσεων…'
        $script:updateWorker = [PowerShell]::Create()
        [void]$script:updateWorker.AddCommand($script:updateFile).AddParameter('Mode','Check').AddParameter('Current',$AppVersion)
        $script:updateTask = $script:updateWorker.BeginInvoke()
        $script:updatePoll.Start()
    } catch {
        if ($script:updateWorker) {$script:updateWorker.Dispose();$script:updateWorker=$null}
        $ui.BtnCheckUpdate.IsEnabled=$true
        $ui.TxtUpdateStatus.Text='Ο έλεγχος δεν ήταν διαθέσιμος.'
    }
}
$ui.BtnCheckUpdate.Add_Click({$ui.TxtUpdateStatus.Visibility='Visible'; Start-PCUpdateCheck})
$window.Add_ContentRendered({
    if (!$script:updateChecked) {$script:updateChecked=$true;Start-PCUpdateCheck}
})

$ui.BtnRefreshHome.Add_Click({ Refresh-HomeStats })
$ui.BtnHomeColorPicker.Add_Click({ Open-ColorPickerPage })
$ui.BtnHomeOnDemand.Add_Click({ Set-ActivePage 'OnDemand'; Refresh-OnDemandPage })
$ui.BtnQuickClean.Add_Click({ Set-ActivePage 'Clean'; Scan-CleanupTargets })
$ui.BtnQuickProcs.Add_Click({ Set-ActivePage 'Procs'; Refresh-Processes })
$ui.BtnQuickStartup.Add_Click({ Open-StartupPage })
$ui.BtnQuickTaskbar.Add_Click({ Restart-TaskbarExplorer; $ui.TxtBoostStatus.Text = "Το Taskbar / Explorer επανεκκινήθηκε." })

# Boost
$ui.BtnBoost.Add_Click({
    $ui.BtnBoost.IsEnabled = $false
    $ui.TxtBoostStatus.Text = "Εκτέλεση Boost..."
    $window.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Render)
    $beforeRam  = [NillyNative]::GetMemory().ullAvailPhys
    Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
        try { if ($_.Handle -and ($script:ProtectedProcs -notcontains $_.Name)) { [void][NillyNative]::EmptyWorkingSet($_.Handle) } } catch {}
    }
    Start-Sleep -Milliseconds 350
    $freedRamMB  = [math]::Max(0, [math]::Round(([NillyNative]::GetMemory().ullAvailPhys - $beforeRam) / 1MB, 0))
    Refresh-HomeStats
    $ui.TxtBoostStatus.Text = "Έτοιμο! Ελευθερώθηκαν ~$freedRamMB MB RAM. Για αρχεία, επίλεξε Καθαρισμός δίσκου."
    $ui.BtnBoost.IsEnabled = $true
})

# On-Demand Toggles
$ui.BtnRefreshOD.Add_Click({ Refresh-OnDemandPage })
$ui.BtnToggleDropbox.Add_Click({ Toggle-OnDemandApp 'Dropbox' 'Dropbox' })
$ui.BtnToggleRazer.Add_Click({ Toggle-OnDemandApp 'Razer' 'Razer Synapse 4' })
$ui.BtnToggleLogiOpt.Add_Click({ Toggle-OnDemandApp 'LogiOpt' 'Logi Options+' })
$ui.BtnToggleGHUB.Add_Click({ Toggle-OnDemandApp 'GHUB' 'Logitech G HUB' })

$ui.BtnFocusMode.Add_Click({
    $beforeRam = [NillyNative]::GetMemory().ullAvailPhys
    foreach ($key in @('Dropbox','Razer','LogiOpt')) {
        foreach ($p in $script:ODApps[$key].Procs) { Get-Process -Name $p -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }
    }
    Get-Process -ErrorAction SilentlyContinue | ForEach-Object {
        try { if ($_.Handle -and ($script:ProtectedProcs -notcontains $_.Name)) { [void][NillyNative]::EmptyWorkingSet($_.Handle) } } catch {}
    }
    Start-Sleep -Milliseconds 500
    $freedMB = [math]::Max(0, [math]::Round(([NillyNative]::GetMemory().ullAvailPhys - $beforeRam) / 1MB, 0))
    Refresh-OnDemandPage
    $ui.TxtODStatus.Text = "Focus / Game Mode ενεργό! Έκλεισαν Dropbox, Razer & Logi Options+ (+~$freedMB MB RAM ελεύθερα)."
})

$ui.BtnRestoreOD.Add_Click({
    foreach ($key in @('Dropbox','Razer','LogiOpt','GHUB')) {
        $cfg = $script:ODApps[$key]
        if (-not (Get-AppRamMB $cfg.Procs).Running -and (Test-Path $cfg.Exe)) {
            if ($cfg.Args) { Start-Process -FilePath $cfg.Exe -ArgumentList $cfg.Args } else { Start-Process -FilePath $cfg.Exe }
        }
    }
    Start-Sleep -Milliseconds 800
    Refresh-OnDemandPage
    $ui.TxtODStatus.Text = "Επαναφέρθηκαν όλες οι On-Demand εφαρμογές."
})

# Cleanup
foreach ($key in $script:cleanKeys) {
    $ui["Chk$key"].Add_Checked({Update-CleanTotal})
    $ui["Chk$key"].Add_Unchecked({Update-CleanTotal})
}
$ui.BtnScanClean.Add_Click({Scan-CleanupTargets})
$window.FindName('ShowCleanFiles').Add_Click({
    if(!$script:plan -or $script:cleanTask){return}
    $list=[Windows.Controls.ListBox]::new()
    $list.Background=$window.Background
    $list.Foreground=$window.Foreground
    $list.ItemsSource=@($script:plan.Files | Where-Object {$ui["Chk$($_.Category)"].IsChecked})
    $preview=[Windows.Window]::new()
    $preview.Owner=$window
    $preview.WindowStartupLocation='CenterOwner'
    $preview.Title="Αρχεία προς καθαρισμό  ·  $($ui.LblCleanTotal.Text)"
    $preview.Width=[Math]::Min(940,$window.ActualWidth)
    $preview.Height=460
    $preview.Content=$list
    [void]$preview.ShowDialog()
})
$ui.BtnRunClean.Add_Click({
    if(!$script:plan -or $script:cleanTask){return}
    $selected=[string[]]@($script:cleanKeys|Where-Object {$ui["Chk$_"].IsChecked})
    if(!$selected.Count){return}
    $summary=($selected|ForEach-Object {$ui["Chk$_"].Content}) -join ', '
    if([Windows.MessageBox]::Show($window,"Να διαγραφούν οριστικά τα επιλεγμένα αρχεία;  $($ui.LblCleanTotal.Text)  •  $summary","Καθαρισμός δίσκου","YesNo","Warning","No") -ne 'Yes'){return}
    $script:deleting=$true
    $ui.TxtCleanLog.Text="Καθαρισμός σε εξέλιξη…"
    $script:cleanTask=$script:plan.Clean($selected)
    Set-CleanBusy $true
    $script:cleanPoll.Start()
})
$window.FindName('OpenRecycle').Add_Click({Start-Process explorer.exe -ArgumentList 'shell:RecycleBinFolder'})
$ui.BtnWinUpdateClean.Add_Click({Start-Process 'ms-settings:storagesense'})

# Processes
$ui.BtnRefreshProcs.Add_Click({ Refresh-Processes })
$ui.TxtProcFilter.Add_TextChanged({ Apply-ProcFilter })
$ui.BtnKillProc.Add_Click({
    $sel = $ui.ListProcs.SelectedItem
    if (-not $sel) { $ui.TxtProcStatus.Text = "Επίλεξε πρώτα μια εφαρμογή από τη λίστα."; return }
    if ($script:ProtectedProcs -contains $sel.Name) { $ui.TxtProcStatus.Text = "Η διεργασία '$($sel.Name)' είναι προστατευμένη."; return }
    Stop-Process -Name $sel.Name -Force -ErrorAction SilentlyContinue
    Start-Sleep -Milliseconds 300
    Refresh-Processes
    Refresh-HomeStats
    $ui.TxtProcStatus.Text = "Τερματίστηκε η εφαρμογή: $($sel.Name)."
})

# Tools & Shortcuts
$ui.BtnDefenderScan.Add_Click({ $ui.TxtDefenderInfo.Text = "Εκκίνηση Windows Defender Quick Scan..."; Start-Process "windowsdefender://threat"; Start-Job -ScriptBlock { Start-MpScan -ScanType QuickScan } | Out-Null })
$ui.BtnNetCheck.Add_Click({
    $ui.TxtNetInfo.Text = "Έλεγχος σύνδεσης & καθαρισμός DNS..."
    $window.Dispatcher.Invoke([Action]{}, [Windows.Threading.DispatcherPriority]::Render)
    ipconfig /flushdns | Out-Null
    $ping = Test-Connection -ComputerName 1.1.1.1 -Count 1 -ErrorAction SilentlyContinue
    if ($ping) { $ui.TxtNetInfo.Text = "Σύνδεση OK! Latency προς 1.1.1.1: $($ping.ResponseTime) ms  |  DNS Cache καθαρίστηκε." }
    else { $ui.TxtNetInfo.Text = "Δεν βρέθηκε απάντηση από 1.1.1.1. DNS Cache καθαρίστηκε." }
})
$ui.BtnWinUpdate.Add_Click({ Start-Process "ms-settings:windowsupdate" })
$ui.BtnWinSecurity.Add_Click({ Start-Process "windowsdefender:" })
$ui.BtnInstalledApps.Add_Click({ Start-Process "ms-settings:appsfeatures" })
$ui.BtnStorageSense.Add_Click({ Start-Process "ms-settings:storagesense" })
$ui.BtnOpenScripts.Add_Click({ Start-Process "explorer.exe" -ArgumentList "`"$PSScriptRoot`"" })
$ui.BtnTaskbarRepair2.Add_Click({ Restart-TaskbarExplorer })












# Initial Load (supports direct deep-link e.g. from Nilly Chatter Blocker Tray icon!)
Refresh-HomeStats
if ($StartPage -eq 'ChatterBlocker') {
    Open-ChatterPage
} else {
    Set-ActivePage 'Home'
}

if ($TestOnly) {
    Refresh-OnDemandPage
    Scan-CleanupTargets
    Refresh-Processes
    Refresh-DefenderInfo
    Open-ColorPickerPage
    $ui.TxtCPInputHex.Text = "#FF6432"
    $ui.BtnCPApplyHex.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    $ui.BtnCopyCmyk.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    Open-QrBarcodePage
    $ui.CmbQRMode.SelectedIndex = 1
    $ui.CmbBCFormat.SelectedIndex = 0 # EAN-13 Packaging + Batch No:
    $ui.CmbBCStyle.SelectedIndex = 0
    $ui.TxtQRMain.Text = "5206000003217"

    $ui.BtnQRGenerate.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    $bcMeta = $ui.TxtQRMeta.Text
    $ui.CmbQRMode.SelectedIndex = 0
    $ui.TxtQRMain.Text = "https://nillygraphics.com/"
    $ui.BtnQRGenerate.RaiseEvent([System.Windows.RoutedEventArgs]::new([System.Windows.Controls.Primitives.ButtonBase]::ClickEvent))
    $qrMeta = $ui.TxtQRMeta.Text
    Open-ImageResizerPage
    Open-BatchRenamerPage
    $slugTest = Convert-GreekToSeoSlug -Text "Φωτογραφία Προϊόντος 01"
    Open-FileLocksmithPage
    Open-AlwaysOnTopPage
    Open-MyHubPage
    Open-HardwarePage
    Open-ImgPdfPage
    Open-NotesPage
    Open-GamepadPage
    Stop-GamepadTesterPolling
    Open-PrintDpiPage
    $pdPx = $ui.ValPDPixels.Text
    $pdBleed = $ui.ValPDBleed.Text
    Open-PixelRulerPage
    $prCtorOk = $false
    try {
        $rf = New-Object NillyRulerCaptureForm
        $prCtorOk = $true
        $rf.Dispose()
    } catch { throw "PixelRuler ctor failed: $($_.Exception.Message)" }
    Open-SeoTextPage
    $seoSlug = Convert-TextToSeoSlugLocal -Text "Σχεδιασμός Λογοτύπου & Συσκευασίας 2026"
    $seoPwLen = (New-CryptoPassword -Length 24 -IncludeSymbols $true).Length
    Open-Base64HashPage
    Process-Base64AndHashFile -FilePath (Join-Path $PSScriptRoot "PCManagerLite.ico")
    $b64Ok = $ui.ValB64Sha.Text.Length -eq 64 -and $ui.ValB64Md5.Text.Length -eq 32 -and $ui.TxtB64Output.Text.StartsWith("data:image/x-icon;base64,")
    Open-ChatterPage
    $cbKeys = @($ui.ListCBKeys.ItemsSource).Count
    Open-StartupPage
    $smCount = @($ui.ListSMItems.ItemsSource).Count
    $hwRows = @($ui.ListHWSpecs.ItemsSource).Count
    Write-Output "SELF-TEST PASSED! Version=$AppVersion | Modules=$($script:LoadedTools.Count) | RAM=$($ui.TxtRamPct.Text) | Drives=$($ui.ListDrives.ItemsSource.Count) | ColorPicker=$($ui.ValCPHex.Text)/$($ui.ValCPCmyk.Text) | QR=[$qrMeta] | BC=[$bcMeta] | Slug=[$slugTest] | HWRows=$hwRows | PrintDPI=[$pdPx | $pdBleed] | RulerCtor=$prCtorOk | SeoSlug=[$seoSlug] PwLen=$seoPwLen | B64Hash=$b64Ok | ChatterKeys=$cbKeys | StartupItems=$smCount"
    try { if ($script:session) { $script:session.Dispose() } } catch {}
    exit 0
}

# Proper WPF Application loop (allows Hide/Show for Screen Loupe WITHOUT closing app!)
$wpfApp = [System.Windows.Application]::Current
if (-not $wpfApp) { $wpfApp = New-Object System.Windows.Application }
$wpfApp.ShutdownMode = [System.Windows.ShutdownMode]::OnMainWindowClose

# Global crash shield: never silently disappear on an unexpected UI exception
$wpfApp.Add_DispatcherUnhandledException({
    param($sender, $e)
    try {
        $errLine = "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] UI Exception: $($e.Exception.Message)"
        Write-Debug "Local tool error"
        if ($ui.TxtCPStatus) { $ui.TxtCPStatus.Text = "Σφάλμα: $($e.Exception.Message)" }
        if ($ui.TxtBoostStatus) { $ui.TxtBoostStatus.Text = "Σφάλμα: $($e.Exception.Message)" }
    } catch {}
    $e.Handled = $true
})

[void]$wpfApp.Run($window)
