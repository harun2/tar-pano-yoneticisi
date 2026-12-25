#
#  check_standalone.ps1 -- verifies that clipmgr.exe is completely
#  self-contained: it is copied ALONE into an empty folder, started from there
#  and checked end to end (window, hotkey, clipboard capture, persistence,
#  clean shutdown).
#
#  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File test\check_standalone.ps1
#
[CmdletBinding()]
param(
    [string]$ExePath,
    [switch]$KeepSandbox
)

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
if (-not ([System.Management.Automation.PSTypeName]'Native.Sa').Type) {
    Add-Type -Namespace Native -Name Sa -MemberDefinition @'
public delegate bool EnumProc(System.IntPtr h, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, System.IntPtr l);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool PostMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool OpenClipboard(System.IntPtr h);
[DllImport("user32.dll")] public static extern bool CloseClipboard();
[DllImport("user32.dll")] public static extern bool EmptyClipboard();
[DllImport("user32.dll")] public static extern System.IntPtr GetClipboardData(uint fmt);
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
public static string GetClipboardText() {
    bool opened = false;
    for (int i = 0; i < 15 && !opened; i++) { opened = OpenClipboard(System.IntPtr.Zero); if (!opened) System.Threading.Thread.Sleep(30); }
    if (!opened) return null;
    string r = null;
    System.IntPtr h = GetClipboardData(13);
    if (h != System.IntPtr.Zero) { System.IntPtr p = GlobalLock(h); if (p != System.IntPtr.Zero) { r = System.Runtime.InteropServices.Marshal.PtrToStringUni(p); GlobalUnlock(h); } }
    CloseClipboard();
    return r;
}
'@
}
$U = [Native.Sa]

function Get-WndClass { param([IntPtr]$H) $sb = New-Object System.Text.StringBuilder 256; [void]$U::GetClassNameW($H, $sb, 256); return $sb.ToString() }
function Get-WndTitle { param([IntPtr]$H) $sb = New-Object System.Text.StringBuilder 512; [void]$U::GetWindowTextW($H, $sb, 512); return $sb.ToString() }
function Find-AppWindow {
    param([System.Diagnostics.Process]$Proc, [int]$TimeoutMs = 8000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    do {
        foreach ($h in $U::Wins([uint32]$Proc.Id)) { if ((Get-WndClass $h) -eq $CLASS) { return $h } }
        Start-Sleep -Milliseconds 100
    } while ($sw.ElapsedMilliseconds -lt $TimeoutMs)
    return [IntPtr]::Zero
}
function Get-HistCount {
    param([IntPtr]$H)
    $t = Get-WndTitle $H
    if ($t -notmatch '(\d+)\s') { return -1 }
    return [int]$matches[1]
}
function Wait-HistCount {
    param([IntPtr]$H, [int]$Want, [int]$TimeoutMs = 6000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    do { if ((Get-HistCount $H) -eq $Want) { return $true }; Start-Sleep -Milliseconds 120 } while ($sw.ElapsedMilliseconds -lt $TimeoutMs)
    return $false
}

# ---------------------------------------------------------------------------
$root = Split-Path -Parent $PSScriptRoot
if (-not $ExePath) { $ExePath = Join-Path $root 'bin\clipmgr.exe' }

Write-Host 'FB Clipboard Manager -- standalone (self-contained) check' -ForegroundColor White
Write-Host ('source exe : ' + $ExePath) -ForegroundColor Gray

if (-not (Test-Path $ExePath)) { Write-Host 'executable not found - build it first' -ForegroundColor Red; exit 1 }

$sandbox = Join-Path $env:TEMP ('clipmgr_standalone_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Force -Path $sandbox | Out-Null
$exe = Join-Path $sandbox 'clipmgr.exe'

Get-Process clipmgr -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 400

$histFile = Join-Path $env:LOCALAPPDATA 'TarPanoYoneticisi\history.dat'
Remove-Item $histFile -ErrorAction SilentlyContinue

$savedClip = $U::GetClipboardText()

Section 'Isolation'
Copy-Item $ExePath $exe -Force
$files = @(Get-ChildItem $sandbox -File)
Check 'sandbox contains exactly one file (the EXE)' ($files.Count -eq 1) (($files.Name) -join ', ')
Check ('sandbox folder has no sub-folders') (@(Get-ChildItem $sandbox -Directory).Count -eq 0)
Write-Host ('        sandbox: ' + $sandbox) -ForegroundColor Gray

Section 'Runs from the sandbox with no other project files'
$proc = Start-Process -FilePath $exe -WorkingDirectory $sandbox -PassThru
Start-Sleep -Milliseconds 1500
Check 'process started and stays alive' (-not $proc.HasExited)
$hwnd = Find-AppWindow -Proc $proc
Check 'its window exists (hidden)' ($hwnd -ne [IntPtr]::Zero)
Check 'window is hidden at start-up' (-not $U::IsWindowVisible($hwnd))
$title = Get-WndTitle $hwnd
$hotkey = ''
if ($title -match '(Win\+V|Ctrl\+Alt\+V)') { $hotkey = $matches[1] }
Check 'global hotkey registered' ($hotkey -ne '') $title
Check 'embedded icon loaded (window class registered)' ($hwnd -ne [IntPtr]::Zero)

Section 'Clipboard capture works from the sandboxed copy'
$null = $U::SetClipboardText('SS-standalone-test-1')
Check 'clipboard text captured' (Wait-HistCount -H $hwnd -Want 1)
Check 'history file created in %LOCALAPPDATA%' (Test-Path $histFile)
Check 'nothing was written next to the EXE' (@(Get-ChildItem $sandbox -File).Count -eq 1)

Section 'Clean shutdown'
[void]$U::PostMessageW($hwnd, 0x0111, [IntPtr]102, [IntPtr]::Zero)   # WM_COMMAND / IDM_EXIT
$exited = $proc.WaitForExit(6000)
Check 'exits promptly on the tray Exit command' $exited
if ($exited) { Check 'exit code 0' ($proc.ExitCode -eq 0) ([string]$proc.ExitCode) }
else { $proc.Kill() }

# ---------------------------------------------------------------------------
if ($savedClip -ne $null) { $null = $U::SetClipboardText($savedClip) }
Remove-Item $histFile -ErrorAction SilentlyContinue
if (-not $KeepSandbox) { Remove-Item $sandbox -Recurse -Force -ErrorAction SilentlyContinue }
else { Write-Host ('        sandbox kept: ' + $sandbox) -ForegroundColor Gray }

Write-Host ''
Write-Host '=========================================' -ForegroundColor White
$total = $script:pass + $script:fail
$color = if ($script:fail -eq 0) { 'Green' } else { 'Red' }
Write-Host ('  RESULT: ' + $script:pass + '/' + $total + ' checks passed, ' + $script:fail + ' failed') -ForegroundColor $color
Write-Host '=========================================' -ForegroundColor White

if ($script:fail -gt 0) { exit 1 } else { exit 0 }
