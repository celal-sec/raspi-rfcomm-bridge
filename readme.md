# RFCOMM Bridge (v1.9)

Raspberry Pi için kalıcı Bluetooth isimli RFCOMM seri terminal köprüsü, etkileşimli eşleştirme/güven (`Trusted`) yöneticisi ve terminal oturum kayıt aracı.

## Özellikler

- Kalıcı Bluetooth adı (`PRETTY_HOSTNAME`, `main.conf`, `bluetoothctl alias`)
- Otomatik `rfkill unblock` ve `bluetooth.service --compat` (SPP) ayarı
- Etkileşimli eşleştirme ve tek adımda `Trusted` onayı (`raspi-bt-pair`)
- Global `rfterm` komutu ile her klasörden menüye erişim
- Uygulama logu (`/var/log/rfterm.log`) ve terminal oturum kaydı (`/var/log/rfterm-sessions/`)
- Tek komutla temiz kaldırma / sıfırlama
  ## Gereksinimler

- **Donanım:** Dahili Bluetooth'lu Raspberry Pi (Pi 3, 4, 5, Zero W / Zero 2 W) veya USB Bluetooth adaptörü
- **Sistem:** Raspberry Pi OS (veya `systemd` + `apt` kullanan Debian tabanlı sistem) ve kurulum sırasında internet bağlantısı
- **Otomatik Kurulan Paketler:** `bluez`, `util-linux`, `python3-dbus`, `python3-gi` (`raspi-rfcomm-bridge.bash` tarafından kurulur)
- **Telefon Tarafı:** Bluetooth Classic / RFCOMM destekli bir VT100 terminal uygulaması (örn. [RFTERM](https://github.com/hxxr/rfterm))

## Ekran Görüntüleri

### Ana Menü
<img width="1080" height="723" alt="WhatsApp Image 2026-12-20 at 18 46 03 (2)" src="https://github.com/user-attachments/assets/f91880e0-5fcf-436f-904e-e93df6e90db4" />


### Sistem ve Servis Durumu
<img width="1080" height="723" alt="WhatsApp Image 2026-12-20 at 18 46 03 (2)" src="https://github.com/user-attachments/assets/0612f87f-00b1-41a3-a8ab-b4fa33f0ce84" />


### Log ve Terminal Oturum Kayıtları
<img width="1080" height="728" alt="WhatsApp Image 2026-12-20 at 18 46 03 (1)" src="https://github.com/user-attachments/assets/a48c3a67-2087-42c2-944a-377fca98a2df" />


## Kurulum 

```bash
git clone https://github.com/celal-sec/raspi-rfcomm-bridge
cd raspi-rfcomm-bridge
sudo bash raspi-rfcomm-bridge.bash
```

Kurulumdan sonra menüyü açmak için herhangi bir dizinde şunu yazman yeterli:

```bash
rfterm
```

## Kullanışlı Komutlar

- `rfterm` — Ana menüyü açar
- `rfterm --name raspi` — Belirtilen Bluetooth adıyla kurulum yapar
- `rfterm --status` — Servis ve eşleşmiş cihaz durumunu gösterir
- `rfterm --logs` — Log ve oturum kayıt menüsünü açar
- `rfterm --uninstall` — Aracı ve ayarları kaldırır
- `sudo raspi-bt-pair` — Yeni cihaz eşleştirir (`--auto` ile otomatik onay)

## Telefondan Bağlanma (Android / HyperOS)

1. Telefonun **Ayarlar > Bluetooth** menüsünü yalnızca ilk eşleştirme için kullan.
2. Pi görünmezse Geliştirici Seçenekleri'nden *"İsimsiz Bluetooth cihazlarını göster"* ayarını aç.
3. Linux renk/imleç kodları (`VT100`) için **RFTERM** gibi bir Bluetooth Classic terminal uygulamasından cihaz adına bağlan. Ekran boş gelirse bir kez Enter'a bas.

## Notlar

- Oturum kayıtları `/var/log/rfterm-sessions/` altında tutulur (yalnızca `root` okuyabilir). Ortak kullanılan cihazlarda logları düzenli temizlemen önerilir.
- Lisans: MIT — **Created by cxc**
