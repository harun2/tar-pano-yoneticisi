''
'' main.bas -- application entry point.
''
'' Compile with -s gui so that FreeBASIC uses WinMain as the entry point.
''
#include once "app.bi"
#include once "win/commctrl.bi"
#include once "win/shellapi.bi"

#ifndef ERROR_ALREADY_EXISTS
	#define ERROR_ALREADY_EXISTS 183
#endif

''----------------------------------------------------------------------------
function WinMain( byval hInstance as HINSTANCE, _
                  byval hPrevInstance as HINSTANCE, _
                  byval lpCmdLine as zstring ptr, _
                  byval nCmdShow as integer ) as integer

	'' single instance: a second copy would fight over the hotkey, the tray
	'' icon and the history file
	dim as HANDLE mtx = CreateMutexW( NULL, FALSE, _
	                                  U8( "FBClipboardManager.SingleInstance" ) )
	if ( mtx <> NULL ) and ( GetLastError() = ERROR_ALREADY_EXISTS ) then
		'' A copy is already running: ask it to show its popup and leave.
		if AppActivateExisting() = FALSE then
			MessageBoxW( NULL, _
			             U8( "Tar Pano Yöneticisi zaten çalışıyor." & chr( 13 ) & chr( 10 ) & _
			                 "Sistem tepsisindeki simgeyi kullanın." ), _
			             U8( "Bilgi" ), MB_OK or MB_ICONINFORMATION )
		end if
		return 0
	end if

	'' themed standard controls (comctl32 v6 via res/app.manifest)
	dim as INITCOMMONCONTROLSEX icc
	icc.dwSize = len( icc )
	icc.dwICC  = ICC_STANDARD_CLASSES
	InitCommonControlsEx( @icc )

	if AppInit( hInstance ) = FALSE then return 1

	dim as integer code = AppRun()

	AppShutdown()

	'' the mutex handle is kept until the process exits on purpose
	return code
end function

''----------------------------------------------------------------------------
end WinMain( GetModuleHandle( NULL ), NULL, Command, SW_SHOWDEFAULT )
