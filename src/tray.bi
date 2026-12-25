''
'' tray.bi -- system tray (notification area) icon helpers.
''
#ifndef __TRAY_BI__
#define __TRAY_BI__

#include once "fbwin32.bi"
#include once "win/shellapi.bi"

'' Add the notification icon.  "callbackMsg" is the WM_APP based message that
'' the window receives for mouse activity (lParam = mouse message).
declare function TrayAdd( byval hWnd as HWND, byval hIcon as HICON, _
                          byref tip as const string, byval callbackMsg as uinteger ) as boolean

'' Remove the notification icon (call while the window still exists).
declare sub TrayRemove( byval hWnd as HWND )

'' Replace the tooltip of the existing notification icon.
declare sub TraySetTip( byval hWnd as HWND, byref tip as const string )

#endif '' __TRAY_BI__
