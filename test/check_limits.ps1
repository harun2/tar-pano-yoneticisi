#
#  check_limits.ps1 -- measures the hard limits of the history buffer.
#
#  Verifies, against the running program:
#    * the maximum number of entries (cap + oldest-first drop),
#    * the per-entry size limit (accepted / rejected boundary),
#    * that blank text is not stored.
#
#  The list box contents are read directly (LB_GETTEXT into a buffer allocated
#  inside the target process), so no entry is ever disturbed.
#
#  Usage:  powershell -NoProfile -ExecutionPolicy Bypass -File test\check_limits.ps1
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
if (-not ([System.Management.Automation.PSTypeName]'Native.Lm').Type) {
    Add-Type -Namespace Native -Name Lm -MemberDefinition @'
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
[DllImport("kernel32.dll")] public static extern System.IntPtr OpenProcess(uint access, bool inherit, uint pid);
[DllImport("kernel32.dll")] public static extern System.IntPtr VirtualAllocEx(System.IntPtr h, System.IntPtr addr, System.IntPtr size, uint type, uint protect);
[DllImport("kernel32.dll")] public static extern bool VirtualFreeEx(System.IntPtr h, System.IntPtr addr, System.IntPtr size, uint type);
[DllImport("kernel32.dll")] public static extern bool ReadProcessMemory(System.IntPtr h, System.IntPtr addr, byte[] buf, System.IntPtr size, out System.IntPtr read);
[DllImport("kernel32.dll")] public static extern bool CloseHandle(System.IntPtr h);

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
// LB_GETCOUNT
public static int ListCount(System.IntPtr hList) { return (int)SendMessageW(hList, 0x018B, System.IntPtr.Zero, System.IntPtr.Zero); }
// LB_GETTEXTLEN / LB_GETTEXT.
// NOTE: the classic list box messages are marshal-led by user32 across
// processes, so a *local* buffer must be passed (not one allocated in the
// target process).
public static string ListItem(System.IntPtr hList, int index) {
    int len = (int)SendMessageW(hList, 0x018A, new System.IntPtr(index), System.IntPtr.Zero);   // LB_GETTEXTLEN
    if (len < 0) return null;
    int bytes = (len + 1) * 2;
    System.IntPtr buf = System.Runtime.InteropServices.Marshal.AllocHGlobal(bytes);
    try {
        for (int i = 0; i < bytes; i++) System.Runtime.InteropServices.Marshal.WriteByte(buf, i, 0);
        SendMessageW(hList, 0x0189, new System.IntPtr(index), buf);                              // LB_GETTEXT
        return System.Runtime.InteropServices.Marshal.PtrToStringUni(buf);
    } finally {
        System.Runtime.InteropServices.Marshal.FreeHGlobal(buf);
    }
}
'@
}
$U = [Native.Lm]
$NS = [NullString]::Value

function Find-AppWindow {
    param([System.Diagnostics.Process]$Proc, [int]$TimeoutMs = 8000)
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    do {
        foreach ($h in $U::Wins([uint32]$Proc.Id)) {
            $sb = New-Object System.Text.StringBuilder 256; [void]$U::GetClassNameW($h, $sb, 256)
            if ($sb.ToString() -eq $CLASS) { return $h }
        }
        Start-Sleep -Milliseconds 100
    } while ($sw.ElapsedMilliseconds -lt $TimeoutMs)
    return [IntPtr]::Zero
}
function Open-Popup {
    param([IntPtr]$H)
    [void]$U::PostMessageW($H, 0x8001, [IntPtr]1, [IntPtr]0x0202)   # WM_APP+1 / WM_LBUTTONUP
    Start-Sleep -Milliseconds 600
}

# ---------------------------------------------------------------------------
$root = Split-Path -Parent $PSScriptRoot
if (-not $ExePath) { $ExePath = Join-Path $root 'bin\clipmgr.exe' }
$histFile = Join-Path $env:LOCALAPPDATA 'TarPanoYoneticisi\history.dat'

