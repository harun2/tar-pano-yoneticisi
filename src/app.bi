''
'' app.bi -- public interface of the application module.
''
#ifndef __APP_BI__
#define __APP_BI__

#include once "fbwin32.bi"

'' Create the (hidden) popup window, the tray icon, the global hotkey and the
'' clipboard listener, then load the saved history.
'' Returns FALSE on a fatal start-up failure (a message box was shown).
declare function AppInit( byval hInstance as HINSTANCE ) as boolean

'' Run the message loop until the application quits.  Returns the exit code.
declare function AppRun() as integer

'' Save the history and release the window class.  Call after AppRun().
declare sub AppShutdown()

'' Name of the hotkey that could actually be registered ("Win+V" or
'' "Ctrl+Alt+V"), or "" when none could be registered.
declare function AppHotkeyName() as string

'' Ask a running instance to show its popup (used by a second instance).
'' Returns FALSE when no running instance was found.
declare function AppActivateExisting() as boolean

#endif '' __APP_BI__
