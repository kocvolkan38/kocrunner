# KocRunner — Simülasyon Araç ve Arazi Fiziği Tasarımı

KocRunner'da sürüş hissi "izometrik arcade" değil, **gerçek kuvvetlere dayalı offroad simülasyonu**dur. Tüm fizik hesaplamaları **3D mantıksal dünya uzayında `(x, y, z)`** sabit `60 Hz` adımda (`_physics_process(dt = 1/60)`) çözülür ve yalnızca render aşamasında 2:1 izometrik ekrana yansıtılır.

---

## 1. Koordinat Sistemi ve 2.5D İzometrik Yansıtma

- Mantıksal birimler **metre** cinsindendir (`1 izometrik karo = 4.0 m × 4.0 m`, yani `256×256` harita = `1024 m × 1024 m` yoğun, her metresi dolu offroad arazisi; veya `8 m` karo ile `2.05 km × 2.05 km` — harita ölçeği `TILE_METERS = 6.0` önerilir: `1.54 km × 1.54 km`).
- Yansıtma formülü:
  ```gdscript
  func world3d_to_iso(pos: Vector3) -> Vector2:
      var gx := pos.x / TILE_METERS
      var gy := pos.y / TILE_METERS
      var ix := (gx - gy) * 32.0
      var iy := (gx + gy) * 16.0 - pos.z * PIXELS_PER_METER_Z
      return Vector2(ix, iy)
  ```
- Her `(x, y)` noktasında arazi örneklemesi şu veriyi döndürür (`TerrainSample`):
  - `ground_z`: Sert zemin yüksekliği (metre, bilinear enterpolasyonlu heightfield)
  - `surface_normal`: Yüzey normali `Vector3` (yokuş ve yan eğim hesapları için)
  - `surface_type`: `ASPHALT | GRAVEL | DIRT | MUD | ROCK | WATER | BRIDGE`
  - `mud_depth`: Mevcut yumuşak çamur derinliği (`0.0 – 1.2 m`) + kalıcı teker izi derinliği (`rut_depth`)
  - `water_level`: Su yüzeyi yüksekliği (`water_depth = max(0, water_level - ground_z)`)

---

## 2. Güç Aktarma Organı (Motor → Şanzıman → Transfer Kutusu → Akslar)

```mermaid
flowchart LR
    ENG["Motor (Engine)\nRPM & Tork Eğrisi τ(ω)"] --> GBX["Şanzıman (Gearbox)\nDişli Oranı g_i & Verim η"]
    GBX --> TFR["Transfer Kutusu (AWD)\n2WD (Arka) vs AWD (Ön+Arka)"]
    TFR --> DIFF["Diferansiyel & Kilit\nAçık Dif vs Diff-Lock"]
    DIFF --> WHL["Tekerlekler (4 / 6 / 8)\nYarıçap r, Kayma Oranı s,\nÇekiş Kuvveti F_t"]
```

### 2.1 Motor (Engine)
Her motorun gerçekçi 5 noktalı tork eğrisi vardır (`idle_rpm = 750`, `peak_torque_rpm`, `redline_rpm`):
- Çıkış torku: $\tau_{\text{eng}} = \text{throttle} \cdot \tau_{\text{curve}}(\text{RPM}) \cdot \text{damage\_mult}$
- Motor hasar gördükçe (`health < 0.5`) tepe tork düşer, rölanti tekler ve motor durma (stop etme) riski doğar.
- Anlık yakıt tüketimi (L/dk):
  $$\dot{V}_{\text{fuel}} = F_{\text{idle}} + F_{\text{load}} \cdot \text{throttle} \cdot \frac{\text{RPM}}{\text{RPM}_{\max}} \cdot (1 + 0.28 \cdot \mathbb{1}_{\text{AWD}})$$
  *Yani yokuşta tam gaz + AWD açıkken yakıt bariz hızla erir; hafif yolda AWD'yi kapatmak gerçek stratejidir!*

### 2.2 Şanzıman (Gearbox) ve Vites Modları
| Vites | Davranış | Nerede Kullanılır? |
|---|---|---|
| `R` | Geri vites (yüksek tork, düşük hız) | Manevra, sıkışınca geri çıkma |
| `N` | Boş (motor tekerlerden ayrılır) | Yokuş aşağı yakıtsız süzülme, çekilme |
| `L-` | Süper ağır düşük vites (Offroad/Heavy şanzıman) | En derin bataklık, teker patinajını sıfıra indirme |
| `L` | Düşük vites (yüksek tork, düşük devir sınırı) | Çamur, dik tırmanış, Diff-Lock kullanımı |
| `L+` | Hızlı düşük vites (Offroad şanzıman) | Orta çamur ve stabilize tırmanış |
| `A` | Otomatik ileri (`1..4`, `1..5` veya `1..6`) | Normal sürüş; yük altında geç vites yükseltir |
| `H` | Yüksek Sabit (High Gear) | Vites düşürmeden tepeye/çamur girişine momentumla girme (hız çok düşerse stop eder!) |

