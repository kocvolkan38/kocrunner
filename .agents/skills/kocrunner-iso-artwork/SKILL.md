---
name: kocrunner-iso-artwork
description: >-
  KocRunner 2:1 izometrik piksel sanat üretim rehberi. KocValley'nin sıcak #23150e paletini
  cayden970207/nb3-pixel-craft Tek Ortak Cetvel (45°/30.0°, 32px=1m, 5-yön+ayna, --key green,
  0 yarı-saydam QA) kurallarıyla birleştirir. Yeni araç, bina, ağaç, zemin karosu veya VFX eklerken oku.
---

# KocRunner İzometrik Piksel Sanat Skill'i

## 1. Tek Ortak Cetvel (One Shared Ruler)
- **Kamera:** Ortografik, `45°` azimut, **`30.0°` eğim** (`35.264°` değil — temiz `2:1` piksel basamağı verir).
- **Ölçek:** `32 sanat pikseli = 1 metre` (ekranda `2× nearest`).
  - `WX × WY × H` metrelik nesne: genişlik `(WX + WY) × 22.6 px`, yükseklik `(WX + WY) × 11.3 + H × 27.7 px`.
  - İnce korkuluk/direk/vinç borusu en az `0.09 m` (`2 px`) kalınlıkta olmalıdır.
- **Dış Çizgi & Işık:** 1 px koyu kahve `#23150e` (asla `#000000` saf siyah yok, en koyu ton ≥ 24). Sol üstten sıcak ışık (`#fff0cf`), sağ alttan morumsu kahve gölge (`#1d1420`).

## 2. Üretim Boru Hattı
- **Araçlar (10 Başlangıç + Gelecek Filo):**
  - `tools/build_iso_assets.py` ile 3D-ortografik (`45°/30.0°`) silüet kilidi + KocRunner 64 renk palet kilidi ile **8 izometrik yön** (`S, SE, E, NE, N` üretilir; `NW, W, SW` otomatik aynalanır — `%37.5` tasarruf).
  - Nano Banana boyama kullanılıyorsa: kırmızı/bordo araçlarda (`Dağcı 4x4`, `Vadi Aile 4WD`) **asla magenta**, mutlaka **`--key green`** kullan; önce 1 pilot yön üretip 3× büyüteçte denetle.
- **Binalar ("Break the Box"):** Düz dikdörtgen kutu yasak! En az 3 duvar yüksekliği, kademeli çatı, taş temel, ahşap sundurma ve sıcak yanan pencereler.
- **Ağaçlar & Doğa:** 3D yaprak küreleri gürültü yapar — karaçam ağaçları, eğrelti otları ve bataklık ağaçları her zaman 2D katmanlı piksel kümesi olarak çizilir.
- **Canlı Doğa Efektleri (`nb3-pixel-craft` teknikleri):**
  - Nehir alabalığı/balığı: tek yan sprite, tam piksel sütunu bükme (`%4–%10` genlik, `%12` üstü dış çizgiyi kırar).
  - Vadi kuşları: gaga/burun noktasına sabitlenmiş (`--pin`) 4–6 karelik kanat çırpma + süzülme.
- **Nötr Yol Zemini:** Asfalt/çakıl nötr soğuk gri (`R - B <= 18`) tutulur ki `Daylight` 24 saatlik ışıklandırması zemini çamurlaştırmasın.

## 3. Zorunlu Piksel QA
Her üretilen sprite şu kontrollerden geçer (`tools/build_iso_assets.py` otomatik doğrular):
- `0` yarı saydam piksel (`alpha == 0` veya `alpha == 255`)
- `0` saf siyah (`#000000`) piksel
- En fazla 48–64 renk, yalnız gürültü pikseli ≤ %2
- Godot'ta her yerde `TEXTURE_FILTER_NEAREST` ve `2d/snap/snap_2d_transforms_to_pixel = true`.
