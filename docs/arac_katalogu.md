# KocRunner — Başlangıç Araç Kataloğu (10 Araç / 5 Sınıf)

Başlangıç sürümünde her biri belirgin bir sürüş karakterine, fizik profiline ve lojistik role sahip **10 özgün araç** (5 sınıf × 2 araç) yer alır. Tüm araçlar `data/vehicles.json` ve `data/upgrades.json` üzerinden veri güdümlü çalışır; ileride yeni araç eklemek yalnızca JSON + sprite eklemektir.

---

## 1. SCOUT (Keşif) Sınıfı

### 1.1 Dağcı 4x4 *(Başlangıç Aracı — Garajda Hazır)*
- **İlham & Siluet:** 80'ler/90'lar kısa dingil mesafeli köşeli 3 kapılı dağ 4×4'ü. Dar gövdesi sayesinde ağaçlar arasından kestirme geçebilir.
- **Boya:** Kiremit Kırmızısı (`#c43c30`), mat siyah boru tampon ve tavan sepeti.
- **Fizik & Sürüş Profili:**
  - Kütle: `1.380 kg` | Yakıt Deposu: `48 L` (+ `20 L` tavan bidonu)
  - Aktarma: **Kalıcı AWD** + **Açılabilir Diff-Lock** (tüm düşük viteslerde)
  - Kargo / Römork: `0` kasa slotu | **Scout Römorku** (1 slot veya yakıt/tamir römorku)
  - Lastik Aralığı: `29" – 35"` (Standart Arazi → Offroad → Çamur)
  - Süspansiyon: Standart (`0.26 m` yükseklik) → Yükseltilmiş (`0.36 m`, gizli yükseltme)
  - Motorlar: `1.7L Karbüratör (62 kW)` → `2.0L Enjeksiyon (84 kW)` → `2.2L Turbo Dizel (108 kW)`
- **Güçlü / Zayıf:** En çevik keşif aracı, dar patikaların kralı; ancak hafif olduğu için derin akıntıda sürüklenebilir ve ağır römork çekemez.

### 1.2 Bozkurt SUV *(Mağaza — 14.500 TL)*
- **İlham & Siluet:** Uzun dingil mesafeli, kutu formunda ağır hizmet keşif/sefer 4×4 SUV'u.
- **Boya:** Orman Haki Yeşili (`#3f6336`), krem sefer tavanı (`#efe8d8`), A-direği şnorkelli.
- **Fizik & Sürüş Profili:**
  - Kütle: `2.450 kg` | Yakıt Deposu: `82 L` (+ `60 L` tavan rafı & `120` tamir puanı)
  - Aktarma: **Açılabilir AWD** + **Kalıcı Diff-Lock**
  - Kargo / Römork: `0` kasa slotu (Tavan rafı: yakıt + yedek teker + tamir) | **Scout & Hafif Römork**
  - Lastik Aralığı: `32" – 39"` (Arazi → Offroad → Çamur)
  - Süspansiyon: Standart (`0.30 m`) → Yükseltilmiş (`0.42 m`)
  - Motorlar: `3.0L Atmosferik Dizel (98 kW)` → `3.5L Turbo Dizel (135 kW)` → `4.2L Sıralı-6 Turbo (168 kW)`
- **Güçlü / Zayıf:** Uzun menzilli keşif, derin su geçişi ve zorlu kurtarma vinci; dar kayalıklarda Dağcı'dan daha uzun dönüş yarıçapına sahip.

---

## 2. KAMYONET (Pickup) Sınıfı

![Kamyonet Sınıfı — Toros Pikap 1500 (Sol) ve Kaya 3500 HD (Sağ)](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/vehicles_pickups_1798550699902.jpg)

### 2.1 Toros Pikap 1500 *(Harita 1 Çiftlik Görevinde Bedava Kurtarılır / Mağaza 16.000 TL)*
- **İlham & Siluet:** 90'lar köşeli gövdeli, ahşap kenarlı açık kasalı, kabin arkası roll-bar spotlu 4×4 pikap.
- **Boya:** Eskitilmiş Hardal/Okr Sarısı (`#e0a435`).
- **Fizik & Sürüş Profili:**
  - Kütle: `2.150 kg` | Yakıt Deposu: `75 L`
  - Aktarma: **Açılabilir AWD** (varsayılan RWD) + **Açılabilir Diff-Lock**
  - Kargo / Römork: **1 Slot Açık Kasa** (veya Bakım/Yakıt Kasası) + **Scout & Hafif Römork**
  - Lastik Aralığı: `31" – 38"` (Asfalt → Arazi → Offroad → Çamur)
  - Süspansiyon: Standart (`0.27 m`) → Yükseltilmiş (`0.38 m`, gizli yükseltme)
  - Motorlar: `2.4L Benzinli (92 kW)` → `2.8L Turbo Dizel (126 kW)` → `3.6L V6 Offroad (158 kW)`
