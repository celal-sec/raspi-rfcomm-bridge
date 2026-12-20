#!/usr/bin/env bash
set -euo pipefail

VERSION="v1.9"
AUTHOR="cxc"
GLOBAL_BIN="/usr/local/bin/rfterm"
SESSION_BIN="/usr/local/bin/rfterm-session"
LOG_FILE="/var/log/rfterm.log"
SESSION_DIR="/var/log/rfterm-sessions"

# ANSI renkler (terminal destekliyorsa)
if [ -t 1 ]; then
  CYAN='\033[0;36m'
  BLUE='\033[1;34m'
  GREEN='\033[0;32m'
  YELLOW='\033[1;33m'
  RED='\033[0;31m'
  BOLD='\033[1m'
  DIM='\033[2m'
  NC='\033[0m'
else
  CYAN=''; BLUE=''; GREEN=''; YELLOW=''; RED=''; BOLD=''; DIM=''; NC=''
fi

init_log() {
  if [ "$EUID" -eq 0 ]; then
    touch "$LOG_FILE" 2>/dev/null || true
    chmod 644 "$LOG_FILE" 2>/dev/null || true
    mkdir -p "$SESSION_DIR" 2>/dev/null || true
    chmod 750 "$SESSION_DIR" 2>/dev/null || true
  fi
}

log_event() {
  local level="${1:-INFO}"
  shift || true
  local msg="$*"
  local ts
  ts=$(date '+%Y-%m-%d %H:%M:%S')
  if [ -w "$LOG_FILE" ] || [ "$EUID" -eq 0 ]; then
    printf "[%s] [%s] %s\n" "$ts" "$level" "$msg" >> "$LOG_FILE" 2>/dev/null || true
  fi
}

show_banner() {
  clear 2>/dev/null || true
  printf "${CYAN}"
  cat <<'BANNER'
██████╗ ███████╗ ██████╗ ██████╗ ███╗   ███╗███╗   ███╗
██╔══██╗██╔════╝██╔════╝██╔═══██╗████╗ ████║████╗ ████║
██████╔╝█████╗  ██║     ██║   ██║██╔████╔██║██╔████╔██║
██╔══██╗██╔══╝  ██║     ██║   ██║██║╚██╔╝██║██║╚██╔╝██║
██║  ██║██║     ╚██████╗╚██████╔╝██║ ╚═╝ ██║██║ ╚═╝ ██║
╚═╝  ╚═╝╚═╝      ╚═════╝ ╚═════╝ ╚═╝     ╚═╝╚═╝     ╚═╝
          RFCOMM Bridge • Serial over Bluetooth
BANNER
  printf "${NC}"
  printf "${DIM}  ───────────────────────────────────────────────────${NC}\n"
  printf "  ${BOLD}Sürüm:${NC} ${GREEN}%s${NC}   ${DIM}|${NC}   ${BOLD}Created by:${NC} ${BLUE}%s${NC}\n" "$VERSION" "$AUTHOR"
  printf "${DIM}  ───────────────────────────────────────────────────${NC}\n\n"
}

require_root() {
  if [ "$EUID" -ne 0 ]; then
    if command -v sudo >/dev/null 2>&1; then
      exec sudo bash "$0" "$@"
    fi
    printf "${RED}[!] Lütfen root olarak çalıştırın:${NC} sudo bash %s\n" "$0"
    exit 1
  fi
  init_log
}

pause_prompt() {
  echo ""
  read -rp "Menüye dönmek için Enter'a basın..." _
}

install_global_cmd() {
  local self_path
  self_path=$(readlink -f "$0" 2>/dev/null || realpath "$0" 2>/dev/null || echo "$0")
  if [ "$self_path" != "$GLOBAL_BIN" ]; then
    cp "$self_path" "$GLOBAL_BIN"
    chmod +x "$GLOBAL_BIN"
    log_event "INFO" "Global komut kuruldu: $GLOBAL_BIN"
    printf "${GREEN}[✓] Global komut eklendi:${NC} Artık herhangi bir yerden '${BOLD}rfterm${NC}' yazarak menüyü açabilirsiniz.\n"
  fi
}

