# KocRunner (KoçRunner) — Oyun Tasarım Dokümanı (GDD)

![KocRunner Amblemi](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/logo_kocrunner_1798550373701.jpg)

> **Vizyon:** KocValley'nin sıcak, elle işlenmiş 16-bit piksel sanat ruhunu ve Godot 4.8 mimari tecrübesini; **2:1 izometrik bakış**, **tek parça (kesintisiz) devasa açık dünya** ve **SnowRunner seviyesinde gerçekçi offroad araç/arazi fiziği** ile birleştiren sandbox lojistik ve arazi simülasyonu.

![KocRunner İzometrik Oynanış Konsepti — Karaçam Vadisi](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/concept_world_iso_1798550375604.jpg)

---

## 1. Oyun Kimliği & Temel Farklar (KocValley → KocRunner)

| Özellik | KocValley (Önceki Proje) | KocRunner (Yeni Proje) |
|---|---|---|
| **Tür** | Kasaba tamirci & işletme RPG | Offroad lojistik & keşif simülasyonu (SnowRunner tarzı sandbox) |
| **Kamera / Perspektif** | Üstten eğik (top-down / 3/4 front) | **Gerçek 2:1 elmas izometrik** + 2.5D yükseklik alanı (eğim, tepe, dere yatağı) |
| **Harita Yapısı** | 5+ ayrı sahne, kapı/yol geçişli | **Tek parça kesintisiz dev harita** (chunk akışlı, sahne geçişi sıfır) |
| **Fizik Modeli** | 2D arcade-simülasyon sürüş (`CarPhysics`) | **3D mantıksal koordinatlı gerçekçi arazi simülasyonu** (tork eğrisi, vites oranları, 4×4/6×6/8×8 çekiş, diferansiyel kilidi, teker bazlı süspansiyon, dinamik çamur batması, vinç, yük ağırlık merkezi) |
| **Ölçeklenebilirlik** | Sabit kasaba sahneleri | Veri güdümlü **bölge/harita kayıt sistemi** (`data/maps/<id>/`) ve **araç kayıt sistemi** (`data/vehicles.json`) — yeni haritalar ve araçlar kod değiştirmeden eklenir |
| **Motor & Platform** | Godot 4.8, GL Compatibility, GDScript (Masaüstü + Web + Android) | **Godot 4.8, GL Compatibility, GDScript** (Masaüstü klavye/gamepad + dokunmatik + Web) |
| **Sanat Dili** | Sıcak `#23150e` dış çizgi, sol üst güneş, 48 renkli OKLab paleti, `nearest` | **Aynı KocValley piksel sanat DNA'sı**, offroad doğa/çamur/kaya tonlarıyla genişletilmiş 64 renkli palet |

---

## 2. Temel Oynanış Döngüsü (SnowRunner Sandbox Akışı)

```mermaid
flowchart LR
    A["Garaj & Hazırlık\n(Araç seç, motor/şanzıman/\nsüspansiyon/lastik tak)"] --> B["Keşif (Scout)\n(Gözetleme kulelerini aç,\nyükseltmeleri ve mahsur\naraçları bul)"]
    B --> C["Altyapı Onarımı (Görevler)\n(Yıkık köprüleri onar,\nheyelanları temizle,\nyolları aç)"]
    C --> D["Ağır Lojistik (Sözleşmeler)\n(Tomruk, çelik kiriş, yakıt,\nbeton blok taşı; vinç ve\nkonvoy kullan)"]
    D --> E["Ödül & İlerleme\n(Para + DP kazan, yeni\nparçalar ve kamyonlar aç)"]
    E --> A
```

### Temel Sandbox İlkeleri
1. **Özgür Rota & Problem Çözme:** Oyuncuya tek bir zorunlu yol dayatılmaz. Asfaltı uzun yoldan dolaşmak, yıkık köprüyü önce tamir etmek ya da ağır 6×6 kamyonla doğrudan bataklıktan geçmek oyuncunun kararıdır.
2. **Risk–Ödül Dengesi:** Kestirme çamur yolu yakıt ve zaman kazandırabilir; ama yanlış lastik veya yüksek ağırlık merkeziyle devrilmek ya da saplanmak kurtarma operasyonu gerektirir.
3. **Kalıcı Dünya Durumu:** Haritada bıraktığın her araç, park ettiğin römork, düşürdüğün kargo sandığı, onardığın köprü ve hatta çamurda açtığın teker izleri (`chunk_state`) kayıtta kalıcıdır.
4. **Garaja Çekme (Kurtarma) vs Sahada Kurtarma:** İstersen başka bir aracınla gelip vinçle çekebilir, yakıt/tamir taşıyabilirsin (gerçekçi simülasyon keyfi); ya da acil durumda aracı Garaja çekebilirsin (Zor/Simülasyon modunda kurtarma ücretlidir).

---

## 3. Tek Parça Harita Mimarisi ve İleride Büyüme

![Harita 1: Karaçam Vadisi Bölge Haritası](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/map1_karacam_vadisi_1798550377619.jpg)

