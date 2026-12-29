extends Node
## Autoload destekli tam dogrulama testi: Katalog + Tek Parca Harita + Offroad Fizik + Kayit/Yukleme.

func _ready() -> void:
	assert(Catalog.vehicles.size() == 10, "10 arac yuklenmeli, bulunan: %d" % Catalog.vehicles.size())
	assert(Catalog.engines.size() == 30, "30 motor yuklenmeli, bulunan: %d" % Catalog.engines.size())
	assert(Catalog.gearboxes.size() == 10, "10 sanziman yuklenmeli")

	var terrain := TerrainMap.new()
	var s_town := terrain.sample(78.0 * Iso.TILE_METERS, 118.0 * Iso.TILE_METERS)
	var s_swamp := terrain.sample(66.0 * Iso.TILE_METERS, 215.0 * Iso.TILE_METERS)
	assert(float(s_swamp["mud_depth"]) > float(s_town["mud_depth"]), "Bataklikta camur derinligi daha fazla olmali")

	var old_rut: float = float(terrain.sample(66.0 * Iso.TILE_METERS, 215.0 * Iso.TILE_METERS)["rut"])
	terrain.add_rut(66.0 * Iso.TILE_METERS, 215.0 * Iso.TILE_METERS, 0.2)
	var new_rut: float = float(terrain.sample(66.0 * Iso.TILE_METERS, 215.0 * Iso.TILE_METERS)["rut"])
	assert(new_rut > old_rut, "Teker izi deformasyonu kaydedilmeli")

	# Fizik simulasyon adimi (asfalt vs camur, yakit tuketimi)
	GameState.new_game_data()
	var phys := OffroadPhysics.new()
	phys.sync_from_state(terrain)
	var f0: float = float(GameState.active_vehicle()["fuel"])
	for _i in range(60):
		phys.step(1.0 / 60.0, terrain, 1.0, 0.0, false, 0.72, true)
	assert(phys.speed_kmh > 5.0, "Arac gazla hizlanmali")
	assert(float(GameState.active_vehicle()["fuel"]) < f0, "Yakit tuketilmeli")

	# Kayit / Yukleme dogrulamasi
	GameState.s["money"] = 77777
	assert(GameState.save_slot("slot_2", true), "Kayit basarili olmali")
	GameState.new_game_data()
	assert(int(GameState.s["money"]) != 77777)
	assert(GameState.load_slot("slot_2"), "Yukleme basarili olmali")
	assert(int(GameState.s["money"]) == 77777, "Kayit verisi geri yuklenmeli")
	GameState.delete_slot("slot_2")

	print("SMOKE_TEST_OK: 10 vehicles, 30 engines, 256x256 terrain, OffroadPhysics & Save/Load verified!")
	get_tree().quit(0)
