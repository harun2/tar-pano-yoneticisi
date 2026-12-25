#
#  check_persistence.ps1 -- proves that the history survives every kind of
#  program termination, including a forced kill (no graceful shutdown) and a
#  copy made only moments before.
#
#  Sleep / hibernate are not simulated here: the process simply keeps running,
#  so nothing can be lost.  This script covers the worst case.
#
#  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File test\check_persistence.ps1
#
[CmdletBinding()]
param([string]$ExePath)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$CLASS = 'FBClipboardManagerWnd'

$script:pass = 0
$script:fail = 0
function Check {
    param([string]$Name, [bool]$Ok, [string]$Detail = '')
    if ($Ok) { $script:pass++; Write-Host ('  [PASS] ' + $Name) -ForegroundColor Green }
    else {
        $script:fail++
        $m = '  [FAIL] ' + $Name
        if ($Detail) { $m += '  ->  ' + $Detail }
        Write-Host $m -ForegroundColor Red
    }
}
function Section { param([string]$Name) Write-Host ''; Write-Host ('=== ' + $Name + ' ===') -ForegroundColor Cyan }

# ---------------------------------------------------------------------------
if (-not ([System.Management.Automation.PSTypeName]'Native.Ps').Type) {
    Add-Type -Namespace Native -Name Ps -MemberDefinition @'
public delegate bool EnumProc(System.IntPtr h, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, System.IntPtr l);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern System.IntPtr SendMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool PostMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr FindWindowExW(System.IntPtr p, System.IntPtr a, string c, string t);
[DllImport("user32.dll")] public static extern bool OpenClipboard(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool CloseClipboard();
[DllImport("user32.dll")] public static extern bool EmptyClipboard();
[DllImport("user32.dll")] public static extern System.IntPtr SetClipboardData(uint fmt, System.IntPtr h);
[DllImport("kernel32.dll")] public static extern System.IntPtr GlobalAlloc(uint flags, System.IntPtr bytes);
[DllImport("kernel32.dll")] public static extern System.IntPtr GlobalLock(System.IntPtr h);
[DllImport("kernel32.dll")] public static extern bool GlobalUnlock(System.IntPtr h);
[DllImport("kernel32.dll")] public static extern System.IntPtr GlobalFree(System.IntPtr h);
public static System.IntPtr[] Wins(uint pid) {
    var l = new System.Collections.Generic.List<System.IntPtr>();
    EnumWindows(delegate(System.IntPtr h, System.IntPtr x) { uint p=0; GetWindowThreadProcessId(h, out p); if (p==pid) l.Add(h); return true; }, System.IntPtr.Zero);
    return l.ToArray();
}
public static bool SetClipboardText(string text) {
    System.IntPtr h = GlobalAlloc(0x0002, new System.IntPtr((text.Length + 1) * 2));
    if (h == System.IntPtr.Zero) return false;
    System.IntPtr p = GlobalLock(h);
    if (p == System.IntPtr.Zero) { GlobalFree(h); return false; }
    System.Runtime.InteropServices.Marshal.Copy(text.ToCharArray(), 0, p, text.Length);
    System.Runtime.InteropServices.Marshal.WriteInt16(p, text.Length * 2, 0);
    GlobalUnlock(h);
    bool opened = false;
    for (int i = 0; i < 15 && !opened; i++) { opened = OpenClipboard(System.IntPtr.Zero); if (!opened) System.Threading.Thread.Sleep(30); }
    if (!opened) { GlobalFree(h); return false; }
    EmptyClipboard();
    if (SetClipboardData(13, h) == System.IntPtr.Zero) { CloseClipboard(); GlobalFree(h); return false; }
    CloseClipboard();
    return true;
}
public static int ListCount(System.IntPtr hList) { return (int)SendMessageW(hList, 0x018B, System.IntPtr.Zero, System.IntPtr.Zero); }
public static string ListItem(System.IntPtr hList, int index) {
    int len = (int)SendMessageW(hList, 0x018A, new System.IntPtr(index), System.IntPtr.Zero);
    if (len < 0) return null;
    int bytes = (len + 1) * 2;
    System.IntPtr buf = System.Runtime.InteropServices.Marshal.AllocHGlobal(bytes);
    try {
        for (int i = 0; i < bytes; i++) System.Runtime.InteropServices.Marshal.WriteByte(buf, i, 0);
        SendMessageW(hList, 0x0189, new System.IntPtr(index), buf);
        return System.Runtime.InteropServices.Marshal.PtrToStringUni(buf);
    } finally { System.Runtime.InteropServices.Marshal.FreeHGlobal(buf); }
}
'@
}
$U = [Native.Ps]
$NS = [NullString]::Value

function Start-App {
    param([string]$Exe)
    $p = Start-Process -FilePath $Exe -PassThru
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    do {
        foreach ($h in $U::Wins([uint32]$p.Id)) {
            $sb = New-Object System.Text.StringBuilder 256; [void]$U::GetClassNameW($h, $sb, 256)
            if ($sb.ToString() -eq $CLASS) { return @{ Proc = $p; Hwnd = $h } }
        }
        Start-Sleep -Milliseconds 100
    } while ($sw.ElapsedMilliseconds -lt 8000)
    return @{ Proc = $p; Hwnd = [IntPtr]::Zero }
}
function Get-AppTitle { param([IntPtr]$H) $sb = New-Object System.Text.StringBuilder 512; [void]$U::GetWindowTextW($H, $sb, 512); return $sb.ToString() }
function Get-HistCount {
    param([IntPtr]$H)
    $t = Get-AppTitle $H
    if ($t -notmatch '(\d+)\s') { return -1 }
    return [int]$matches[1]
}
function Get-ListHandle {
    param([IntPtr]$H) return $U::FindWindowExW($H, [IntPtr]::Zero, 'ListBox', $NS)
}
function Show-Popup {
    param([IntPtr]$H)
    [void]$U::PostMessageW($H, 0x8001, [IntPtr]1, [IntPtr]0x0202)
    Start-Sleep -Milliseconds 700
}

# ---------------------------------------------------------------------------
$root = Split-Path -Parent $PSScriptRoot
if (-not $ExePath) { $ExePath = Join-Path $root 'bin\clipmgr.exe' }
$histFile = Join-Path $env:LOCALAPPDATA 'TarPanoYoneticisi\history.dat'

Write-Host 'FB Clipboard Manager -- persistence / shutdown check' -ForegroundColor White
Write-Host ('history file: ' + $histFile) -ForegroundColor Gray

Get-Process clipmgr -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 400
Remove-Item $histFile -ErrorAction SilentlyContinue

Section 'On-disk format'
$app = Start-App $ExePath
Check 'program started' ($app.Hwnd -ne [IntPtr]::Zero)
$null = $U::SetClipboardText('KALICI-AAA')
Start-Sleep -Milliseconds 900
$null = $U::SetClipboardText('KALICI-BBB')
Start-Sleep -Milliseconds 900
Check 'two entries captured' ((Get-HistCount $app.Hwnd) -eq 2) (Get-AppTitle $app.Hwnd)
Check 'history file written' (Test-Path $histFile)
$magic = ''
if (Test-Path $histFile) { $magic = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($histFile), 0, 4) }
Check 'file starts with the CBM1 signature' ($magic -eq 'CBM1') ("magic = '$magic'")