install_stack() {
  local BT_NAME="${1:-}"

  if [ -z "$BT_NAME" ]; then
    echo ""
    read -rp "Raspberry Pi Bluetooth adı ne olsun? (örn: raspi): " BT_NAME
  fi
  BT_NAME=${BT_NAME:-raspi}

  log_event "INFO" "Kurulum başlatıldı (hedef ad: '$BT_NAME')"

  echo ""
  printf "${CYAN}[1/6]${NC} Gerekli paketler kuruluyor...\n"
  apt-get update -qq
  apt-get install -y -qq bluez util-linux python3-dbus python3-gi
  log_event "INFO" "Gerekli paketler doğrulandı (bluez, util-linux, python3-dbus, python3-gi)"

  printf "${CYAN}[2/6]${NC} Bluetooth adı '${BOLD}%s${NC}' olarak ayarlanıyor...\n" "$BT_NAME"
  touch /etc/machine-info
  if grep -q "^PRETTY_HOSTNAME=" /etc/machine-info; then
    sed -i "s/^PRETTY_HOSTNAME=.*/PRETTY_HOSTNAME=\"$BT_NAME\"/" /etc/machine-info
  else
    echo "PRETTY_HOSTNAME=\"$BT_NAME\"" >> /etc/machine-info
  fi

  local MAIN_CONF="/etc/bluetooth/main.conf"
  if [ ! -f "${MAIN_CONF}.bak" ]; then
    cp "$MAIN_CONF" "${MAIN_CONF}.bak"
  fi
  sed -i '/^Name\s*=/d; /^Class\s*=/d; /^DiscoverableTimeout\s*=/d' "$MAIN_CONF"
  sed -i "/^\[General\]/a Name = $BT_NAME\nClass = 0x000100\nDiscoverableTimeout = 0" "$MAIN_CONF"
  log_event "INFO" "Bluetooth adı güncellendi: '$BT_NAME'"

  printf "${CYAN}[3/6]${NC} Bluetooth servisine --compat (SPP) desteği ekleniyor...\n"
  local BLUETOOTHD_BIN
  BLUETOOTHD_BIN=$(find /usr/libexec/bluetooth /usr/lib/bluetooth -name bluetoothd -type f 2>/dev/null | head -n 1 || true)
  if [ -z "$BLUETOOTHD_BIN" ]; then
    log_event "ERROR" "bluetoothd ikilisi bulunamadı"
    printf "${RED}[!] bluetoothd bulunamadı.${NC}\n"
    exit 1
  fi
  mkdir -p /etc/systemd/system/bluetooth.service.d
  cat <<EOF > /etc/systemd/system/bluetooth.service.d/override.conf
[Service]
ExecStart=
ExecStart=${BLUETOOTHD_BIN} --compat
EOF

  printf "${CYAN}[4/6]${NC} RFCOMM terminal ve oturum kayıt servisi oluşturuluyor...\n"
  mkdir -p "$SESSION_DIR"
  chmod 750 "$SESSION_DIR"

  cat <<'EOF' > /usr/local/bin/rfterm-session
#!/usr/bin/env bash
LOG_FILE="/var/log/rfterm.log"
SESSION_DIR="/var/log/rfterm-sessions"
mkdir -p "$SESSION_DIR"
chmod 750 "$SESSION_DIR"

TS="$(date '+%Y-%m-%d_%H-%M-%S')"
SESSION_LOG="${SESSION_DIR}/session_${TS}.log"

echo "[$(date '+%Y-%m-%d %H:%M:%S')] [SESSION] Oturum başladı -> ${SESSION_LOG}" >> "$LOG_FILE"
# script -q (sessiz) -f (anlık diske yaz) -c (komutu çalıştır)
script -q -f -c "/sbin/agetty -L rfcomm0 115200 vt100" "$SESSION_LOG"
echo "[$(date '+%Y-%m-%d %H:%M:%S')] [SESSION] Oturum kapandı -> ${SESSION_LOG}" >> "$LOG_FILE"
EOF
  chmod +x "$SESSION_BIN"

  cat <<EOF > /etc/systemd/system/bt-terminal.service
[Unit]
Description=Raspberry Pi Bluetooth RFCOMM Serial Terminal (with Session Recording)
After=bluetooth.service
Requires=bluetooth.service

[Service]
Type=simple
ExecStartPre=/usr/bin/sdptool add SP
ExecStart=/usr/bin/rfcomm watch hci0 1 ${SESSION_BIN}
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
EOF

  printf "${CYAN}[5/6]${NC} Etkileşimli eşleştirme ve güven aracı (/usr/local/bin/raspi-bt-pair) kuruluyor...\n"
  cat <<'EOF' > /usr/local/bin/raspi-bt-pair
#!/usr/bin/env python3
import sys
import datetime
import subprocess
import dbus
import dbus.service
import dbus.mainloop.glib
from gi.repository import GLib

AGENT_PATH = "/org/raspi/bt_agent"
LOG_FILE = "/var/log/rfterm.log"
AUTO_ACCEPT = "--auto" in sys.argv


def write_log(level, msg):
    ts = datetime.datetime.now().strftime("%Y-%m-%d %H:%M:%S")
    try:
        with open(LOG_FILE, "a", encoding="utf-8") as f:
            f.write(f"[{ts}] [{level}] [pair] {msg}\n")
    except Exception:
        pass


def get_props(bus, device_path):
    return dbus.Interface(
        bus.get_object("org.bluez", device_path),
        "org.freedesktop.DBus.Properties",
    )


def get_device_label(bus, device_path):
    mac = device_path.split("dev_")[-1].replace("_", ":")
    try:
        alias = get_props(bus, device_path).Get("org.bluez.Device1", "Alias")
        return f"{alias} ({mac})"
    except Exception:
        return mac


def is_trusted(bus, device_path):
    try:
        return bool(get_props(bus, device_path).Get("org.bluez.Device1", "Trusted"))
    except Exception:
        return False


def ask_trust(bus, device_path, label):
    if is_trusted(bus, device_path):
        return
    if AUTO_ACCEPT:
        get_props(bus, device_path).Set("org.bluez.Device1", "Trusted", dbus.Boolean(True))
        write_log("INFO", f"Otomatik Trusted verildi: {label}")
        print(f"[OTOMATİK] {label} güvenilir (Trusted) olarak işaretlendi.")
        return
    ans = input(
        f"[{label}] Bu cihaza güvenilsin mi? (Sonraki bağlantılarda tekrar onay sormaz) (e/h): "
    ).strip().lower()
    if ans in ("e", "y", "yes", "evet"):
        get_props(bus, device_path).Set("org.bluez.Device1", "Trusted", dbus.Boolean(True))
        write_log("INFO", f"Kullanıcı Trusted verdi: {label}")
        print(f"[{label}] Güvenilir cihaz olarak kaydedildi. İşleme devam ediliyor...")
    else:
        write_log("INFO", f"Kullanıcı Trusted vermedi: {label}")
        print(f"[{label}] Güvenilir listesine eklenmeden devam ediliyor...")


class BtAgent(dbus.service.Object):
    def __init__(self, bus, path):
        super().__init__(bus, path)
        self.bus = bus

    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Release(self):
        write_log("INFO", "Ajan serbest bırakıldı")

    @dbus.service.method("org.bluez.Agent1", in_signature="ou", out_signature="")
    def RequestConfirmation(self, device, passkey):
        label = get_device_label(self.bus, device)
        if AUTO_ACCEPT:
            write_log("INFO", f"Otomatik eşleşme onayı: {label} (kod: {passkey:06d})")
            print(f"[OTOMATİK] {label} eşleşmesi onaylandı (Kod: {passkey:06d})")
            ask_trust(self.bus, device, label)
            return
        ans = input(
            f"\n[{label}] Eşleşme kodu: {passkey:06d} — Eşleşmeyi onaylıyor musunuz? (e/h): "
        ).strip().lower()
        if ans in ("e", "y", "yes", "evet"):
            write_log("INFO", f"Eşleşme onaylandı: {label} (kod: {passkey:06d})")
            ask_trust(self.bus, device, label)
            return
        write_log("WARN", f"Eşleşme reddedildi: {label}")
        raise dbus.DBusException("org.bluez.Error.Rejected", "Kullanıcı reddetti")

    @dbus.service.method("org.bluez.Agent1", in_signature="o", out_signature="")
    def RequestAuthorization(self, device):
        if is_trusted(self.bus, device):
            return
        label = get_device_label(self.bus, device)
        if not AUTO_ACCEPT:
            ans = input(f"\n[{label}] Bağlantı izni istiyor. Onaylıyor musunuz? (e/h): ").strip().lower()
            if ans not in ("e", "y", "yes", "evet"):
                write_log("WARN", f"Bağlantı izni reddedildi: {label}")
                raise dbus.DBusException("org.bluez.Error.Rejected", "Kullanıcı reddetti")
        write_log("INFO", f"Bağlantı izni onaylandı: {label}")
        ask_trust(self.bus, device, label)

    @dbus.service.method("org.bluez.Agent1", in_signature="os", out_signature="")
    def AuthorizeService(self, device, uuid):
        if is_trusted(self.bus, device):
            return
        label = get_device_label(self.bus, device)
        if not AUTO_ACCEPT:
            ans = input(
                f"\n[{label}] Servis bağlantısı istiyor ({uuid}). İzin verilsin mi? (e/h): "
            ).strip().lower()
            if ans not in ("e", "y", "yes", "evet"):
                write_log("WARN", f"Servis reddedildi ({uuid}): {label}")
                raise dbus.DBusException("org.bluez.Error.Rejected", "Kullanıcı reddetti")
        write_log("INFO", f"Servis onaylandı ({uuid}): {label}")
        ask_trust(self.bus, device, label)

    @dbus.service.method("org.bluez.Agent1", in_signature="", out_signature="")
    def Cancel(self):
        write_log("WARN", "Eşleştirme isteği iptal edildi")
        print("\nEşleştirme isteği iptal edildi.")


def main():
    mode = "auto" if AUTO_ACCEPT else "interactive"
    write_log("INFO", f"Eşleştirme ajanı başlatıldı (mod: {mode})")
    subprocess.run(["rfkill", "unblock", "bluetooth"], check=False)
    for cmd in (["power", "on"], ["pairable", "on"], ["discoverable", "on"]):
        subprocess.run(["bluetoothctl", *cmd], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)

    dbus.mainloop.glib.DBusGMainLoop(set_as_default=True)
    bus = dbus.SystemBus()
    agent = BtAgent(bus, AGENT_PATH)
    manager = dbus.Interface(bus.get_object("org.bluez", "/org/bluez"), "org.bluez.AgentManager1")
    capability = "NoInputNoOutput" if AUTO_ACCEPT else "DisplayYesNo"
    manager.RegisterAgent(AGENT_PATH, capability)
    manager.RequestDefaultAgent(AGENT_PATH)

    print("------------------------------------------------------------")
    print("Eşleştirme modu aktif. Telefonunuzdan Pi'yi seçip bağlanın.")
    print("İstek geldiğinde onay ve güven sorularını yanıtlayın (Çıkış: Ctrl+C).")
    print("------------------------------------------------------------")
    try:
        GLib.MainLoop().run()
    except KeyboardInterrupt:
        write_log("INFO", "Eşleştirme modundan çıkıldı")
        print("\nEşleştirme modundan çıkıldı.")


if __name__ == "__main__":
    main()
EOF
  chmod +x /usr/local/bin/raspi-bt-pair

  printf "${CYAN}[6/6]${NC} Kilit açılıyor ve servisler başlatılıyor...\n"
  rfkill unblock bluetooth >/dev/null 2>&1 || true
  systemctl disable --now bt-agent.service >/dev/null 2>&1 || true
  rm -f /etc/systemd/system/bt-agent.service
  systemctl daemon-reload
  systemctl restart bluetooth
  sleep 2
  bluetoothctl system-alias "$BT_NAME" >/dev/null 2>&1 || true
  bluetoothctl power on >/dev/null 2>&1 || true
  systemctl enable --now bt-terminal.service

  install_global_cmd
  log_event "INFO" "Kurulum tamamlandı (ad: '$BT_NAME', sürüm: $VERSION)"

  echo ""
  printf "${GREEN}[✓] Kurulum tamamlandı!${NC} Cihaz '${BOLD}%s${NC}' adıyla RFCOMM terminal ve oturum kaydı için hazır.\n" "$BT_NAME"
  read -rp "Şimdi bir cihazla eşleştirme yapmak ister misiniz? (e/h): " DO_PAIR
  if [[ "$DO_PAIR" =~ ^[eEyY]$ ]]; then
    /usr/local/bin/raspi-bt-pair
  else
    printf "İstediğiniz zaman '${BOLD}rfterm${NC}' komutuyla menüyü açabilirsiniz.\n"
  fi
}

