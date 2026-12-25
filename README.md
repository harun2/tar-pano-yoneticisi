<p align="center">
  <img src="docs/logo.png" alt="Tar Pano Yöneticisi" width="96" height="96" />
</p>

<h1 align="center">Tar Pano Yöneticisi</h1>

<p align="center">
  Windows 10/11 için <strong>FreeBASIC + saf Win32 API</strong> ile geliştirilmiş, ~64 KB boyutunda, hızlı ve kalıcı sistem tepsisi pano yöneticisi.
</p>

<p align="center">
  <img alt="Sürüm" src="https://img.shields.io/badge/Sürüm-v2.1-3b82f6?style=flat-square" />
  <img alt="Platform" src="https://img.shields.io/badge/Platform-Windows%2010%20%2F%2011-06b6d4?style=flat-square" />
  <img alt="Lisans" src="https://img.shields.io/badge/Lisans-MIT-10b981?style=flat-square" />
</p>

<p align="center">
  <a href="https://harun2.github.io/tar-pano-yoneticisi/"><strong>🌐 Web Sitesi</strong></a> ·
  <a href="https://github.com/harun2/tar-pano-yoneticisi/releases/download/v2.1/TarPanoYoneticisi-Setup-v2.1.exe"><strong>⬇ Kurulum Dosyasını İndir (v2.1)</strong></a> ·
  <a href="https://github.com/harun2/tar-pano-yoneticisi/releases/tag/v2.1"><strong>📋 Sürüm Notları</strong></a>
</p>

---

## Ekran Görüntüsü

<p align="center">
  <img src="docs/screenshot-main.png" alt="Tar Pano Yöneticisi Ana Pencere" width="640" />
</p>

---

## Özellikler

| Özellik | Açıklama |
|---|---|
| **Pano Geçmişi** | Son **50 metin** girdisini (girdi başına maks. **32 KB**) bellekte ve diskte tutar. |
| **Kayıpsız Yakalama** | `WM_CLIPBOARDUPDATE` + 40 ms gecikmeli okuma + sıra numarası + 700 ms yoklama ile 3 katmanlı yakalama. |
| **Global Kısayol** | Önce **Win+V** dener; sistem kullanıyorsa otomatik olarak **Ctrl+Alt+V** kısayoluna düşer. |
| **Hızlı Kopyalama** | İmlecin yanında açılır; satır seçip **Enter** veya çift tıklama ile panoya kopyalar ve gizlenir. |
| **Anlık Kalıcılık** | Her kopyalama anında `%LOCALAPPDATA%\TarPanoYoneticisi\history.dat` (`CBM1` ikili UTF-8) dosyasına yazılır. |
| **Dışa Aktarma** | Seçili girdiyi `.txt` dosyası olarak diske kaydetme (`Kaydet...`). |
| **Tam Türkçe / Unicode** | Türkçe karakterler (`ğ, ü, ş, ı, İ, ö, ç`) yakalama, saklama ve geri kopyalamada birebir korunur. |
| **Modern Windows Uyumu** | Per-Monitor V2 DPI farkındalığı, `comctl32 v6` temaları, tek örnek devir teslimi ve Explorer yeniden başlatma kurtarma. |
| **Hafif & Bağımsız** | Üçüncü taraf bağımlılık yok, ~64 KB çekirdek yürütülebilir dosya (`clipmgr.exe`). |

---

## Kurulum (Önerilen)

1. [**TarPanoYoneticisi-Setup-v2.1.exe**](https://github.com/harun2/tar-pano-yoneticisi/releases/download/v2.1/TarPanoYoneticisi-Setup-v2.1.exe) dosyasını indirin ve çalıştırın.
2. Kurulum sihirbazı (Türkçe / İngilizce) sizi yönlendirecektir:
   - **Windows açıldığında otomatik başlat** (varsayılan seçili)
   - **Masaüstüne kısayol oluştur** (isteğe bağlı)
3. Kurulum sonrası program sistem tepsisinde çalışmaya başlar.

> **Sıfır Başlangıç:** Her kullanıcı kurulumdan sonra kendi boş `%LOCALAPPDATA%\TarPanoYoneticisi\history.dat` geçmiş dosyasıyla sıfırdan başlar.

---

## Kullanım

1. Herhangi bir uygulamada metin kopyalayın (`Ctrl+C`) → geçmişe otomatik eklenir.
2. **Win+V** (veya **Ctrl+Alt+V**) tuşlarına basın → pencere imlecin yanında açılır.
3. Bir satır seçip **Enter** tuşuna basın veya çift tıklayın → metin panoya konur ve pencere gizlenir.
4. **Düğmeler:** `Kopyala` (Enter), `Sil`, `Kaydet...` (`.txt`), `Temizle` (onaylı), `Gizle` (Esc).
5. **Sistem Tepsisi:** Sol tık pencereyi açar; sağ tık menüsünden geçmişi açabilir, temizleyebilir veya çıkış yapabilirsiniz.

### Win+V Hakkında Not

Windows 10/11'de **Win+V** varsayılan olarak Windows Pano Geçmişi tarafından ayrılmış olabilir. Bu durumda program otomatik olarak **Ctrl+Alt+V** kısayolunu etkinleştirir ve etkin kısayolu pencere başlığında ile tepsi ipucunda gösterir. Win+V'yi bu programla kullanmak için **Ayarlar → Sistem → Pano → "Pano geçmişi"** seçeneğini kapatabilirsiniz.

---

## Teknik Mimari ve Proje Yapısı

```
tar-pano-yoneticisi/
├── build.bat                  # FreeBASIC derleme betiği (release / debug)
├── installer.iss              # Inno Setup 7 kurulum betiği
├── src/
│   ├── fbwin32.bi / .bas      # Win32 yardımcıları (UTF-8 ↔ UTF-16)
│   ├── cliphist.bi / .bas     # Geçmiş modeli ve CBM1 kalıcı depolama
│   ├── clipboard.bi / .bas    # Pano okuma/yazma (CF_UNICODETEXT + CF_TEXT yedeği)
│   ├── tray.bi / .bas         # Sistem tepsisi simgesi (Shell_NotifyIconW)
│   ├── app.bi / .bas          # Pencere, kısayol, pano izleyici, arayüz ve menü
│   ├── app_ids.bi             # Kontrol ve menü kimlikleri
│   └── main.bas               # Giriş noktası (WinMain) ve tek örnek denetimi
├── res/                       # Kaynak dosyaları (app.rc, app.manifest, app.ico, resource.h)
├── docs/                      # GitHub Pages web sitesi ve logo
├── tools/make_icon.ps1        # İkon üretim aracı
└── test/                      # Otomatik kabul, kalıcılık, sınır ve taşınabilirlik testleri
```

## Kaynaktan Derleme ve Testler

**Gereksinimler:** FreeBASIC 1.10.x (`fbc.exe`), Inno Setup 7 (kurulum paketi için).

```bat
build.bat            :: optimize edilmiş release (bin\clipmgr.exe)
build.bat debug      :: -O 0 -g -exx hata ayıklama derlemesi
```

**Otomatik testler:**

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File test\run_tests.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File test\check_persistence.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File test\check_limits.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File test\check_standalone.ps1
```

---

## Lisans

Bu proje **MIT Lisansı** ile lisanslanmıştır. Ayrıntılar için [LICENSE](LICENSE) dosyasına bakın.

**Geliştirici:** Harun Güngör — © 2026
