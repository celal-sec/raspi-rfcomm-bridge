&lt;div align=&quot;center&quot;&gt;

```text
██████╗ ███████╗ ██████╗ ██████╗ ███╗   ███╗███╗   ███╗
██╔══██╗██╔════╝██╔════╝██╔═══██╗████╗ ████║████╗ ████║
██████╔╝█████╗  ██║     ██║   ██║██╔████╔██║██╔████╔██║
██╔══██╗██╔══╝  ██║     ██║   ██║██║╚██╔╝██║██║╚██╔╝██║
██║  ██║██║     ╚██████╗╚██████╔╝██║ ╚═╝ ██║██║ ╚═╝ ██║
╚═╝  ╚═╝╚═╝      ╚═════╝ ╚═════╝ ╚═╝     ╚═╝╚═╝     ╚═╝
          RFCOMM Bridge • Serial over Bluetooth
```

**Raspberry Pi için kalıcı isimlendirmeli Bluetooth RFCOMM seri terminal köprüsü, etkileşimli eşleştirme/güven (`Trusted`) yöneticisi ve oturum kayıt aracı.**






&lt;/div&gt;

## ✨ Özellikler

- **Kalıcı Bluetooth Adı:** Verilen cihaz adını `/etc/machine-info` (`PRETTY_HOSTNAME`), `/etc/bluetooth/main.conf` ve `bluetoothctl system-alias` üzerinden 3 noktadan sabitler.
- **Otomatik `rfkill` ve SPP Kurulumu:** `off-blocked` Bluetooth kilidini açar, `bluetooth.service` için `systemd` drop-in (`--compat`) oluşturur ve `bt-terminal.service` servisini açılışta otomatik başlatır.
- **Etkileşimli Eşleştirme ve Güven Aracı (`raspi-bt-pair`):** BlueZ D-Bus ajanı ile eşleşme kodunu onaylatır, ardından *"Bu cihaza güvenilsin mi?"* diye sorarak cihazı tek adımda `Trusted` olarak işaretler (`--auto` modu da mevcuttur).
- **Global Komut (`rfterm`):** Kurulumdan sonra hangi klasörde olursanız olun `rfterm` yazarak menüyü açabilirsiniz (gerekirse otomatik `sudo` yükseltmesi yapar).
- **Uygulama Logu ve Terminal Oturum Kaydı:** Kurulum/eşleştirme olaylarını `/var/log/rfterm.log` dosyasına, RFCOMM terminalde yazılan komut ve çıktıları ise `script -q -f` ile `/var/log/rfterm-sessions/` altına zaman damgalı kaydeder.
- **Tek Adımda Kaldırma:** Tüm servisleri, ayarları, global komutları ve isteğe bağlı olarak logları temizce sıfırlar.

## 📸 Ekran Görüntüleri

### Ana Menü


### Sistem ve Servis Durumu


### Log ve Terminal Oturum Kayıtları


## 🚀 Kurulum

```bash
git clone https://github.com/KULLANICI_ADIN/REPO_ADIN.git
cd REPO_ADIN
sudo bash install.sh
```

Kurulum tamamlandıktan sonra herhangi bir dizinden menüyü açmak için:

```bash
rfterm
```

### CLI Parametreleri

| Komut | Açıklama |
| --- | --- |
| `rfterm` | Etkileşimli ana menüyü açar |
| `rfterm --name raspi` | Menüye girmeden belirtilen Bluetooth adıyla kurulum yapar |
| `rfterm --status` | Sistem, servis ve eşleşmiş cihaz durumunu gösterir |
| `rfterm --logs` | Log ve oturum kayıt menüsünü açar |
| `rfterm --guide` | Kurulum ve kullanım rehberini görüntüler |
| `rfterm --uninstall` | Tüm servisleri ve ayarları kaldırıp sistemi sıfırlar |
| `rfterm --version` | Sürüm bilgisini yazdırır |

## 🔑 Cihaz Eşleştirme

Yeni bir telefon veya cihaz eşleştirmek için menüden **2) Yeni Cihaz Eşleştir** seçeneğini açın veya doğrudan çalıştırın:

```bash
sudo raspi-bt-pair
```

Sormadan otomatik onay ve güven (`Trusted`) vermek için:

```bash
sudo raspi-bt-pair --auto
```

## 📱 Telefondan Terminale Bağlanma (Android / HyperOS)

1. **Ayarlar > Bluetooth** menüsü yalnızca ilk eşleştirme içindir. Eşleşme bittikten sonra sistem menüsünden bağlanmaya çalışırsanız telefon Pi'yi ses/medya cihazı sanıp *"Bağlanıyor..."* ekranında kalabilir.
2. Cihaz taramada görünmezse Android/HyperOS **Geliştirici Seçenekleri** altından *"İsimsiz Bluetooth cihazlarını göster"* ayarını açın.
3. Linux renk ve imleç kodlarını (`VT100`) düzgün görüntülemek için RFCOMM destekli bir Linux terminal uygulaması (**[RFTERM](https://github.com/hxxr/rfterm)** veya benzeri) kullanın.
4. Uygulama içinden **Bluetooth Classic** listesinden kendi verdiğiniz cihaz adına bağlanın. Ekran boş gelirse bir kez **Enter** tuşuna basın.

## 📝 Loglama ve Oturum Kayıtları

- **Sistem ve eşleştirme logları:** `/var/log/rfterm.log`
- **Terminal oturum kayıtları:** `/var/log/rfterm-sessions/session_YYYY-AA-GG_SS-DD-SS.log` (klasör izni `750`, yalnızca `root` okuyabilir)

> **Gizlilik notu:** Oturum kaydı, RFCOMM terminalinde çalıştırılan komutları ve ekran çıktılarını saklar. Ortak kullanılan sistemlerde kullanıcıları bilgilendirin ve gerektiğinde menüdeki **4) Loglar > Tüm logları temizle** seçeneğiyle eski kayıtları silin.

## 🗑️ Kaldırma / Sıfırlama

Menüden **6) Kaldır ve Sistemi Sıfırla** seçeneğini kullanın veya:

```bash
rfterm --uninstall
```

Ardından telefonunuzun Bluetooth ayarlarından eski Pi kaydını **Unut** diyerek silmeniz önerilir.

## 📁 Depo Yapısı

```text
.
├── install.sh          # Kurulum, menü ve global rfterm betiği (v1.9)
├── README.md           # Proje dokümantasyonu
└── images/
    ├── menu.jpeg       # Ana menü ekran görüntüsü
    ├── status.jpeg     # Durum kontrolü ekran görüntüsü
    └── logs.jpeg       # Log menüsü ekran görüntüsü
```

## 📄 Lisans

Bu proje [MIT Lisansı](https://www.google.com/search?q=LICENSE) altında lisanslanmıştır. — **Created by cxc**
