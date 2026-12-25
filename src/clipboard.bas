''
'' clipboard.bas -- clipboard text helpers (see clipboard.bi).
''
#include once "clipboard.bi"

'' Another process may hold the clipboard for a moment; retry briefly instead
'' of failing instantly.
private function OpenClipRetry() as boolean
	for attempt as integer = 0 to 9
		if OpenClipboard( NULL ) <> 0 then return TRUE
		Sleep 20
	next attempt
	return FALSE
end function

''----------------------------------------------------------------------------
function ClipHasText() as boolean
	if IsClipboardFormatAvailable( CF_UNICODETEXT ) <> 0 then return TRUE
	if IsClipboardFormatAvailable( CF_TEXT ) <> 0 then return TRUE
	return FALSE
end function

''----------------------------------------------------------------------------
function ClipGetText( byref dstText as string ) as boolean
	dstText = ""

	if OpenClipRetry() = FALSE then return FALSE

	'' preferred: native Unicode text
	dim as HANDLE h = GetClipboardData( CF_UNICODETEXT )
	if h <> NULL then
		dim as wstring ptr p = cast( wstring ptr, GlobalLock( h ) )
		if p <> NULL then
			dstText = W2U8( p )
			GlobalUnlock( h )
		end if
	end if

	'' fallback: legacy ANSI text (system code page)
	if ( len( dstText ) = 0 ) and ( IsClipboardFormatAvailable( CF_TEXT ) <> 0 ) then
		h = GetClipboardData( CF_TEXT )
		if h <> NULL then
			dim as zstring ptr z = cast( zstring ptr, GlobalLock( h ) )
			if z <> NULL then
				dim as integer nn = lstrlenA( z )
				if nn > 0 then
					dim as integer need = MultiByteToWideChar( CP_ACP, 0, z, nn, NULL, 0 )
					if need > 0 then
						dim as wstring * 8192 w
						if need > WSTR_CAP( w ) - 1 then need = WSTR_CAP( w ) - 1
						MultiByteToWideChar( CP_ACP, 0, z, nn, @w, need )
						w[need] = 0
						dstText = W2U8( @w )
					end if
				end if
				GlobalUnlock( h )
			end if
		end if
	end if

	CloseClipboard()
	return ( len( dstText ) > 0 )
end function

''----------------------------------------------------------------------------
function ClipSetText( byref text as const string ) as boolean
	dim as integer n = len( text )
	if n <= 0 then return FALSE

	'' UTF-8 -> UTF-16 (length in wide characters, terminator excluded)
	dim as integer need = MultiByteToWideChar( CP_UTF8, 0, _
	                                           cast( LPCSTR, strptr( text ) ), n, _
	                                           NULL, 0 )
	if need <= 0 then return FALSE

	dim as integer nbytes = ( need + 1 ) * 2
	dim as HGLOBAL g = GlobalAlloc( GMEM_MOVEABLE, nbytes )
	if g = NULL then return FALSE

	dim as wstring ptr p = cast( wstring ptr, GlobalLock( g ) )
	if p = NULL then
		GlobalFree( g )
		return FALSE
	end if

	MultiByteToWideChar( CP_UTF8, 0, cast( LPCSTR, strptr( text ) ), n, p, need )
	p[need] = 0
	GlobalUnlock( g )

	if OpenClipRetry() = FALSE then
		GlobalFree( g )
		return FALSE
	end if

	EmptyClipboard()
	if SetClipboardData( CF_UNICODETEXT, g ) = NULL then
		'' ownership was NOT transferred -> we must free the block ourselves
		CloseClipboard()
		GlobalFree( g )
		return FALSE
	end if

	'' on success the system owns the block; do not free it
	CloseClipboard()
	return TRUE
end function
