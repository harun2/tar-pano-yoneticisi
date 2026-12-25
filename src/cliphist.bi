''
'' cliphist.bi -- clipboard history model (newest first) + persistence.
''
'' Entries are stored as UTF-8 strings (FreeBASIC's native String type).
''
#ifndef __CLIPHIST_BI__
#define __CLIPHIST_BI__

#include once "fbwin32.bi"

'' Maximum number of entries kept in memory / on disk.
const HIST_MAX as integer = 50

'' Longest single entry accepted (UTF-8 bytes). Longer text is ignored.
const HIST_MAX_BYTES as integer = 32768

'' Forget everything currently held in memory.
declare sub HistInit()

'' Number of entries (0..HIST_MAX).
declare function HistCount() as integer

'' Copy of entry "index" (0 = newest). Empty string if out of range.
declare function HistGet( byval index as integer ) as string

'' Add "text" as the newest entry.  Returns TRUE if the history changed:
''   * empty / blank text is ignored,
''   * text equal to the newest entry is ignored (de-duplication),
''   * an identical older entry is moved to the top.
declare function HistAdd( byref text as const string ) as boolean

'' Remove entry "index".
declare sub HistRemove( byval index as integer )

'' Forget all entries.
declare sub HistClear()

'' Full path of the history file (creates its directory when needed).
declare function HistStoragePath() as string

'' Persist / restore the history.  Both return FALSE on I/O failure.
declare function HistSave( byref filePath as const string ) as boolean
declare function HistLoad( byref filePath as const string ) as boolean

#endif '' __CLIPHIST_BI__