- **Vites geçiş anı:** Tork kısa süreli (`0.18 s`) kesilir, devir düşer ve aracın burnu hafifçe öne eğilir (KocValley'deki sürüş hissinden esinli).

### 2.3 AWD ve Diferansiyel Kilidi (Diff-Lock)
- **AWD Kapalı (RWD / 2WD / 6×4):** Tüm tork arka aks(lar)a gider. Ön tekerler çamurda pasif sürükleme direnci yaratır ama yakıt tasarrufu sağlar.
- **AWD Açık (4×4 / 6×6 / 8×8):** Tork ön ve arka akslar arasında ağırlık/oran dağılımına (`40/60` veya `33/67`) göre paylaştırılır.
- **Açık Diferansiyel:** Tek bir teker çamura/havaya düşerse, açık diferansiyel torkun çoğunu kayan tekere kaçırır — diğer teker kuru kayada dursa bile araç ilerleyemez!
- **Diferansiyel Kilidi (Diff-Lock) Açık:** Aynı akstaki sol ve sağ tekerlekler aynı açısal hızda (`ω_L = ω_R`) dönmeye zorlanır; kuru zemindeki teker tüm çekişi üstlenir.
  - **Bedeli:** Dönüş yarıçapı `%30` büyür; sert asfaltta dönüş yaparken şanzıman/aks gerilimi hasar biriktirir.

---

## 3. Tekerlek, Lastik ve Çamur Deformasyon Fiziği

### 3.1 Lastik Tutunma Matrisi
Her lastik seti 4 ana parametre taşır: `radius_m`, `asphalt_grip`, `dirt_grip`, `mud_grip` (ek olarak `ice_grip` ileri haritalar için).

| Lastik Tipi | Asfalt | Toprak / Çakıl | Çamur | Karakter |
|---|---|---|---|---|
| **Asfalt (Highway)** | `1.10` | `0.55` | `0.25` | Hızlı, sessiz, çamurda anında saplanır |
| **Arazi (All-Terrain)** | `0.95` | `0.85` | `0.55` | Dengeli günlük lojistik |
| **Offroad** | `0.80` | `1.10` | `0.85` | Orman yolları ve kayalık tırmanış |
| **Çamur (Mudtires)** | `0.70` | `1.00` | `1.20` | Bataklık canavarı; asfaltta biraz kaygan |
| **Ağır Çamur (Heavy Mud)** | `0.65` | `0.95` | `1.35` | Sadece 6×6 ve 8×8 ağır kamyonlarda |

### 3.2 Tekerlek Batması ve Dinamik Çamur Direnci
Her tekerlek için yük $F_z$, lastik temas genişliği $w$ ve zemin yumuşaklığına göre **batma derinliği (`sink`)** hesaplanır:
1. Çamurlu karede tekerlek ne kadar ağırsa ve **teker patinajı (`wheel_slip`)** ne kadar yüksekse, teker zemini o kadar hızlı kazar:
   $$\Delta \text{rut} = k_{\text{dig}} \cdot |\text{slip}| \cdot \frac{F_z}{w \cdot r} \cdot dt$$
   *Sonuç:* Çamurda `A` viteste tam gaz basmak tekerleri boşuna döndürüp aracı gövdesine kadar gömer! `L-` veya `L` vitesle düşük patinajda ilerlemek aracı yüzeyde tutar — tıpkı gerçek SnowRunner gibi!
2. **Gövde Oturması (Belly Drag):** Eğer tekerleklerin ortalama batma derinliği aracın **yerden yüksekliğini (`clearance_m`)** aşarsa, şasi altı çamura/kayaya sürter ve dev bir sürtünme kuvveti (`F_belly`) doğar. Yükseltilmiş süspansiyon + büyük lastik doğrudan bu eşiği yükseltir!

---

## 4. Süspansiyon, Ağırlık Merkezi (CoG) ve Devrilme

- Her araçta tekerlek başına (`4`, `6` veya `8` nokta) yay–amortisör modeli çalışır:
  $$F_{\text{susp}, i} = k_{\text{spring}} \cdot \text{compression}_i - c_{\text{damp}} \cdot \dot{\text{compression}}_i$$
- **Yük Etkisi:** Kasaya yüklenen her kargo slotu (ör. 1 slot Tahta Kalas = `800 kg`, 2 slot Çelik Kiriş = `2.600 kg`, 2 slot Beton Levha = `3.400 kg`) aracın toplam kütlesini artırır **ve** ağırlık merkezini (`CoG.z`) yükseltir.
  - Arka süspansiyon gözle görülür biçimde çöker.
  - Yan eğimli bir dağ yolunda yükseltilmiş süspansiyon + yüksek kargo kombinasyonu aracı yan yatmaya (devrilmeye) iter!
  - Araç devrilme açısını (`roll > 68°`) aşarsa motor boğulur (stop eder) ve kargo kasadan dökülür; kurtarmak için Otonom Scout Vinci veya başka bir araç gerekir.

---

## 5. Su Geçişi, Şnorkel ve Vinç Fiziği

### 5.1 Su Geçişi & Akıntı
- Derin nehir geçişlerinde her teker suyun sürükleme kuvvetini ve **akıntı vektörünü (`river_flow`)** hisseder (hafif scout araçlar güçlü akıntıda sürüklenebilir, ağır 8×8 kamyonlar kaya gibi sabit durur).
- Su yüksekliği aracın **hava giriş yüksekliğini (`intake_height_m`)** aşarsa motor hızla su alır (`engine_water_dmg` artar, uyarı yanar, motor stop eder). **Şnorkel yükseltmesi** bu sınırı tavan hizasına çıkarır.

### 5.2 Vinç (Winch) Fiziği
- Oyuncu aracın 4–6 bağlantı noktasından (ön tampon, arka tampon, sağ/sol şasi) menzil içindeki (`14 m` standart, `20 m` uzun) ağaçlara, elektrik direklerine, kayalara veya başka araçlara çelik halat bağlayabilir.
- Vinç çekildiğinde halat boyunca gerçek bir çekme kuvveti (`F_winch`) uygulanır.
- İnce fidanlar çok yüksek yükte (ör. 15 tonluk kamyon asılınca) **kırılabilir**; kalın karaçamlar ve taş direkler sağlam tutar!
- İki araç birbirine bağlandığında öndeki araç çekici, arkadaki araç "motor çalıştırıp destek verebilen" konvoy moduna geçebilir.
