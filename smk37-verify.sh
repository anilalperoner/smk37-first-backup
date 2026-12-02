#!/usr/bin/env bash
# SPDX-License-Identifier: MPL-2.0
# Copyright (C) 2026 Anıl Öner
#
# Checks an SMK-37 flash backup you already have. Reads only; needs no keyboard.
# Elindeki bir SMK-37 flash yedeğini kontrol eder. Sadece okur; klavye gerekmez.
#
#   bash smk37-verify.sh ~/smk37-backup-20261127-1642        a backup folder / yedek klasörü
#   bash smk37-verify.sh smk37-backup-1.bin [smk37-backup-2.bin]
#
# Checks: 1 MiB each; two copies identical; SHA256.txt (if there) still matches; the calibration marker
# "trimdat" at 0xC1224; the unit-unique ranges not blank (all 0xFF or all 0x00).
# Exit 0: all good. 1: a check failed. 2: wrong use.
# Messages: Turkish when LANG starts with "tr", English otherwise (SMK_LANG=en|tr overrides).

# shellcheck disable=SC1112,SC2209  # (Turkish apostrophes in messages; L=tr is a string)
set -uo pipefail
case "${SMK_LANG:-${LANG:-en}}" in tr*) L=tr ;; *) L=en ;; esac
t() { if [ "$L" = tr ]; then printf '%s' "$2"; else printf '%s' "$1"; fi; }
okl()  { printf '\033[1;32m✓\033[0m %s\n' "$1"; }
badl() { printf '\033[1;31m✗\033[0m %s\n' "$1"; GOOD=0; }
GOOD=1

[ $# -ge 1 ] || { t "Usage: bash smk37-verify.sh BACKUP-FOLDER | FILE.bin [FILE2.bin]" \
                    "Kullanım: bash smk37-verify.sh YEDEK-KLASÖRÜ | DOSYA.bin [DOSYA2.bin]"; echo; exit 2; }
for k in sha256sum cmp od; do
  command -v "$k" >/dev/null || { echo "$k ?"; exit 2; }
done

SUMS=""
if [ -d "$1" ]; then
  D="$1"
  FILES=()
  for f in "$D"/smk37-backup-*.bin "$D"/smk37-dump-*.bin; do [ -f "$f" ] && FILES+=("$f"); done
  [ -f "$D/SHA256.txt" ] && SUMS="$D/SHA256.txt"
else
  FILES=("$@")
  [ -f "$(dirname "$1")/SHA256.txt" ] && SUMS="$(dirname "$1")/SHA256.txt"
fi
[ "${#FILES[@]}" -ge 1 ] || { t "No backup files (smk37-backup-*.bin) found." "Yedek dosyası (smk37-backup-*.bin) bulunamadı."; echo; exit 2; }

hexat() { od -An -tx1 -v -j "$2" -N "$3" "$1" | tr -d ' \n'; }   # FILE OFFSET COUNT -> hex
blank() {   # FILE OFFSET COUNT: 0 when the range is all 0xFF or all 0x00
  local h; h="$(hexat "$1" "$2" "$3")"
  [ -z "${h//f/}" ] || [ -z "${h//0/}" ]
}

for f in "${FILES[@]}"; do
  echo
  echo "== $(basename "$f")"
  [ -f "$f" ] || { badl "$(t 'no such file' 'dosya yok')"; continue; }
  s="$(stat -c %s "$f" 2>/dev/null || wc -c < "$f")"
  if [ "$s" = "1048576" ]; then okl "1048576 B (1 MiB)"; else badl "$s B ($(t 'must be 1048576' '1048576 olmalı'))"; continue; fi
  if [ "$(hexat "$f" $((0xC1224)) 7)" = "7472696d646174" ]; then
    okl "$(t 'calibration marker trimdat at 0xC1224' 'kalibrasyon işareti trimdat 0xC1224’te')"
  elif grep -qa trimdat "$f"; then
    badl "$(t 'trimdat found, but not at 0xC1224' 'trimdat var ama 0xC1224’te değil')"
  else
    badl "$(t 'no trimdat: the calibration is not in this file' 'trimdat yok: bu dosyada kalibrasyon yok')"
  fi
  if blank "$f" $((0xC1000)) 4096; then badl "$(t 'calibration sector 0xC1000 is blank' 'kalibrasyon sektörü 0xC1000 boş')"
  else okl "$(t 'calibration sector 0xC1000 holds data' 'kalibrasyon sektörü 0xC1000 dolu')"; fi
  if blank "$f" 0 16384; then badl "$(t 'boot area 0x0000-0x3FFF is blank' 'boot alanı 0x0000-0x3FFF boş')"
  else okl "$(t 'boot area 0x0000-0x3FFF holds data' 'boot alanı 0x0000-0x3FFF dolu')"; fi
  if grep -qa "SMK-37 Pro_016" "$f"; then
    echo "  $(t 'stock V016 app area inside (method A backup)' 'içinde stok V016 uygulama alanı var (yöntem A yedeği)')"
  fi
  if [ -n "$SUMS" ]; then
    want="$(grep " \*\?$(basename "$f")\$" "$SUMS" | cut -d' ' -f1)"
    got="$(sha256sum "$f" | cut -d' ' -f1)"
    if [ -z "$want" ]; then echo "  $(t 'not listed in SHA256.txt' 'SHA256.txt içinde yok')"
    elif [ "$want" = "$got" ]; then okl "$(t 'matches SHA256.txt' 'SHA256.txt ile aynı')"
    else badl "$(t 'DOES NOT match SHA256.txt: this copy changed since the backup' 'SHA256.txt ile UYMUYOR: bu kopya yedekten sonra değişmiş')"; fi
  fi
done

if [ "${#FILES[@]}" -ge 2 ]; then
  echo
  if cmp -s "${FILES[0]}" "${FILES[1]}"; then okl "$(t 'the two copies are identical' 'iki kopya birebir aynı')"
  else badl "$(t 'the two copies differ' 'iki kopya farklı')"; fi
fi

echo
if [ "$GOOD" = 1 ]; then
  ok="$(t 'BACKUP OK' 'YEDEK SAĞLAM')"; printf '\033[1;32m>> %s\033[0m\n' "$ok"; exit 0
else
  bad="$(t 'A CHECK FAILED: do not rely on this copy; use another copy or read the flash again' \
           'BİR KONTROL GEÇMEDİ: bu kopyaya güvenme; başka bir kopyayı kullan ya da flash’ı yeniden oku')"
  printf '\033[1;31m!! %s\033[0m\n' "$bad"; exit 1
fi
