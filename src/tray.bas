''
'' tray.bas -- system tray icon helpers (see tray.bi).
''
#include once "tray.bi"

const TRAY_UID as uinteger = 1

'' A NOTIFYICONDATAW pre-filled with the mandatory fields.
private function MakeNid( byval hWnd as HWND ) as NOTIFYICONDATAW
	dim as NOTIFYICONDATAW nid
	nid.cbSize = len( nid )
	nid.hWnd   = hWnd
	nid.uID    = TRAY_UID
	return nid
end function

''----------------------------------------------------------------------------
function TrayAdd( byval hWnd as HWND, byval hIcon as HICON, _
                  byref tip as const string, byval callbackMsg as uinteger ) as boolean

	dim as NOTIFYICONDATAW nid = MakeNid( hWnd )
	nid.uFlags           = NIF_ICON or NIF_TIP or NIF_MESSAGE
	nid.uCallbackMessage = callbackMsg
	nid.hIcon            = hIcon

	dim as wstring * 128 wtip
	U8ToW( @wtip, WSTR_CAP( wtip ), tip )
	lstrcpynW( @nid.szTip, @wtip, 128 )        '' szTip is 128 wide chars

	return ( Shell_NotifyIconW( NIM_ADD, @nid ) <> 0 )
end function

''----------------------------------------------------------------------------
sub TrayRemove( byval hWnd as HWND )
	dim as NOTIFYICONDATAW nid = MakeNid( hWnd )
	Shell_NotifyIconW( NIM_DELETE, @nid )
end sub

''----------------------------------------------------------------------------
sub TraySetTip( byval hWnd as HWND, byref tip as const string )
	dim as NOTIFYICONDATAW nid = MakeNid( hWnd )
	nid.uFlags = NIF_TIP

	dim as wstring * 128 wtip
	U8ToW( @wtip, WSTR_CAP( wtip ), tip )
	lstrcpynW( @nid.szTip, @wtip, 128 )

	Shell_NotifyIconW( NIM_MODIFY, @nid )
end sub
