# KocRunner — Harita 1: Karaçam Vadisi & Görev Yapısı

![Karaçam Vadisi Taktik Bölge Haritası](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/map1_karacam_vadisi_1798550377619.jpg)

## 1. Tek Parça Açık Dünya Topolojisi (256 × 256 Karo ≈ 1.54 × 1.54 km)

**Karaçam Vadisi**, KocValley'den farklı olarak **hiçbir sahne geçişi olmayan**, tek parça, chunk-streamed dev bir dağ-vadi haritasıdır. Batıda güvenli asfalt kasaba yolundan başlayıp, doğuda derin bataklıklara, kuzeyde dik taş ocağına ve güneyde kereste ormanına doğru zorluk kademeli olarak artar.

```mermaid
flowchart TB
    subgraph NW["KUZEYBATI: KAYA OCAĞI & YAYLA (Yüksek Rakım)"]
        QT["Taş Ocağı\n(Beton & Çakıl)"]
        WT1["Gözetleme Kulesi 1\n(Kartal Tepe)"]
    end

    subgraph NE["KUZEYDOĞU: KARAÇAM ORMANI & KERESTE"]
        LOG["Tomruk Kesim Alanı"]
        SAW["Kereste Fabrikası"]
        WT2["Gözetleme Kulesi 2\n(Orman Sırtı)"]
    end

    subgraph CW["MERKEZ-BATI: VADİ KASABASI & GARAJ"]
        GAR["ANA GARAJ\n(Başlangıç Üssü)"]
        FUEL1["Vadi Petrol\n(Yakıt İstasyonu)"]
        WH["Kasaba Deposu\n(Çelik & Tuğla)"]
        WT3["Gözetleme Kulesi 3\n(Kasaba Tepesi)"]
    end

    subgraph RIVER["MERKEZ: KIZILIRMAK DERESİ (Kuzey→Güney)"]
        BR1["Kuzey Ahşap Köprü\n(YIKIK — Görev 1)"]
        FORD["Sığ Taşlı Geçit\n(Doğal Nehir Geçişi)"]
        BR2["Güney Çelik Köprü\n(YIKIK — Sözleşme)"]
    end

    subgraph SW["GÜNEYBATI: SAZLIK BATAKLIĞI (Derin Çamur)"]
        SWP["Çamur Havzası &\nMahsur Kamyon"]
        FARM["Eski Çiftlik\n(Yedek Parça)"]
        WT4["Gözetleme Kulesi 4\n(Sazlık Kulesi)"]
    end

    subgraph SE["GÜNEYDOĞU: HİDROELEKTRİK BARAJ & RADYO"]
        DAM["Eski Baraj Türbini\n(Final Sözleşmesi)"]
        WT5["Gözetleme Kulesi 5\n(Baraj Sırtı)"]
        FUEL2["Dağ İkmal Tankeri\n(Mobil Yakıt)"]
    end

    GAR --- FUEL1
    FUEL1 --- WH
    WH ---|"Asfalt + Heyelan"| QT
    GAR ---|"Asfalt"| BR1
    BR1 ---|"Yıkık Köprü"| SAW
    SAW ---|"Çamurlu Orman Yolu"| LOG
    GAR ---|"Toprak Yol"| FARM
    FARM ---|"Derin Çamur"| SWP
    WH ---|"Taşlı Nehir"| FORD
    FORD ---|"Dik Çamur Tırmanışı"| SAW
    SWP ---|"Bataklık Geçişi"| BR2
    BR2 ---|"Sert Kaya Yolu"| DAM
```

---

## 2. Başlangıçta Kapalı Sis (Fog of War) ve 6 Gözetleme Kulesi