Write-Host 'FB Clipboard Manager -- history limit check' -ForegroundColor White

Get-Process clipmgr -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Milliseconds 400
Remove-Item $histFile -ErrorAction SilentlyContinue

$proc = Start-Process -FilePath $ExePath -PassThru
$hwnd = Find-AppWindow -Proc $proc
if ($hwnd -eq [IntPtr]::Zero) { Write-Host 'program did not start' -ForegroundColor Red; exit 1 }
Open-Popup $hwnd
$list = $U::FindWindowExW($hwnd, [IntPtr]::Zero, 'ListBox', $NS)
Check 'list box found' ($list -ne [IntPtr]::Zero)
if ($list -eq [IntPtr]::Zero) { $proc.Kill(); exit 1 }

Section 'Entry count limit'
$N = 55
for ($i = 1; $i -le $N; $i++) {
    $null = $U::SetClipboardText(('KAYIT-{0:D3}-abcdef' -f $i))
    Start-Sleep -Milliseconds 210
}
Start-Sleep -Milliseconds 800
$count = $U::ListCount($list)
Check ("after $N distinct copies the count is capped at 50") ($count -eq 50) ("count = $count")

Section 'Oldest entries are dropped (ring buffer)'
$top = $U::ListItem($list, 0)
$old = $U::ListItem($list, 49)
Check 'newest copy is at the top (KAYIT-055)' ($top -eq 'KAYIT-055-abcdef') ("top = '$top'")
Check 'oldest kept entry is the 6th copy (KAYIT-006)' ($old -eq 'KAYIT-006-abcdef') ("index 49 = '$old'")
Check 'the first 5 copies were dropped' (($U::ListItem($list, 49)) -ne 'KAYIT-001-abcdef')

Section 'Per-entry size limit (32768 bytes)'
$big1 = 'X' * 32768
$null = $U::SetClipboardText($big1)
Start-Sleep -Milliseconds 1200
$p1 = $U::ListItem($list, 0)
Check '32768-byte entry accepted' (($p1 -ne $null) -and $p1.StartsWith('X')) ('preview starts: ' + $(if ($p1) { $p1.Substring(0, [Math]::Min(12, $p1.Length)) } else { '<null>' }))
Check 'its preview is truncated to 160 bytes + "..."' (($p1 -ne $null) -and ($p1.Length -eq 163) -and $p1.EndsWith('...')) ("preview = $" + $(if ($p1) { $p1.Length } else { '<null>' }))

$big2 = 'Y' * 32769
$null = $U::SetClipboardText($big2)
Start-Sleep -Milliseconds 1200
$p2 = $U::ListItem($list, 0)
Check '32769-byte entry rejected (limit is inclusive 32768)' (($p2 -ne $null) -and $p2.StartsWith('X')) ('top preview starts: ' + $(if ($p2) { $p2.Substring(0, [Math]::Min(12, $p2.Length)) } else { '<null>' }))
Check 'count unchanged at 50 after the rejected entry' ($U::ListCount($list) -eq 50) ([string]$U::ListCount($list))

Section 'Blank text is not stored'
$before = $U::ListItem($list, 0)
$null = $U::SetClipboardText('        ')
Start-Sleep -Milliseconds 900
$after = $U::ListItem($list, 0)
Check 'whitespace-only copy is ignored' ($before -eq $after)
Check 'count still 50' ($U::ListCount($list) -eq 50) ([string]$U::ListCount($list))

Section 'Program still works after the limit tests'
$null = $U::SetClipboardText('SON-KONTROL')
Start-Sleep -Milliseconds 900
$last = $U::ListItem($list, 0)
Check 'a normal copy is still captured' ($last -eq 'SON-KONTROL') ("top = '$last'")
Check 'the previous top was pushed down, count still 50' ($U::ListCount($list) -eq 50)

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
