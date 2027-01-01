[![License](https://img.shields.io/badge/License-Apache%202.0-blue.svg)](LICENSE)
[![Platform](https://img.shields.io/badge/Platform-Windows%20%7C%20macOS-lightgrey.svg)](#)
[![Downloads](https://img.shields.io/github/downloads/cagritaskn/GoodbyeDPI-Turkey/total.svg)](https://github.com/cagritaskn/GoodbyeDPI-Turkey/releases/)

> **Bu bir QOL fork'udur:** GoodbyeDPI'ı grafik bir panelden yönetmek için **[kurulum ve kullanım kılavuzuna](#goodbyedpi-türkiye-qol--grafik-arayüzlü-kullanım)** bakın, hazır paketi **[Releases](https://github.com/atiince/GoodbyeDPI-Turkey-QOL/releases/latest)** sayfasından indirin.

> **macOS desteği:** Bu fork artık macOS'ta da çalışır (Intel ve Apple Silicon).
> Hızlı başlangıç için **[`macOS Kullanıcıları İçin`](https://github.com/cagritaskn/GoodbyeDPI-Turkey#macos-kullan%C4%B1c%C4%B1lar%C4%B1-i%CC%87%C3%A7in)** başlığını ziyaret edebilirsiniz.

> Detaylı kurulum ve kullanım talimatları için **[`macos/README.md`](macos/README.md)** dosyasına bakın.


# SplitWire-Turkey Hakkında Önemli Not (29.07.2025)
>
> [!IMPORTANT]
> Bazı kullanıcılar Discord'a erişmekte veya diğer web sitelerindeki bazı içeriklerin yüklenmemesi hakkında geri bildirimde bulunduğundan farklı metotlarla ancak aynı işlev ile çalışan **[SplitWire-Turkey](https://github.com/cagritaskn/SplitWire-Turkey)** uygulamasını yayınladık. GoodbyeDPI'ı kaldırdıktan sonra ([GoodbyeDPI-Turkey Doğru Şekilde Kaldırma Rehberi](https://github.com/cagritaskn/GoodbyeDPI-Turkey/blob/master/REVERT.md)) **[bu aracımızı](https://github.com/cagritaskn/SplitWire-Turkey)** kullanmayı deneyebilirsiniz.

# Kaspersky Antivirüsü Hakkında Önemli Not (13.01.2025)
>
> [!CAUTION]
> Kaspersky isimli antivirüs yazılımı Rus hükümetiyle olan anlaşmasından dolayı GoodbyeDPI'ın çalışmasına engel olmaktadır. Kaspersky isimli yazılımı kullanıyorsanız, kullandıysanız veya devre dışı halde bile olsa bilgisayarınızda bulunuyorsa lütfen tamamen kaldırın. Bunu yapmadığınız taktirde GoodbyeDPI çok yüksek ihtimalle çalışmayacaktır. Kaspersky yerine alternatif antivirüs yazılımları tercih edebilir ya da Windows Defender kullanabilirsiniz. (Windows Defender 2025 yılı itibariyle kötü amaçlı yazılım ve siteleri engellemekte son derece yeterlidir.)
Kaspersky'i GoodbyeDPI ZIP dosyasının indirme işlemi sırasında devre dışı bırakmanız, indirdikten sonra dışlamalara eklemeniz veya devre dışı bırakmanız sorunu çözmeyecektir. GoodbyeDPI'ı doğru şekilde kullanabilmek için Kaspersky isimli antivirüs yazılımından bir şekilde kurtulmalısınız.

# GoodbyeDPI Türkiye QOL — Grafik Arayüzlü Kullanım

Bu depo, [cagritaskn/GoodbyeDPI-Turkey](https://github.com/cagritaskn/GoodbyeDPI-Turkey) projesinin **QOL (kullanım kolaylığı)** fork'udur. `.cmd` dosyalarıyla uğraşmadan her şeyi tek pencereden yönetebileceğiniz bir **kontrol paneli** ve motora yeni DPI atlatma yöntemleri eklendi.

**Bu fork'ta neler var:**
- Masaüstü kısayolundan açılan Türkçe bir panel
- Saatin yanındaki **sistem tepsisi simgesinden** pencere açmadan hızlı kontrol
- **Standart** (tüm siteler) ve **Güvenli Liste** (sadece seçtiğiniz siteler) modları
- Tek tıkla **Kapat** ve gerektiğinde **Tamamen Kaldır**
- Bağlantınızda çalışan yöntemi tek düğmeyle bulup kaydeden **Otomatik Bul**
- Bilgisayar yeniden başladığında son seçtiğiniz modla otomatik çalışma

## 1. Kurulum

1. **[Releases (Sürümler)](https://github.com/atiince/GoodbyeDPI-Turkey-QOL/releases/latest)** sayfasından `GoodbyeDPI-Turkey-QOL-....zip` dosyasını indirin.
2. ZIP'i **kalıcı olarak duracağı** bir klasöre çıkarın, örneğin `C:\GoodbyeDPI`.
   İndirilenler klasöründe ya da masaüstünde bırakmayın: servis bu klasördeki dosyaları kullanır, klasör silinirse veya taşınırsa çalışmaz.
3. Klasördeki **`GoodbyeDPI-Panel.cmd`** dosyasına çift tıklayın.
4. Windows **"Bu uygulamanın cihazınızda değişiklik yapmasına izin vermek istiyor musunuz?"** diye sorduğunda **Evet** deyin. Panel, Windows servisi kurabilmek için yönetici izni ister.
5. Masaüstünüze **GoodbyeDPI Paneli** kısayolu eklenir. Bundan sonra paneli hep bu kısayoldan açabilirsiniz.

> [!TIP]
> Daha önce bu projenin `.cmd` dosyalarıyla bir GoodbyeDPI servisi kurduysanız önce kaldırmanıza gerek yok. Panel açılınca "Başka bir yerden kurulmuş GoodbyeDPI servisi var" der; bir mod seçtiğinizde aynı servis panelin ayarlarına göre güncellenir.

## 2. Paneli kullanma

![GoodbyeDPI Türkiye Paneli](windows/panel.png)

Pencerenin üstündeki **Durum** satırı her zaman şu anki durumu gösterir: **ÇALIŞIYOR** (yeşil), **KAPALI** (gri) ya da bir sorun varsa kırmızı uyarı. O an etkin olan mod düğmesi yeşil renkle işaretlenir.

### Çalışma modları

| Düğme | Ne yapar | Ne zaman kullanılır |
|---|---|---|
| **Standart** | DPI atlatmayı **bütün sitelere** uygular. | En basit seçenek. Hangi sitelerin engelli olduğunu düşünmek istemiyorsanız. |
| **Güvenli Liste** | DPI atlatmayı **yalnızca listedeki sitelere** (ve alt alan adlarına) uygular; diğer sitelere dokunmaz. | Banka, oyun gibi diğer sitelerin hiç etkilenmemesini istiyorsanız. |
| **Kapat** | DPI atlatmayı durdurur. Bilgisayar açılışında da başlamaz. | Geçici olarak kapatmak istediğinizde. Tekrar açmak için bir mod seçmeniz yeterli. |

Seçtiğiniz mod **kalıcıdır**: bilgisayarı yeniden başlattığınızda paneli açmanıza gerek kalmadan aynı modla çalışmaya devam eder.

### Sistem tepsisinden hızlı kontrol

Panel açıkken saatin yanında bir simgesi olur. Simgeye tıkladığınızda açılan menüden **Standart**, **Güvenli Liste** veya **Kapat**'ı seçebilirsiniz; pencereyi açmanız gerekmez.

- Simgedeki noktanın rengi durumu gösterir: **yeşil** Standart, **mavi** Güvenli Liste, **gri** kapalı, **turuncu** bir sorun var ya da başka bir GoodbyeDPI servisi çalışıyor.
- Pencereyi **X** ile kapattığınızda panel kapanmaz, tepsiye gizlenir. Menüdeki **Paneli Aç** ya da masaüstü kısayolu pencereyi geri getirir.
- **Windows açılınca tepside başlat** seçeneğini işaretlerseniz simge her açılışta kendiliğinden, yönetici izni sormadan gelir. Bunun için "GoodbyeDPI Paneli" adında bir zamanlanmış görev oluşturulur; işareti kaldırınca silinir.
- **Panelden Çık** yalnızca paneli kapatır; seçtiğiniz mod arka planda çalışmaya devam eder.

> [!TIP]
> Windows 11 yeni simgeleri saatin yanındaki **^** okunun içine saklar. Simgeyi oradan görev çubuğuna sürüklerseniz hep görünür kalır.

### Güvenli listeyi düzenleme

1. **Güvenli Listeyi Yönet** düğmesine tıklayın.
2. Her satıra bir adres yazın, örneğin `discord.com`. Tarayıcıdan kopyaladığınız `https://www.ornek.com/sayfa` gibi tam adresleri de yapıştırabilirsiniz; panel bunları otomatik olarak `ornek.com` haline getirir.
3. `discord.com` yazmanız `cdn.discord.com`, `www.discord.com` gibi tüm alt adresleri de kapsar.
4. **Discord varsayılanları ekle** düğmesi Discord'un çalışması için gereken adresleri listeye ekler.
5. **Kaydet**'e basın. Güvenli Liste modu açıksa yeni liste hemen uygulanır.

### Otomatik Bul: çalışan yöntemi bulma

DPI engelini aşmanın birden çok yöntemi vardır ve hangisinin çalıştığı internet sağlayıcınıza göre değişir. Panel bunu sizin yerinize bulur:

1. **İnternet sağlayıcı** listesinden kendi sağlayıcınızı seçin.
2. **Otomatik Bul**'a basın ve onaylayın.
3. Panel önce hangi adreslerin engelli olduğuna bakar, sonra yöntemleri sırayla dener. Engelli adreslerin hepsini açan ve diğer siteleri bozmayan ilk yöntemi kaydeder.
4. Bir mod açıksa yeni yöntem hemen uygulanır. Kapalıysa Standart modu açmak isteyip istemediğinizi sorar.

Çoğu zaman 1 dakikadan kısa sürer, en fazla 3–4 dakika. Bulunan yöntem sağlayıcı başına ayrı kaydedilir; evde ve işte farklı sağlayıcı kullanıyorsanız sağlayıcıyı değiştirmeniz yeterli olur.

> [!NOTE]
> Deneme sırasında GoodbyeDPI kısa süreliğine durdurulur ve engelli siteler açılmaz. PS Remote Play açıksa panel denemeyi başlatmaz, çünkü deneme onu çökertir.

### Gelişmiş bölümü

Sağ alttaki **Gelişmiş** düğmesi elle ayarları açar. Otomatik Bul sizde çalışıyorsa buraya girmeniz gerekmez.

- **Yöntem:** Yöntemi elle seçer. Servis çalışıyorsa hemen uygulanır. "Varsayılan" ve "Alternatif 1–6", `.cmd` dosyalarındaki yöntemlerin aynısıdır.
- **DNS:** Aşağıda anlatılmıştır. Kırmızı **"Bu yöntem DNS yönlendirmesi yapmaz"** uyarısını görürseniz DNS olarak Cloudflare veya Google'ı (şifreli) seçin.
- **Test adresi:** Açılmayan başka bir site varsa adresini yazın; denemelere o da eklenir.
- **Tüm Yöntemleri Dene:** İlk uygun yöntemde durmaz, hepsini dener ve sonuçlarını listeler.
- **Raporu Kopyala:** Sonuçları panoya kopyalar. Sağlayıcınızda hiçbir yöntem çalışmıyorsa [GitHub'da paylaşın](https://github.com/atiince/GoodbyeDPI-Turkey-QOL/issues). IP adresiniz ve kendi yazdığınız test adresi rapora girmez.

### DNS seçimi

Alan adlarını hangi sunucunun çözeceğini **Gelişmiş** bölümündeki **DNS** listesinden seçebilirsiniz. Siteler geç açılıyorsa başka bir DNS deneyin; en hızlısı bağlantınıza göre değişir.

| DNS | Nasıl çalışır | Windows ayarı |
|---|---|---|
| **Yandex** (varsayılan) | GoodbyeDPI, DNS sorgularını Yandex'in 1253 portuna yönlendirir (orijinal `.cmd` dosyalarıyla aynı). | Değişmez |
| **Quad9** | Sorgular Quad9'un 9953 portuna yönlendirilir. | Değişmez |
| **Cloudflare** / **Google** | Windows 11'in yerleşik **şifreli DNS** (DNS over HTTPS) özelliği kullanılır. | Değişir; **Kapat** veya **Tamamen Kaldır** önceki ayarı geri yükler |

> [!NOTE]
> Cloudflare (`1.1.1.1`) ve Google (`8.8.8.8`) yalnızca standart 53 portunda çalışır. İnternet sağlayıcıları bu porttaki sorgulara müdahale ettiği için bu iki sunucu ancak şifreli olarak kullanılabilir; bu yüzden Windows 11 gerektirir. DNS yalnızca bir sitenin **ilk açılışındaki** adres çözme süresini etkiler; oyun içi veya sesli sohbetteki pingi değiştirmez.

### Tamamen kaldırma

Pencerenin altındaki **Tamamen Kaldır** düğmesi GoodbyeDPI servisini, WinDivert sürücüsünü ve varsa panelin Windows açılışında başlatma görevini bilgisayardan siler. Ayarlarınız ve güvenli listeniz silinmez; tekrar bir mod seçtiğinizde servis yeniden kurulur. GoodbyeDPI'ı bilgisayarınızdan tamamen kaldırmak istiyorsanız önce bu düğmeye basın, tepsi menüsünden **Panelden Çık**'ı seçin, sonra klasörü silin.

### Diğer

- **Masaüstü kısayolu oluştur:** Kısayolu yanlışlıkla sildiyseniz geri getirir.
- **Klasörü taşıdıysanız** paneli yeni konumdaki `GoodbyeDPI-Panel.cmd` ile açın, kısayolu yeniden oluşturun ve modu yeniden seçin. Tepside başlatmayı kullanıyorsanız onu da yeniden işaretleyin.
- Ayarlar `ayarlar.json`, güvenli liste `guvenli_liste.txt` dosyasında, panelle aynı klasörde tutulur.

## 3. Sık karşılaşılan durumlar

| Durum | Çözüm |
|---|---|
| Panel açılmıyor | `GoodbyeDPI-Panel.cmd` dosyasına çift tıklayın ve yönetici izni sorusuna **Evet** deyin. |
| "goodbyedpi.exe bulunamadı" uyarısı | ZIP'in tamamını çıkardığınızdan emin olun; `x86` ve `x86_64` klasörleri panelle aynı klasörde olmalı. |
| "Servis çalıştırılamadı" uyarısı | Antivirüs WinDivert sürücüsünü engelliyor olabilir (özellikle Kaspersky, yukarıdaki nota bakın). Klasörü antivirüsün dışlamalarına ekleyin. |
| Durum "ÇALIŞIYOR" ama site açılmıyor | **Otomatik Bul** ile sizde çalışan yöntemi bulun. Güvenli Liste modundaysanız sitenin listede olduğundan emin olun. |
| Durum kırmızı "DURMUŞ" | Modu yeniden seçin. Sorun devam ederse **Otomatik Bul**'u çalıştırın. |
| DNS Cloudflare/Google iken otel, kafe gibi giriş sayfalı bir Wi-Fi'da internet yok | Şifreli DNS giriş sayfasının açılmasını engelleyebilir. **Kapat**'a basın, Wi-Fi'a giriş yapın, sonra modu yeniden seçin. |
| PS Remote Play gibi bir uygulama açılırken çöküyor | GoodbyeDPI'ın kullandığı WinDivert sürücüsü yüklüyken bazı uygulamalar çöker. **Kapat**'a basın: Kapat sürücüyü de durdurur, bilgisayarı yeniden başlatmanız gerekmez. |

> [!NOTE]
> Güvenli Liste modunda seçtiğiniz DNS yine **tüm** trafik için geçerlidir. Liste yalnızca DPI atlatmanın hangi sitelere uygulanacağını belirler.

Panel dışındaki her şey (`.cmd` dosyaları, aşağıdaki orijinal açıklamalar) orijinal projeyle aynıdır ve isteyenler için kullanılmaya devam edebilir.

## 4. Bu fork'taki değişiklikler ve lisans

Bu depo [cagritaskn/GoodbyeDPI-Turkey](https://github.com/cagritaskn/GoodbyeDPI-Turkey) projesinden (o da [ValdikSS/GoodbyeDPI](https://github.com/ValdikSS/GoodbyeDPI) projesinden) türetilmiştir. Orijinal projenin [Apache License 2.0](LICENSE) lisansı aynen geçerlidir.

**Bu fork'ta eklenen dosyalar:**
- `windows/GoodbyeDPI-Panel.ps1`, `windows/GoodbyeDPI-Panel.cmd`: grafik kontrol paneli
- `windows/PANEL-KULLANIMI.txt`: sürüm paketindeki kısa kullanım notu
- `windows/KAYNAK-KODLARI.txt`: sürüm paketindeki programların lisansları ve kaynak kod adresleri
- `src/tcpsplit.c`, `src/tcpsplit.h`: TCP parçalarını örtüştürerek (`--seqovl`) ve site adının ortasından (`--frag-mid-sni`) bölme
- `src/hellotrack.c`, `src/hellotrack.h`: Güvenli Liste için iki pakete taşan TLS mesajlarını birlikte değerlendirme
- `tests/test_tcpsplit.c`: bölme kodunun çevrimdışı testi
- `tests/hat-testi.ps1`, `tests/hat-testi.cmd`: yöntemleri gerçek bağlantıda deneyen geliştirici testi
- `windows/panel.png`: bu sayfadaki ekran görüntüsü

**Bu fork'ta değiştirilen dosyalar:**
- `src/goodbyedpi.c`: `--seqovl`, `--seqovl-same` ve `--frag-mid-sni` seçenekleri eklendi, `--blacklist` site adı ikinci pakette olsa da siteyi tanıyor (v0.2.3rc3-qol4 ve sonrası)
- `README.md`: bu "QOL" bölümü ve en baştaki fork notu eklendi; orijinal metin aşağıda değiştirilmeden duruyor
- `.gitignore`: sürüm dosyalarının ve kişisel panel ayarlarının depoya girmemesi için satırlar eklendi
- `.editorconfig`: `.ps1` ve `.cmd` dosyaları için karakter kodlaması ve satır sonu ayarları eklendi

Değişikliklerin tamamı depo geçmişinde (commit'lerde) görülebilir. GoodbyeDPI kaynak kodunda (`src/`) yalnızca yukarıda yazan değişiklikler var; orijinal `.cmd` dosyaları değiştirilmemiştir.

**Sürüm paketindeki üçüncü taraf bileşenler:**

| Bileşen | Lisans | Not |
|---|---|---|
| GoodbyeDPI (`goodbyedpi.exe`) | Apache License 2.0 | 0.2.3rc3 temel alındı, yukarıdaki değişikliklerle bu depodaki `src/` klasöründen derlendi |
| WinDivert 2.2.0 (`WinDivert.dll`, `WinDivert32.sys`, `WinDivert64.sys`) | GNU LGPL v3 | Değiştirilmeden dağıtılır. Kaynak kodu: [basil00/WinDivert v2.2.0](https://github.com/basil00/WinDivert/tree/v2.2.0) |
| uthash, getline | BSD | `goodbyedpi.exe` içinde |

Lisans metinlerinin tamamı sürüm paketindeki `licenses` klasöründe, kaynak kod adresleri `KAYNAK-KODLARI.txt` dosyasındadır.

---

## Özet​

Bu proje Discord ve diğer engelli site ve uygulamalara VPN'siz ve internet hızında yavaşlama olmadan girmek için GoodbyeDPI'ın düzenlenmiş bir versiyonudur.

## GoodbyeDPI — Derin Paket İnceleme (DPI) atlatma aracı (Türkiye versiyonu)

Bu uygulama, Türkiye'de bazı internet servis sağlayıcılarının DNS değişikliğine izin vermemesi sebebiyle, bu durumu bertaraf etmek için asıl proje olan [GoodbyeDPI](https://github.com/ValdikSS/GoodbyeDPI)'ın düzenlenmiş bir versiyonudur.
Bu yazılım, birçok ISS'da (İnternet Servis Sağlayıcısı) bulunan ve belirli web sitelerine erişimi engelleyen "Derin Paket İnceleme" (DPI) sistemlerini atlatmak için tasarlanmıştır.
Optik ayırıcı veya port yansıtma (Pasif DPI) kullanarak bağlanan ve herhangi bir veriyi engellemeyen, ancak istenen hedeften daha hızlı yanıt veren DPI'yi ve sıralı olarak bağlanan Aktif DPI'yi işler. Bu uygulama kesinlikle bir VPN değildir ve oyunlarda/genel internet kullanımında bir hız değişikliğine sebep olmayacaktır.

> [!NOTE]
> Windows 7, 8, 8.1, 10 veya 11 işletim sistemlerinde **yönetici olarak çalıştırmanız** mecburidir.

## Virüs & Veri Sızıntısı & Bitcoin Mining

Program açık kaynak kodlu olduğundan tüm kodu görüp inceleyebilirsiniz. Bazı kullanıcılar VirusTotal'de false positive bildirimi yapsa da bu ``WinDivert.dll`` ve ``WinDivert64.sys`` dosyalarının fonksiyonlarından dolayı bu şekilde yanlış bir sonuç verebiliyor (bu dosyalar sistemi etkiler). Bu .dll ve .sys dosyaları da açık kaynak kodludur ve incelenebilir, yani tamamen temizdir. İstemeyen ve güvenmeyen kullanıcılar kullanmak zorunda değildir, herkesin kendi seçimidir.
Dilerseniz tüm klasörü ya da .zip dosyasını [VirusTotal](https://www.virustotal.com/gui/home/upload) gibi bir sitede taratıp sonuçları inceleyebilirsiniz.
> [!NOTE]
> **[VirusTotal sonuçlarında](https://www.virustotal.com/gui/file/3ca863444ce065361b1152e1dddae1147962fc78b90c17ff346efbb35bd146ee)** 73 adet antivirüs progamı içerisinde (bağlantıyla yönlendirileceğiniz sayfada 66 adet antivirüs programı bulunmakta çünkü bazıları ``.zip`` dosyalarını online taramayı desteklememekte) yalnızca Kaspersky isimli uygulama bu yazılımın zararlı olduğunu söylemektedir ancak bu hatalı bir uyarıdır (yukarıdaki uyarıyı okuyunuz). **Dolayısıyla Kaspersky kullanıyorsanız ya devre dışı bırakmanız ya da antivirüs programınızı değiştirmeniz önerilir.**

> [!IMPORTANT]
> WinDivert dosyalarının açıklamalarında ya da silmeye çalışırken karşılaşacağınız Bitcoin adresi sizi korkutmasın.
WinDivert açık kaynaklı bir Windows Paket İnceleme-Değiştirme aracı kütüphanesidir. Bu kütüphanenin sahibi [basil00](https://github.com/basil00) isminde bir geliştiricidir. Bu geliştirici tamamen ücretsiz ve açık kaynak kodlu şekilde bu kütüphaneyi [Github - Windivert](https://github.com/basil00/WinDivert) isimli Github repository'sinde paylaşmaktadır.
Bu geliştirici tamamen ücretsiz şekilde yayınladığı bu kütüphaneden hiçbir gelir elde etmemekte ancak kendisine gelecek bağışları da kabul etmektedir. Bağış yapılacak adres ise .dll ve .sys dosyalarının açıklamalarında bulunuyor. Yani gördüğünüz Bitcoin yazısı ve yanındaki karmaşık sayılar ve harflerden oluşan adres WinDivert kütüphanesinin geliştiricisi olan basil00'a ait bağış yapabileceğiniz **Bitcoin cüzdan adresidir.** Bu adresi resmi sitesinde de paylaşıyor, [bu da bağış sayfasının linki](https://reqrypt.org/donate.html).

## GoodbyeDPI'ı Kullanmak

GoodbyeDPI'ın Türkiye fork'unu kullanmak için iki yöntem bulunmaktadır.

- Hizmet kurarak kullanma: Yalnızca bir kez hizmeti kurup ardından elle herhangi bir şey çalıştırmaya gerek kalmaksızın bilgisayarınız her yeniden başlatıldığında otomatik olarak çalışır.
- Batch dosyası ile kullanma: batch dosyası ile kullanmada her defasında elle batch dosyasını başlatarak kullanmanız gerekir (batch penceresi kapatıldığında GoodbyeDPI kullanımına son verilir).

> [!NOTE]
> İndirdiğiniz ZIP dosyasını çıkarttığınız konumdan taşımayın. Kurulacak hizmet .cmd dosyasını çalıştırdığınız dosya yolunu kullanacağından eğer dosyaları taşırsanız hizmet çalışmayacaktır. (Tavsiyem sizi rahatsız etmeyecek bir konuma ZIP dosyasını çıkarmanız ve dosyaları orada saklamanız. Örneğin, ``C:\GoodbyeDPI\``.)

## Hizmet Kurarak Kullanma (Windows başlatılırken otomatik olarak çalıştırılır)

GoodbyeDPI Türkiye versiyonunu hizmet kurarak kullanmak için:

- [goodbyedpi-0.2.3rc3-turkey.zip](https://github.com/cagritaskn/GoodbyeDPI-Turkey/releases/download/release-0.2.3rc3-turkey/goodbyedpi-0.2.3rc3-turkey.zip) dosyasını bilgisayarınıza indirin.
- ZIP dosyasını herhangi bir dizine çıkarın.
- Çıkartılan dosyalardan ``service_install_dnsredir_turkey.cmd`` dosyasına sağ tıklayarak ``Yönetici Olarak Çalıştır`` seçeneğini seçin.
- Açılan konsol penceresinde herhangi bir tuşuna basın.
- Pencere, hizmet kurulduğunda otomatik olarak kapanacak ve hizmet de otomatik olarak başlayacaktır.

> [!NOTE]
> Bu işlem bilgisayarınıza GoodbyeDPI hizmetini kuracaktır. GoodbyeDPI hizmetini bilgisayarınızdan kaldırmak için çıkarttığınız dosyalar içerisindeki ``service_remove.cmd`` dosyasını yönetici olarak çalıştırmanız gerekmektedir.

## Batch Dosyası İle Kullanma (Tek seferlik, pencere kapatıldığında sona erecek şekilde)

GoodbyeDPI Türkiye fork'unu batch dosyasını çalıştırarak kullanmak için **(Bir komut penceresi açılır ve uygulama çalışmaya başlar, bu pencere kapatıldığında çalışmaya son verilir)** :

- [goodbyedpi-0.2.3rc3-turkey.zip](https://github.com/cagritaskn/GoodbyeDPI-Turkey/releases/download/release-0.2.3rc3-turkey/goodbyedpi-0.2.3rc3-turkey.zip) dosyasını bilgisayarınıza indirin.
- ZIP dosyasını herhangi bir dizine çıkarın.
- Çıkartılan dosyalardan ``turkey_dnsredir.cmd`` dosyasına sağ tıklayarak ``Yönetici Olarak Çalıştır`` seçeneğini seçin.

> [!NOTE]
> ``turkey_dnsredir.cmd`` dosyasını yönetici olarak çalıştırdığınızda GoodbyeDPI aktif olacaktır. Ancak bu yöntemle çalıştırıldığında hem bilgisayarınız yeniden başlatıldığında GoodbyeDPI'ı elle açmanız gerekecek, hem de ``turkey_dnsredir.cmd`` ile açılan pencere kapatıldığında GoodbyeDPI deaktive olacaktır.

## GoodbyeDPI'ı Kaldırmak ve DNS Ayarlarını Eski Haline Getirmek

GoodbyeDPI'ı tamamen kapatmak ve silmek, bununla birlikte DNS atamasını kaldırmak için **[bu rehberi](https://github.com/cagritaskn/GoodbyeDPI-Turkey/blob/master/REVERT.md)** takip edebilirsiniz.

## macOS Kullanıcıları İçin

> [!NOTE]
> macOS'ta WinDivert sürücüsü olmadığı için Windows kodu aynen çalışmaz.
> Bu depo macOS tarafında **byedpi (`ciadpi`)** isimli, aynı DPI atlatma
> tekniklerini kullanan ancak userspace bir SOCKS5 proxy olarak çalışan
> aracı sarmalar. `--set-ttl` / `--auto-ttl` gibi sahte-paket+düşük-TTL
> tabanlı yöntemler macOS'ta tam olarak desteklenmez; bunun yerine TLS
> ClientHello bölme, ters sıralı segment gönderme, TLS kayıt bölme ve
> HTTP başlık karıştırma kombinasyonları kullanılır. Detaylar ve tam
> Windows ↔ macOS yöntem eşlemesi için **[`macos/README.md`](macos/README.md)**.

macOS kullanıcıları için özet:

```bash
# 1. Tek seferlik kurulum
git clone https://github.com/cagritaskn/GoodbyeDPI-Turkey.git
cd GoodbyeDPI-Turkey
./macos/build.sh                                            # ciadpi'yi derler

# 2. Tek seferlik kullanım (Ctrl-C ile çıkınca ayarlar otomatik geri alınır)
sudo ./macos/scripts/turkey_dnsredir.sh

# 3. Hizmet olarak kurma (her açılışta otomatik başlar)
sudo ./macos/scripts/service_install_dnsredir_turkey.sh

# 4. Hizmeti kaldırma + ağ ayarlarını eski haline döndürme
sudo ./macos/scripts/service_remove.sh
```

## Sık Karşılaşılan Sorunlar

- WinDivert dosyaları bulunamadı hatası (Yalancı virüs algılaması):
WinDivert dosyaları bulunamadı hatası alıyorsanız antivirüs programınıza ayıkladığınız klasörü dışlama/istisna olarak ekleyin. Windows Defender kullanıyorsanız [buradaki rehberi](https://support.microsoft.com/tr-tr/windows/windows-g%C3%BCvenli%C4%9Fi-ne-d%C4%B1%C5%9Flama-ekleme-811816c0-4dfd-af4a-47e4-c301afe13b26) (Kaspersky antivirüs programı için [buradaki rehberi](https://support.kaspersky.com/ksos/8.5/tr-TR/227390.htm)) takip ederek "goodbyedpi-0.2.3rc3-turkey" klasörünü dışlamalara ekleyebilirsiniz. Ancak dışlamalara eklemek sorununuzu çözmeyebilir. Bu durumda Kaspersky isimli programı sisteminizden tamamen kaldırıp ardından GoodbyeDPI-Turkey'in kurulumunu tekrar gerçekleştirmeniz gerekebilir.

- Hizmetin başlatmaya çalışıldığında "Dosya yolu bulunamadı" hatası:
Bu hata indirdiğiniz .zip klasörünü çıkardığınız konumdan farklı bir konuma taşımanız halinde ya da bazı dosyaları silmeniz halinde ortaya çıkar. Bu durumda [goodbyedpi-0.2.3rc3-turkey.zip](https://github.com/cagritaskn/GoodbyeDPI-Turkey/releases/download/release-0.2.3rc3-turkey/goodbyedpi-0.2.3rc3-turkey.zip) dosyasını tekrar bilgisayarınızda bir konuma çıkararak öncelikle service_remove.cmd dosyasını yönetici olarak çalıştırdıktan sonra seçeceğiniz diğer .cmd dosyasını tekrar çalıştırarak bu sorunu çözebilirsiniz.

- Bazı sitelerin yavaş açılması/açılmaması sorunu:
Bu sorunu komut dosyalarında TTL ayarı bulunan yöntemlerde yaşayabilirsiniz. Eğer belirli siteler yavaş açılıyor ya da hiç açılmıyorsa TTL ayarı içermeyen 2 ve 4 numaralı alternatif metodları kullanarak bu sorunu çözebilirsiniz. Eğer hali hazırda başka bir komut dosyası ile kurulum yaptıysanız öncelikle ``service_remove.cmd`` komut dosyasını yönetici olarak çalıştırıp ardından 2 veya 4 numaralı alternatif yöntemleri ``service_install_dnsredir_turkey_alternative2_superonline`` ya da ``service_install_dnsredir_turkey_alternative4_superonline`` isimli komut dosyalarını yönetici olarak çalıştırıp talimatları takip ederek kurmalısınız.

- Discord'a web üzerinden giriş yapabilmeye rağmen uygulamanın açılmaması sorunu:
Bu sorun genellikle fiber tarife kullanıcılarının karşılaştığı bir sorun ve maalesef kesin bir çözüm yolu yok. Ancak yine de bu çözüm yolunu deneyebilirsiniz: **[WinDivertTool.exe](https://github.com/basil00/WinDivertTool/releases/download/v2.2.0/WinDivertTool.exe)** isimli WinDivert tanı aracını indirip çalıştırdıktan sonra konsol penceresinin en altında yer alan listede hangi uygulamaların WinDivert kullanarak çalıştığını görebilirsiniz. Bu listede birden fazla uygulama var ise ilgili satırlarda bulunan konuma giderek söz konusu uygulamayı veya uygulamaları siliniz. Yalnızca en son kurduğunuz konumdaki WinDivert kütüphanesini kullanan uygulamayı silmeyiniz. Ardından bilgisayarınızı yeniden başlatarak doğru şekilde çalışıp çalışmadığını deneyebilirsiniz. 

- Ethernet bağlantısı sorunu: 
İnternet bağlantınızı ethernet adaptörü aracılığı ile sağlıyorsanız ve GoodbyeDPI tüm çözümleri denemenize rağmen GoodbyeDPI'ı çalıştaramadıysanız **harmanprecious** isimli kullanıcıya ait çözüm rehberine **[bu adresten](https://www.technopat.net/sosyal/konu/goodbyedpi-ethernet-kartiyla-calismiyorsa-ne-yapilmali.3619948/)** adresinden ulaşabilirsiniz.

## DNS ve Port'u Düzenleme

Bu forktaki komut dosyalarında varsayılan olarak **Yandex DNS** kullanılmaktadır. Farklı bir DNS kullanmak için ``turkey_dnsredir.cmd`` ve ``service_install_dnsredir_turkey.cmd`` dosyalarını herhangi bir metin düzenleyici ile düzenleyerek DNS ve port bilgilerini değiştirebilirsiniz. Eğer alternatif metod 1, 2 veya 6'yı kullanacaksanız, **Windows 10 için [buradan](https://www.ipsorgu.com/windows_10_dns_degistirme.php)**, **Windows 11 için [buradan](https://www.ipsorgu.com/windows_11_dns_degistirme.php)** bakarak Windows ayarlarında DNS'inizi tercih ettiğiniz bir DNS adresine çevirin (Tavsiye edilen: Yandex DNS - 77.88.8.8/77.88.8.1 , Cloudflare DNS - 1.1.1.1/1.0.0.1). Eğer alternatif metod 3, 4 veya 5'i kullanacaksanız ayrıca DNS ayarlamanıza gerek yok, çünkü alternatif metod 3, 4 ve 5'te önayarlı olarak Yandex DNS kullanılmaktayken; 1, 2 ve 6 numaralı alternatif metodlarda önayarlı DNS bulunmamaktadır.

## WinDivert.dll ve WinDivert64.sys Dosyalarını Silmek​

Eğer bu dosyaları silmeye çalıştığınızda dosya kullanımda hatası alırsanız, indirdiğiniz dosyalardaki ``service_remove.cmd`` dosyasını yönetici olarak çalıştırdıktan sonra silebilirsiniz.
> [!NOTE]
> WinDivert dosyaları da açık kaynak kodludur. Buradan WinDivert kütüphanesinin açık kaynak kodlarına ulaşabilirsiniz: **[WinDivert 2.2: Windows Packet Divert](https://github.com/basil00/WinDivert)**

## SuperOnline Alternatif Yöntemler

Eğer SuperOnline Fiber kullanıyorsanız ve "Discord update failed - retrying in ** seconds" hatası alıyorsanız:

### 1- Alternatif CMD Dosyaları
>
> [!NOTE]
> Daha önceden diğer bir servisi kurduysanız ``service_remove.cmd`` dosyası ile kurulmuş olan servisi kaldırıp ardından alternatif aşağıdaki işlemleri yapın.

- Yukarıda anlatılan işlemleri ``turkey_dnsredir_alternative(1/2/3/4/5/6)_superonline.cmd``
komut dosyalarından biri ile veya  ``service_install_dnsredir_turkey_alternative(1/2/3/4/5/6)_superonline.cmd`` komut dosyaları ile yapmayı deneyin (Sağ tık > Yönetici Olarak Çalıştır, daha sonra pencere açıldığında herhangi bir tuşa basın).
- Bu işlemleri tamamladıktan sonra **Windows 10 için [buradan](https://www.ipsorgu.com/windows_10_dns_degistirme.php)**, **Windows 11 için [buradan](https://www.ipsorgu.com/windows_11_dns_degistirme.php)** bakarak Windows ayarlarında DNS'inizi tercih ettiğiniz bir DNS adresine çevirin. (Tavsiye edilen: Yandex DNS - 77.88.8.8/77.88.8.1 , Cloudflare DNS - 1.1.1.1/1.0.0.1)
- Ardından bilgisayarınızı yeniden başlatın.

Bu şekilde de Discord update failed - retrying in ** seconds hatası alıyorsanız:

### 2- VPN ile Kaba Kuvvet

Yukarıda anlatılan işlemleri yaptıktan (Hizmeti kurduktan veya cmd dosyasını çalışır hale getirdikten) sonra, herhangi bir Windows VPN'i açıp discordu başlatın ve discordun açılmasını bekleyin. Discord açıldıktan sonra VPN'i kapatın ve Discordu kullanmaya devam edin.

Bunlara rağmen Superonline ile Discorda giriş yapamıyorsanız

### 3- GoodbyeDPI ile Benzer Programlar

SecureDNSClient veya Zapret isimli programları da deneyebilirsiniz. (Ben denemedim ve rehberlerini de bulamadım ufak bir araştırma ile bulabilirsiniz.)


## Bağış ve Destek

Bu programı kullanmak tamamen ücretsizdir. Kullanımından herhangi bir gelir elde etmiyorum. Ancak çalışmalarıma devam edebilmem için aşağıda bulunan bağış adreslerinden beni destekleyebilirsiniz.

**GitHub Sponsor:**

[![Sponsor](https://img.shields.io/static/v1?label=Sponsor&message=%E2%9D%A4&logo=GitHub&color=%23fe8e86)](https://github.com/sponsors/cagritaskn)

**Patreon:**

[![Static Badge](https://img.shields.io/badge/cagritaskn-purple?logo=patreon&label=Patreon)](https://www.patreon.com/cagritaskn/membership)

## Yasal Uyarı
>
> [!IMPORTANT]
> Bu uygulamanın kullanımından doğan her türlü yasal sorumluluk kullanan kişiye aittir. Uygulama yalnızca eğitim ve araştırma amaçları ile yazılmış ve düzenlenmiş olup; bu uygulamayı bu şartlar altında kullanmak ya da kullanmamak kullanıcının kendi seçimidir. Açık kaynak kodlarının paylaşıldığı bu platformdaki düzenlenmiş bu proje, bilgi paylaşımı ve kodlama eğitimi amaçları ile yazılmış ve düzenlenmiştir.