Haritanın başında yalnızca **Ana Garaj ve Vadi Petrol çevresi** açıktır; kalan `%85` alan haritada parşömen sisiyle kaplıdır. Oyuncu scout araçlarıyla dağ patikalarına tırmanıp **6 Gözetleme Kulesini** (5 ana bölge kulesi + 1 gizli zirve kulesi: *Dumanlı Zirve*) açtıkça:
- Çevredeki yollar, çamur çukurları ve kestirmeler haritada belirir,
- Yakındaki **Görev (Task)**, **Mahsur Araç** ve **Gizli Yükseltme (Upgrade)** konumları işaretlenir.

---

## 3. Altyapı Onarımları (Dünyayı Kalıcı Olarak Değiştiren İşler)

SnowRunner'ın en tatmin edici döngüsü, haritayı lojistikle kendi elinle açmaktır:
1. **Kuzey Ahşap Köprüsü Onarımı (İlk Öğretici Görev):** Kasaba Deposu'ndan `1× Çelik Kiriş` + Kereste Yardım Noktası'ndan `2× Kalas` getir → Ana asfalt hattı doğu yakasına açılır!
2. **Taş Ocağı Heyelan Temizliği:** Kuzeybatı asfaltını kapatan kayaları temizlemek için `2× Yedek Parça` + `1× Yakıt Varili` (iş makinesine) → Taş Ocağına kolay erişim açılır.
3. **Güney Çelik Köprüsü İnşası:** `2× Çelik Kiriş` + `2× Beton Blok` → Bataklıktan dolanmadan Baraj bölgesine ağır kamyon yolu açılır.
4. **Sazlık Kalas Geçidi:** Bataklığın en derin noktasına `3× Kalas` dökülür → Sazlıkta ağır römorkların geçebileceği ahşap kütük yolu oluşur.

---

## 4. Görev Yapısı (Sözleşmeler, Yan Görevler, Yarışmalar)

### A. Ana Sözleşmeler (Contracts — 5 Büyük Zincir)
| # | Sözleşme Adı | Aşamalar / Gerekli Kargolar | Önerilen Araç | Ödül |
|---|---|---|---|---|
| 1 | **Vadiyi Yeniden Bağla** | Kuzey Köprüsünü onar + Kasaba Deposuna `2× Kalas` teslim et | Toros Pikap 1500 / Kaya 3500 HD | `3.500 TL` + `350 DP` |
| 2 | **Kereste Hattı** | Ormandan Kereste Fabrikasına `2× Uzun Tomruk` + `4× Orta Tomruk` taşı | Demir 6×6 | `6.800 TL` + `650 DP` |
| 3 | **Taş Ocağı Şantiyesi** | Heyelanı aç, Taş Ocağına `2× Yakıt`, `2× Yedek Parça`, ocaktan kasabaya `3× Beton Levha` | Kaya 3500 HD + Demir 6×6 | `8.500 TL` + `800 DP` |
| 4 | **Sazlık Kurtarma Operasyonu** | Bataklıktaki elektrik direklerini onar (`3× Çelik Kiriş` + `2× Bakım Malzemesi`) | Yolcu Kargo 4×4 + Demir 6×6 | `9.200 TL` + `900 DP` |
| 5 | **Karaçam Barajı Uyanıyor (Final)** | Güney Köprüsünü kur, Baraja `Dev Türbin Yükü (Özel Ağır Yarı Römork)` + `4× Beton Blok` + `2× Çelik Kiriş` ulaştır | Anadolu Titan 8×8 | `18.000 TL` + `1.600 DP` + *Bölge Tamamlandı Rozeti* |

