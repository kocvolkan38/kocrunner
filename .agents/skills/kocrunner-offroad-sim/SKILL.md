---
name: kocrunner-offroad-sim
description: >-
  KocRunner SnowRunner-tarzı 3D mantıksal offroad araç fiziği, yükseltme sistemi ve veri güdümlü
  harita/araç/görev genişletme skill'i. Yeni araç, yükseltme veya harita eklerken oku.
---

# KocRunner Offroad Simülasyon & Veri Skill'i

## Veri Güdümlü Dosyalar (`godot/data/` & `data/`)
- `vehicles.json`: 5 sınıf (Scout, Kamyonet, Panelvan, Minivan, Büyük Kamyon). Yeni araç eklemek için JSON girdisi + `tools/build_iso_assets.py` içine 3D gövde tanımı eklenir.
- `engines.json` & `upgrades.json`: Motor tork eğrisi (`power_kw`, `peak_torque_nm`, `fuel_load_lpm`), şanzıman dişli oranları (`R/N/L-/L/L+/A/H`), süspansiyon yüksekliği (`std`/`raised`) ve 3 yüzeyli lastik matrisi (`asphalt`/`dirt`/`mud`/`ice`).
- `map1_karacam_vadisi.json`: Tek parça 256×256 harita POI, gözetleme kulesi, altyapı onarımı, gizli yükseltme ve mahsur araç noktaları. Yeni haritalar `data/maps/<id>/` altına aynı şemayla eklenir.

## Fizik Kuralları (`scripts/world/offroad_physics.gd`)
- Tüm fizik 3D mantıksal metre uzayında `60 Hz` sabit adımda çözülür (`Iso.world_to_iso` yalnızca çizimde kullanılır).
- Her yükseltme doğrudan fizik denklemlerine girer: motor torku, şanzıman oranı/patinaj limiti, süspansiyon yüksekliği (karın oturma eşiği `belly_drag`), lastik tutunma katsayısı, AWD yakıt çarpanı ve kargo kütlesi/ağırlık merkezi (`CoG`).
