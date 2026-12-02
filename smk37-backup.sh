#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (C) 2026 Anıl Öner
#
# SMK-37 Pro: the first full flash backup, one command (Linux).
# SMK-37 Pro: ilk tam flash yedeği, tek komut (Linux).
#
#   bash smk37-backup.sh              the Skiff package is fetched by itself / Skiff paketi kendisi indirilir
#   bash smk37-backup.sh FILE.fwsc    a skiff-X.Y.Z-smk37.fwsc you downloaded / elle indirdiğin paket
#   bash smk37-backup.sh --info       only show the running firmware / sadece çalışan firmware'i göster
#
# Messages are Turkish when LANG starts with "tr", English otherwise (SMK_LANG=en|tr overrides).
# LANG "tr" ile başlıyorsa mesajlar Türkçe, değilse İngilizce (SMK_LANG=en|tr ile değiştirilebilir).
#
# Needs: Linux, git, python3 (+ venv), curl, cmp, lsblk, sudo, internet. The keyboard on, on a USB data cable.
# THIS SCRIPT WRITES NOTHING TO THE KEYBOARD'S FLASH: it only enters the chip's boot mode and reads.
# BU SCRIPT KLAVYENİN FLASH'INA HİÇBİR ŞEY YAZMAZ: sadece çipin boot moduna alır ve okur.
#
# Tested on one SMK-37 Pro running M-VAVE V016 (Zorin OS, 27 Nov 2026). SMK-37 Pro only.

# shellcheck disable=SC1112,SC2209  # (Turkish apostrophes in messages; L=tr is a string)
set -uo pipefail   # no set -e on purpose: every step's failure is caught below

WORK="${SMK_WORK:-$HOME/smk37}"
VENV="$WORK/.venv"
PY="$VENV/bin/python"
OUT="$HOME/smk37-backup-$(date +%Y%m%d-%H%M)"
INFO_ONLY=0; [ "${1:-}" = "--info" ] && { INFO_ONLY=1; shift; }