### B. Yan Görevler (Tasks — 10 Adet Keşif & Kurtarma)
- **Çamurda Kalan Kamyonet:** Çiftlik arkasında saplanan *Toros Pikap 1500*'ü tamir edip vinçle ana yola çek → **Araç oyuncuya hediye edilir!**
- **Sazlığın Unutulan Efsanesi:** Derin bataklıkta yarı gömülü **Demir 6×6**'yı tamir et, yakıt ikmali yap ve Garaja çek → **İlk büyük 6×6 kamyon bedava açılır!**
- **Eski Bukhanka'nın Dönüşü:** Orman kulübesindeki **Yolcu Kargo 4×4** panelvanı kurtar → **Filoya katılır!**
- **Yayla Kuryesi:** Yağmurda yolu kesilen yayla evine `1× Erzak Sandığı` ulaştır (Minivan / Scout için ideal).
- **Nehirdeki Devrilmiş Römork:** Sığ geçitte devrilen kargo römorkunu vinçle düzeltip Kasaba Deposuna çek.
- **Taş Ocağı Yakıt Krizi:** Dağdaki jeneratöre `600 L` yakıt götür (Panelvan veya Yakıt Tankerli Kamyonet).
- **Ormancı'nın Lastiği:** Zirvedeki gözetleme noktasına `150` tamir puanı ulaştır.
- **Kayıp Kereste Sandıkları:** Dere kenarına saçılmış 2 kalas yükünü vinçli kamyonla toplayıp fabrikaya teslim et.
- **Kaya Tırmanışı Testi:** Kartal Tepe'deki eski radyo kulesine yedek parça çıkar.
- **Gece Işıkları:** Kasaba girişindeki arızalı trafoya tamir malzemesi götür.

### C. Zamanlı Yarışmalar (Contests — 3 Adet Tekrarlanabilir)
1. **Çamur Rallisi (Scout / Minivan):** Sazlık kenarındaki 6 kontrol noktasından en hızlı geçiş (Altın < 2:30).
2. **Kereste Ekspresi (Kamyonet / Panelvan):** Kereste Fabrikasından Kasabaya hasarsız `1× Kalas` teslimatı.
3. **Zirve Tırmanışı (Serbest Sınıf):** Vadi Petrol'den Dumanlı Zirve'ye tırmanış yarışı.

---

## 5. Haritada Keşfedilebilir 8 Gizli Yükseltme (Upgrade Drops)

Bazı kritik parçalar mağazada kilitlidir; haritanın ücra köşelerine gidip onları bulmak gerekir:
1. **Yükseltilmiş Süspansiyon (Dağcı 4×4 & Toros Pikap 1500)** — Kuzeybatı kayalık patika sonu
2. **AWD Sistemi (Kaya 3500 HD)** — Eski Çiftlik samanlık arkası
3. **Offroad Şanzıman (Scout & Minivan Sınıfı)** — Sazlık adacığı
4. **Offroad Şanzıman (Kamyonet & Panelvan Sınıfı)** — Dere kenarı eski kamp
5. **V6 Turbo Dizel Motor (Orta Sınıf)** — Taş Ocağı alt terası
6. **Diferansiyel Kilidi (Fırtına Sprinter AWD & Poyraz MultiVan)** — Orman içi eski köprü ayağı
7. **Yükseltilmiş Süspansiyon (Demir 6×6)** — Dumanlı Zirve orman açıklığı
8. **Ağır V12 Dizel Motor (Anadolu Titan 8×8 & Demir 6×6)** — Baraj üstü unutulmuş şantiye kulübesi

---

## 6. Gelecek Haritalar İçin Modüler Yapı (`data/maps/`)

Harita 1 tamamlandığında, motor mimarisi sayesinde yeni haritalar doğrudan yeni klasörler olarak eklenecek:
- `data/maps/01_karacam_vadisi/` (Başlangıç — Çamur, Orman, Nehir, Kaya)
- `data/maps/02_buzul_gecidi/` *(Gelecek — Kar derinliği, buz tutunma, zincirli lastikler)*
- `data/maps/03_kizil_kanyon/` *(Gelecek — Dik kaya tırmanışı, kum, uzun yakıt hatları)*
- `data/maps/04_karadeniz_yaylasi/` *(Gelecek — Şiddetli yağmur, dinamik çamur artışı, dar uçurumlar)*