- **Başlangıç Haritası (Harita 1): Karaçam Vadisi**
  - Boyut: **256 × 256 izometrik karo** (karo başına `64×32` dünya pikseli / `32×16` sanat pikseli; ölçek olarak ~2 km × 2 km kesintisiz arazi).
  - **Sıfır sahne geçişi:** Oyuncu garaj avlusundan çıkıp dağ taş ocağına, nehir geçidine, bataklığa ve kereste fabrikasına tek bir kesintisiz haritada gider. (Garaj özelleştirme ekranı yalnızca bir arayüz/kamera odağı olarak açılır; dünya arkada canlı kalır.)
  - **Chunk Streaming:** Harita `16×16` karoluk **256 chunk**'a bölünür. Kameranın çevresindeki aktif `5×5` chunk yüksek detayda render ve deformasyon belleğinde tutulur; uzak chunk'lar hafızadan boşaltılır. Böylece dev harita bile 60+ FPS çalışır.
  - **İleride Çoklu Harita Desteği:** Her harita kendi `data/maps/<map_id>/` klasöründe yükseklik haritası (`height.png`), zemin/çamur katmanı (`terrain.png`), nesne/görev JSON'ları ve palet profiliyle tanımlanır. İleride *Buzul Geçidi (Kar/Buz)*, *Kızıl Kanyon (Kaya/Çöl)* veya *Karadeniz Yaylası (Şiddetli Yağmur/Heyelan)* gibi yeni bölgeler aynı motor üzerine zahmetsizce eklenir.

