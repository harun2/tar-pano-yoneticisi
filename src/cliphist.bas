''
'' cliphist.bas -- clipboard history model + persistence (see cliphist.bi).
''
'' File format (little endian, binary):
''   uinteger  magic   &h314D4243 ("CBM1")
''   uinteger  count
''   count x { uinteger byteLen ; byteLen x BYTE (UTF-8) }
''
#include once "cliphist.bi"

const HIST_MAGIC as uinteger = &h314D4243   '' "CBM1"

dim shared as string  g_items( 0 to HIST_MAX - 1 )
dim shared as integer g_count = 0

''----------------------------------------------------------------------------
sub HistInit()
	HistClear()
end sub

''----------------------------------------------------------------------------
function HistCount() as integer
	return g_count
end function

''----------------------------------------------------------------------------
function HistGet( byval index as integer ) as string
	if ( index < 0 ) or ( index >= g_count ) then return ""
	return g_items( index )
end function

''----------------------------------------------------------------------------
'' Blank text (only whitespace) is not worth storing.
private function IsBlank( byref s as const string ) as boolean
	return ( len( Trim( s ) ) = 0 )
end function

''----------------------------------------------------------------------------
function HistAdd( byref text as const string ) as boolean
	if ( IsBlank( text ) ) or ( len( text ) > HIST_MAX_BYTES ) then return FALSE

	dim as string t = text

	'' already the newest entry -> nothing to do
	if ( g_count > 0 ) and ( g_items( 0 ) = t ) then return FALSE

	'' drop an identical older entry (it will be re-inserted on top)
	dim as integer i = 0
	do while i < g_count
		if g_items( i ) = t then
			HistRemove( i )
		else
			i += 1
		end if
	loop

	'' shift everything one slot down, then put the new text on top
	dim as integer last = g_count - 1
	if last > HIST_MAX - 2 then last = HIST_MAX - 2
	if last >= 0 then
		for j as integer = last to 0 step -1
			g_items( j + 1 ) = g_items( j )
		next j
	end if
	g_items( 0 ) = t

	if g_count < HIST_MAX then g_count += 1
	return TRUE
end function

''----------------------------------------------------------------------------
sub HistRemove( byval index as integer )
	if ( index < 0 ) or ( index >= g_count ) then exit sub

	for i as integer = index to g_count - 2
		g_items( i ) = g_items( i + 1 )
	next i

	g_count -= 1
	g_items( g_count ) = ""
end sub

''----------------------------------------------------------------------------
sub HistClear()
	for i as integer = 0 to HIST_MAX - 1
		g_items( i ) = ""
	next i
	g_count = 0
end sub

''----------------------------------------------------------------------------
function HistStoragePath() as string
	dim as string baseDir = GetEnvU8( "LOCALAPPDATA" )
	if len( baseDir ) = 0 then baseDir = GetEnvU8( "TEMP" )
	if len( baseDir ) = 0 then baseDir = "."

	dim as string storeDir = baseDir & "\TarPanoYoneticisi"

	dim as wstring * 512 wdir
	U8ToW( @wdir, WSTR_CAP( wdir ), storeDir )
	CreateDirectoryW( @wdir, NULL )        '' ok if it already exists

	return storeDir & "\history.dat"
end function

''----------------------------------------------------------------------------
function HistSave( byref filePath as const string ) as boolean
	dim as integer f = FreeFile
	dim as integer rc = Open( filePath For Binary As #f )
	if rc <> 0 then return FALSE

	dim as uinteger magic = HIST_MAGIC
	dim as uinteger n     = g_count
	Put #f, , magic
	Put #f, , n

	for i as integer = 0 to g_count - 1
		dim as uinteger l = len( g_items( i ) )
		Put #f, , l
		if l > 0 then Put #f, , g_items( i )
	next i

	Close #f
	return TRUE
end function

''----------------------------------------------------------------------------
function HistLoad( byref filePath as const string ) as boolean
	HistClear()

	dim as integer f = FreeFile
	dim as integer rc = Open( filePath For Binary As #f )
	if rc <> 0 then return FALSE

	'' an empty / missing file simply means "nothing stored yet"
	if Lof( f ) = 0 then
		Close #f
		return FALSE
	end if

	dim as uinteger magic = 0, n = 0
	if Eof( f ) then
		Close #f
		return FALSE
	end if
	Get #f, , magic
	if magic <> HIST_MAGIC then
		Close #f
		return FALSE
	end if

	Get #f, , n
	if n > HIST_MAX then n = HIST_MAX

	for i as integer = 0 to cast( integer, n ) - 1
		if Eof( f ) then exit for

		dim as uinteger l = 0
		Get #f, , l
		if l > HIST_MAX_BYTES then exit for

		dim as string s = ""
		if l > 0 then
			s = space( l )
			Get #f, , s
		end if
		'' bypass de-duplication: keep the stored order
		g_items( g_count ) = s
		g_count += 1
	next i

	Close #f
	return TRUE
end function