Section 'Forced kill (like a crash or a power cut)'
$app.Proc.Kill()
$app.Proc.WaitForExit(5000) | Out-Null
Start-Sleep -Milliseconds 500
Check 'process really gone' (@(Get-Process clipmgr -ErrorAction SilentlyContinue).Count -eq 0)

$app = Start-App $ExePath
Check 'restart after the forced kill' ($app.Hwnd -ne [IntPtr]::Zero)
Check 'both entries survived the forced kill' ((Get-HistCount $app.Hwnd) -eq 2) (Get-AppTitle $app.Hwnd)
Show-Popup $app.Hwnd
$list = Get-ListHandle $app.Hwnd
Check 'newest entry restored on top (KALICI-BBB)' (($U::ListItem($list, 0)) -eq 'KALICI-BBB') ("top = '" + $U::ListItem($list, 0) + "'")
Check 'older entry restored as well (KALICI-AAA)' (($U::ListItem($list, 1)) -eq 'KALICI-AAA') ("index1 = '" + $U::ListItem($list, 1) + "'")

Section 'Copy made right before a kill'
$null = $U::SetClipboardText('SON-SANIYE-CCC')
Start-Sleep -Milliseconds 350           # just enough for the 40 ms delayed capture
$app.Proc.Kill()
$app.Proc.WaitForExit(5000) | Out-Null
Start-Sleep -Milliseconds 500

$app = Start-App $ExePath
Check 'restart again' ($app.Hwnd -ne [IntPtr]::Zero)
Check 'the last copy was already on disk (nothing lost)' ((Get-HistCount $app.Hwnd) -eq 3) (Get-AppTitle $app.Hwnd)
Show-Popup $app.Hwnd
$list = Get-ListHandle $app.Hwnd
Check 'it is the top entry (SON-SANIYE-CCC)' (($U::ListItem($list, 0)) -eq 'SON-SANIYE-CCC') ("top = '" + $U::ListItem($list, 0) + "'")

Section 'Graceful exit path also keeps everything'
[void]$U::PostMessageW($app.Hwnd, 0x0111, [IntPtr]102, [IntPtr]::Zero)   # WM_COMMAND / IDM_EXIT
Check 'graceful exit' ($app.Proc.WaitForExit(6000))
$app = Start-App $ExePath
Check 'entries still there after a normal shutdown' ((Get-HistCount $app.Hwnd) -eq 3) (Get-AppTitle $app.Hwnd)

# ---------------------------------------------------------------------------
Get-Process clipmgr -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 300
Remove-Item $histFile -ErrorAction SilentlyContinue

Write-Host ''
Write-Host '=========================================' -ForegroundColor White
$total = $script:pass + $script:fail
$color = if ($script:fail -eq 0) { 'Green' } else { 'Red' }
Write-Host ('  RESULT: ' + $script:pass + '/' + $total + ' checks passed, ' + $script:fail + ' failed') -ForegroundColor $color
Write-Host '=========================================' -ForegroundColor White

if ($script:fail -gt 0) { exit 1 } else { exit 0 }
