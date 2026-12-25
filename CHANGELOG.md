# Değişiklik Günlüğü (Changelog)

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
