# KocRunner (KoçRunner)

<p align="center">
  <img src="godot/assets/sprites/boot_splash.png" alt="KocRunner" width="640" />
</p>

<p align="center">
  <a href="https://kocvolkan38.github.io/kocrunner/" target="_blank" rel="noopener noreferrer">
    <img src="docs/assets/play_web_button.png" alt="KocRunner — Tarayıcıda Oyna (Web)" width="340" />
  </a>
</p>

**KocValley**'nin sıcak 16-bit piksel sanat ruhunu **2:1 izometrik bakış**, **tek parça (sahne geçişsiz) kesintisiz dev açık dünya** ve **SnowRunner seviyesinde gerçekçi offroad araç/arazi simülasyonu** ile birleştiren sandbox lojistik ve keşif oyunu (**Godot 4.8 • GDScript**).

## Hemen Oyna

- **Tarayıcı (Web):** Yukarıdaki butona tıklayarak veya doğrudan [kocvolkan38.github.io/kocrunner](https://kocvolkan38.github.io/kocrunner/) adresinden kurulumsuz oynayabilirsin.
- **Android (APK):** En güncel imzalı `kocrunner.apk` sürümünü [Releases](https://github.com/kocvolkan38/kocrunner/releases/latest) sayfasından indirip kurabilirsin.

## Öne Çıkan Özellikler

- **Tek Parça Harita (`Karaçam Vadisi` — 256×256 karo):** Sahne geçişi olmadan garajdan çıkıp asfalt, çakıl, dik kaya ocağı, nehir geçidi, derin sazlık bataklığı ve karaçam ormanına kesintisiz sürüş.
- **Simülasyon Araç Fiziği:** 3D mantıksal koordinatlı motor tork eğrisi, şanzıman oranları (`R / N / L- / L / L+ / A / H`), AWD (4×4/6×6/8×8), Diferansiyel Kilidi, süspansiyon yüksekliği, 3 yüzeyli lastik tutunma matrisi (`Asfalt / Toprak / Çamur`), dinamik çamur batması ve kalıcı teker izleri, su/şnorkel, vinç ve kargo ağırlık merkezi.
- **4 Ana Mekanik Yükseltme:** Motor (30 motor), Şanzıman (10 şanzıman), Süspansiyon (Standart / Yükseltilmiş) ve Lastik tipleri & çapları sürüş fiziğini doğrudan değiştirir.
- **10 Başlangıç Aracı (5 Sınıf × 2):**
  - **Scout:** Dağcı 4x4, Bozkurt SUV
  - **Kamyonet:** Toros Pikap 1500, Kaya 3500 HD
  - **Panelvan:** Yolcu Kargo 4x4, Fırtına Sprinter AWD
  - **Minivan:** Vadi Aile 4WD, Poyraz MultiVan AWD
  - **Büyük Kamyon:** Demir 6x6, Anadolu Titan 8x8
- **KocValley Arayüz Mirası:** Özel piksel sanat açılış ekranı (`boot_splash.png` + Web ahşap-pirinç ilerleme çubuğu), ana menü, çoklu yuvalı kayıt/yükleme (otomatik + 3 manuel slot), 3 sekmeli ayarlar, dinamik HUD, pusulalı mini harita, 24 saatlik gündüz-gece döngüsü ve Android dokunmatik kontroller.

## Kontroller

| Tuş | İşlev |
|---|---|
| `W / S / A / D` veya Oklar | Gaz, Fren, Direksiyon |
| `Boşluk` | El Freni |
| `Q` / `Z` | AWD (4×4/6×6/8×8) / Diferansiyel Kilidi |
| `F` veya `V` | Vinç (en yakın ağaca bağla/çek) |
| `R` / `T` | Vites Yükselt / Düşür (`R, N, L-, L, L+, A, H`) |
| `E` | Etkileşim (Garaj, Yakıt, Kargo, Köprü, Kule, Kurtarma) |
| `G` / `M` / `J` | Garaj / Bölge Haritası / Görevler |
| `F5` / `ESC` | Hızlı Kayıt / Menü & Kayıt Yönetimi |

## Yerel Geliştirme (Godot 4.8)

1. Godot 4.8 ile `godot/project.godot` dosyasını aç.
2. `F5` ile çalıştır.

## Tasarım & Belgeler

- [Oyun Tasarım Dokümanı (GDD)](game_design_doc.md)
- [İzometrik Sanat Tasarımı](art_style.md)
- [Simülasyon Fiziği](docs/fizik_ve_simulasyon.md)
- [Harita 1 (Karaçam Vadisi) & Görevler](docs/harita_ve_gorevler.md)
- [10 Araç Kataloğu](docs/arac_katalogu.md)
