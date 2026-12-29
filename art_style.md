# KocRunner — İzometrik Piksel Sanat Tasarımı Rehberi

Bu rehber, **KocValley**'nin sıcak, elle işlenmiş 16-bit piksel sanat dilini koruyarak **KocRunner**'ın 2:1 izometrik offroad dünyasına taşır. Projeye eklenen her görsel, araç, arazi karosu ve arayüz parçası bu kurallara uyar.

---

## 1. KocValley'den Devralınan Değişmez Kurallar
- **Dış çizgi:** Her nesne ve araçta **1 sanat pikseli** kalınlığında sıcak koyu kahverengi `#23150e` kullanılır. Saf siyah (`#000000`) kullanılmaz.
- **Işık yönü:** Işık daima **sol üstten** gelir. Üst ve sol yüzeyler sıcak krem `#fff0cf` ile açılır (`up()`), alt ve sağ yüzeyler derin mor-kahve `#1d1420` ile koyulaştırılır (`dn()`).
- **Süzgeç & Ölçek:** Her yerde `nearest` (en yakın komşu) ve tam sayı piksel ölçeği (`1 sanat pikseli = 2 dünya pikseli`). Bulanıklık, yumuşak degrade, düz vektör ve anti-aliasing yasaktır.
- **Gerçek marka yok:** Hiçbir araçta, tabelada veya akaryakıt istasyonunda gerçek marka logosu bulunmaz.
- **Dil & Yazı:** Kaynak dil Türkçe, şapkalı `â` kullanılmaz (`garaj`, `tezgah`, `kağıt`, `hala`, `kar`). Görsellere yazı basılmaz; yazılar `PixelFont` + `Loc.t()` ile oyun içinde basılır.

---

## 2. 2:1 Elmas İzometrik Izgara ve Yükseklik (2.5D)

| Kural | Değer |
|---|---|
| Temel izometrik karo (sanat pikseli) | `32 × 16` px |
| Ekranda çizim boyutu (`2× nearest`) | `64 × 32` dünya pikseli |
| Yükseklik basamağı (`1 z-birimi`) | `4` sanat pikseli (`8` dünya pikseli) dikey ofset |
| Kamera & Taban Çözünürlük | `1280 × 720` (`canvas_items`, geniş ekranda açılır) |
| Derinlik sıralaması (Y-Sort) | `depth = (wx + wy) * 0.5 + z_bias` |

### Eğimli Karolar & Arazi Katmanları
Offroad simülasyonu düz zeminde hissedilmez. Bu yüzden 2:1 izometrik zemin 3 katmanla çizilir:
1. **Temel Yükseklik Karonu:** Düz, 4 ana eğim (`N/E/S/W`), 4 iç/dış köşe rampası ve kaya/toprak yamaç etekleri (cliff skirt).
2. **Yüzey Örtüsü & Otomatik Geçiş (Autotile):** Asfalt, stabilize çakıl, orman toprağı, çimen, kayalık, sığ dere, derin bataklık çamuru.
3. **Dinamik Deformasyon Katmanı (Teker İzleri):** Araç geçtikçe chunk'ın `rut_layer` dokusuna koyu çamur (`#3b2214` / `#2b180e`) ve kenar sıçrama çamuru (`#5e3822`) işlenir; su birikintileri çukur izlere dolar!

---

## 3. Genişletilmiş KocRunner Paleti (KocValley 48 + Offroad 16 = 64 Renk)

KocValley'nin 48 renkli OKLab kilitli paleti birebir korunur (ahşap UI, kağıt paneller, sıcak kiremit, çimen, asfalt, sarı farlar). Offroad doğası için **16 yeni doğa/çamur/çam/kaya tonu** eklenir:

| Grup | Hex Kodları | Kullanım |
|---|---|---|
| **Derin Çamur & Bataklık** | `#3b2214`, `#54321e`, `#6e4429`, `#855a3c` | Islak çamur, teker izi, sıçrama |
| **Karaçam Ormanı** | `#243b24`, `#33522f`, `#486e3b`, `#628a48` | Çam ağaçları, yosun, eğrelti |
| **Dağ Kayası & Taş Ocağı** | `#525761`, `#6d7480`, `#99a0ab`, `#babfc7` | Şev, kayalık patika, çakıl |
| **Akarsu & Nehir Geçidi** | `#1f4f7a`, `#2f7bbd`, `#5fa4d4`, `#c2d2de` | Derin nehir, sığ geçit, köpük |

Tam palet JSON dosyası: `scratch/palette_offroad.json` (projeye `tools/sprite_forge/palette_locked/palette.json` olarak aktarılır).

---

## 4. Çok Açılı İzometrik Araç Çizim Sistemi (Modüler Katmanlama)