pair_menu() {
  if [ ! -x /usr/local/bin/raspi-bt-pair ]; then
    printf "${RED}[!] raspi-bt-pair henüz kurulu değil. Önce 1. seçenekten kurulumu yapın.${NC}\n"
    return
  fi
  echo ""
  printf "  ${BOLD}1)${NC} Etkileşimli mod (Onay ve güven sorusu sorar - önerilen)\n"
  printf "  ${BOLD}2)${NC} Otomatik mod (--auto, sormadan onaylar ve güvenir)\n"
  printf "  ${BOLD}0)${NC} İptal\n"
  echo ""
  read -rp "Seçiminiz: " pchoice
  case "$pchoice" in
    1) /usr/local/bin/raspi-bt-pair ;;
    2) /usr/local/bin/raspi-bt-pair --auto ;;
    *) return ;;
  esac
}

show_status() {
  show_banner
  printf "${BOLD}═══ SİSTEM VE SERVİS DURUMU ═══${NC}\n\n"

  local bt_name bt_power bt_disc bt_pair session_count
  bt_name=$(bluetoothctl show 2>/dev/null | awk -F': ' '/Alias:/ {print $2; exit}' || true)
  bt_power=$(bluetoothctl show 2>/dev/null | awk -F': ' '/Powered:/ {print $2; exit}' || true)
  bt_disc=$(bluetoothctl show 2>/dev/null | awk -F': ' '/Discoverable:/ {print $2; exit}' || true)
  bt_pair=$(bluetoothctl show 2>/dev/null | awk -F': ' '/Pairable:/ {print $2; exit}' || true)
  session_count=$(find "$SESSION_DIR" -maxdepth 1 -name 'session_*.log' 2>/dev/null | wc -l || echo 0)

  printf "  ${BOLD}Bluetooth Adı  :${NC} %s\n" "${bt_name:-bilinmiyor}"
  printf "  ${BOLD}Powered        :${NC} %s\n" "${bt_power:-bilinmiyor}"
  printf "  ${BOLD}Discoverable   :${NC} %s\n" "${bt_disc:-bilinmiyor}"
  printf "  ${BOLD}Pairable       :${NC} %s\n" "${bt_pair:-bilinmiyor}"
  printf "  ${BOLD}bluetooth svc  :${NC} %s\n" "$(systemctl is-active bluetooth 2>/dev/null || echo kapalı)"
  printf "  ${BOLD}bt-terminal    :${NC} %s\n" "$(systemctl is-active bt-terminal.service 2>/dev/null || echo kapalı)"
  printf "  ${BOLD}Global komut   :${NC} %s\n" "$( [ -x "$GLOBAL_BIN" ] && echo "kurulu (rfterm)" || echo kurulu_degil )"
  printf "  ${BOLD}Oturum kaydı   :${NC} %s (%s kayıtlı oturum)\n" "$SESSION_DIR" "$session_count"
  printf "  ${BOLD}Sistem logu    :${NC} %s\n" "$LOG_FILE"

  echo ""
  printf "${BOLD}─── Eşleşmiş / Kayıtlı Cihazlar ───${NC}\n"
  local devices
  devices=$(bluetoothctl devices 2>/dev/null || true)
  if [ -z "$devices" ]; then
    echo "  Kayıtlı cihaz yok."
  else
    while read -r _ mac rest; do
      [ -z "${mac:-}" ] && continue
      local trusted
      trusted=$(bluetoothctl info "$mac" 2>/dev/null | awk -F': ' '/Trusted:/ {print $2; exit}' || true)
      printf "  • %s (%s) — Trusted: %s\n" "$rest" "$mac" "${trusted:-no}"
    done <<< "$devices"
  fi
}