case "${SMK_LANG:-${LANG:-en}}" in tr*) L=tr ;; *) L=en ;; esac
t() { if [ "$L" = tr ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }   # t "english" "türkçe"
ok()   { printf "\n\033[1;32m>> %s\033[0m\n" "$1"; }
bad()  { printf "\n\033[1;31m!! %s\033[0m\n" "$1"; }
stop() { bad "$1"; t "Nothing was written to the keyboard." "Klavyeye hiçbir şey yazılmadı."; echo; exit 1; }

# ---------- 1. checks ----------
ok "1/8  $(t 'Checks' 'Ön kontroller')"
for k in git python3 curl cmp lsblk sudo; do
  command -v "$k" >/dev/null || stop "$(t "'$k' not found. Install it (Debian/Ubuntu: sudo apt install $k, Fedora: sudo dnf install $k)." \
                                         "'$k' bulunamadı. Kur (Debian/Ubuntu/Zorin: sudo apt install $k, Fedora: sudo dnf install $k).")"
done
python3 -c "import venv, ensurepip" 2>/dev/null \
  || stop "$(t 'python3 venv is missing (Debian/Ubuntu: sudo apt install python3-venv).' \
              'python3 venv modülü eksik (Debian/Ubuntu/Zorin: sudo apt install python3-venv).')"

# ---------- 2. tools ----------
ok "2/8  $(t 'Fetching the tools' 'Araçlar indiriliyor') ($WORK)"
mkdir -p "$WORK" && cd "$WORK" || stop "$(t 'Cannot create the work folder' 'Çalışma klasörü oluşturulamadı')"
[ -d skiff ]         || git clone -q --depth 1 https://github.com/illuminus5/skiff         || stop "$(t 'Cannot fetch Skiff' 'Skiff indirilemedi')"
[ -d jl-uboot-tool ] || git clone -q --depth 1 https://github.com/kagaimiq/jl-uboot-tool || stop "$(t 'Cannot fetch jl-uboot-tool' 'jl-uboot-tool indirilemedi')"

# ---------- 3. Python environment (the system's Python is left alone) ----------
ok "3/8  $(t 'A separate Python environment (venv)' 'Ayrı Python ortamı (venv)')"
[ -x "$PY" ] || python3 -m venv "$VENV" || stop "$(t 'Cannot create the venv' 'venv oluşturulamadı')"
"$PY" -m pip install -q --upgrade pip
"$PY" -m pip install -q mido python-rtmidi \
  || stop "$(t 'Cannot install mido / python-rtmidi. Install the ALSA headers (Debian/Ubuntu: sudo apt install libasound2-dev, Fedora: sudo dnf install alsa-lib-devel) and run again.' \
              'mido / python-rtmidi kurulamadı. ALSA başlıklarını kur (Debian/Ubuntu/Zorin: sudo apt install libasound2-dev, Fedora: sudo dnf install alsa-lib-devel), sonra tekrar çalıştır.')"
if [ -f jl-uboot-tool/requirements.txt ]; then
  "$PY" -m pip install -q -r jl-uboot-tool/requirements.txt || stop "$(t 'Cannot install jl-uboot-tool requirements' 'jl-uboot-tool bağımlılıkları kurulamadı')"
fi

# ---------- 4. the running firmware (read only) ----------
ok "4/8  $(t 'Reading the keyboard firmware' 'Klavyenin firmware sürümü okunuyor')"
cd "$WORK/skiff" || stop "skiff?"
INFO="$("$PY" tools/fm1_install.py --info 2>&1)"; echo "$INFO"
case "$INFO" in
  *"update loader"*) stop "$(t 'The keyboard is in update mode. Power it off and on, then run again.' \
                               'Klavye güncelleme modunda. Kapatıp aç, sonra tekrar çalıştır.')" ;;
  *"Elite"*|*"MKE-P37"*|*"STARRY"*) stop "$(t 'This is not an SMK-37 Pro. This script is for the Pro only (see the README for the others).' \
                                              'Bu klavye SMK-37 Pro değil. Bu script sadece Pro için (diğerleri için README).')" ;;
  *"SMK-37 Pro_016"*"[running]"*) t '✓ SMK-37 Pro, M-VAVE V016 running' '✓ SMK-37 Pro, M-VAVE V016 çalışıyor'; echo ;;
  *"SMK-37 Pro_0"*) stop "$(t 'The keyboard is older than V016. Update it to V016 with M-VAVE’s updater first.' \
                              'Klavye V016’dan eski. Önce M-VAVE’in güncelleyicisiyle V016’ya güncelle.')" ;;
  *"SMK-37 Pro_"*"[running]"*)    t '✓ SMK-37 Pro with a custom firmware: the backup still holds the unit-unique ranges (README, method B)' \
                                    '✓ SMK-37 Pro, özel firmware kurulu: yedek yine de cihaza özel alanları içerir (README, yöntem B)'; echo ;;
  *) stop "$(t 'Keyboard not found. Is it on, on a USB data cable (not a charge-only one), with no other program using its MIDI port?' \
              'Klavye bulunamadı. Açık mı, USB veri kablosuyla mı bağlı (şarj kablosu değil), MIDI portunu başka program kullanıyor mu?')" ;;
esac
[ "$INFO_ONLY" = 1 ] && { ok "$(t 'Info only: done.' 'Sadece sürüm kontrolü: bitti.')"; exit 0; }
mkdir -p "$OUT" || stop "$(t 'Cannot create the backup folder' 'Yedek klasörü oluşturulamadı')"

