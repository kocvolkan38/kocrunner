---
trigger: always_on
---
# KocRunner Proje Kuralları
- Her yeni görsel, araç, bina, ağaç veya efekt eklerken `.agents/skills/kocrunner-iso-artwork/SKILL.md` ve `art_style.md` kurallarına uy: `45°/30.0°` 2:1 izometrik cetvel, `#23150e` 1px dış çizgi, sol üst sıcak ışık, 0 yarı saydam piksel, `nearest` süzgeç.
- Dünya render'ında asla kare başına karo poligon döngüsü yazma; `.agents/skills/kocrunner-godot-perf/SKILL.md` uyarınca pişmiş chunk `ImageTexture` önbelleği ve uzamsal kırpma kullan (hedef: 60 FPS Web + Android).
- Harita tek parçadır; sahne geçişi eklenmez. Metinlerde şapkalı `â` kullanılmaz ve `Loc.t()`/`Loc.f()` üzerinden geçer.
- Her büyük iş sonunda `godot --headless --path godot res://tools/smoke_test.tscn` çalıştır ve açıklayıcı Türkçe mesajla local Git'e commit at.
