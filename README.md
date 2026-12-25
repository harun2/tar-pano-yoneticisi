<p align="center">
  <img src="docs/logo.png" alt="Tar Pano Yöneticisi / Tar Clipboard Manager" width="96" height="96" />
</p>

<h1 align="center">Tar Pano Yöneticisi / Tar Clipboard Manager</h1>

<p align="center">
  Windows 10/11 için <strong>FreeBASIC + saf Win32 API</strong> ile geliştirilmiş, hafif, hızlı ve kalıcı sistem tepsisi pano yöneticisi (TR / EN).<br />
  Lightweight, fast, and persistent Windows 10/11 system tray clipboard manager built with <strong>FreeBASIC + pure Win32 API</strong> (TR / EN).
</p>

<p align="center">
  <img alt="Version" src="https://img.shields.io/badge/Version-v2.2-3b82f6?style=flat-square" />
  <img alt="Platform" src="https://img.shields.io/badge/Platform-Windows%2010%20%2F%2011-06b6d4?style=flat-square" />
  <img alt="Languages" src="https://img.shields.io/badge/Languages-TR%20%7C%20EN-8b5cf6?style=flat-square" />
  <img alt="License" src="https://img.shields.io/badge/License-MIT-10b981?style=flat-square" />
</p>

<p align="center">
  <a href="#-türkçe"><strong>🇹🇷 Türkçe</strong></a> ·
  <a href="#-english"><strong>🇬🇧 English</strong></a> ·
  <a href="https://harun2.github.io/tar-pano-yoneticisi/"><strong>🌐 Web Sitesi / Website</strong></a> ·
  <a href="https://github.com/harun2/tar-pano-yoneticisi/releases/download/v2.2/TarPanoYoneticisi-Setup-v2.2.exe"><strong>⬇ Setup İndir / Download (v2.2)</strong></a>
</p>

---

## Ekran Görüntüsü / Screenshot

<p align="center">
  <img src="docs/screenshot-main.png" alt="Tar Pano Yöneticisi / Tar Clipboard Manager" width="640" />
</p>

---

## 🇹🇷 Türkçe

### Özellikler

| Özellik | Açıklama |
|---|---|
| **Pano Geçmişi** | Son **50 metin** girdisini (girdi başına maks. **32 KB**) bellekte ve diskte tutar. |
| **Çift Dil (TR / EN)** | Sağ üstteki **EN / TR** düğmesi veya tepsi menüsündeki **Dil / Language** seçeneğiyle anlık dil değişimi. |
| **Kayıpsız Yakalama** | `WM_CLIPBOARDUPDATE` + 40 ms gecikmeli okuma + sıra numarası + 700 ms yoklama ile 3 katmanlı yakalama. |
| **Global Kısayol** | Önce **Win+V** dener; sistem kullanıyorsa otomatik olarak **Ctrl+Alt+V** kısayoluna düşer. |
| **Hızlı Kopyalama** | İmlecin yanında açılır; satır seçip **Enter** veya çift tıklama ile panoya kopyalar ve gizlenir. |
| **Anlık Kalıcılık** | Her kopyalama anında `%LOCALAPPDATA%\TarPanoYoneticisi\history.dat` (`CBM1` ikili UTF-8) dosyasına yazılır. |
| **Dışa Aktarma** | Seçili girdiyi `.txt` dosyası olarak diske kaydetme (`Kaydet...`). |
| **Tam Türkçe / Unicode** | Türkçe karakterler (`ğ, ü, ş, ı, İ, ö, ç`) yakalama, saklama ve geri kopyalamada birebir korunur. |
| **Modern Windows Uyumu** | Per-Monitor V2 DPI farkındalığı, `comctl32 v6` temaları, tek örnek devir teslimi ve Explorer yenileme kurtarma. |
| **Hafif & Bağımsız** | Üçüncü taraf bağımlılık yok, ~100 KB çekirdek yürütülebilir dosya (`clipmgr.exe`). |

### Kurulum