# ---------- 5. the Skiff package (only to reach boot mode) ----------
ok "5/8  $(t 'Skiff package (.fwsc), only to reach the boot mode' 'Skiff paketi (.fwsc), sadece boot moduna geçmek için')"
FWSC=""
if [ $# -ge 1 ]; then
  FWSC="$(readlink -f "$1")"; [ -f "$FWSC" ] || stop "$(t "No such file: $1" "Dosya yok: $1")"
else
  # Skiff's packages live in the gh-pages branch, folder firmware/
  [ -d "$WORK/skiff-pages" ] || git clone -q --depth 1 -b gh-pages https://github.com/illuminus5/skiff "$WORK/skiff-pages" \
    || stop "$(t 'Cannot fetch the Skiff packages' 'Skiff paketleri indirilemedi')"
  FWSC="$(ls "$WORK"/skiff-pages/firmware/skiff-*-smk37.fwsc 2>/dev/null | sort -V | tail -n1)"
  [ -n "$FWSC" ] || stop "$(t 'No Pro package found. Download skiff-X.Y.Z-smk37.fwsc from https://illuminus5.github.io/skiff/ and give it as the argument.' \
                              'Pro paketi bulunamadı. https://illuminus5.github.io/skiff/ adresinden skiff-X.Y.Z-smk37.fwsc indir ve argüman olarak ver.')"
fi
echo "$(t 'Package' 'Paket'): $(basename "$FWSC")"
case "$(basename "$FWSC" | tr 'A-Z' 'a-z')" in
  *elite*|*mke*|*p37*|*starry*) stop "$(t 'This package is not for the Pro. Use skiff-X.Y.Z-smk37.fwsc.' \
                                          'Bu paket Pro için değil. skiff-X.Y.Z-smk37.fwsc kullan.')" ;;
  *-smk37.fwsc) : ;;
  *) stop "$(t 'Unexpected file name (skiff-X.Y.Z-smk37.fwsc expected).' 'Dosya adı beklenen biçimde değil (skiff-X.Y.Z-smk37.fwsc).')" ;;
esac
grep -qa "SMK-37 Pro_" "$FWSC" || stop "$(t "The file has no 'SMK-37 Pro' identity." "Dosyada 'SMK-37 Pro' kimliği yok.")"

# ---------- 6. boot mode ----------
ok "6/8  $(t 'Entering the boot mode (no firmware is WRITTEN)' 'Boot moduna geçiliyor (firmware YAZILMIYOR)')"
t 'Loading the sg module (for /dev/sg*; sudo may ask for your password)' 'sg modülü yükleniyor (/dev/sg* için; sudo şifre isteyebilir)'; echo
sudo modprobe sg || stop "$(t 'Cannot load the sg module' 'sg modülü yüklenemedi')"
BEFORE="$(ls /dev/sg* 2>/dev/null | sort)"
echo
t "fm1_install.py will ask: 'Start this package's update loader ... [y/N]'  ->  type y, Enter." \
  "fm1_install.py soracak: 'Start this package's update loader ... [y/N]'  ->  y yaz, Enter."; echo
t "(It says the device stays in update mode: after the backup, power the keyboard off and on.)" \
  "(Cihazın güncelleme modunda kalacağını söyler: yedekten sonra klavyeyi kapatıp aç.)"; echo
read -rp "$(t 'Ready? Enter (Ctrl+C to stop) ' 'Hazır mısın? Enter (vazgeçmek için Ctrl+C) ')"
cd "$WORK/skiff" || stop "skiff?"
"$PY" tools/fm1_install.py --uboot "$FWSC" || stop "$(t 'fm1_install.py --uboot failed' 'fm1_install.py --uboot başarısız')"

t 'Waiting for the WL82 UBOOT1.00 disk (30 s at most)...' 'WL82 UBOOT1.00 diski bekleniyor (en fazla 30 sn)...'; echo
t 'If the system offers to FORMAT or initialise this disk: CANCEL.' 'Sistem bu diski BİÇİMLENDİRMEYİ ya da başlatmayı önerirse: İPTAL ET.'; echo
DEV=""
for _ in $(seq 1 30); do
  AFTER="$(ls /dev/sg* 2>/dev/null | sort)"
  DEV="$(comm -13 <(echo "$BEFORE") <(echo "$AFTER") | head -n1)"
  [ -n "$DEV" ] && break
  sleep 1
done
if [ -z "$DEV" ]; then   # no new node: look for UBOOT / WL82 in vendor and model
  for s in /sys/class/scsi_generic/sg*; do
    [ -e "$s" ] || continue
    if cat "$s/device/vendor" "$s/device/model" 2>/dev/null | grep -qiE "UBOOT|WL82"; then DEV="/dev/$(basename "$s")"; fi
  done
fi
echo; t 'USB disks:' 'USB diskler:'; echo
lsblk -d -o NAME,TRAN,VENDOR,MODEL,SIZE | grep -iE "NAME|usb" || true
[ -n "$DEV" ] || stop "$(t "Boot disk not found. Send the output of 'lsblk -d -o NAME,TRAN,VENDOR,MODEL,SIZE' and 'ls -l /dev/sg*', then power the keyboard off and on." \
                           "Boot diski bulunamadı. 'lsblk -d -o NAME,TRAN,VENDOR,MODEL,SIZE' ve 'ls -l /dev/sg*' çıktısını paylaş, sonra klavyeyi kapatıp aç.")"
