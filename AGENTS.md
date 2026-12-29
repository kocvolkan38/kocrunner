# KocRunner: çalışma notları
- Oyun `godot/` klasöründe geliştirilecektir (Godot 4.8, GL Compatibility, GDScript).
- Görsel, araç, arazi veya arayüz eklemeden önce `art_style.md` dosyasını oku ve `#23150e` dış çizgi, sol üst ışık ve 2:1 izometrik piksel kurallarına uy.
- Harita tek parçadır; sahne geçişi eklenmez. Yeni bölgeler `data/maps/<id>/`, yeni araçlar `data/vehicles.json` altına veri güdümlü eklenir.
- Metinlerde şapkalı `â` kullanılmaz ve tüm metinler `Loc.t()` / `Loc.f()` ile yazılır.
- **Local Git kuralı:** Her değişiklik/iş tamamlandığında açıklayıcı Türkçe bir mesajla local Git'e commit at (`git add -A && git commit -m "..."`).
