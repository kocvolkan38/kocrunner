---
name: kocrunner-godot-perf
description: >-
  KocRunner Godot 4.8 (GL Compatibility, Web WASM + Android) 60 FPS performans ve chunk-baking
  mimarisi skill'i. Dünya çizimi, zemin, gölge, VFX veya harita kodu yazmadan önce oku.
---

# KocRunner Godot 4.8 Performans & Render Skill'i

## Altın Kural: Kare Başına Karo Döngüsü YASAK!
WebAssembly (tek iş parçacıklı) ve Android cihazlarda `world_stage.gd` içinde her kare yüzlerce/binlerce `draw_colored_polygon` çağrısı yapmak FPS'i 5'e düşürür.

## Zorunlu 60 FPS Render Mimarisi
1. **Pişmiş Chunk Dokuları (`16×16` karo = 1 `ImageTexture`):**
   - `256×256` tek parça harita `16×16` karoluk chunk'lara bölünür (`16×16 = 256` chunk).
   - Her görünür chunk, önceden üretilmiş piksel sanat 2:1 izometrik karo dokularıyla (`grass`, `dirt`, `mud`, `gravel`, `asphalt`, `rock`, `water`, `bridge` + eğim gölgesi + çamur izleri) **yalnızca 1 kez** `Image` üzerine pişirilir ve LRU önbelleğinde (`max 20 chunk`) saklanır.
   - Ekranda tüm zemin yalnızca **4 ila 9 `draw_texture`** çağrısıyla çizilir!
   - Araç çamurda yeni teker izi açtığında yalnızca o tek chunk'ın `dirty` bayrağı işaretlenir ve saniyede en fazla 3 kez yeniden pişirilir (ya da çamur izi hafif ayrı decal listesinde çizilir).
2. **Görünüm Kırpma (Viewport Frustum Culling):**
   - Sadece kameranın `Rect2.grow(160)` alanına düşen `prop_buckets` (ağaç, kaya, bina, kule, VFX) çizim listesine girer.
   - Hedef bütçe: kare başına **< 120 `draw_texture`** çağrısı, `0` kare içi `PackedVector2Array` tahsisi.
3. **KocValley Efekt & Atmosfer Katmanları:**
   - `Daylight` 24 saatlik kesintisiz atmosfer örtüsü + yönlü güneş gölgeleri + akşam far konileri.
   - `FxArt` 1×→2× animasyonlu piksel VFX (`fx_mud`, `fx_water`, `fx_smoke`, `fx_dust`, `fx_spark`).
   - `see_through` yakın ağaç/bina arkasında kalınca yumuşak saydamlaşma.
4. **Doğrulama:** Her render değişikliğinden sonra `godot --headless --path godot res://tools/smoke_test.tscn` ile hem fizik/kayıt hem de chunk pişirme süresi ölçülür.