strip_ansi() {
  sed -r 's/\x1B\[[0-9;?]*[a-zA-Z]//g; s/\r//g' "$1"
}

logs_menu() {
  show_banner
  printf "${BOLD}═══ LOG VE OTURUM KAYITLARI ═══${NC}\n\n"
  printf "  ${BOLD}1)${NC} Son 40 uygulama/eşleştirme logu (%s)\n" "$LOG_FILE"
  printf "  ${BOLD}2)${NC} Son terminal oturum kaydını oku (yazılanlar ve çıktılar)\n"
  printf "  ${BOLD}3)${NC} Kayıtlı terminal oturumlarını listele\n"
  printf "  ${BOLD}4)${NC} Canlı RFCOMM servis logu (Ctrl+C ile çık)\n"
  printf "  ${BOLD}5)${NC} Tüm logları ve oturum kayıtlarını temizle\n"
  printf "  ${BOLD}0)${NC} Geri\n"
  echo ""
  read -rp "Seçiminiz [0-5]: " lchoice
  echo ""
  case "$lchoice" in
    1)
      if [ -s "$LOG_FILE" ]; then
        tail -n 40 "$LOG_FILE"
      else
        echo "Henüz kayıtlı uygulama logu yok."
      fi
      ;;
    2)
      local latest
      latest=$(ls -1t "${SESSION_DIR}"/session_*.log 2>/dev/null | head -n 1 || true)
      if [ -n "$latest" ] && [ -s "$latest" ]; then
        printf "${CYAN}Dosya:${NC} %s\n\n" "$latest"
        strip_ansi "$latest" | tail -n 80
      else
        echo "Henüz kayıtlı bir terminal oturumu yok."
      fi
      ;;
    3)
      if ls -1 "${SESSION_DIR}"/session_*.log >/dev/null 2>&1; then
        ls -lh -t "${SESSION_DIR}"/session_*.log
      else
        echo "Henüz kayıtlı bir terminal oturumu yok."
      fi
      ;;
    4)
      journalctl -u bt-terminal.service -n 20 -f || true
      ;;
    5)
      : > "$LOG_FILE"
      rm -f "${SESSION_DIR}"/session_*.log
      log_event "INFO" "Uygulama ve oturum logları kullanıcı tarafından temizlendi"
      printf "${GREEN}[✓] Tüm loglar ve oturum kayıtları temizlendi.${NC}\n"
      ;;
    *) return ;;
  esac
}

