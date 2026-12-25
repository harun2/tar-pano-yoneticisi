''
'' app.bas -- Clipboard Manager application module.
''
'' Responsibilities:
''   * a hidden popup window that owns the tray icon, the global hotkey and the
''     clipboard listener,
''   * the popup UI (history list + buttons),
''   * capturing clipboard text into the history and putting it back.
''
#include once "app.bi"
#include once "app_ids.bi"
#include once "cliphist.bi"
#include once "clipboard.bi"
#include once "tray.bi"
#include once "win/commdlg.bi"

'' tray callback message (mouse activity) -- must be a compile time constant
#define WM_TRAYNOTIFY   (WM_APP + 1)
#define HOTKEY_ID       1

'' Timers.  The clipboard notification can arrive while the writer still holds
'' the clipboard open (right after it emptied it), so the actual read is done a
'' few milliseconds later -- at which point the content is final.  A slow poll
'' additionally recovers from notifications the shell may have dropped.
#define TIMER_CAPTURE   1
#define TIMER_POLL      2
const CAPTURE_DELAY_MS as integer = 40
const POLL_PERIOD_MS   as integer = 700
const CAPTURE_MAX_RETRY as integer = 4

'' window class name and the single-instance "show popup" IPC message
#define APP_WINDOW_CLASS  "FBClipboardManagerWnd"
#define APP_SHOW_MSG_NAME "FBClipboardManager.ShowPopup"

'' popup client area
const UI_W as integer = 560
const UI_H as integer = 416

'' ---------------------------------------------------------------------------
''  module state
'' ---------------------------------------------------------------------------
dim shared as wstring * 64  g_className
dim shared as HINSTANCE     g_hInst     = NULL
dim shared as HWND          g_hWnd      = NULL
dim shared as HICON         g_hIcon     = NULL
dim shared as HFONT         g_uiFont    = NULL

dim shared as HWND          g_hHead     = NULL
dim shared as HWND          g_hList     = NULL
dim shared as HWND          g_hStatus   = NULL
dim shared as HWND          g_hBtnCopy  = NULL
dim shared as HWND          g_hBtnDel   = NULL
dim shared as HWND          g_hBtnClear = NULL
dim shared as HWND          g_hBtnSave  = NULL
dim shared as HWND          g_hBtnHide  = NULL
dim shared as HWND          g_hBtnLang  = NULL

dim shared as integer       g_lang           = 0     '' 0 = TR, 1 = EN
dim shared as string        g_hotkey
dim shared as uinteger      g_taskbarCreated = 0
dim shared as uinteger      g_showMsg        = 0
dim shared as uinteger      g_lastSeq        = 0     '' last captured clipboard sequence
dim shared as integer       g_seqRetry       = 0

#define REG_LANG_SUBKEY "Software\TarPanoYoneticisi"
#define REG_LANG_VALUE  "Language"

'' ---------------------------------------------------------------------------
''  localization (TR / EN)
'' ---------------------------------------------------------------------------
private function Tr( byref trText as const string, byref enText as const string ) as string
	if g_lang = 1 then return enText
	return trText
end function

private sub LoadLanguage()
	dim as HKEY hKey = NULL
	if RegOpenKeyExW( HKEY_CURRENT_USER, U8( REG_LANG_SUBKEY ), 0, KEY_READ, @hKey ) <> 0 then
		g_lang = 0
		exit sub
	end if

	dim as wstring * 32 buf
	dim as DWORD cbData = sizeof( buf )
	dim as DWORD dwType = 0
	if RegQueryValueExW( hKey, U8( REG_LANG_VALUE ), NULL, @dwType, cast( any ptr, @buf ), @cbData ) = 0 then
		if dwType = REG_SZ then
			dim as string v = LCase( Trim( W2U8( @buf ) ) )
			if v = "en" then
				g_lang = 1
			else
				g_lang = 0
			end if
		end if
	end if

	RegCloseKey( hKey )
end sub

