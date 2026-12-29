# KocRunner: çalışma notları
- Oyun `godot/` klasöründe geliştirilecektir (Godot 4.8, GL Compatibility, GDScript).
- Görsel, araç, arazi veya arayüz eklemeden önce `art_style.md` ve `.agents/skills/kocrunner-iso-artwork/SKILL.md` dosyalarını oku: `45°/30.0°` 2:1 izometrik cetvel, `#23150e` 1px dış çizgi, sol üst ışık, 0 yarı saydam piksel ve `nearest` kurallarına uy.
- Dünya çiziminde `.agents/skills/kocrunner-godot-perf/SKILL.md` uyarınca asla kare başına karo poligon döngüsü yazma; 16×16 pişmiş chunk `ImageTexture` önbelleği + uzamsal kırpma kullan (60 FPS Web/Android hedefi).
- Harita tek parçadır; sahne geçişi eklenmez. Yeni bölgeler `data/maps/<id>/`, yeni araçlar `data/vehicles.json` altına veri güdümlü eklenir.
- Metinlerde şapkalı `â` kullanılmaz ve tüm metinler `Loc.t()` / `Loc.f()` ile yazılır.
- **Local Git kuralı:** Her değişiklik/iş tamamlandığında açıklayıcı Türkçe bir mesajla local Git'e commit at (`git add -A && git commit -m "..."`).
