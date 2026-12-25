''
'' fbwin32.bas -- Implementation of the shared helpers (see fbwin32.bi).
''
#include once "fbwin32.bi"

''----------------------------------------------------------------------------
'' UTF-8 -> UTF-16 into "dst" (a buffer of "dstChars" wide chars).
''----------------------------------------------------------------------------
function U8ToW( byval dst as wstring ptr, _
                byval dstChars as integer, _
                byref src as const string ) as integer

	if ( dst = NULL ) or ( dstChars <= 0 ) then return 0

	dst[0] = 0

	dim as integer n = len( src )
	if n <= 0 then return 0

	dim as integer got = MultiByteToWideChar( CP_UTF8, 0, _
	                                          cast( LPCSTR, strptr( src ) ), n, _
	                                          dst, dstChars - 1 )
	if got <= 0 then
		dst[0] = 0
		return 0
	end if

	dst[got] = 0
	return got
end function

''----------------------------------------------------------------------------
'' UTF-8 literal/string -> pointer into a static wide buffer ring.
''----------------------------------------------------------------------------
function U8( byref src as const string ) as wstring ptr
	static as wstring * U8_SLOT_LEN pool( 0 to U8_SLOTS - 1 )
	static as integer slot = 0

	dim as wstring ptr p = cast( wstring ptr, @pool( slot ) )
	slot = ( slot + 1 ) mod U8_SLOTS

	U8ToW( p, U8_SLOT_LEN, src )
	return p
end function

''----------------------------------------------------------------------------
'' UTF-16 (NUL terminated) -> UTF-8.
''----------------------------------------------------------------------------
function W2U8( byval src as wstring ptr ) as string
	if src = NULL then return ""

	dim as integer n = lstrlenW( src )
	if n <= 0 then return ""

	dim as integer need = WideCharToMultiByte( CP_UTF8, 0, src, n, _
	                                           NULL, 0, NULL, NULL )
	if need <= 0 then return ""

	dim as string s = space( need )
	WideCharToMultiByte( CP_UTF8, 0, src, n, strptr( s ), need, NULL, NULL )
	return s
end function

''----------------------------------------------------------------------------
'' Environment variable -> UTF-8.
''----------------------------------------------------------------------------
function GetEnvU8( byref varName as const string ) as string
	dim as wstring * 64 wname
	U8ToW( @wname, WSTR_CAP( wname ), varName )

	dim as wstring * 1024 wval
	if GetEnvironmentVariableW( @wname, @wval, WSTR_CAP( wval ) ) = 0 then return ""

	return W2U8( @wval )
end function

''----------------------------------------------------------------------------
'' Byte based "replace all" (FreeBASIC 1.10 has no built-in Replace()).
''----------------------------------------------------------------------------
function StrReplaceAll( byref s as const string, _
                        byref find as const string, _
                        byref repl as const string ) as string
	dim as integer fl = len( find )
	if fl = 0 then return s

	dim as string acc = ""
	dim as integer i = 1
	dim as integer n = len( s )

	do while i <= n
		if mid( s, i, fl ) = find then
			acc &= repl
			i += fl
		else
			acc &= mid( s, i, 1 )
			i += 1
		end if
	loop

	return acc
end function

''----------------------------------------------------------------------------
'' Unrecoverable error: message box + GetLastError, then exit.
''----------------------------------------------------------------------------
sub FatalError( byval hWnd as HWND, byref utf8Context as const string )
	dim as string text = utf8Context & chr(13) & chr(10) & _
	                     "GetLastError = " & GetLastError()
	MessageBoxW( hWnd, U8( text ), U8( "Kritik hata" ), MB_OK or MB_ICONERROR )
	ExitProcess( 1 )
end sub