private sub SaveLanguage()
	dim as HKEY hKey = NULL
	dim as DWORD disp = 0
	if RegCreateKeyExW( HKEY_CURRENT_USER, U8( REG_LANG_SUBKEY ), 0, NULL, _
	                    REG_OPTION_NON_VOLATILE, KEY_WRITE, NULL, @hKey, @disp ) <> 0 then
		exit sub
	end if

	dim as wstring * 8 wval
	dim as integer chars = U8ToW( @wval, WSTR_CAP( wval ), Tr( "tr", "en" ) )
	dim as DWORD cbData = cast( DWORD, ( chars + 1 ) * 2 )
	RegSetValueExW( hKey, U8( REG_LANG_VALUE ), 0, REG_SZ, cast( const any ptr, @wval ), cbData )
	RegCloseKey( hKey )
end sub

'' ---------------------------------------------------------------------------
''  UI text (UTF-8 source literals, converted on the fly by U8())
'' ---------------------------------------------------------------------------
private function AppTitle() as string
	return Tr( "Tar Pano Yöneticisi", "Tar Clipboard Manager" )
end function

private function HeadText() as string
	return Tr( "Kopyaladığınız metinler otomatik olarak burada toplanır. " & _
	           "Kullanmak için seçip Enter'a basın.", _
	           "Copied texts are collected here automatically. " & _
	           "Select an item and press Enter to use it." )
end function

'' ---------------------------------------------------------------------------
''  small helpers
'' ---------------------------------------------------------------------------
'' Truncate a UTF-8 string to at most maxBytes bytes without splitting a
'' multi-byte character.
private function Utf8Truncate( byref s as const string, byval maxBytes as integer ) as string
	if len( s ) <= maxBytes then return s

	dim as integer n = maxBytes
	do while n > 0
		dim as ubyte c = s[ n - 1 ]
		if ( c and &hC0 ) = &h80 then
			n -= 1
		else
			exit do
		end if
	loop

	if n > 0 then
		dim as ubyte c = s[ n - 1 ]
		dim as integer seqLen = 1
		if ( c and &hE0 ) = &hC0 then seqLen = 2
		if ( c and &hF0 ) = &hE0 then seqLen = 3
		if ( c and &hF8 ) = &hF0 then seqLen = 4
		if ( n - 1 + seqLen ) > maxBytes then n -= 1
	end if

	if n <= 0 then return "..."
	return Left( s, n ) & "..."
end function

'' One line, shortened preview of an entry (for the list box).
private function PreviewLine( byref s as const string ) as string
	dim as string t = StrReplaceAll( s, chr( 13 ), " " )
	t = StrReplaceAll( t, chr( 10 ), " " )
	t = StrReplaceAll( t, chr( 9 ), " " )
	t = Trim( t )
	return Utf8Truncate( t, 160 )
end function

'' Reliable way to bring a window to the foreground (works around the
'' foreground lock for tray/hotkey activation).
private sub ForceForeground( byval hWnd as HWND )
	dim as DWORD fgThread = 0
	dim as DWORD ourThread = GetCurrentThreadId()
	dim as HWND  fg = GetForegroundWindow()

	if fg <> NULL then fgThread = GetWindowThreadProcessId( fg, NULL )
	if ( fgThread <> 0 ) and ( fgThread <> ourThread ) then
		AttachThreadInput( fgThread, ourThread, TRUE )
	end if

	SetForegroundWindow( hWnd )
	BringWindowToTop( hWnd )

	if ( fgThread <> 0 ) and ( fgThread <> ourThread ) then
		AttachThreadInput( fgThread, ourThread, FALSE )
	end if
end sub

'' Give every child control the shell UI font.
private sub ApplyUiFont( byval hWnd as HWND )
	if g_uiFont = NULL then
		dim as NONCLIENTMETRICSW ncm
		ncm.cbSize = len( ncm )
		if SystemParametersInfoW( SPI_GETNONCLIENTMETRICS, len( ncm ), @ncm, 0 ) <> 0 then
			g_uiFont = CreateFontIndirectW( @ncm.lfMessageFont )
		end if
	end if
	if g_uiFont = NULL then exit sub

	dim as HWND h = GetWindow( hWnd, GW_CHILD )
	do while h <> NULL
		SendMessageW( h, WM_SETFONT, cast( WPARAM, g_uiFont ), cast( LPARAM, 1 ) )
		h = GetWindow( h, GW_HWNDNEXT )
	loop
end sub

