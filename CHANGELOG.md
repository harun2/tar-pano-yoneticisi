# Değişiklik Günlüğü / Changelog

### v2.2

**Türkçe:**
- **İngilizce / Türkçe Dil Desteği:** Pencere sağ üst köşesine anlık **EN / TR** geçiş düğmesi ve sistem tepsisi menüsüne **Dil / Language** alt menüsü eklendi. Seçilen dil kayıt defterinde saklanır.
- **Kurulum Dilini Otomatik Algılama:** Inno Setup sihirbazında seçilen dil (Türkçe veya İngilizce) uygulama ilk açılışında otomatik olarak uygulanır.
- **Arayüz Düzeltmesi:** Üst açıklama metninin 2. satırındaki (`"basın."`) liste kutusu tarafından kesilmesi giderildi; yüksek DPI'da metin rahatça görüntülenir.
- **Çift Dilli GitHub & Web Sitesi:** `README.md` ve GitHub Pages tanıtım sitesi (`docs/index.html`) hem Türkçe hem İngilizce olarak yenilendi.

**English:**
- **English / Turkish Language Support:** Added an instant **EN / TR** toggle button inside the popup window and a **Dil / Language** submenu in the system tray menu. Language preference is saved in the Windows Registry.
- **Installer Language Auto-Detection:** The language chosen in the Inno Setup wizard (Turkish or English) is applied automatically on first launch.
- **UI Fix:** Fixed clipping of the second line of the header description text above the history list box on high-DPI displays.
- **Bilingual GitHub & Website:** Updated `README.md` and the GitHub Pages site (`docs/index.html`) with full English and Turkish documentation.

### v2.1

- Uygulama **Tar Pano Yöneticisi** olarak yeniden markalandı ve sürüm bilgisi `2.1.0.0` olarak güncellendi.
- **Inno Setup Kurulum Sihirbazı** (`TarPanoYoneticisi-Setup-v2.1.exe`) eklendi; Türkçe ve İngilizce kurulum desteği, Windows başlangıcında otomatik başlatma ve isteğe bağlı masaüstü kısayolu seçenekleri sunuldu.
- Her kullanıcı için izole ve sıfırdan başlayan `%LOCALAPPDATA%\TarPanoYoneticisi\history.dat` geçmiş dosyası yapısına geçildi.
- Yeni modern uygulama ve GitHub simgesi eklendi.
- 3 katmanlı kayıpsız pano izleme (`WM_CLIPBOARDUPDATE` + 40 ms gecikmeli okuma + sıra numarası denetimi + 700 ms güvenlik yoklaması).
- Son 50 metin girdisi, girdi başına 32 KB limit ve anlık `CBM1` ikili UTF-8 kalıcı kayıt.
- **Win+V** (sistem meşgulse otomatik **Ctrl+Alt+V**) global kısayolu ve sistem tepsisi entegrasyonu.
- Tek örnek (single-instance) devir teslimi, Per-Monitor V2 DPI farkındalığı ve `comctl32 v6` tema desteği.
- `.txt` dışa aktarma, onaylı geçmiş temizleme ve tam Türkçe Unicode uyumu.