show_guide() {
  show_banner
  printf "${BOLD}═══ KURULUM VE KULLANIM REHBERİ ═══${NC}\n\n"
  cat <<'GUIDE'
1. HIZLI KURULUM
   • İlk kurulum   : sudo bash install.sh
   • Kurulumdan sonra herhangi bir klasörden sadece: rfterm
   • Tek satır CLI : rfterm --name raspi

   Kurulum sırasında Raspberry Pi Bluetooth adı hem
   /etc/machine-info (PRETTY_HOSTNAME), hem /etc/bluetooth/main.conf
   hem de bluetoothctl alias üzerinden kalıcı olarak ayarlanır.

2. CİHAZ EŞLEŞTİRME
   • Menüden 2. seçeneği veya doğrudan: sudo raspi-bt-pair
   • Telefonunuzdan Pi adını seçin. Ekranda gelen eşleşme kodunu
     onayladıktan sonra araç size "Bu cihaza güvenilsin mi?" diye
     sorar. "e" derseniz cihaz Trusted olarak kaydedilir ve sonraki
     bağlantılarda tekrar onay istemez.
   • Otomatik mod için: sudo raspi-bt-pair --auto

3. TELEFONDAN TERMİNALE BAĞLANMA (ANDROID / HYPEROS)
   • ÖNEMLİ: Telefonun Ayarlar > Bluetooth menüsü yalnızca ilk
     eşleştirme içindir. Oradan bağlanmaya çalışırsanız telefon Pi'yi
     ses/medya cihazı sanıp "Bağlanıyor..." ekranında takılabilir.
   • Pi görünmezse Geliştirici Seçenekleri altından
     "İsimsiz Bluetooth cihazlarını göster" ayarını açın.
   • Linux renk/imleç kodlarını (VT100) düzgün görmek için RFCOMM
     destekli bir Linux terminal uygulaması (örn. RFTERM) kullanın.
   • Uygulama içinden Bluetooth Classic > cihaz adınız seçip bağlanın.
     Ekran boş gelirse bir kez Enter tuşuna basın.

4. LOGLAMA VE OTURUM KAYDI
   • Kurulum, eşleştirme ve güven (Trusted) kararları:
     /var/log/rfterm.log
   • RFCOMM terminalde yazılan komutlar ve çıktılar (script ile):
     /var/log/rfterm-sessions/session_YYYY-AA-GG_SS-DD-SS.log
   • Menüden 4. seçenek veya CLI'dan: rfterm --logs

5. KALABALIK ORTAMDA KULLANIM & GÜVENLİK
   • Eşleştirmeyi bir kez tamamladıktan sonra tarama yapmadan
     doğrudan Eşleştirilmiş Cihazlar listesinden bağlanabilirsiniz.
   • İsterseniz cihazı gizlemek için: sudo bluetoothctl discoverable off

6. KALDIRMA / SIFIRLAMA
   • Menüden 6. seçeneği veya CLI üzerinden:
     rfterm --uninstall
GUIDE
}