Ayrıntılı harita tasarımı, POI noktaları ve tüm görev listesi için bkz. [harita_ve_gorevler.md](file:///home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/harita_ve_gorevler.md).

---

## 4. Simülasyon Seviyesinde Araç Fiziği ve Yükseltmeler

![Garaj ve Mekanik Yükseltme Arayüzü Konsepti](/home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/concept_garage_ui_1798550377748.jpg)

Fizik motoru ekran uzayında değil, gerçek **3D dünya koordinatlarında `(x, y, z)`** çalışır ve çizim anında `Iso.world3d_to_iso(x, y, z)` ile 2:1 izometrik ekrana yansıtılır.

### 4 Ana Mekanik Yükseltme (Sürüşe Doğrudan Etki)
1. **Motor (Engine):** Tork eğrisi (Nm / devir), tepe güç (kW), yük altında yakıt tüketimi (L/dk) ve ağırlık-güç oranı (`S+` ile `C-` arası). Yokuşta ağır yükle vites düşürmeden çıkabilmeyi belirler.
2. **Şanzıman (Gearbox):** Gerçek vites dişli oranları:
   - **Dengeli (Balanced):** `R`, `N`, `L`, `A (1–4)`
   - **Offroad (Arazi):** `R`, `N`, `L-`, `L`, `L+`, `A (1–4)`, `H` — düşük hızda yüksek tork ve patinaj kontrolü!
   - **Yüksek Hız (Highrange):** `R`, `N`, `L`, `A (1–6)`, `H` — asfalt ve sert toprak lojistiğinde sürat.
   - **Ağır Hizmet / Karayolu (Fine-Tune / Heavy):** kademesiz düşük vites ayarı, yüksek dayanıklılık.
3. **Süspansiyon (Suspension):** Her teker/aks için yay sertliği, amortisör sönümü ve şasi yüksekliği (**Standart**, **Yükseltilmiş / Raised**, **Aktif / Ağır Yük**).
   - Daha büyük lastik çapına yer açar, kaya/kütük üstünde şasi oturmasını (high-centering) azaltır ve su geçiş derinliğini artırır; ancak ağırlık merkezini yükseltip yan eğimde devrilme riskini artırır!
4. **Lastikler (Tires):** Çap (inç — efektif dişli oranı ve yerden yükseklik!) + **3 yüzey tutunma katsayısı `(Asfalt / Toprak / Çamur)`**:
   - **Asfalt (Highway):** Asfaltta mükemmel, çamurda anında gömülür.
   - **Arazi (All-Terrain):** Karma yollar için dengeli.
   - **Offroad:** Toprak ve orta çamurda güçlü.
   - **Çamur (Mudtires):** Derin bataklıkta yüksek çekiş ve çamur boşaltma; asfaltta biraz daha yumuşak/kaygan.
   - **Zincirli (Chained — ileri kar/buz haritalarına hazır):** Buzda tam tutunma.

### Yardımcı Arazi Sistemleri
- **AWD (4×4 / 6×6 / 8×8) Aç/Kapa:** Tüm akslara güç dağıtır; yakıt tüketimini `%20–%35` artırır.
- **Diferansiyel Kilidi (Diff-Lock):** Sağ/sol teker hızlarını eşitler; yalnızca `L- / L / L+` viteslerinde (veya kalıcı kilitli araçlarda her viteste) aktif olur; asfaltta açık bırakılırsa aktarma organı hasar görür ve dönüş yarıçapı büyür.
- **Vinç (Winch):** Ağaçlara, direklere, kayalara ve diğer araçlara bağlanabilir (Standart / Uzun / Otonom Scout Vinci — motor dursa bile devrilen aracı dikeltebilir!).
- **Şnorkel, Kasa Modülleri ve Römorklar:** Şnorkel su geçiş limitini artırır; kasaya açık kasa, vinçli kasa, yakıt tankeri, bakım kasası veya alçak/yüksek beşinci teker (semi-trailer eyeri) takılabilir.

Ayrıntılı matematiksel fizik modeli için bkz. [fizik_ve_simulasyon.md](file:///home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/fizik_ve_simulasyon.md).

---

## 5. Başlangıç Araç Filosu (5 Sınıf × 2 Araç = 10 Araç)

Gerçek marka logosu kullanılmaz; tüm araçlar KocValley geleneğiyle özgün, 80'ler–2000'ler Anadolu/Avrasya arazi ruhunu taşıyan kurgu modellerdir:

| Sınıf | Araç 1 (Klasik / Çevik) | Araç 2 (Ağır / Modern) | Temel Rol |
|---|---|---|---|
| **Scout (Keşif)** | **Dağcı 4x4** (Kısa şasi klasik 4×4) | **Bozkurt SUV** (Uzun şasi keşif SUV) | Gözetleme kulesi, dar patika keşfi, gizli yükseltme avı |
| **Kamyonet (Pickup)** | **Toros Pikap 1500** (1 slot açık kasa 4×4) | **Kaya 3500 HD** (2 slot çift teker ağır pikap) | Hızlı hafif lojistik, römork çekme, saha desteği |
| **Panelvan (Panel Van)** | **Yolcu Kargo 4x4** (Klasik burunsuz 4×4 van) | **Fırtına Sprinter AWD** (Uzun şasi yüksek tavan AWD) | Mobil tamir/yakıt servisi, kapalı kargo teslimatı |
| **Minivan** | **Vadi Aile 4WD** (Yükseltilmiş 90'lar 4×4 kutu van) | **Poyraz MultiVan AWD** (Ekonomik kurye/destek MPV) | Ekip/erzak taşıma, ekonomik keşif, hafif destek |
| **Büyük Kamyon** | **Demir 6x6** (Burunsuz 6×6 orman/arazi kamyonu) | **Anadolu Titan 8x8** (Dev 8×8 ağır nakliye canavarı) | Tomruk, çelik, beton, dev yarı römork ve kurtarma |

Her aracın eksiksiz teknik değerleri, yükseltme ağacı ve karakteri için bkz. [arac_katalogu.md](file:///home/koc/.gemini/antigravity-cli/brain/e86204e0-cefc-45f5-b029-cfacfc516f54/arac_katalogu.md).

---

## 6. Teknik Mimari & Geliştirme Aşamaları (Godot 4.8)

KocValley'den edinilen en kritik dersler doğrudan mimariye gömülür:
- **Saf GDScript + GL Compatibility:** Hem masaüstü, hem Web (WASM), hem Android (dokunmatik) tek tabandan çıkar.
- **Veri Güdümlü İçerik:** Araçlar (`data/vehicles.json`), yükseltmeler (`data/upgrades.json`), kargo tipleri (`data/cargo.json`), haritalar (`data/maps/<id>/`) JSON'dan okunur; ileride yeni araç/harita eklemek içerik eklemekten ibarettir.
- **KocValley UI & Ses Altyapısı:** `UiKit` (ahşap + kağıt 9-slice paneller), `PixelFont` (Türkçe şapkasız a kuralı, `Loc.t()`), `Daylight` 24 saatlik dinamik güneş/gece far ışığı döngüsü, `AudioStreamGenerator` tabanlı motor devri/turbo/çamur/yağmur sesi.

### Önerilen Geliştirme Yol Haritası (Fazlar)
1. **Faz 1 — Çekirdek Motor & Fizik Prototipi:** 2:1 izometrik chunk-stream harita okuyucu, 2.5D yükseklik alanı, 4/6/8 tekerli `OffroadPhysics` çekirdeği, çamur deformasyon ızgarası, vinç ve 1 test kamyonu.
2. **Faz 2 — Sanat & Filo Üretimi:** Nano Banana konseptlerinin OKLab paletine kilitlenerek 16-yönlü izometrik araç sprite katmanlarına (gövde + teker/süspansiyon + kargo/eklenti + çamur) dönüştürülmesi ve Karaçam Vadisi tileset/dekor üretimi.
3. **Faz 3 — Garaj, Yükseltme & Ekonomi:** Motor, şanzıman, süspansiyon, lastik, şnorkel, kasa/römork takma ekranı; yakıt ve hasar simülasyonu; 10 aracın tamamının dengelenmesi.
4. **Faz 4 — Karaçam Vadisi Görevleri & Cila:** 6 Gözetleme Kulesi, 5 Ana Sözleşme, 10 Yan Görev, 3 Zamanlı Yarışma, gece/yağmur efektleri, ses tasarımı, gamepad/dokunmatik destek ve kayıt sistemi.
