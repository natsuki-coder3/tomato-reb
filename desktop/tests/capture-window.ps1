param(
    [Parameter(Mandatory=$true)][int]$ProcessId,
    [Parameter(Mandatory=$true)][string]$Title,
    [Parameter(Mandatory=$true)][string]$OutputPath
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Windows.Forms
Add-Type @'
using System;
using System.Runtime.InteropServices;
using System.Text;
public static class YumeCapture {
    public delegate bool EnumProc(IntPtr hwnd, IntPtr lparam);
    [StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; }
    [DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc callback, IntPtr lparam);
    [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hwnd);
    [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr hwnd, out uint pid);
    [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowText(IntPtr hwnd, StringBuilder title, int count);
    [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr hwnd, out Rect rect);
    [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
    [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
}
'@
[YumeCapture]::SetProcessDPIAware() | Out-Null
$script:targetWindow = [IntPtr]::Zero
$callback = [YumeCapture+EnumProc]{
    param($hwnd, $lparam)
    [uint32]$owner = 0
    [YumeCapture]::GetWindowThreadProcessId($hwnd, [ref]$owner) | Out-Null
    if ($owner -eq $ProcessId -and [YumeCapture]::IsWindowVisible($hwnd)) {
        $caption = New-Object System.Text.StringBuilder 256
        [YumeCapture]::GetWindowText($hwnd, $caption, $caption.Capacity) | Out-Null
        if ($caption.ToString() -eq $Title) {
            $script:targetWindow = $hwnd
            return $false
        }
    }
    return $true
}
[YumeCapture]::EnumWindows($callback, [IntPtr]::Zero) | Out-Null
if ($script:targetWindow -eq [IntPtr]::Zero) { throw "Window not found: $Title" }
$bounds = New-Object YumeCapture+Rect
if (-not [YumeCapture]::GetWindowRect($script:targetWindow, [ref]$bounds)) { throw 'Cannot read window bounds' }
[uint32]$foregroundOwner = 0
[YumeCapture]::GetWindowThreadProcessId([YumeCapture]::GetForegroundWindow(), [ref]$foregroundOwner) | Out-Null
if ($foregroundOwner -ne $ProcessId) { throw 'The application must be in the foreground to capture rendered video' }
$windowRect = [System.Drawing.Rectangle]::FromLTRB($bounds.Left, $bounds.Top, $bounds.Right, $bounds.Bottom)
$visible = [System.Drawing.Rectangle]::Intersect($windowRect, [System.Windows.Forms.SystemInformation]::VirtualScreen)
if ($visible.IsEmpty) { throw 'The application window is outside the visible desktop' }
$bitmap = New-Object System.Drawing.Bitmap $visible.Width, $visible.Height
$graphics = [System.Drawing.Graphics]::FromImage($bitmap)
try {
    $graphics.CopyFromScreen($visible.Location, [System.Drawing.Point]::Empty, $visible.Size)
    $bitmap.Save($OutputPath, [System.Drawing.Imaging.ImageFormat]::Png)
} finally {
    $graphics.Dispose()
    $bitmap.Dispose()
}
