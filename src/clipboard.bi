''
'' clipboard.bi -- small, robust clipboard text helpers (CF_UNICODETEXT).
''
#ifndef __CLIPBOARD_BI__
#define __CLIPBOARD_BI__

#include once "fbwin32.bi"

'' Read the clipboard text into "dstText" (UTF-8).  Returns TRUE only when the
'' clipboard really contained text.  Handles the CF_TEXT (ANSI) fallback.
declare function ClipGetText( byref dstText as string ) as boolean

'' Put "text" (UTF-8) on the clipboard as CF_UNICODETEXT.
declare function ClipSetText( byref text as const string ) as boolean

'' TRUE when the clipboard currently offers a text format.
declare function ClipHasText() as boolean

#endif '' __CLIPBOARD_BI__