- **Güçlü / Zayıf:** Oyunun erken aşamasında hızlı 1 slot lojistik + köprü onarımı için mükemmel; ağır yükte arka süspansiyon belirgin çöker.

### 2.2 Kaya 3500 HD *(Mağaza — 26.500 TL)*
- **İlham & Siluet:** Çift kabin, arka çift tekerli (dually) ağır hizmet şantiye ve çekici pikap kamyoneti.
- **Boya:** Çelik Arduvaz Mavisi (`#2f7bbd`), mat kömür tampon ve dikey egzoz.
- **Fizik & Sürüş Profili:**
  - Kütle: `3.650 kg` | Yakıt Deposu: `115 L`
  - Aktarma: **RWD** (AWD gizli yükseltme ile açılır!) + **Açılabilir Diff-Lock**
  - Kargo / Römork: **2 Slot Çelik Platform Kasa** (veya Çekici/Tamir Kasası) + **Normal Kamyon Römorkları**
  - Lastik Aralığı: `34" – 42"` (Çift arka tekerlekli Arazi / Offroad / Çamur)
  - Süspansiyon: Ağır Hizmet (`0.29 m`) → Yükseltilmiş Ağır Hizmet (`0.40 m`)
  - Motorlar: `5.2L V8 Dizel (165 kW)` → `6.0L V8 Turbo (210 kW)` → `6.7L Ağır Tork Dizel (255 kW)`
- **Güçlü / Zayıf:** Çift arka teker sayesinde 2 slot çelik/beton taşırken devrilmeye son derece dirençli; AWD açılana kadar derin bataklıkta ön akssız zorlanır.

---

## 3. PANELVAN (Panel Van) Sınıfı

![Panelvan Sınıfı — Yolcu Kargo 4x4 (Sol) ve Fırtına Sprinter AWD (Sağ)](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/vehicles_panelvans_1798550782592.jpg)

### 3.1 Yolcu Kargo 4x4 *(Harita 1 Orman Görevinde Kurtarılır / Mağaza 15.500 TL)*
- **İlham & Siluet:** Burunsuz, yuvarlak köşeli, yanları penceresiz nervürlü efsanevi klasik 4×4 arazi panelvanı (Bukhanka ruhu).
- **Boya:** Soluk Adaçayı-Petrol Yeşili (`#4f7c78`), krem tavan ve alet yüklü tavan rafı.
- **Fizik & Sürüş Profili:**
  - Kütle: `2.280 kg` | Yakıt Deposu: `85 L` (+ `120 L` iç yedek yakıt seçeneği)
  - Aktarma: **Kalıcı AWD** + **Kalıcı Diff-Lock**
  - Kargo / Römork: **1 Slot Kapalı Kargo** *veya* **Mobil Atölye Modülü** (`300` tamir puanı + `2` yedek teker + `140 L` yakıt) + Scout Römorku
  - Lastik Aralığı: `30" – 37"` (Arazi → Offroad → Çamur)
  - Süspansiyon: Standart (`0.29 m`) → Yükseltilmiş (`0.39 m`)
  - Motorlar: `2.5L Sıralı-4 (78 kW)` → `2.9L Torklu Dizel (108 kW)` → `3.2L Turbo (134 kW)`
- **Güçlü / Zayıf:** Kalıcı 4×4 + kilitli diferansiyelle çamurda kamyonetleri utandırır; sahada kamyon tamir ve yakıt ikmalinin vazgeçilmezi. Yüksek tavanlı dar gövde nedeniyle yan eğimde dikkat ister.

### 3.2 Fırtına Sprinter AWD *(Mağaza — 24.000 TL)*
- **İlham & Siluet:** Uzun şasi, yüksek tavanlı, tepe uyarı lambalı modern arazi servis ve hızlı lojistik panelvanı.
- **Boya:** Sanayi Krem Beyazı (`#efe8d8`), turuncu şerit (`#c9743a`), çamurlu siyah alt kaplama.
- **Fizik & Sürüş Profili:**
  - Kütle: `3.150 kg` | Yakıt Deposu: `110 L`
  - Aktarma: **Açılabilir AWD** + **Diff-Lock** (gizli yükseltme ile açılır)
  - Kargo / Römork: **2 Slot Kapalı Kargo** *veya* **Büyük Servis & Yakıt Vanı** (`450` tamir + `300 L` yakıt) + Hafif Römork
  - Lastik Aralığı: `31" – 38"` (Asfalt → Arazi → Offroad → Çamur)
  - Süspansiyon: Standart (`0.25 m`) → Yükseltilmiş Arazi (`0.36 m`)
  - Motorlar: `2.2L Çift Turbo (120 kW)` → `3.0L V6 Dizel (162 kW)` → `3.5L V6 Yüksek Tork (195 kW)`