'' ---------------------------------------------------------------------------
''  status / title
'' ---------------------------------------------------------------------------
private sub UpdateStatus()
	dim as string hk = g_hotkey
	if len( hk ) = 0 then hk = Tr( "(kısayol yok)", "(no hotkey)" )

	dim as string title = AppTitle() & "  -  " & hk & "  -  " & HistCount() & Tr( " kayıt", " items" )
	SetWindowTextW( g_hWnd, U8( title ) )

	dim as string st = Tr( "Kısayol: ", "Hotkey: " ) & hk & _
	                   Tr( "   |   Enter = kopyala   |   Esc = gizle", _
	                       "   |   Enter = copy   |   Esc = hide" )
	SetWindowTextW( g_hStatus, U8( st ) )

	TraySetTip( g_hWnd, title )
end sub

private sub ApplyLanguageToUi()
	if g_hHead <> NULL then SetWindowTextW( g_hHead, U8( HeadText() ) )
	if g_hBtnCopy <> NULL then SetWindowTextW( g_hBtnCopy, U8( Tr( "Kopyala", "Copy" ) ) )
	if g_hBtnDel <> NULL then SetWindowTextW( g_hBtnDel, U8( Tr( "Sil", "Delete" ) ) )
	if g_hBtnSave <> NULL then SetWindowTextW( g_hBtnSave, U8( Tr( "Kaydet...", "Save..." ) ) )
	if g_hBtnClear <> NULL then SetWindowTextW( g_hBtnClear, U8( Tr( "Temizle", "Clear" ) ) )
	if g_hBtnHide <> NULL then SetWindowTextW( g_hBtnHide, U8( Tr( "Gizle", "Hide" ) ) )
	if g_hBtnLang <> NULL then SetWindowTextW( g_hBtnLang, U8( Tr( "EN", "TR" ) ) )
	UpdateStatus()
end sub

private sub SetLanguage( byval newLang as integer )
	if newLang = 1 then
		g_lang = 1
	else
		g_lang = 0
	end if
	SaveLanguage()
	ApplyLanguageToUi()
end sub

'' ---------------------------------------------------------------------------
''  history list box
'' ---------------------------------------------------------------------------
private function SelectedIndex() as integer
	return cast( integer, SendMessageW( g_hList, LB_GETCURSEL, 0, 0 ) )
end function

'' Rebuild the list box from the history.  The previous selection is kept
'' (matched by content, because a new entry shifts all indices).
private sub PopulateList()
	dim as integer sel = SelectedIndex()
	dim as string selText = ""
	if ( sel >= 0 ) and ( sel < HistCount() ) then selText = HistGet( sel )

	SendMessageW( g_hList, LB_RESETCONTENT, 0, 0 )

	for i as integer = 0 to HistCount() - 1
		dim as string disp = PreviewLine( HistGet( i ) )
		SendMessageW( g_hList, LB_ADDSTRING, 0, cast( LPARAM, U8( disp ) ) )
	next i

	dim as integer newSel = -1
	if len( selText ) > 0 then
		for i as integer = 0 to HistCount() - 1
			if HistGet( i ) = selText then
				newSel = i
				exit for
			end if
		next i
	end if
	if ( newSel < 0 ) and ( HistCount() > 0 ) then newSel = 0
	if newSel >= 0 then
		SendMessageW( g_hList, LB_SETCURSEL, cast( WPARAM, newSel ), 0 )
	end if
end sub

'' ---------------------------------------------------------------------------
''  actions
'' ---------------------------------------------------------------------------
private sub HidePopup()
	ShowWindow( g_hWnd, SW_HIDE )
end sub

private sub ShowPopup()
	PopulateList()
	UpdateStatus()

	'' place the popup next to the mouse cursor, inside the work area
	dim as POINT pt
	GetCursorPos( @pt )

	dim as RECT wa = type<RECT>( 0, 0, 800, 600 )
	dim as HMONITOR mon = MonitorFromPoint( type<POINT>( pt.x, pt.y ), MONITOR_DEFAULTTONEAREST )
	dim as MONITORINFO mi
	mi.cbSize = len( mi )
	if GetMonitorInfoW( mon, @mi ) <> 0 then wa = mi.rcWork

	dim as RECT wr
	GetWindowRect( g_hWnd, @wr )
	dim as integer w = wr.right - wr.left
	dim as integer h = wr.bottom - wr.top

	dim as integer xx = pt.x - w \ 2
	dim as integer yy = pt.y - h - 12
	if xx < wa.left then xx = wa.left
	if yy < wa.top  then yy = wa.top
	if xx + w > wa.right  then xx = wa.right - w
	if yy + h > wa.bottom then yy = wa.bottom - h

	SetWindowPos( g_hWnd, NULL, xx, yy, 0, 0, SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE )

	ShowWindow( g_hWnd, SW_SHOW )
	if GetForegroundWindow() <> g_hWnd then ForceForeground( g_hWnd )
	SetFocus( g_hList )

	if SendMessageW( g_hList, LB_GETCOUNT, 0, 0 ) > 0 then
		SendMessageW( g_hList, LB_SETCURSEL, 0, 0 )
	end if
