extends Node
## Veri gudumlu katalog: araclar, motorlar, sanzimanlar, lastikler, kargolar, harita ve gorevler.

var vehicles: Array = []
var vehicles_by_id: Dictionary = {}
var engines: Array = []
var engines_by_id: Dictionary = {}
var gearboxes: Array = []
var gearboxes_by_id: Dictionary = {}
var tire_profiles: Dictionary = {}
var suspension_templates: Dictionary = {}
var cargo_types: Array = []
var cargo_by_id: Dictionary = {}
var trailers: Array = []
var trailers_by_id: Dictionary = {}
var map1: Dictionary = {}
var contracts: Array = []
var tasks: Array = []

const CLASS_NAMES := {
	"scout": "Scout (Keşif)",
	"pickup": "Kamyonet",
	"panelvan": "Panelvan",
	"minivan": "Minivan",
	"heavy_truck": "Büyük Kamyon"
}

const PAINT_PRESETS := [
	{"id": "terracotta", "name": "Kiremit Kırmızı", "hex": "#c43c30"},
	{"id": "forest", "name": "Karaçam Yeşili", "hex": "#3f6336"},
	{"id": "ochre", "name": "Toros Sarısı", "hex": "#e0a435"},
	{"id": "steel_blue", "name": "Çelik Mavisi", "hex": "#2f7bbd"},
	{"id": "sage", "name": "Adaçayı Petrol", "hex": "#4f7c78"},
	{"id": "cream", "name": "Sanayi Kremi", "hex": "#efe8d8"},
	{"id": "maroon", "name": "Vadi Bordosu", "hex": "#8c2129"},
	{"id": "burnt_orange", "name": "Orman Turuncusu", "hex": "#c9743a"},
	{"id": "olive_slate", "name": "Titan Haki", "hex": "#4a5542"}
]

func _ready() -> void:
	_load_all()