- **Güçlü / Zayıf:** Asfalt ve stabilize yollarda en hızlı 2 slot lojistik aracı; uzun dingil mesafesi dik tümseklerde karın sürtmesine açıktır (yükseltme şart!).

---

## 4. MİNİVAN Sınıfı

![Minivan Sınıfı — Vadi Aile 4WD (Sol) ve Poyraz MultiVan AWD (Sağ)](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/vehicles_minivans_1798550605959.jpg)

### 4.1 Vadi Aile 4WD *(Mağaza — 13.000 TL)*
- **İlham & Siluet:** 90'lar Japon/Anadolu kült klasiği, geniş panoramik yan camlı, ön koruma barlı ve sarı sis farlı yükseltilmiş 4×4 kutu minivan.
- **Boya:** Çift ton Bordo (`#8c2129`) üst + Kum Beji (`#d9bf8d`) alt gövde.
- **Fizik & Sürüş Profili:**
  - Kütle: `1.920 kg` | Yakıt Deposu: `68 L`
  - Aktarma: **Açılabilir AWD** + **Açılabilir Diff-Lock**
  - Kargo / Römork: **1 Slot Çok Amaçlı Arka Kabin** (Erzak, Yedek Parça, Hafif Kargo) + Tavan Kamp/İkmal Sepeti (`60 L` + `80` tamir) + Scout Römorku
  - Lastik Aralığı: `29" – 36"` (Arazi → Offroad → Çamur)
  - Süspansiyon: Standart (`0.25 m`) → Yükseltilmiş Overland (`0.37 m`)
  - Motorlar: `2.5L Turbo Dizel (86 kW)` → `2.8L Intercooler (112 kW)` → `3.0L V6 Benzin/Tork (142 kW)`
- **Güçlü / Zayıf:** Scout kadar çevik ama 1 slot kargo taşıyabiliyor! Yayla ve dar orman yollarında erzak/parça ulaştırmak için eşsiz.

### 4.2 Poyraz MultiVan AWD *(Başlangıçta Uygun Fiyatlı — 10.500 TL)*
- **İlham & Siluet:** 2000'ler kompakt, geniş camlı, alçak burunlu ekonomik AWD yolcu/kurye minivanı; yükseltildiğinde şaşırtıcı bir dağ kuryesine dönüşür.
- **Boya:** Dağ Mavisi-Gümüş (`#5e829e`), koyu gri çamurluk korumaları ve tavan bagaj kutusu.
- **Fizik & Sürüş Profili:**
  - Kütle: `1.680 kg` | Yakıt Deposu: `62 L` (Çok düşük yakıt tüketimi!)
  - Aktarma: **Otomatik/Açılabilir AWD** + **Diff-Lock** (gizli yükseltme ile)
  - Kargo / Römork: **1 Slot Hafif Kargo** + Tavan Kutusu (`40 L` + `60` tamir) + Scout Römorku
  - Lastik Aralığı: `27" – 33"` (Asfalt → Arazi → Offroad)
  - Süspansiyon: Standart (`0.21 m`) → Yükseltilmiş (`0.31 m`)
  - Motorlar: `1.9L Ekonomik Dizel (74 kW)` → `2.2L Turbo (104 kW)` → `2.5L Ralli/Arazi (132 kW)`
- **Güçlü / Zayıf:** En düşük yakıt tüketimi ve asfalt/çakıl hız şampiyonu (Zamanlı Yarışmalar ve uzun menzilli kurye işleri için); derin bataklık onun yeri değil.

---

## 5. BÜYÜK KAMYON (Heavy Truck) Sınıfı

![Büyük Kamyon Sınıfı — Demir 6x6 (Sol) ve Anadolu Titan 8x8 (Sağ)](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/vehicles_heavy_trucks_1798550607118.jpg)

