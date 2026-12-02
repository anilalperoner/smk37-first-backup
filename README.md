# SMK-37 Pro: the first full flash backup

**[Türkçe](README.tr.md)**

You just got an **M-VAVE SMK-37 Pro** and want to try a custom firmware (Skiff, CHOPPAH, YANKI, AMB-1 ...).
Do this first: read the keyboard's whole 1 MiB flash, twice, and keep it. One command on Linux.

Unofficial; not affiliated with M-VAVE. Tested on one SMK-37 Pro (M-VAVE V016, Zorin OS, 27 Nov 2026).

## Why

The flash holds two things that no download can give back:

| Range | What | Why it matters |
|---|---|---|
| `0xC0000–0xC0FFF` | BTIF: Bluetooth pairing | made on your unit |
| `0xC1000–0xC1FFF` | USRTRIM: the factory calibration of keys, pads and faders (`trimdat` at `0xC1224`) | measured at the factory, for your unit |
| `0xFF000–0xFFFFF` | key_mac | unique to your unit |

A correct custom firmware never writes these ranges, and the official package puts everything else back.
The backup is the insurance for the day something goes wrong anyway. **It is only good for your own unit.**

## What you need

- A Linux computer (Debian/Ubuntu/Zorin or Fedora tested). Windows: see [manual steps](#manual-steps).
- The keyboard on **M-VAVE V016** (`SMK-37 Pro_016`; older ones: update with M-VAVE's updater first), on a
  **USB data cable** (not a charge-only one). Close every program that uses its MIDI port (DAW, browser tabs).
- `git`, `python3` with `venv`, `curl`, `sudo` and internet. The script puts its Python packages in a separate
  venv (`~/smk37/.venv`) and leaves the system's Python alone.

## Run it

```sh
git clone https://github.com/anilalperoner/smk37-first-backup
cd smk37-first-backup
bash smk37-backup.sh --info      # only reads the running firmware: should say SMK-37 Pro_016 [running]
bash smk37-backup.sh             # the backup
```

Messages follow your system language (Turkish or English; `SMK_LANG=en` or `tr` to choose).

What it does, step by step (8 steps, **nothing is written to the flash**):

1. Checks the tools.
2. Clones [Skiff](https://github.com/illuminus5/skiff) (for its installer) and
   [jl-uboot-tool](https://github.com/kagaimiq/jl-uboot-tool) into `~/smk37`.
3. Makes the venv and installs `mido`, `python-rtmidi` and jl-uboot-tool's requirements.
4. Reads the running firmware (`fm1_install.py --info`) and stops on anything that is not an SMK-37 Pro.
5. Takes Skiff's SMK-37 Pro package (`skiff-X.Y.Z-smk37.fwsc`). It is used **only to reach the boot mode**: you
   can give your own copy as the argument (`bash smk37-backup.sh skiff-2.7.2-smk37.fwsc`).
6. Runs `fm1_install.py --uboot`: the stock app accepts the package and starts its update loader, which is sent the
   UBOOT key. The app area is not touched. The keyboard comes back as a USB disk **`WL82 UBOOT1.00`**. The script
   finds it by comparing `/dev/sg*` before and after, shows it and waits for you to type `yes`.
   **If your desktop offers to format or initialise that disk: cancel.**
7. Reads the flash twice with jl-uboot-tool (`read 0 0x100000`).
8. Checks: both files 1 048 576 bytes, identical, `trimdat` at `0xC1224`. Writes `SHA256.txt` and `DEVICE-INFO.txt`.

Then **power the keyboard off and on**. It stays in update mode until then (the update record is still there).
After the power cycle the stock firmware starts as before.

You get `~/smk37-backup-DATE-TIME/`:

| File | |
|---|---|
| `smk37-backup-1.bin` | the whole flash: this is the backup |
| `smk37-backup-2.bin` | the second read, identical: proves the read was clean |
| `SHA256.txt` | fingerprints, to check the copies later |
| `DEVICE-INFO.txt` | which firmware was running |

Check any copy with `bash smk37-verify.sh FOLDER` ([below](#check-a-backup-later)).

**Keep the folder in at least two places** (a USB stick, a cloud drive). Do not share it, do not upload it to a
repository, do not write it to another keyboard.

## Already on a custom firmware? (method B)

If the keyboard already runs a custom firmware, a backup is still worth making: the unit-unique ranges are still
there (a correct port never writes them); only the stock app area is gone, and the stock package restores that.

- The script accepts a running `SMK-37 Pro_9xx` / Skiff identity and tries the same way. Whether the running
  firmware accepts Skiff's package and its loader takes the UBOOT key depends on that firmware: tested here only
  from the stock V016. If step 6 fails, go back to V016 first, or use the firmware's own way below.
- Or enter the boot mode from the firmware itself, then read by hand ([manual steps](#manual-steps), from step 3):
  - SLOOP-based firmware: hold OCTAVE- + OCTAVE+ for 5 s while stopped, or `uboot yes` in the USB serial console.
  - fm1-base based firmware (CHOPPAH, YANKI): REC held at power-on enters the chip's update mode (in the board
    layer's code; not tried on our unit yet).

## Manual steps

The same as the script, from the [port kit's guide](https://github.com/genkigenki/fm1-to-smk37/blob/main/docs/02-update-and-recovery.md), section 3:

1. `git clone https://github.com/illuminus5/skiff` and `git clone https://github.com/kagaimiq/jl-uboot-tool`,
   `pip install mido python-rtmidi` (and jl-uboot-tool's requirements), in a venv.
2. In `skiff/`: `python3 tools/fm1_install.py --uboot skiff-X.Y.Z-smk37.fwsc`, answer `y`.
3. Find the `WL82 UBOOT1.00` device: `/dev/sgN` on Linux (`sudo modprobe sg`, then `lsscsi -g` or compare
   `ls /dev/sg*`), `\\.\PhysicalDriveN` on Windows (Disk Management; run the shell as administrator).
4. In `jl-uboot-tool/`, twice:
   ```
   sudo python3 jluboottool.py --device /dev/sgN "read 0 0x100000 smk37-backup-1.bin"
   sudo python3 jluboottool.py --device /dev/sgN "read 0 0x100000 smk37-backup-2.bin"
   ```
5. Check: `ls -l` (1048576 each), `cmp smk37-backup-1.bin smk37-backup-2.bin` (no output), 
   `xxd -s 0xC1224 -l 7 smk37-backup-1.bin` (shows `trimdat`). If any check fails, read again.
6. Power-cycle the keyboard. Keep the dump in two places.

## Check a backup later

```sh
bash smk37-verify.sh ~/smk37-backup-20261127-1642      # a backup folder
bash smk37-verify.sh /media/usb/smk37-backup-1.bin      # or a single copy (a USB stick, a download from the cloud)
```

Reads only, needs no keyboard: 1 MiB, the two copies identical, `SHA256.txt` still matching, `trimdat` at
`0xC1224`, the calibration and boot sectors not blank. Run it on every copy you keep, now and then, and before you
ever write anything back.

## Troubleshooting

Problems met on a real unit, and what fixed them:

| You see | Do |
|---|---|
| `Keyboard not found` / the installer finds no port | A charge-only USB cable, or another program holds the MIDI port (a DAW, a browser tab with Web MIDI): use a data cable, close them. |
| `needs mido and python-rtmidi` | The venv is not active, or the packages are missing: `source ~/smk37/.venv/bin/activate`, or `pip install mido python-rtmidi`. Building `python-rtmidi` needs the ALSA headers (`libasound2-dev` / `alsa-lib-devel`). |
| `older than V016` | Update with M-VAVE's own updater first (the stock tools refuse older firmware). |
| The screen says UPDATE MODE / the computer sees "… Update" | The update record is still there: power-cycle; if it stays, run the same install again, or install the stock V016 package. |
| `Boot disk not found` | `sudo modprobe sg`, then `lsscsi -g` (or `ls /dev/sg*` before and after) to see the new `/dev/sgN`; give it by hand. |
| The desktop offers to format `WL82 UBOOT1.00` | **Cancel.** It is the chip's boot mode, not a disk. |
| The reads differ, or no `trimdat` | Read again. Another cable or USB port helps. Never keep a dump that fails the checks. |
| No USB device at all after the backup | Power the keyboard off and on; if the computer still sees nothing, restart the computer. |

## Using the backup later

Most of the time you never write it back.

| Situation | What to do |
|---|---|
| Back to the stock firmware | No backup needed: install M-VAVE's `SMK-37 Pro_016.fwsc` with the custom firmware's installer (or M-VAVE's updater). |
| An install stopped halfway | Power-cycle, run the same install again: the loader resumes. |
| Stock app area damaged, keyboard stuck in boot mode | Write only `0x4000–0x9CFFF` from your dump in the boot mode (below), or install the stock package. |
| Calibration or Bluetooth data damaged (rare) | Write back only that range (`0xC0000–0xC1FFF`) from **your own** dump. |

Writing in the boot mode, the port kit's rules: whole 4 KiB sectors; erase, write, read back and compare.

```sh
# cut the app area from your dump
dd if=smk37-backup-1.bin of=app-area.bin bs=4096 skip=4 count=153     # 0x4000 .. 0x9CFFF
sudo python3 jluboottool.py --device /dev/sgN --chip wl82 "erase 0x4000 0x99000"
sudo python3 jluboottool.py --device /dev/sgN --chip wl82 "write 0x4000 app-area.bin"
sudo python3 jluboottool.py --device /dev/sgN --chip wl82 "read 0x4000 0x99000 check.bin"
cmp app-area.bin check.bin
```

**Never write the whole 1 MiB file back blindly, and never write `0x0000–0x3FFF`.**

## Other models

Elite, MKE-P37 and Starrykey 37 Play: this script stops on them. The way is the same
(another model's Skiff package: `skiff-X.Y.Z-smk37-elite.fwsc`, `-mke`, `-starry`), but it is untested here.
Follow the manual steps with your model's package, and say so in an issue if it works.

## Next

- [smk37-porting-guide](https://github.com/anilalperoner/smk37-porting-guide): bringing an FM-1 firmware to the SMK-37
- [hello-smk37](https://github.com/anilalperoner/hello-smk37): a starter firmware that reads every control
- [smk37-switch](https://github.com/anilalperoner/smk37-switch): move between firmwares safely
- [awesome-smk37](https://github.com/anilalperoner/awesome-smk37): every SMK-37 firmware, tool and document

## Credits and licence

The method is from genkigenki's [fm1-to-smk37](https://github.com/genkigenki/fm1-to-smk37) port kit; the tools are
[Skiff](https://github.com/illuminus5/skiff) (illuminus5) and [jl-uboot-tool](https://github.com/kagaimiq/jl-uboot-tool)
(kagaimiq). Script and text by Anıl Öner ([aniloner.com](https://aniloner.com)), MPL-2.0 ([LICENSE](LICENSE)).
No M-VAVE material is in this repository. Use at your own risk.