end sub

'' Quick copy: selected entry -> clipboard, then hide the popup.
private sub CopySelected()
	dim as integer idx = SelectedIndex()
	if idx < 0 then exit sub

	dim as string t = HistGet( idx )
	if len( t ) = 0 then exit sub

	if ClipSetText( t ) = FALSE then
		MessageBoxW( g_hWnd, _
		             U8( Tr( "Metin panoya yazılamadı." & chr( 13 ) & chr( 10 ) & _
		                     "Başka bir uygulama panoyu kilitliyor olabilir; tekrar deneyin.", _
		                     "Could not write text to the clipboard." & chr( 13 ) & chr( 10 ) & _
		                     "Another app may be locking the clipboard; please try again." ) ), _
		             U8( Tr( "Pano hatası", "Clipboard error" ) ), MB_OK or MB_ICONWARNING )
		exit sub
	end if

	HistAdd( t )                          '' move the used entry to the top
	HistSave( HistStoragePath() )
	HidePopup()
end sub

private sub DeleteSelected()
	dim as integer idx = SelectedIndex()
	if idx < 0 then exit sub

	HistRemove( idx )
	HistSave( HistStoragePath() )
	PopulateList()

	if HistCount() > 0 then
		dim as integer sel = idx
		if sel >= HistCount() then sel = HistCount() - 1
		SendMessageW( g_hList, LB_SETCURSEL, cast( WPARAM, sel ), 0 )
	end if
	UpdateStatus()
end sub

private sub ClearAll()
	if HistCount() = 0 then exit sub

	if MessageBoxW( g_hWnd, U8( Tr( "Tüm pano geçmişi silinsin mi?", "Clear all clipboard history?" ) ), _
	                U8( Tr( "Onay", "Confirm" ) ), MB_YESNO or MB_ICONQUESTION or MB_DEFBUTTON2 ) <> IDYES then
		exit sub
	end if

	HistClear()
	HistSave( HistStoragePath() )
	PopulateList()
	UpdateStatus()
end sub

