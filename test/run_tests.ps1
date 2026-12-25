#
#  run_tests.ps1 -- automated acceptance tests for the FB Clipboard Manager.
#
#  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File test\run_tests.ps1
#
#  Covers: build artefact, PE header, embedded resources, tray/hotkey start-up,
#  clipboard capture, popup UI, quick copy, persistence, single instance
#  hand-over and clean shutdown.
#
#  NOTE: the tests use the real system clipboard.  Its content is saved at the
#  start and restored at the end.  Pure ASCII source: the expected Turkish
#  strings are built from Unicode code points.
#
[CmdletBinding()]
param(
    [string]$ExePath,
    [switch]$KeepHistory
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$S = @{
    ClassName   = 'FBClipboardManagerWnd'
    TitlePrefix = 'Tar Pano Y' + [char]0x00F6 + 'neticisi'      # "Tar Pano Yoneticisi"
}

$T1 = 'T' + [char]0x00FC + 'rk' + [char]0x00E7 + 'e ' + [char]0x0131 + 'l' + [char]0x0131 + 'k ' + [char]0x015E + 'a' + [char]0x011F + 'lam testi 123'
$T2 = "satir-bir`r`nsatir-iki`r`nbir" + [char]0x0131 + "m daha"

$UNICODE_MSG = 'T' + [char]0x00FC + 'rk' + [char]0x00E7 + 'e karakter testi: ' + [char]0x0130 + [char]0x0131 + [char]0x015E + [char]0x015F + [char]0x011E + [char]0x011F

# ---------------------------------------------------------------------------
#  test harness
# ---------------------------------------------------------------------------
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
#  Win32 surface
# ---------------------------------------------------------------------------
if (-not ([System.Management.Automation.PSTypeName]'Native.Cm').Type) {
    Add-Type -Namespace Native -Name Cm -MemberDefinition @'
public delegate bool EnumProc(System.IntPtr h, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool EnumWindows(EnumProc cb, System.IntPtr l);
[DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(System.IntPtr h, out uint pid);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetWindowTextW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int GetClassNameW(System.IntPtr h, System.Text.StringBuilder s, int n);
[DllImport("user32.dll")] public static extern bool IsWindowVisible(System.IntPtr h);
[DllImport("user32.dll")] public static extern System.IntPtr SendMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll")] public static extern bool PostMessageW(System.IntPtr h, uint m, System.IntPtr w, System.IntPtr l);
[DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr FindWindowExW(System.IntPtr p, System.IntPtr a, string c, string t);
[DllImport("kernel32.dll", CharSet=CharSet.Unicode)] public static extern System.IntPtr LoadLibraryExW(string f, System.IntPtr h, uint flags);
[DllImport("kernel32.dll")] public static extern System.IntPtr FindResourceW(System.IntPtr m, System.IntPtr n, System.IntPtr t);
[DllImport("kernel32.dll")] public static extern bool FreeLibrary(System.IntPtr h);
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
    if (text == null) text = "";
    System.IntPtr h = GlobalAlloc(0x0002, new System.IntPtr((text.Length + 1) * 2));   // GMEM_MOVEABLE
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
    System.IntPtr h = GetClipboardData(13);   // CF_UNICODETEXT
    if (h != System.IntPtr.Zero) {
        System.IntPtr p = GlobalLock(h);
        if (p != System.IntPtr.Zero) { r = System.Runtime.InteropServices.Marshal.PtrToStringUni(p); GlobalUnlock(h); }
    }
    CloseClipboard();
    return r;
}
'@
}
$U = [Native.Cm]
$NS = [NullString]::Value

function Get-WndClass { param([IntPtr]$H) $sb = New-Object System.Text.StringBuilder 256; [void]$U::GetClassNameW($H, $sb, 256); return $sb.ToString() }
function Get-WndTitle { param([IntPtr]$H) $sb = New-Object System.Text.StringBuilder 512; [void]$U::GetWindowTextW($H, $sb, 512); return $sb.ToString() }

function Find-AppWindow {
    param([System.Diagnostics.Process]$Proc, [int]$TimeoutMs = 8000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    do {
        foreach ($h in $U::Wins([uint32]$Proc.Id)) {
            if ((Get-WndClass $h) -eq $S.ClassName) { return $h }
        }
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
    do {
        if ((Get-HistCount $H) -eq $Want) { return $true }
        Start-Sleep -Milliseconds 120
    } while ($sw.ElapsedMilliseconds -lt $TimeoutMs)
    return $false
}

function Wait-Visible {
    param([IntPtr]$H, [bool]$Want, [int]$TimeoutMs = 4000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    do {
        if ($U::IsWindowVisible($H) -eq $Want) { return $true }
        Start-Sleep -Milliseconds 100
    } while ($sw.ElapsedMilliseconds -lt $TimeoutMs)
    return $false
}

$WM_COMMAND    = 0x0111
$WM_LBUTTONUP  = 0x0202
$WM_TRAYNOTIFY = 0x8001          # WM_APP + 1
$IDM_SHOW      = 100
$IDM_CLEAR     = 101
$IDM_EXIT      = 102
$IDC_BTN_COPY  = 1002
$IDC_BTN_HIDE  = 1005
$BM_CLICK      = 0x00F5
$LB_GETCOUNT   = 0x018B
$LB_SETCURSEL  = 0x0186

function Stop-App {
    param([System.Diagnostics.Process]$Proc, [IntPtr]$Hwnd)
    if ($Proc.HasExited) { return $Proc.ExitCode }
    if ($Hwnd -eq [IntPtr]::Zero) { $Hwnd = Find-AppWindow -Proc $Proc -TimeoutMs 2000 }
    if ($Hwnd -ne [IntPtr]::Zero) {
        [void]$U::PostMessageW($Hwnd, $WM_COMMAND, [IntPtr]$IDM_EXIT, [IntPtr]::Zero)
    }
    if ($Proc.WaitForExit(6000)) { return $Proc.ExitCode }
    $Proc.Kill()
    return -999
}

# ---------------------------------------------------------------------------
#  paths / clean slate
# ---------------------------------------------------------------------------
$root = Split-Path -Parent $PSScriptRoot
if (-not $ExePath) { $ExePath = Join-Path $root 'bin\clipmgr.exe' }
$histFile = Join-Path $env:LOCALAPPDATA 'TarPanoYoneticisi\history.dat'

Write-Host 'FB Clipboard Manager test suite' -ForegroundColor White
Write-Host ('executable : ' + $ExePath) -ForegroundColor Gray
Write-Host ('history    : ' + $histFile) -ForegroundColor Gray

Get-Process clipmgr -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 400
Remove-Item $histFile -ErrorAction SilentlyContinue
Start-Sleep -Milliseconds 200

$savedClip = $U::GetClipboardText()

Section 'Build artefact'
if (-not (Test-Path $ExePath)) {
    Write-Host '  building ...' -ForegroundColor Yellow
    & (Join-Path $root 'build.bat') | Out-Null
}
$exeOk = Test-Path $ExePath
Check 'executable exists' $exeOk $ExePath
if (-not $exeOk) { Write-Host "`nCannot continue without the executable." -ForegroundColor Red; exit 1 }
$exeSize = (Get-Item $ExePath).Length
Check ('executable is small (< 256 KiB), actual ' + $exeSize + ' bytes') ($exeSize -lt 262144)

# ---------------------------------------------------------------------------
Section 'PE header and resources'
$bytes = [System.IO.File]::ReadAllBytes($ExePath)
$peOff = [BitConverter]::ToInt32($bytes, 0x3C)
$machine = [BitConverter]::ToUInt16($bytes, $peOff + 4)
$optMagic = [BitConverter]::ToUInt16($bytes, $peOff + 24)
$subsystem = [BitConverter]::ToUInt16($bytes, $peOff + 24 + 68)
Check 'valid PE signature' ([System.Text.Encoding]::ASCII.GetString($bytes, $peOff, 4) -eq "PE`0`0")
Check 'PE32 (32-bit)' ($optMagic -eq 0x010B)
Check 'machine i386' ($machine -eq 0x014C)
Check 'subsystem = Windows GUI (2)' ($subsystem -eq 2) ([string]$subsystem)

$hMod = $U::LoadLibraryExW($ExePath, [IntPtr]::Zero, 0x2)
Check 'module mapped for resource inspection' ($hMod -ne [IntPtr]::Zero)
if ($hMod -ne [IntPtr]::Zero) {
    $one = [IntPtr]1
    Check 'icon present         (RT_GROUP_ICON)' ($U::FindResourceW($hMod, $one, [IntPtr]14) -ne [IntPtr]::Zero)
    Check 'manifest present     (RT_MANIFEST)'   ($U::FindResourceW($hMod, $one, [IntPtr]24) -ne [IntPtr]::Zero)
    Check 'version info present (RT_VERSION)'    ($U::FindResourceW($hMod, $one, [IntPtr]16) -ne [IntPtr]::Zero)
    [void]$U::FreeLibrary($hMod)
}
$ascii = [System.Text.Encoding]::ASCII.GetString($bytes)
Check 'manifest requests comctl32 v6' $ascii.Contains('Microsoft.Windows.Common-Controls')

# ---------------------------------------------------------------------------
Section 'Start-up: hidden popup, tray icon, global hotkey'
$proc = Start-Process -FilePath $ExePath -PassThru
$hwnd = Find-AppWindow -Proc $proc
Check 'application window created' ($hwnd -ne [IntPtr]::Zero)
if ($hwnd -eq [IntPtr]::Zero) { if (-not $proc.HasExited) { $proc.Kill() }; exit 1 }

Check 'exactly one process running' (@(Get-Process clipmgr -ErrorAction SilentlyContinue).Count -eq 1)
Check 'popup starts hidden' (-not $U::IsWindowVisible($hwnd))

$title = Get-WndTitle $hwnd
Check 'title starts with "Tar Pano Yoneticisi"' ($title.StartsWith($S.TitlePrefix)) $title
$hotkey = ''
if ($title -match '(Win\+V|Ctrl\+Alt\+V)') { $hotkey = $matches[1] }
Check 'a global hotkey is active (Win+V or Ctrl+Alt+V)' ($hotkey -ne '') $title
Write-Host ('        active hotkey: ' + $hotkey) -ForegroundColor Gray
Check 'history starts empty (0 kayit)' ((Get-HistCount $hwnd) -eq 0) $title

# ---------------------------------------------------------------------------
Section 'Clipboard capture (Unicode)'
$null = $U::SetClipboardText($T1)
Check 'first clipboard text captured' (Wait-HistCount -H $hwnd -Want 1)
$null = $U::SetClipboardText($T2)
Check 'second clipboard text captured' (Wait-HistCount -H $hwnd -Want 2)
$null = $U::SetClipboardText($T1)
Start-Sleep -Milliseconds 900
Check 'duplicate text de-duplicated (count stays 2)' ((Get-HistCount $hwnd) -eq 2) ([string](Get-HistCount $hwnd))
Start-Sleep -Milliseconds 600
Check 'history file written' (Test-Path $histFile)
if (Test-Path $histFile) { Check 'history file is not empty' ((Get-Item $histFile).Length -gt 8) ([string](Get-Item $histFile).Length) }

# ---------------------------------------------------------------------------
Section 'Popup UI'
[void]$U::PostMessageW($hwnd, $WM_TRAYNOTIFY, [IntPtr]1, [IntPtr]$WM_LBUTTONUP)
Check 'popup opens via tray callback' (Wait-Visible -H $hwnd -Want $true)

$list = $U::FindWindowExW($hwnd, [IntPtr]::Zero, 'ListBox', $NS)
Check 'history list box present' ($list -ne [IntPtr]::Zero)
$btnCopy = $U::FindWindowExW($hwnd, [IntPtr]::Zero, 'Button', 'Kopyala')
$btnDel  = $U::FindWindowExW($hwnd, [IntPtr]::Zero, 'Button', 'Sil')
$btnSave = $U::FindWindowExW($hwnd, [IntPtr]::Zero, 'Button', 'Kaydet...')
$btnHide = $U::FindWindowExW($hwnd, [IntPtr]::Zero, 'Button', 'Gizle')
Check 'quick copy button present' ($btnCopy -ne [IntPtr]::Zero)
Check 'delete button present' ($btnDel -ne [IntPtr]::Zero)
Check 'save-to-file button present' ($btnSave -ne [IntPtr]::Zero)
Check 'hide button present' ($btnHide -ne [IntPtr]::Zero)
if ($list -ne [IntPtr]::Zero) {
    $n = $U::SendMessageW($list, $LB_GETCOUNT, [IntPtr]::Zero, [IntPtr]::Zero)
    Check 'list box shows 2 entries' ($n -eq 2) ([string]$n)
}

# ---------------------------------------------------------------------------
Section 'Quick copy'
# Put T2 (already in the history) on the clipboard: it must be de-duplicated and
# only move to the top, so the count stays 2 and index 1 is T1.
$null = $U::SetClipboardText($T2)
Start-Sleep -Milliseconds 1000
Check 're-copying an existing entry only moves it up (still 2)' ((Get-HistCount $hwnd) -eq 2) ([string](Get-HistCount $hwnd))
if (-not $U::IsWindowVisible($hwnd)) { [void]$U::PostMessageW($hwnd, $WM_TRAYNOTIFY, [IntPtr]1, [IntPtr]$WM_LBUTTONUP); Start-Sleep -Milliseconds 500 }
if ($list -ne [IntPtr]::Zero) { [void]$U::SendMessageW($list, $LB_SETCURSEL, [IntPtr]1, [IntPtr]::Zero) }
Start-Sleep -Milliseconds 250
$before = $U::GetClipboardText()
[void]$U::PostMessageW($btnCopy, $BM_CLICK, [IntPtr]::Zero, [IntPtr]::Zero)
Start-Sleep -Milliseconds 1200
$after = $U::GetClipboardText()
Check 'quick copy put the selected row on the clipboard' (($before -eq $T2) -and ($after -eq $T1)) ('before=' + $before + ' after=' + $after)
Check 'popup hides itself after quick copy' (Wait-Visible -H $hwnd -Want $false)

# ---------------------------------------------------------------------------
Section 'Unicode round trip'
$null = $U::SetClipboardText($UNICODE_MSG)
Start-Sleep -Milliseconds 1000
Check 'unicode text captured (3 entries)' ((Get-HistCount $hwnd) -eq 3) ([string](Get-HistCount $hwnd))
# move T2 to the top so that index 1 becomes the unicode entry
$null = $U::SetClipboardText($T2)
Start-Sleep -Milliseconds 1000
if (-not $U::IsWindowVisible($hwnd)) { [void]$U::PostMessageW($hwnd, $WM_TRAYNOTIFY, [IntPtr]1, [IntPtr]$WM_LBUTTONUP); Start-Sleep -Milliseconds 500 }
if ($list -ne [IntPtr]::Zero) { [void]$U::SendMessageW($list, $LB_SETCURSEL, [IntPtr]1, [IntPtr]::Zero) }
Start-Sleep -Milliseconds 250
$beforeU = $U::GetClipboardText()
[void]$U::PostMessageW($btnCopy, $BM_CLICK, [IntPtr]::Zero, [IntPtr]::Zero)
Start-Sleep -Milliseconds 1200
$afterU = $U::GetClipboardText()
Check 'Turkish text survives capture + quick copy' (($beforeU -eq $T2) -and ($afterU -eq $UNICODE_MSG)) ('after=' + $afterU)

# ---------------------------------------------------------------------------
Section 'Second instance hands over to the first'
$proc2 = Start-Process -FilePath $ExePath -PassThru
$exited = $proc2.WaitForExit(6000)
Check 'second instance exits promptly' $exited
if ($exited) { Check 'second instance exit code 0' ($proc2.ExitCode -eq 0) ([string]$proc2.ExitCode) }
else { $proc2.Kill(); $proc2.WaitForExit(3000) | Out-Null }
Check 'first instance still running' (-not $proc.HasExited)
Check 'first instance popup opened by the second one' (Wait-Visible -H $hwnd -Want $true)
[void]$U::PostMessageW($hwnd, $WM_COMMAND, [IntPtr]$IDC_BTN_HIDE, [IntPtr]::Zero)
Start-Sleep -Milliseconds 400

# ---------------------------------------------------------------------------
Section 'Persistence across restart'
$countBefore = Get-HistCount $hwnd
Check ('history holds ' + $countBefore + ' entries before the restart') ($countBefore -ge 3) ([string]$countBefore)
$code = Stop-App -Proc $proc -Hwnd $hwnd
Check 'clean exit via tray command (code 0)' ($code -eq 0) ([string]$code)
Start-Sleep -Milliseconds 500

$proc = Start-Process -FilePath $ExePath -PassThru
$hwnd = Find-AppWindow -Proc $proc
Check 'restart created the window' ($hwnd -ne [IntPtr]::Zero)
Check 'previous entries were restored from disk' (Wait-HistCount -H $hwnd -Want $countBefore 4000) (Get-WndTitle $hwnd)

# ---------------------------------------------------------------------------
Section 'Clear history (tray menu command)'
[void]$U::PostMessageW($hwnd, $WM_COMMAND, [IntPtr]$IDM_CLEAR, [IntPtr]::Zero)
Start-Sleep -Milliseconds 800
$dlg = [IntPtr]::Zero
foreach ($h in $U::Wins([uint32]$proc.Id)) { if ((Get-WndClass $h) -eq '#32770') { $dlg = $h } }
Check 'clear asks for confirmation' ($dlg -ne [IntPtr]::Zero)
if ($dlg -ne [IntPtr]::Zero) {
    [void]$U::SendMessageW($dlg, $WM_COMMAND, [IntPtr]6, [IntPtr]::Zero)   # IDYES
    Start-Sleep -Milliseconds 800
    Check 'history is empty after confirmation' (Wait-HistCount -H $hwnd -Want 0 4000) (Get-WndTitle $hwnd)
}

# ---------------------------------------------------------------------------
Section 'Shutdown'
$code = Stop-App -Proc $proc -Hwnd $hwnd
Check 'final exit code 0' ($code -eq 0) ([string]$code)
Start-Sleep -Milliseconds 400
Check 'no clipmgr process left behind' (@(Get-Process clipmgr -ErrorAction SilentlyContinue).Count -eq 0)

# ---------------------------------------------------------------------------
#  cleanup: restore the user's clipboard, remove the test history
if ($savedClip -ne $null) { $null = $U::SetClipboardText($savedClip) }
if (-not $KeepHistory) { Remove-Item $histFile -ErrorAction SilentlyContinue }

Write-Host ''
Write-Host '=========================================' -ForegroundColor White
$total = $script:pass + $script:fail
$color = if ($script:fail -eq 0) { 'Green' } else { 'Red' }
Write-Host ('  RESULT: ' + $script:pass + '/' + $total + ' checks passed, ' + $script:fail + ' failed') -ForegroundColor $color
Write-Host '=========================================' -ForegroundColor White

if ($script:fail -gt 0) { exit 1 } else { exit 0 }