uninstall_stack() {
  echo ""
  printf "${YELLOW}[!] Tüm RFCOMM servisleri, ayarlar, global 'rfterm' komutu ve eşleşmiş cihazlar silinecek.${NC}\n"
  read -rp "Devam etmek istediğinize emin misiniz? (e/h): " confirm
  if [[ ! "$confirm" =~ ^[eEyY]$ ]]; then
    echo "İşlem iptal edildi."
    return
  fi

  log_event "INFO" "Kaldırma işlemi başlatıldı"
  echo "Servisler durduruluyor ve kaldırılıyor..."
  systemctl disable --now bt-terminal.service bt-agent.service 2>/dev/null || true
  rm -f /etc/systemd/system/bt-terminal.service
  rm -f /etc/systemd/system/bt-agent.service
  rm -f /etc/systemd/system/bluetooth.service.d/override.conf
  rmdir /etc/systemd/system/bluetooth.service.d 2>/dev/null || true
  rm -f /usr/local/bin/raspi-bt-pair
  rm -f "$SESSION_BIN"
  rm -f "$GLOBAL_BIN"

  echo "Bluetooth ayarları sıfırlanıyor..."
  if [ -f /etc/bluetooth/main.conf.bak ]; then
    mv /etc/bluetooth/main.conf.bak /etc/bluetooth/main.conf
  else
    sed -i '/^Name\s*=/d; /^Class\s*=/d; /^DiscoverableTimeout\s*=/d' /etc/bluetooth/main.conf
  fi
  sed -i '/^PRETTY_HOSTNAME=/d' /etc/machine-info 2>/dev/null || true

  echo "Kayıtlı cihazlar temizleniyor..."
  while read -r _ mac _; do
    [ -n "${mac:-}" ] && bluetoothctl remove "$mac" >/dev/null 2>&1 || true
  done < <(bluetoothctl devices 2>/dev/null || true)

  systemctl daemon-reload
  systemctl restart bluetooth

  read -rp "Log dosyası ve kayıtlı oturumlar da silinsin mi? (e/h): " del_log
  if [[ "$del_log" =~ ^[eEyY]$ ]]; then
    rm -f "$LOG_FILE"
    rm -rf "$SESSION_DIR"
  else
    log_event "INFO" "Kaldırma tamamlandı (loglar ve oturum kayıtları korundu)"
  fi

  echo ""
  printf "${GREEN}[✓] Temizlik tamamlandı.${NC}\n"
  echo "Not: Telefonunuzun Bluetooth ayarlarından eski Pi kaydını da 'Unut' diyerek silin."
}

