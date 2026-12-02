# SMK-37 Pro: ilk tam flash yedeği

**[English](README.md)**

Yeni bir **M-VAVE SMK-37 Pro** aldın ve özel bir firmware (Skiff, CHOPPAH, YANKI, AMB-1 ...) denemek istiyorsun.
Önce şunu yap: klavyenin 1 MiB'lık flash'ının tamamını iki kez oku ve sakla. Linux'ta tek komut.

Resmi değildir, M-VAVE ile bağı yoktur. Bir SMK-37 Pro'da denendi (M-VAVE V016, Zorin OS, 27 Kasım 2026).

## Neden

Flash'ta hiçbir indirmenin geri getiremeyeceği iki şey var:

| Alan | Ne | Neden önemli |
|---|---|---|
| `0xC0000–0xC0FFF` | BTIF: Bluetooth eşleşmeleri | senin cihazında oluştu |
| `0xC1000–0xC1FFF` | USRTRIM: tuş, pad ve faderlerin fabrika kalibrasyonu (`0xC1224`'te `trimdat`) | fabrikada senin cihazın için ölçüldü |
| `0xFF000–0xFFFFF` | key_mac | cihaza özel |

Doğru yazılmış bir özel firmware bu alanlara hiç yazmaz, geri kalan her şeyi de resmi paket geri getirir. Yedek,
yine de bir şeyler ters giderse diye sigorta. **Sadece kendi cihazında işe yarar.**

## Gerekenler

- Linux bilgisayar (Debian/Ubuntu/Zorin ve Fedora denendi). Windows için [elle adımlar](#elle-adımlar).
- Klavye **M-VAVE V016**'da (`SMK-37 Pro_016`; daha eskiyse önce M-VAVE'in güncelleyicisiyle güncelle), **USB veri
  kablosuyla** bağlı (sadece şarj eden kablo olmaz). MIDI portunu kullanan her programı kapat (DAW, tarayıcı sekmeleri).
- `git`, `venv` modülüyle `python3`, `curl`, `sudo` ve internet. Script Python paketlerini ayrı bir venv'e
  (`~/smk37/.venv`) kurar, sistemin Python'una dokunmaz.

## Çalıştır

```sh
git clone https://github.com/anilalperoner/smk37-first-backup
cd smk37-first-backup
bash smk37-backup.sh --info      # sadece çalışan firmware'i okur: SMK-37 Pro_016 [running] yazmalı
bash smk37-backup.sh             # yedek
```

Mesajlar sistem diline göre Türkçe ya da İngilizce çıkar (seçmek için `SMK_LANG=tr` ya da `en`).

Adım adım ne yapar (8 adım, **flash'a hiçbir şey yazılmaz**):

1. Araçları kontrol eder.
2. [Skiff](https://github.com/illuminus5/skiff)'i (kurulum aracı için) ve
   [jl-uboot-tool](https://github.com/kagaimiq/jl-uboot-tool)'u `~/smk37` içine indirir.
3. venv'i kurar; `mido`, `python-rtmidi` ve jl-uboot-tool'un bağımlılıklarını yükler.
4. Çalışan firmware'i okur (`fm1_install.py --info`). SMK-37 Pro değilse durur.
5. Skiff'in SMK-37 Pro paketini (`skiff-X.Y.Z-smk37.fwsc`) alır. Paket **sadece boot moduna geçmek için**
   kullanılır. Kendi kopyanı argüman olarak verebilirsin: `bash smk37-backup.sh skiff-2.7.2-smk37.fwsc`.
6. `fm1_install.py --uboot` çalıştırır: stok uygulama paketi kabul edip güncelleme yükleyicisini başlatır, yükleyiciye
   UBOOT anahtarı gönderilir. Uygulama alanına dokunulmaz. Klavye **`WL82 UBOOT1.00`** adlı bir USB disk olarak geri
   gelir. Script onu `/dev/sg*` listesini önce ve sonra karşılaştırarak bulur, sana gösterir, `evet` yazmanı bekler.
   **Masaüstün bu diski biçimlendirmeyi ya da başlatmayı önerirse: iptal et.**
7. Flash'ı jl-uboot-tool ile iki kez okur (`read 0 0x100000`).
8. Kontrol eder: iki dosya da 1.048.576 bayt mı, birebir aynı mı, `0xC1224`'te `trimdat` var mı.
   `SHA256.txt` ve `DEVICE-INFO.txt` yazar.

Sonra **klavyeyi kapatıp aç**. O zamana kadar güncelleme modunda kalır (güncelleme kaydı hâlâ duruyor). Kapatıp
açınca stok firmware eskisi gibi başlar.

Sonuç `~/smk37-backup-TARİH-SAAT/` klasöründe:

| Dosya | |
|---|---|
| `smk37-backup-1.bin` | flash'ın tamamı: asıl yedek bu |
| `smk37-backup-2.bin` | ikinci okuma, birebir aynı: okumanın temiz olduğunu kanıtlar |
| `SHA256.txt` | parmak izleri, kopyaları ileride kontrol etmek için |
| `DEVICE-INFO.txt` | yedek alınırken hangi firmware çalışıyordu |

Herhangi bir kopyayı `bash smk37-verify.sh KLASÖR` ile kontrol edebilirsin ([aşağıda](#yedeği-sonra-kontrol-et)).

**Klasörü en az iki yerde sakla** (USB bellek, bulut). Kimseyle paylaşma, bir repoya yükleme, başka bir klavyeye yazma.

## Klavyede zaten özel firmware mi var? (yöntem B)

Klavyede özel bir firmware çalışıyorsa da yedek almaya değer: cihaza özel alanlar yerinde durur (doğru bir port
onlara yazmaz). Gitmiş olan sadece stok uygulama alanıdır, onu da stok paket geri getirir.

- Script çalışan bir `SMK-37 Pro_9xx` ya da Skiff kimliğini kabul eder ve aynı yolu dener. Çalışan firmware'in
  Skiff paketini kabul edip etmeyeceği ve yükleyicisinin UBOOT anahtarını alıp almayacağı o firmware'e bağlı: burada
  sadece stok V016'dan denendi. 6. adım başarısız olursa önce V016'ya dön ya da firmware'in kendi yolunu kullan:
  - SLOOP tabanlı firmware: sequencer dururken OCTAVE- + OCTAVE+ 5 saniye basılı tut, ya da USB seri konsolda `uboot yes`.
  - fm1-base tabanlı firmware (CHOPPAH, YANKI): açılışta REC basılı tutulursa çip güncelleme moduna geçer (kart
    katmanının kodunda var; bizim cihazda henüz denenmedi).

  Sonra [elle adımlar](#elle-adımlar) 3. adımdan devam.

## Elle adımlar

Script'in yaptığının aynısı, [port kitinin rehberinden](https://github.com/genkigenki/fm1-to-smk37/blob/main/docs/02-update-and-recovery.md), 3. bölüm:

1. `git clone https://github.com/illuminus5/skiff` ve `git clone https://github.com/kagaimiq/jl-uboot-tool`;
   bir venv içinde `pip install mido python-rtmidi` (ve jl-uboot-tool'un bağımlılıkları).
2. `skiff/` içinde: `python3 tools/fm1_install.py --uboot skiff-X.Y.Z-smk37.fwsc`, `y` ile onayla.
3. `WL82 UBOOT1.00` cihazını bul: Linux'ta `/dev/sgN` (`sudo modprobe sg`, sonra `lsscsi -g` ya da `ls /dev/sg*`
   önce/sonra), Windows'ta `\\.\PhysicalDriveN` (Disk Yönetimi; terminali yönetici olarak aç).
4. `jl-uboot-tool/` içinde, iki kez:
   ```
   sudo python3 jluboottool.py --device /dev/sgN "read 0 0x100000 smk37-backup-1.bin"
   sudo python3 jluboottool.py --device /dev/sgN "read 0 0x100000 smk37-backup-2.bin"
   ```
5. Kontrol: `ls -l` (ikisi de 1048576), `cmp smk37-backup-1.bin smk37-backup-2.bin` (çıktı yok),
   `xxd -s 0xC1224 -l 7 smk37-backup-1.bin` (`trimdat` görünür). Biri tutmazsa tekrar oku.
6. Klavyeyi kapatıp aç. Yedeği iki yerde sakla.

## Yedeği sonra kontrol et

```sh
bash smk37-verify.sh ~/smk37-backup-20261127-1642      # bir yedek klasörü
bash smk37-verify.sh /media/usb/smk37-backup-1.bin      # ya da tek bir kopya (USB bellek, buluttan indirilen)
```

Sadece okur, klavye gerekmez: 1 MiB mı, iki kopya aynı mı, `SHA256.txt` hâlâ tutuyor mu, `0xC1224`'te `trimdat`
var mı, kalibrasyon ve boot sektörleri boş değil mi. Sakladığın her kopyada arada bir ve bir şeyi geri yazmadan önce
mutlaka çalıştır.

## Sorun giderme

Gerçek bir cihazda karşılaşılan sorunlar ve çözümleri:

| Görürsen | Yap |
|---|---|
| `Klavye bulunamadı` / kurulum aracı port bulamıyor | Sadece şarj eden USB kablosu, ya da MIDI portunu başka bir program tutuyor (DAW, Web MIDI kullanan bir tarayıcı sekmesi): veri kablosu kullan, onları kapat. |
| `needs mido and python-rtmidi` | venv etkin değil ya da paketler eksik: `source ~/smk37/.venv/bin/activate` ya da `pip install mido python-rtmidi`. `python-rtmidi` derlenirken ALSA başlıkları gerekir (`libasound2-dev` / `alsa-lib-devel`). |
| `V016’dan eski` | Önce M-VAVE'in kendi güncelleyicisiyle güncelle (stok araçlar eski firmware'i reddeder). |
| Ekranda UPDATE MODE / bilgisayar "… Update" görüyor | Güncelleme kaydı hâlâ duruyor: kapatıp aç; geçmezse aynı kurulumu tekrar çalıştır ya da stok V016 paketini yükle. |
| `Boot diski bulunamadı` | `sudo modprobe sg`, sonra `lsscsi -g` (ya da önce/sonra `ls /dev/sg*`) ile yeni `/dev/sgN`'yi bul; elle ver. |
| Masaüstü `WL82 UBOOT1.00`'ı biçimlendirmeyi öneriyor | **İptal et.** Bu bir disk değil, çipin boot modu. |
| Okumalar farklı ya da `trimdat` yok | Tekrar oku. Başka bir kablo ya da USB portu işe yarar. Kontrollerden geçmeyen bir yedeği asla saklama. |
| Yedekten sonra hiç USB cihaz görünmüyor | Klavyeyi kapatıp aç; bilgisayar hâlâ görmüyorsa bilgisayarı yeniden başlat. |

## Yedeği sonra kullanmak

Çoğu zaman hiç geri yazmazsın.

| Durum | Ne yapılır |
|---|---|
| Stok firmware'e dönmek | Yedek gerekmez: M-VAVE'in `SMK-37 Pro_016.fwsc` paketini özel firmware'in kurulum aracıyla (ya da M-VAVE'in güncelleyicisiyle) yükle. |
| Kurulum yarıda kaldı | Kapatıp aç, aynı kurulumu tekrar çalıştır: yükleyici kaldığı yerden devam eder. |
| Stok uygulama alanı bozuldu, klavye boot modunda takılı | Boot modunda yedekten sadece `0x4000–0x9CFFF` aralığını yaz (aşağıda) ya da stok paketi yükle. |
| Kalibrasyon ya da Bluetooth verisi bozuldu (nadir) | **Sadece kendi** yedeğinden sadece o aralığı (`0xC0000–0xC1FFF`) geri yaz. |

Boot modunda yazarken port kitinin kuralları: hep 4 KiB'lık tam sektörler; sil, yaz, geri oku, karşılaştır.

```sh
# yedekten uygulama alanını kes
dd if=smk37-backup-1.bin of=app-area.bin bs=4096 skip=4 count=153     # 0x4000 .. 0x9CFFF
sudo python3 jluboottool.py --device /dev/sgN --chip wl82 "erase 0x4000 0x99000"
sudo python3 jluboottool.py --device /dev/sgN --chip wl82 "write 0x4000 app-area.bin"
sudo python3 jluboottool.py --device /dev/sgN --chip wl82 "read 0x4000 0x99000 check.bin"
cmp app-area.bin check.bin
```

**1 MiB'lık dosyanın tamamını asla körlemesine geri yazma, `0x0000–0x3FFF` aralığına da asla yazma.**

## Diğer modeller

Elite, MKE-P37 ve Starrykey 37 Play'de script durur. Yol aynı (modelin kendi Skiff paketiyle:
`skiff-X.Y.Z-smk37-elite.fwsc`, `-mke`, `-starry`), ama burada denenmedi. Elle adımları kendi modelinin paketiyle
izle, işe yaradıysa bir issue'da yaz.

## Sonra

- [smk37-porting-guide](https://github.com/anilalperoner/smk37-porting-guide): bir FM-1 firmware'ini SMK-37'ye taşımak
- [hello-smk37](https://github.com/anilalperoner/hello-smk37): her kontrolü okuyan bir başlangıç firmware'i
- [smk37-switch](https://github.com/anilalperoner/smk37-switch): firmware'ler arasında güvenli geçiş
- [awesome-smk37](https://github.com/anilalperoner/awesome-smk37): SMK-37 için bütün firmware'ler, araçlar ve belgeler

## Emeği geçenler ve lisans

Yöntem genkigenki'nin [fm1-to-smk37](https://github.com/genkigenki/fm1-to-smk37) port kitinden. Araçlar
[Skiff](https://github.com/illuminus5/skiff) (illuminus5) ve [jl-uboot-tool](https://github.com/kagaimiq/jl-uboot-tool)
(kagaimiq). Script ve metin Anıl Öner ([aniloner.com](https://aniloner.com)), MPL-2.0 ([LICENSE](LICENSE)).
Bu repoda M-VAVE'e ait hiçbir şey yok. Risk sana ait.