1. [**TarPanoYoneticisi-Setup-v2.2.exe**](https://github.com/harun2/tar-pano-yoneticisi/releases/download/v2.2/TarPanoYoneticisi-Setup-v2.2.exe) dosyasını indirin ve çalıştırın.
2. Kurulum sihirbazında dilinizi (Türkçe / English) seçin — uygulama ilk açılışta seçtiğiniz dilde başlar.
3. İsteğe bağlı görevler: **Windows açıldığında otomatik başlat** (varsayılan seçili) ve **Masaüstüne kısayol oluştur**.

> **Sıfır Başlangıç:** Her kullanıcı kendi boş `%LOCALAPPDATA%\TarPanoYoneticisi\history.dat` geçmiş dosyasıyla sıfırdan başlar.

### Kullanım

- **Win+V** (veya **Ctrl+Alt+V**): Pano geçmişi penceresini imlecin yanında açar.
- **Enter** / çift tık: Seçili metni panoya kopyalar ve pencereyi gizler.
- **EN / TR** düğmesi veya tepsi sağ tık → **Dil / Language**: Anlık dil değişimi yapar.
- **Esc** / **Gizle**: Pencereyi gizler, program arka planda izlemeye devam eder.

> **Win+V notu:** Windows 10/11'de Win+V sistemin kendi pano geçmişine ayrılmışsa program otomatik olarak **Ctrl+Alt+V** kullanır. Win+V'yi atamak için *Ayarlar → Sistem → Pano → "Pano geçmişi"* seçeneğini kapatabilirsiniz.

---

## 🇬🇧 English

### Features

| Feature | Description |
|---|---|
| **Clipboard History** | Keeps the last **50 text** items (up to **32 KB** each) in memory and on disk. |
| **Bilingual UI (TR / EN)** | Switch instantly between Turkish and English via the **EN / TR** button or tray **Dil / Language** submenu. |
| **Reliable Capture** | 3-layer capture: `WM_CLIPBOARDUPDATE` + 40 ms delayed read + sequence number check + 700 ms safety poll. |
| **Global Hotkey** | Tries **Win+V** first; automatically falls back to **Ctrl+Alt+V** if Windows reserves Win+V. |
| **Quick Copy** | Pops up near the cursor; press **Enter** or double-click to copy back and hide immediately. |
| **Instant Persistence** | Every copy is saved immediately to `%LOCALAPPDATA%\TarPanoYoneticisi\history.dat` (`CBM1` binary UTF-8). |
| **Export to `.txt`** | Save any selected entry to a text file with the **Save...** button. |
| **Full Unicode Support** | Preserves Turkish and international Unicode characters end-to-end. |
| **Modern Windows Support** | Per-Monitor V2 DPI awareness, `comctl32 v6` visual styles, single-instance handoff, and Explorer restart recovery. |
| **Tiny & Standalone** | Zero third-party dependencies, ~100 KB native Win32 executable (`clipmgr.exe`). |

### Installation

1. Download and run [**TarPanoYoneticisi-Setup-v2.2.exe**](https://github.com/harun2/tar-pano-yoneticisi/releases/download/v2.2/TarPanoYoneticisi-Setup-v2.2.exe).
2. Choose **English** or **Turkish** in the setup wizard — the app automatically launches in your selected language.
3. Optional tasks: **Start automatically when Windows starts** (enabled by default) and **Create a desktop shortcut**.

### Usage

- **Win+V** (or **Ctrl+Alt+V**): Opens the clipboard history popup near your cursor.
- **Enter** / double-click: Copies the selected item back to the clipboard and hides the popup.
- **TR / EN** button or tray right-click → **Dil / Language**: Switches the UI language immediately and saves it to the Registry.
- **Esc** / **Hide**: Hides the popup while monitoring continues in the background.

---

## Kaynaktan Derleme ve Testler / Build & Tests

**Requirements:** FreeBASIC 1.10.x (`fbc.exe`), Inno Setup 7 (for the installer).

```bat
build.bat            :: release build (bin\clipmgr.exe)
build.bat debug      :: debug build (-O 0 -g -exx)
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File test\run_tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File test\check_persistence.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File test\check_limits.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File test\check_standalone.ps1
```

## Lisans / License

MIT License — See [LICENSE](LICENSE).

**Geliştirici / Developer:** Harun Güngör — © 2026