KocValley'deki gibi tek bir sabit sprite yerine, yükseltmelerin (süspansiyon yüksekliği, lastik tipi/çapı, kasa eklentisi, kargo, çamur) **araç üstünde canlı görünmesi** için her araç **16 izometrik yön** (`22.5°` adım; simetrik sol/sağ yansıma ile fiilen 9 benzersiz açı çizilip aynalanabilir, asimetrik ekipmanlar ayrı katmanda çizilir) ve **5 görsel katman** halinde render edilir:

1. **Gölge Katmanı:** Aracın altındaki eliptik/izometrik zemin gölgesi (`#23150e`, `%28` saydamlık, yükseltilmiş süspansiyonda gölge biraz daha aşağıda ve hafif ayrık durur).
2. **Tekerlek & Süspansiyon Katmanı:** Seçili lastik tipine (**Asfalt / Arazi / Offroad / Çamur / Zincirli**) ve çapa göre ayrı çizilir; her tekerlek kendi süspansiyon sıkışmasına ve çamur batma derinliğine göre dikey (`±4` sanat pikseli) oynar! Ön tekerlekler direksiyon açısına göre döner.
3. **Şasi & Boya Maskesi Katmanı:** Gövde + boya maskesi (`*_m.png`, KocValley'deki `PixelArt.paint` kuralı: cam, far, tampon ve lastik boyanmaz). Gövde, aracın `pitch` (yokuş yukarı/aşağı) ve `roll` (yana yatma) açısına göre piksel-snapped eğim ofseti alır.
4. **Çamur & Hasar Katmanı:** Tekerlek çamurlukları ve marşpiyellere çamurda geçtikçe biriken piksel çamur kaplaması; hasar aldıkça motor kaputunda duman/buhar VFX.
5. **Eklenti & Kargo Katmanı:** Şnorkel, tavan sepeti, açık kasa/bakım kasası/tanker, üstündeki kargo blokları (tomruk, çelik kiriş, sandık, yakıt varili) ve aktif vinç çelik halatı (`draw_line` + gerginlik titremesi).

### Araç Sanat Pikseli Ölçekleri (`1×` Sanat Pikseli → Ekranda `2×`)
| Sınıf | Çerçeve Boyutu (1× sanat px) | Ekranda Boyut (2×) |
|---|---|---|
| Scout | `44 × 36` | `88 × 72` |
| Minivan | `48 × 38` | `96 × 76` |
| Kamyonet / Panelvan | `54 × 42` | `108 × 84` |
| Büyük Kamyon (6×6) | `68 × 50` | `136 × 100` |
| Ağır Kamyon (8×8) | `78 × 56` | `156 × 112` |

---

## 5. Arayüz (HUD & Garaj) — KocValley `UiKit` Mirası

KocValley'nin **ahşap çerçeve (`#4a2b1a`/`#7a4a2b`) + krem kağıt (`#f3e2bd`) + pirinç/demir köşebent** tarzı aynen korunur; sürüş ekranı dünyayı kapatmayacak şekilde sade tutulur:
- **Sol Üst:** Bölge adı (`Karaçam Vadisi`), aktif takip edilen görev/sözleşme kartı (katlanabilir) ve kargo listesi.
- **Sağ Üst:** Mini harita (pusula, keşfedilen/sisli alan, aktif araç ve görev işareti; tıklayınca Tam Harita açılır) + saat/hava durumu.
- **Sol Alt:** Kompakt **Offroad Gösterge Paneli** (`260×124` px):
  - Analog devir saati & hız (`km/s`), yakıt çubuğu (`L` + `L/dk` anlık tüketim), araç hasar ikonları (motor/şanzıman/süspansiyon/lastik/yakıt deposu).
- **Sağ Alt:** **Aktarma & Vinç Konsolu**:
  - Etkileşimli **Vites Kolu Kutusu** (`R / N / L- / L / L+ / A / H`), **AWD** anahtarı, **DİF. KİLİT** anahtarı, **VİNÇ** hızlı düğmesi ve **EL FRENİ** ikonu.
  - Dokunmatik ekranda sol alt yön okları, sağ alt gaz/fren/vinç başparmak yayı (en az `64×64` px).

---

## 6. Nano Banana + Sprite Forge Üretim Boru Hattı

1. **Konsept & Referans Aşaması (Nano Banana):** Logo, izometrik dünya konsepti, Harita 1 taktik haritası, Garaj arayüzü ve 10 başlangıç aracının 5 sınıf tasarım paftası Nano Banana ile üretilir.
2. **Piksel Kilitleme (KocValley `sprite_forge`):** Nano Banana çıktıları `pixel_reduce.py` + `palette_tool.py --palette palette_offroad.json --strict` boru hattından geçirilerek **0 yarı saydam piksel** ve **0 palet dışı piksel** garantisine alınır.
3. **Oyun-İçi Çok Açılı Üretim:** Onaylanan Nano Banana araç siluetleri referans alınarak 16-yönlü oyun-içi katmanlı sprite sheet'ler üretilir ve `pixel_qa.py --strict` testinden geçirilir.