'' Save the selected entry to a .txt file.
private sub SaveSelected()
	dim as integer idx = SelectedIndex()
	if idx < 0 then exit sub

	dim as string t = HistGet( idx )
	if len( t ) = 0 then exit sub

	dim as wstring * 512 wfile
	dim as wstring * 260 wname
	dim as OPENFILENAMEW ofn

	U8ToW( @wname, WSTR_CAP( wname ), "clipboard.txt" )
	lstrcpynW( @wfile, @wname, WSTR_CAP( wfile ) )

	clear( ofn, 0, len( ofn ) )
	ofn.lStructSize = len( ofn )
	ofn.hwndOwner   = g_hWnd
	ofn.lpstrFilter = U8( Tr( "Metin dosyası (*.txt)" & chr( 0 ) & "*.txt" & chr( 0 ) & _
	                          "Tüm dosyalar (*.*)" & chr( 0 ) & "*.*" & chr( 0 ) & chr( 0 ), _
	                          "Text file (*.txt)" & chr( 0 ) & "*.txt" & chr( 0 ) & _
	                          "All files (*.*)" & chr( 0 ) & "*.*" & chr( 0 ) & chr( 0 ) ) )
	ofn.lpstrFile   = @wfile
	ofn.nMaxFile    = WSTR_CAP( wfile )
	ofn.lpstrDefExt = U8( "txt" )
	ofn.Flags       = OFN_OVERWRITEPROMPT or OFN_PATHMUSTEXIST

	if GetSaveFileNameW( @ofn ) = 0 then exit sub

	dim as string filePath = W2U8( @wfile )
	dim as integer f = FreeFile
	if Open( filePath For Output As #f ) <> 0 then
		MessageBoxW( g_hWnd, U8( Tr( "Dosya yazılamadı:", "Could not write file:" ) & chr( 13 ) & chr( 10 ) & filePath ), _
		             U8( Tr( "Hata", "Error" ) ), MB_OK or MB_ICONERROR )
		exit sub
	end if
	Print #f, t
	Close #f
end sub

'' Read the clipboard and append it to the history.
''
'' Uses the clipboard sequence number so that:
''   * a change is processed exactly once,
''   * an unreadable moment (writer still holds the clipboard) is retried a few
''     times instead of losing the entry,
''   * non-text content (image, files, ...) is skipped without spinning.
private sub CaptureClipboard()
	dim as uinteger seq = GetClipboardSequenceNumber()
	if seq = g_lastSeq then exit sub          '' nothing new

	dim as string t
	if ClipGetText( t ) = FALSE then
		g_seqRetry += 1
		if g_seqRetry >= CAPTURE_MAX_RETRY then
			g_lastSeq  = seq                  '' unreadable / non-text: move on
			g_seqRetry = 0
		else
			SetTimer( g_hWnd, TIMER_CAPTURE, CAPTURE_DELAY_MS, NULL )
		end if
		exit sub
	end if

	g_lastSeq  = seq
	g_seqRetry = 0

	if HistAdd( t ) = FALSE then exit sub

	HistSave( HistStoragePath() )
	if IsWindowVisible( g_hWnd ) <> 0 then PopulateList()
	UpdateStatus()
end sub

'' ---------------------------------------------------------------------------
''  tray context menu
'' ---------------------------------------------------------------------------
private sub ShowTrayMenu( byval hWnd as HWND )
	dim as HMENU m = CreatePopupMenu()
	if m = NULL then exit sub

	dim as HMENU mLang = CreatePopupMenu()
	if mLang <> NULL then
		dim as UINT fTr = MF_STRING or iif( g_lang = 0, MF_CHECKED, 0 )
		dim as UINT fEn = MF_STRING or iif( g_lang = 1, MF_CHECKED, 0 )
		AppendMenuW( mLang, fTr, IDM_LANG_TR, U8( "Türkçe" ) )
		AppendMenuW( mLang, fEn, IDM_LANG_EN, U8( "English" ) )
	end if

	AppendMenuW( m, MF_STRING,    IDM_SHOW,  U8( Tr( "Pano geçmişini aç", "Open clipboard history" ) ) )
	AppendMenuW( m, MF_SEPARATOR, 0,         NULL )
	if mLang <> NULL then
		AppendMenuW( m, MF_POPUP, cast( UINT_PTR, mLang ), U8( "Dil / Language" ) )
		AppendMenuW( m, MF_SEPARATOR, 0, NULL )
	end if
	AppendMenuW( m, MF_STRING,    IDM_CLEAR, U8( Tr( "Geçmişi temizle", "Clear history" ) ) )
	AppendMenuW( m, MF_STRING,    IDM_EXIT,  U8( Tr( "Çıkış", "Exit" ) ) )

	dim as POINT pt
	GetCursorPos( @pt )

	ForceForeground( hWnd )          '' required so the menu closes properly
	TrackPopupMenu( m, TPM_RIGHTBUTTON or TPM_BOTTOMALIGN, _
	                pt.x, pt.y, 0, hWnd, NULL )
	PostMessageW( hWnd, WM_NULL, 0, 0 )

	DestroyMenu( m )
end sub

'' ---------------------------------------------------------------------------
''  window procedure
'' ---------------------------------------------------------------------------
private function WndProc( byval hWnd as HWND, byval uMsg as UINT, _
                          byval wParam as WPARAM, byval lParam as LPARAM ) as LRESULT

	dim as integer id

	'' Explorer restarted -> the tray icon has to be re-added (runtime message,
	'' therefore compared with "if" instead of "select case")
	if ( g_taskbarCreated <> 0 ) and ( uMsg = g_taskbarCreated ) then
		if g_hIcon <> NULL then TrayAdd( hWnd, g_hIcon, AppTitle(), WM_TRAYNOTIFY )
		return 0
	end if

	'' a second instance asked us to open the popup (single instance IPC)
	if ( g_showMsg <> 0 ) and ( uMsg = g_showMsg ) then
		ShowPopup()
		return 0
	end if

	select case uMsg

	case WM_CREATE
		g_hHead = CreateWindowExW( 0, U8( "STATIC" ), U8( HeadText() ), _
		                           WS_CHILD or WS_VISIBLE or SS_LEFT, _
		                           12, 8, UI_W - 88, 42, hWnd, _
		                           cast( HMENU, IDC_HEAD ), g_hInst, NULL )

		g_hBtnLang = CreateWindowExW( 0, U8( "BUTTON" ), U8( Tr( "EN", "TR" ) ), _
		                              WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, _
		                              UI_W - 68, 10, 56, 26, hWnd, _
		                              cast( HMENU, IDC_BTN_LANG ), g_hInst, NULL )

		g_hList = CreateWindowExW( WS_EX_CLIENTEDGE, U8( "LISTBOX" ), NULL, _
		                           WS_CHILD or WS_VISIBLE or WS_VSCROLL or _
		                           WS_TABSTOP or LBS_NOTIFY or LBS_NOINTEGRALHEIGHT, _
		                           12, 54, UI_W - 24, UI_H - 154, hWnd, _
		                           cast( HMENU, IDC_LIST ), g_hInst, NULL )

		g_hBtnCopy  = CreateWindowExW( 0, U8( "BUTTON" ), U8( "Kopyala" ), _
		                               WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, _
		                               12, UI_H - 90, 104, 30, hWnd, _
		                               cast( HMENU, IDC_BTN_COPY ), g_hInst, NULL )
		g_hBtnDel   = CreateWindowExW( 0, U8( "BUTTON" ), U8( "Sil" ), _
		                               WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, _
		                               124, UI_H - 90, 104, 30, hWnd, _
		                               cast( HMENU, IDC_BTN_DEL ), g_hInst, NULL )
		g_hBtnSave  = CreateWindowExW( 0, U8( "BUTTON" ), U8( "Kaydet..." ), _
		                               WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, _
		                               236, UI_H - 90, 104, 30, hWnd, _
		                               cast( HMENU, IDC_BTN_SAVE ), g_hInst, NULL )
		g_hBtnClear = CreateWindowExW( 0, U8( "BUTTON" ), U8( "Temizle" ), _
		                               WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, _
		                               348, UI_H - 90, 104, 30, hWnd, _
		                               cast( HMENU, IDC_BTN_CLEAR ), g_hInst, NULL )
		g_hBtnHide  = CreateWindowExW( 0, U8( "BUTTON" ), U8( "Gizle" ), _
		                               WS_CHILD or WS_VISIBLE or WS_TABSTOP or BS_PUSHBUTTON, _
		                               460, UI_H - 90, 88, 30, hWnd, _
		                               cast( HMENU, IDC_BTN_HIDE ), g_hInst, NULL )

		g_hStatus = CreateWindowExW( 0, U8( "STATIC" ), NULL, _
		                             WS_CHILD or WS_VISIBLE or SS_LEFT, _
		                             12, UI_H - 48, UI_W - 24, 20, hWnd, _
		                             cast( HMENU, IDC_STATUS ), g_hInst, NULL )

		ApplyUiFont( hWnd )
		ApplyLanguageToUi()
		return 0

	case WM_COMMAND
		id = loWord( wParam )

		if id = IDC_LIST then
			if hiWord( wParam ) = LBN_DBLCLK then CopySelected()
			return 0
		end if

		select case id
		case IDOK
			CopySelected()
		case IDCANCEL
			HidePopup()
		case IDC_BTN_COPY
			CopySelected()
		case IDC_BTN_DEL
			DeleteSelected()
		case IDC_BTN_SAVE
			SaveSelected()
		case IDC_BTN_CLEAR, IDM_CLEAR
			ClearAll()
		case IDC_BTN_HIDE
			HidePopup()
		case IDC_BTN_LANG
			SetLanguage( iif( g_lang = 0, 1, 0 ) )
		case IDM_LANG_TR
			SetLanguage( 0 )
		case IDM_LANG_EN
			SetLanguage( 1 )
		case IDM_SHOW
			ShowPopup()
		case IDM_EXIT
			DestroyWindow( hWnd )
		end select
		return 0

	case WM_HOTKEY
		if wParam = HOTKEY_ID then ShowPopup()
		return 0

	case WM_CLIPBOARDUPDATE
		'' do not read immediately: wait a moment so the writer has finished
		SetTimer( hWnd, TIMER_CAPTURE, CAPTURE_DELAY_MS, NULL )
		return 0

	case WM_TIMER
		if wParam = TIMER_CAPTURE then
			KillTimer( hWnd, TIMER_CAPTURE )
			CaptureClipboard()
		elseif wParam = TIMER_POLL then
			CaptureClipboard()            '' safety net for dropped notifications
		end if
		return 0

	case WM_TRAYNOTIFY
		select case cast( integer, lParam )
		case WM_LBUTTONUP, WM_LBUTTONDBLCLK, NIN_SELECT
			ShowPopup()
		case WM_RBUTTONUP, WM_CONTEXTMENU
			ShowTrayMenu( hWnd )
		end select
		return 0

	case WM_CLOSE
		HidePopup()
		return 0

	case WM_QUERYENDSESSION
		'' windows is shutting down / logging off: make sure the newest state is
		'' on disk (in practice it already is - every change is saved at once)
		HistSave( HistStoragePath() )
		return TRUE

	case WM_ENDSESSION
		HistSave( HistStoragePath() )
		return 0

	case WM_DESTROY
		KillTimer( hWnd, TIMER_CAPTURE )
		KillTimer( hWnd, TIMER_POLL )
		RemoveClipboardFormatListener( hWnd )
		UnregisterHotKey( hWnd, HOTKEY_ID )
		TrayRemove( hWnd )
		if g_uiFont <> NULL then
			DeleteObject( g_uiFont )
			g_uiFont = NULL
		end if
		g_hWnd = NULL
		PostQuitMessage( 0 )
		return 0

	end select

	return DefWindowProcW( hWnd, uMsg, wParam, lParam )
end function

'' ---------------------------------------------------------------------------
''  public interface
'' ---------------------------------------------------------------------------
function AppInit( byval hInstance as HINSTANCE ) as boolean
	AppInit = FALSE
	g_hInst = hInstance
	LoadLanguage()

	U8ToW( @g_className, WSTR_CAP( g_className ), APP_WINDOW_CLASS )

	g_taskbarCreated = RegisterWindowMessageW( U8( "TaskbarCreated" ) )
	g_showMsg        = RegisterWindowMessageW( U8( APP_SHOW_MSG_NAME ) )

	dim as WNDCLASSEXW wc
	wc.cbSize        = len( wc )
	wc.style         = 0
	wc.lpfnWndProc   = @WndProc
	wc.cbClsExtra    = 0
	wc.cbWndExtra    = 0
	wc.hInstance     = hInstance
	wc.hIcon         = LoadIconW( hInstance, cast( LPCWSTR, IDI_APP ) )
	wc.hIconSm       = wc.hIcon
	wc.hCursor       = LoadCursorW( NULL, cast( LPCWSTR, IDC_ARROW ) )
	wc.hbrBackground = GetSysColorBrush( COLOR_BTNFACE )
	wc.lpszMenuName  = NULL
	wc.lpszClassName = @g_className

	if RegisterClassExW( @wc ) = 0 then
		FatalError( NULL, "RegisterClassExW() başarısız oldu" )
		return FALSE
	end if

	dim as DWORD style   = WS_OVERLAPPED or WS_CAPTION or WS_SYSMENU
	dim as DWORD exStyle = WS_EX_TOOLWINDOW or WS_EX_CONTROLPARENT

	dim as RECT rc = type<RECT>( 0, 0, UI_W, UI_H )
	AdjustWindowRectEx( @rc, style, FALSE, exStyle )
	dim as integer w = rc.right  - rc.left
	dim as integer h = rc.bottom - rc.top

	'' created WITHOUT WS_VISIBLE: the popup stays hidden until the hotkey/tray
	g_hWnd = CreateWindowExW( exStyle, @g_className, U8( AppTitle() ), style, _
	                          CW_USEDEFAULT, CW_USEDEFAULT, w, h, _
	                          NULL, NULL, hInstance, NULL )
	if g_hWnd = NULL then
		FatalError( NULL, "CreateWindowExW() başarısız oldu" )
		return FALSE
	end if

	g_hIcon = wc.hIcon
	if TrayAdd( g_hWnd, g_hIcon, AppTitle(), WM_TRAYNOTIFY ) = FALSE then
		MessageBoxW( NULL, U8( Tr( "Sistem tepsisi simgesi eklenemedi.", "Could not add system tray icon." ) ), _
		             U8( Tr( "Uyarı", "Warning" ) ), MB_OK or MB_ICONWARNING )
	end if

	AddClipboardFormatListener( g_hWnd )
	SetTimer( g_hWnd, TIMER_POLL, POLL_PERIOD_MS, NULL )

	'' global hotkey: prefer Win+V, fall back to Ctrl+Alt+V
	if RegisterHotKey( g_hWnd, HOTKEY_ID, MOD_WIN or MOD_NOREPEAT, asc( "V" ) ) <> 0 then
		g_hotkey = "Win+V"
	elseif RegisterHotKey( g_hWnd, HOTKEY_ID, MOD_CONTROL or MOD_ALT or MOD_NOREPEAT, asc( "V" ) ) <> 0 then
		g_hotkey = "Ctrl+Alt+V"
	else
		g_hotkey = ""
		MessageBoxW( NULL, _
		             U8( Tr( "Global kısayol kaydedilemedi." & chr( 13 ) & chr( 10 ) & _
		                     "Win+V ve Ctrl+Alt+V başka bir uygulama tarafından kullanılıyor." & chr( 13 ) & chr( 10 ) & _
		                     "Program yine de tepsi simgesinden kullanılabilir.", _
		                     "Could not register global hotkey." & chr( 13 ) & chr( 10 ) & _
		                     "Win+V and Ctrl+Alt+V are already in use by another app." & chr( 13 ) & chr( 10 ) & _
		                     "You can still open the app from the tray icon." ) ), _
		             U8( Tr( "Uyarı", "Warning" ) ), MB_OK or MB_ICONWARNING )
	end if

	HistInit()
	HistLoad( HistStoragePath() )

	'' only capture what changes from now on (the content that happens to be on
	'' the clipboard at start-up is not injected into the history)
	g_lastSeq = GetClipboardSequenceNumber()

	UpdateStatus()
	return TRUE
end function

function AppRun() as integer
	dim as MSG     msg
	dim as integer ret

	do
		ret = GetMessageW( @msg, NULL, 0, 0 )
		if ret = 0 then exit do          '' WM_QUIT
		if ret = -1 then return 1        '' message loop error

		'' IsDialogMessage gives the popup the standard Tab / Enter / Esc
		'' handling; it is only used while the popup is on screen so that it
		'' can never swallow WM_HOTKEY / WM_CLIPBOARDUPDATE.
		if IsWindowVisible( g_hWnd ) <> 0 then
			if IsDialogMessageW( g_hWnd, @msg ) <> 0 then continue do
		end if

		TranslateMessage( @msg )
		DispatchMessageW( @msg )
	loop

	return cast( integer, msg.wParam )
end function

sub AppShutdown()
	HistSave( HistStoragePath() )
	if g_hIcon <> NULL then
		DestroyIcon( g_hIcon )
		g_hIcon = NULL
	end if
	if len( g_className ) > 0 then
		UnregisterClassW( @g_className, g_hInst )
	end if
end sub

function AppHotkeyName() as string
	return g_hotkey
end function

''----------------------------------------------------------------------------
'' Used by a SECOND instance: tell the already running instance to open its
'' popup, then the caller exits.  Returns FALSE when no running instance (or no
'' message could be registered) was found.
''----------------------------------------------------------------------------
function AppActivateExisting() as boolean
	dim as wstring * 64 wcls
	U8ToW( @wcls, WSTR_CAP( wcls ), APP_WINDOW_CLASS )

	dim as HWND h = FindWindowW( @wcls, NULL )
	if h = NULL then return FALSE

	dim as uinteger m = RegisterWindowMessageW( U8( APP_SHOW_MSG_NAME ) )
	if m = 0 then return FALSE

	PostMessageW( h, m, 0, 0 )
	return TRUE
end function