M="$(cat /sys/class/scsi_generic/"$(basename "$DEV")"/device/{vendor,model} 2>/dev/null | tr -s ' \n' ' ')"
echo "$(t 'Device' 'Cihaz'): $DEV  ($M)"
read -rp "$(t "Is this the WL82 / UBOOT device? Type 'yes' if sure: " "Bu WL82 / UBOOT cihazı mı? Eminsen 'evet' yaz: ")" ANS
case "$ANS" in yes|evet) : ;; *) stop "$(t 'Not confirmed. Power the keyboard off and on.' 'Onay verilmedi. Klavyeyi kapatıp aç.')" ;; esac

# ---------- 7. read twice (read only) ----------
ok "7/8  $(t 'Reading the flash twice (sudo may ask for your password)' 'Flash iki kez okunuyor (sudo şifre isteyebilir)')"
cd "$WORK/jl-uboot-tool" || stop "jl-uboot-tool?"
for n in 1 2; do
  sudo "$PY" jluboottool.py --device "$DEV" "read 0 0x100000 $OUT/smk37-backup-$n.bin" \
    || { compgen -G "$OUT/*.bin" >/dev/null && sudo chown "$(id -u):$(id -g)" "$OUT"/*.bin
         stop "$(t "Read $n failed. Power the keyboard off and on." "$n. okuma başarısız. Klavyeyi kapatıp aç.")"; }
done
compgen -G "$OUT/*.bin" >/dev/null && sudo chown "$(id -u):$(id -g)" "$OUT"/*.bin

# ---------- 8. check ----------
ok "8/8  $(t 'Check' 'Kontrol')"
cd "$OUT" || stop "?"
GOOD=1
for f in smk37-backup-1.bin smk37-backup-2.bin; do
  if [ -f "$f" ]; then
    b="$(stat -c %s "$f")"
    if [ "$b" = "1048576" ]; then echo "✓ $f: 1048576 B"; else echo "✗ $f: $b B (1048576)"; GOOD=0; fi
  else echo "✗ $f ?"; GOOD=0; fi
done
if cmp -s smk37-backup-1.bin smk37-backup-2.bin; then t '✓ both reads identical' '✓ iki okuma birebir aynı'; echo
else t '✗ the reads differ' '✗ okumalar farklı'; echo; GOOD=0; fi
if dd if=smk37-backup-1.bin bs=1 skip=$((0xC1224)) count=7 2>/dev/null | grep -q trimdat; then
  t '✓ calibration marker (trimdat) at 0xC1224' '✓ kalibrasyon işareti (trimdat) 0xC1224’te'; echo
elif grep -qa trimdat smk37-backup-1.bin; then
  t '! trimdat found, but not at 0xC1224: ask before you trust it' '! trimdat var ama 0xC1224’te değil: güvenmeden önce sor'; echo; GOOD=0
else
  t '✗ no trimdat at all' '✗ trimdat hiç yok'; echo; GOOD=0
fi
sha256sum smk37-backup-*.bin > SHA256.txt 2>/dev/null
echo "$INFO" > DEVICE-INFO.txt

echo
t 'Now power the keyboard OFF and ON. If no USB device shows up, restart the computer too.' \
  'Şimdi klavyeyi KAPATIP AÇ. Hiç USB cihaz görünmezse bilgisayarı da yeniden başlat.'; echo
if [ "$GOOD" = 1 ]; then
  ok "$(t 'BACKUP READY' 'YEDEK HAZIR'): $OUT"
  t 'Copy the folder to a USB stick or cloud as well. Never share it, never write it to another unit.' \
    'Klasörü bir USB belleğe ya da buluta da kopyala. Kimseyle paylaşma, başka cihaza yazma.'; echo
else
  bad "$(t 'A check failed. Do NOT install anything on the keyboard; read again or ask.' \
           'Bir kontrol geçmedi. Klavyeye HİÇBİR ŞEY yükleme; tekrar oku ya da sor.')"
  exit 2
fi