func _read_json(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		push_error("Catalog dosyasi bulunamadi: " + path)
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	return parsed if parsed is Dictionary else {}

func _load_all() -> void:
	var vdoc := _read_json("res://data/vehicles.json")
	vehicles = vdoc.get("vehicles", [])
	vehicles_by_id.clear()
	for v in vehicles:
		vehicles_by_id[str(v["id"])] = v

	var edoc := _read_json("res://data/engines.json")
	engines = edoc.get("engines", [])
	engines_by_id.clear()
	for e in engines:
		engines_by_id[str(e["id"])] = e

	var udoc := _read_json("res://data/upgrades.json")
	gearboxes = udoc.get("gearboxes", [])
	gearboxes_by_id.clear()
	for g in gearboxes:
		gearboxes_by_id[str(g["id"])] = g
	tire_profiles = udoc.get("tire_profiles", {})
	suspension_templates = udoc.get("suspension_templates", {})

	var cdoc := _read_json("res://data/cargo_and_trailers.json")
	cargo_types = cdoc.get("cargo_types", [])
	cargo_by_id.clear()
	for c in cargo_types:
		cargo_by_id[str(c["id"])] = c
	trailers = cdoc.get("trailers", [])
	trailers_by_id.clear()
	for t in trailers:
		trailers_by_id[str(t["id"])] = t

	map1 = _read_json("res://data/map1_karacam_vadisi.json")
	_build_missions()

func _build_missions() -> void:
	contracts = [
		{
			"id": "c_connect_valley",
			"title": "Vadiyi Yeniden Bağla",
			"desc": "Kuzey Ahşap Köprüsünü onar ve Kasaba Deposundan Kereste Fabrikasına malzeme hattını aç.",
			"target_poi": "infra_north_bridge",
			"needs": {"steel_beams": 1, "wooden_planks": 2},
			"reward_money": 3500,
			"reward_xp": 350,
			"infra_id": "infra_north_bridge"
		},
		{
			"id": "c_quarry_slide",
			"title": "Taş Ocağı Heyelanı",
			"desc": "Kaya Ocağı asfaltını kapatan heyelanı temizlemek için iş makinesine yedek parça ve yakıt götür.",
			"target_poi": "infra_quarry_slide",
			"needs": {"spare_parts": 2, "fuel_barrel": 1},
			"reward_money": 5200,
			"reward_xp": 500,
			"infra_id": "infra_quarry_slide"
		},
		{
			"id": "c_timber_line",
			"title": "Kereste Hattı",
			"desc": "Tomruk Kesim Alanından Kereste Fabrikasına orta tomruk sevkiyatı yap.",
			"target_poi": "poi_sawmill",
			"needs": {"medium_logs": 2},
			"reward_money": 6800,
			"reward_xp": 650,
			"infra_id": ""
		},
		{
			"id": "c_south_bridge",
			"title": "Güney Çelik Köprüsü",
			"desc": "Baraj yolunu açmak için Güney Çelik Köprüsüne çelik kiriş ve beton blok ulaştır.",
			"target_poi": "infra_south_bridge",
			"needs": {"steel_beams": 2, "concrete_blocks": 2},
			"reward_money": 9500,
			"reward_xp": 900,
			"infra_id": "infra_south_bridge"
		},
		{
			"id": "c_dam_awakens",
			"title": "Karaçam Barajı Uyanıyor",
			"desc": "Final sözleşmesi: Baraj türbini onarımı için beton blok ve çelik kirişleri baraja ulaştır.",
			"target_poi": "poi_dam",
			"needs": {"concrete_blocks": 2, "steel_beams": 2},
			"reward_money": 18000,
			"reward_xp": 1600,
			"infra_id": ""
		}
	]

	tasks = [
		{
			"id": "task_farm_rescue",
			"title": "Çamurda Kalan Kamyonet",
			"desc": "Eski Çiftlik yakınında saplanan Toros Pikap 1500'e ulaşıp kurtar. Araç filona katılır!",
			"vehicle_reward": "pickup_toros_1500",
			"reward_money": 1800,
			"reward_xp": 250
		},
		{
			"id": "task_forest_van",
			"title": "Eski Panelvanın Dönüşü",
			"desc": "Karaçam ormanındaki Yolcu Kargo 4x4 panelvanı bul ve çalıştır. Filona katılır!",
			"vehicle_reward": "panelvan_yolcu_4x4",
			"reward_money": 2200,
			"reward_xp": 300
		},
		{
			"id": "task_swamp_6x6",
			"title": "Sazlığın Unutulan Efsanesi",
			"desc": "Güneybatı bataklığında mahsur kalan Demir 6x6 ağır kamyonunu kurtar. Filona katılır!",
			"vehicle_reward": "heavy_demir_6x6",
			"reward_money": 4500,
			"reward_xp": 550
		}
	]

func get_vehicle(id: String) -> Dictionary:
	return vehicles_by_id.get(id, vehicles[0] if not vehicles.is_empty() else {})

func get_engine(id: String) -> Dictionary:
	return engines_by_id.get(id, engines[0] if not engines.is_empty() else {})

func get_gearbox(id: String) -> Dictionary:
	return gearboxes_by_id.get(id, gearboxes[0] if not gearboxes.is_empty() else {})

func get_tire_profile(tire_type: String) -> Dictionary:
	return tire_profiles.get(tire_type, tire_profiles.get("all_terrain", {"label": "Arazi", "asphalt": 0.9, "dirt": 0.85, "mud": 0.55}))

func get_cargo(id: String) -> Dictionary:
	return cargo_by_id.get(id, {"id": id, "name": id, "slots": 1, "mass_kg": 800, "cog_z_offset_m": 0.25})

func vehicle_class_label(cls: String) -> String:
	return str(CLASS_NAMES.get(cls, cls))

func suspension_kind(susp_id: String) -> String:
	return "raised" if susp_id.ends_with("_raised") else "std"
