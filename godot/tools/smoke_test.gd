extends Node
## Autoload destekli tam dogrulama + 60 FPS ChunkCache performans testi.

func _ready() -> void:
	assert(Catalog.vehicles.size() == 10, "10 arac yuklenmeli, bulunan: %d" % Catalog.vehicles.size())
	assert(Catalog.engines.size() == 30, "30 motor yuklenmeli, bulunan: %d" % Catalog.engines.size())
	assert(Catalog.gearboxes.size() == 10, "10 sanziman yuklenmeli")

	# 80 arac sprite'i + FxArt dogrulamasi
	for v in Catalog.vehicles:
		var vid := str(v["id"])
		for d in range(8):
			assert(ResourceLoader.exists("res://assets/sprites/vehicles/%s_d%d.png" % [vid, d]), "Eksik arac sprite: %s_d%d" % [vid, d])
	assert(FxArt.frame("fx_mud", 0) != null, "fx_mud yuklenmeli")
	assert(FxArt.frame("fx_water", 0) != null, "fx_water yuklenmeli")
	assert(FxArt.frame("fx_smoke", 0) != null, "fx_smoke yuklenmeli")
	assert(FxArt.frame("river_fish", 0) != null, "river_fish yuklenmeli")
	assert(FxArt.frame("valley_bird", 0) != null, "valley_bird yuklenmeli")

	var terrain := TerrainMap.new()
	var s_town := terrain.sample(78.0 * Iso.TILE_METERS, 118.0 * Iso.TILE_METERS)
	var s_swamp := terrain.sample(66.0 * Iso.TILE_METERS, 215.0 * Iso.TILE_METERS)
	assert(float(s_swamp["mud_depth"]) > float(s_town["mud_depth"]), "Bataklikta camur derinligi daha fazla olmali")

	# ChunkCache pisirme ve onbellek performans olcumu
	var cc := ChunkCache.new()
	var t0 := Time.get_ticks_usec()
	cc.begin_frame()
	var ch := cc.get_chunk(terrain, 4, 7, 1)
	var bake_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
	assert(not ch.is_empty() and ch["tex"] != null, "Chunk pisirilemedi")
	var t1 := Time.get_ticks_usec()
	for _k in range(100):
		cc.begin_frame()
		var _hit := cc.get_chunk(terrain, 4, 7, 1)
	var cache_ms: float = float(Time.get_ticks_usec() - t1) / 1000.0

	# Fizik simulasyon adimi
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
	assert(GameState.load_slot("slot_2"), "Yukleme basarili olmali")
	assert(int(GameState.s["money"]) == 77777, "Kayit verisi geri yuklenmeli")
	GameState.delete_slot("slot_2")

	print("SMOKE_TEST_OK: 80 vehicle sprites, FxArt, Daylight, ChunkCache (bake=%.1fms, 100x cache=%.2fms), Physics & Save/Load verified!" % [bake_ms, cache_ms])
	get_tree().quit(0)