main_menu() {
  while true; do
    show_banner
    printf "  ${BOLD}1)${NC} Kurulum / Bluetooth Adını Ayarla\n"
    printf "  ${BOLD}2)${NC} Yeni Cihaz Eşleştir (raspi-bt-pair)\n"
    printf "  ${BOLD}3)${NC} Durum Kontrolü ve Kayıtlı Cihazlar\n"
    printf "  ${BOLD}4)${NC} Loglar ve Terminal Oturum Kayıtları\n"
    printf "  ${BOLD}5)${NC} Kurulum ve Kullanım Rehberi\n"
    printf "  ${BOLD}6)${NC} Kaldır ve Sistemi Sıfırla\n"
    printf "  ${BOLD}0)${NC} Çıkış\n"
    echo ""
    read -rp "Seçiminiz [0-6]: " choice
    case "$choice" in
      1) install_stack; pause_prompt ;;
      2) pair_menu; pause_prompt ;;
      3) show_status; pause_prompt ;;
      4) logs_menu; pause_prompt ;;
      5) show_guide; pause_prompt ;;
      6) uninstall_stack; pause_prompt ;;
      0) echo "Çıkılıyor..."; exit 0 ;;
      *) printf "${RED}Geçersiz seçim.${NC}\n"; sleep 1 ;;
    esac
  done
}

# CLI parametreleri
CLI_MODE=""
CLI_NAME=""
ORIG_ARGS=("$@")
while [[ "$#" -gt 0 ]]; do
  case "$1" in
    -n|--name)
      CLI_NAME="${2:-}"
      CLI_MODE="install"
      shift
      ;;
    --uninstall)
      CLI_MODE="uninstall"
      ;;
    --logs)
      CLI_MODE="logs"
      ;;
    --guide|--help|-h)
      show_guide
      exit 0
      ;;
    --status)
      show_status
      exit 0
      ;;
    --version|-v)
      echo "RFCOMM Bridge $VERSION (created by $AUTHOR)"
      exit 0
      ;;
  esac
  shift
done

require_root "${ORIG_ARGS[@]}"

case "$CLI_MODE" in
  install)
    show_banner
    install_stack "$CLI_NAME"
    ;;
  uninstall)
    show_banner
    uninstall_stack
    ;;
  logs)
    logs_menu
    ;;
  *)
    main_menu
    ;;
esac