### 5.1 Demir 6x6 *(Harita 1 Sazlık Görevinde Bedava Kurtarılır / Mağaza 58.000 TL)*
- **İlham & Siluet:** Klasik burunsuz, 3 akslı (6×6), yüksek şasili orman ve şantiye arazi kamyonu.
- **Boya:** Yanık Turuncu / Sanayi Okr Kabin (`#c9743a`), koyu çelik şasi ve çamurlu dev jantlar.
- **Fizik & Sürüş Profili:**
  - Kütle: `9.400 kg` | Yakıt Deposu: `260 L`
  - Aktarma: **Kalıcı 6×6 AWD** + **Açılabilir Diff-Lock**
  - Kargo / Römork: **2 Slot Platform / Tomruk Kasası + Yükleme Vinci**, **Yakıt Tankeri (1.800 L)**, **Alçak & Yüksek Beşinci Teker (Semi-Trailer)** + Tüm Ağır Römorklar
  - Lastik Aralığı: `44" – 51"` (Arazi → Offroad → Ağır Çamur)
  - Süspansiyon: Standart (`0.42 m`) → Yükseltilmiş (`0.54 m`, gizli yükseltme)
  - Motorlar: `10.8L V8 Dizel (220 kW)` → `12.0L Turbo V8 (285 kW)` → `14.5L V12 Ağır Hizmet (345 kW, gizli yükseltme)`
- **Güçlü / Zayıf:** Çamur, dere ve dik orman yollarında oyunun belkemiği iş atı; yüksek yakıt tüketimi yüzünden uzun seferlerde ikmal planlaması ister.

### 5.2 Anadolu Titan 8x8 *(Mağaza — 112.000 TL / Seviye 8)*
- **İlham & Siluet:** Devasa 4 akslı (8×8), çift dikey egzozlu, çift şnorkelli, sarı tehlike şeritli tampona sahip süper ağır nakliye canavarı.
- **Boya:** Koyu Orman Haki-Antrasit (`#4a5542` / `#3a3a46`), sarı tampon şeritleri (`#f2b83a`).
- **Fizik & Sürüş Profili:**
  - Kütle: `16.800 kg` | Yakıt Deposu: `380 L`
  - Aktarma: **Kalıcı 8×8 AWD** + **Kalıcı Diff-Lock**
  - Kargo / Römork: **3 Slot Ağır Platform** *veya* **Yüksek Beşinci Teker (Süper Ağır Baraj Türbini Römorku)** *veya* **Ağır Kurtarma Vinci + Bakım Gövdesi**
  - Lastik Aralığı: `52" – 59"` (Süper Ağır Offroad → Süper Ağır Çamur)
  - Süspansiyon: Ağır Aktif Denge (`0.48 m`) → Ekstra Yükseltilmiş (`0.58 m`)
  - Motorlar: `14.8L V10 Turbo (310 kW)` → `16.2L V12 Tork (380 kW)` → `18.0L V12 Çift Turbo (460 kW, gizli yükseltme)`
- **Güçlü / Zayıf:** Hiçbir bataklıkta ve nehir akıntısında durmaz, 30 tonluk baraj türbinini çeker; ancak çok geniştir, dar dağ virajlarında manevra zordur ve yakıtı içer!

---

## 6. Özet Karşılaştırma Tablosu

| Araç | Sınıf | Kütle | Aks | Varsayılan AWD / Kilit | Kasa Slotu | Maks. Lastik |
|---|---|---|---|---|---|---|
| **Dağcı 4x4** | Scout | 1.38 t | 4×4 | Kalıcı / Açılabilir | 0 (Scout Römork) | 35" |
| **Bozkurt SUV** | Scout | 2.45 t | 4×4 | Açılabilir / Kalıcı | 0 (Tavan İkmal) | 39" |
| **Toros Pikap 1500** | Kamyonet | 2.15 t | 4×4 | Açılabilir / Açılabilir | 1 Slot | 38" |
| **Kaya 3500 HD** | Kamyonet | 3.65 t | 4×4 (Çift Arka) | Yükseltme / Açılabilir | 2 Slot | 42" |
| **Yolcu Kargo 4x4** | Panelvan | 2.28 t | 4×4 | Kalıcı / Kalıcı | 1 Slot / Mobil Tamir | 37" |
| **Fırtına Sprinter AWD** | Panelvan | 3.15 t | 4×4 | Açılabilir / Yükseltme | 2 Slot / Servis | 38" |
| **Vadi Aile 4WD** | Minivan | 1.92 t | 4×4 | Açılabilir / Açılabilir | 1 Slot | 36" |
| **Poyraz MultiVan AWD** | Minivan | 1.68 t | 4×4 | Açılabilir / Yükseltme | 1 Slot | 33" |
| **Demir 6x6** | Büyük Kamyon | 9.40 t | 6×6 | Kalıcı / Açılabilir | 2 Slot / Yarı Römork | 51" |
| **Anadolu Titan 8x8** | Büyük Kamyon | 16.80 t | 8×8 | Kalıcı / Kalıcı | 3 Slot / Süper Ağır | 59" |
