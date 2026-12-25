''
'' fbwin32.bi -- Shared, dependency-free Win32 helpers used by every module.
''
'' Include this header BEFORE any other Windows/CRT header so that the Unicode
'' (W) API aliases are selected (UNICODE / _UNICODE).
''
#ifndef __FBWIN32_BI__
#define __FBWIN32_BI__

#ifndef UNICODE
	#define UNICODE
#endif
#ifndef _UNICODE
	#define _UNICODE
#endif

'' Ask the bindings for the modern Windows API surface.  Without this, the
'' declarations guarded by "_WIN32_WINNT >= ..." (AddClipboardFormatListener,
'' MOD_NOREPEAT, ...) are hidden.
#ifndef _WIN32_WINNT
	#define _WIN32_WINNT &h0601
#endif
#ifndef WINVER
	#define WINVER &h0601
#endif

#include once "windows.bi"
#include once "win/windowsx.bi"

'' ---------------------------------------------------------------------------
''  Constants missing from the FreeBASIC 1.10 Win32 bindings
'' ---------------------------------------------------------------------------
#ifndef WM_DPICHANGED
	#define WM_DPICHANGED &h02E0
#endif
#ifndef WM_HOTKEY
	#define WM_HOTKEY &h0312
#endif

'' ---------------------------------------------------------------------------
''  UTF-8 <-> UTF-16 conversion
'' ---------------------------------------------------------------------------
''  FreeBASIC does not decode UTF-8 source text: a literal keeps its raw bytes.
''  All user visible text is therefore kept in UTF-8 (FreeBASIC's native
''  "String") and converted at the Win32 boundary.
''
const U8_SLOT_LEN as integer = 1024
const U8_SLOTS    as integer = 8

'' Capacity of a fixed-length WString buffer, in wide characters.
'' NOTE: Len() on a WString*N returns the *current* (0-terminated) length, not
''       the declared capacity -- use this macro for buffer sizes instead.
#define WSTR_CAP( buf ) ( sizeof( buf ) \ 2 )

'' Convert UTF-8 -> UTF-16 into a caller supplied buffer.
'' Returns the number of wide characters written, terminator excluded.
declare function U8ToW( byval dst as wstring ptr, _
                       byval dstChars as integer, _
                       byref src as const string ) as integer

'' Convert a UTF-8 string and return a pointer to a static wide buffer
'' (rotating ring of U8_SLOTS buffers -> leak free, no allocation).
declare function U8( byref src as const string ) as wstring ptr

'' Convert a NUL terminated UTF-16 string to UTF-8.
declare function W2U8( byval src as wstring ptr ) as string

'' Read an environment variable as UTF-8 (Unicode safe).
declare function GetEnvU8( byref varName as const string ) as string

'' Replace every occurrence of "find" with "repl" in "s" (byte based).
declare function StrReplaceAll( byref s as const string, _
                               byref find as const string, _
                               byref repl as const string ) as string

'' ---------------------------------------------------------------------------
''  Diagnostics
'' ---------------------------------------------------------------------------
'' Show an unrecoverable start-up error (UTF-8 context + GetLastError) and
'' terminate the process.
declare sub FatalError( byval hWnd as HWND, byref utf8Context as const string )

#endif '' __FBWIN32_BI__
