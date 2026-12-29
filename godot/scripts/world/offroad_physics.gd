class_name OffroadPhysics
extends RefCounted
## 3D mantiksal koordinatli gercekci SnowRunner-tarzi offroad arac simulasyonu.
## Motor torku, sanziman disli oranlari, AWD, Diff-Lock, suspansiyon, lastik tutunmasi,
## camur batmasi, su akintisi/snorkel, vinc ve kargo kutlesi/agirlik merkezi.

const GRAVITY: float = 9.81

var pos: Vector3 = Vector3.ZERO
var vel: Vector2 = Vector2.ZERO
var heading: float = 0.0
var steer_angle: float = 0.0
var rpm: float = 750.0
var gear_mode: String = "A"       ## R, N, L-, L, L+, A, H
var auto_gear: int = 1
var speed_kmh: float = 0.0
var fuel_lpm: float = 0.0
var wheel_slip: float = 0.0
var mud_sink: float = 0.0
var belly_drag: bool = false
var water_warning: bool = false
var pitch: float = 0.0
var roll: float = 0.0
var susp_squat: float = 0.0
var wheel_spin: float = 0.0
var surface_type: int = TerrainMap.Surf.ASPHALT
var winch_active: bool = false
var winch_anchor: Vector2 = Vector2.ZERO
var winch_pulling: bool = false

func sync_from_state(terrain: TerrainMap) -> void:
	var v := GameState.active_vehicle()
	if v.is_empty():
		return
	var wx: float = float(v.get("x", 480.0))
	var wy: float = float(v.get("y", 716.0))
	var s := terrain.sample(wx, wy)
	pos = Vector3(wx, wy, float(s["z"]))
	heading = float(v.get("heading", 0.3))
	vel = Vector2.ZERO
	rpm = 750.0
	winch_active = false
	winch_pulling = false

func available_gears() -> Array:
	var v := GameState.active_vehicle()
	var gbx := Catalog.get_gearbox(str(v.get("gearbox", "gbx_scout_bal")))
	var raw: Array = gbx.get("gears", ["R", "N", "L", "A1", "A2", "A3", "A4"])
	var modes: Array = []
	for g in raw:
		var gs := str(g)
		var m := "A" if gs.begins_with("A") else gs
		if m not in modes:
			modes.append(m)
	return modes

func set_gear_mode(mode: String) -> void:
	var avail := available_gears()
	if mode in avail:
		gear_mode = mode
		RetroAudio.shift_clunk()

func shift_gear(delta_step: int) -> void:
	var avail := available_gears()
	var idx: int = avail.find(gear_mode)
	if idx < 0:
		idx = avail.find("A")
	var next_idx: int = clampi(idx + delta_step, 0, avail.size() - 1)
	if next_idx != idx:
		gear_mode = str(avail[next_idx])
		RetroAudio.shift_clunk()

func current_gear_label() -> String:
	if gear_mode == "A":
		return "A%d" % auto_gear
	return gear_mode

func _cargo_stats(v: Dictionary) -> Dictionary:
	var extra_mass: float = 0.0
	var cog_bonus: float = 0.0
	for cid in v.get("cargo", []):
		var c := Catalog.get_cargo(str(cid))
		extra_mass += float(c.get("mass_kg", 800.0))
		cog_bonus += float(c.get("cog_z_offset_m", 0.25)) * 0.45
	return {"mass": extra_mass, "cog": cog_bonus}

func effective_clearance(v: Dictionary, spec: Dictionary) -> float:
	var base: float = 0.26 if str(spec.get("class", "")) in ["scout", "minivan"] else (0.30 if str(spec.get("class", "")) in ["pickup", "panelvan"] else 0.44)
	var susp_k := Catalog.suspension_kind(str(v.get("suspension", "")))
	var susp_bonus: float = 0.11 if susp_k == "raised" else 0.0
	var tire_in: float = float(v.get("tire_size", 32))
	var tire_bonus: float = (tire_in - 30.0) * 0.008
	return maxf(0.18, base + susp_bonus + tire_bonus)

func step(dt: float, terrain: TerrainMap, throttle_in: float, steer_in: float, handbrake: bool, steer_sens: float, realistic_dmg: bool) -> void:
	var v := GameState.active_vehicle()
	var spec := GameState.active_spec()
	if v.is_empty() or spec.is_empty():
		return

	var eng := Catalog.get_engine(str(v.get("engine", "eng_s_17")))
	var gbx := Catalog.get_gearbox(str(v.get("gearbox", "gbx_scout_bal")))
	var tprof := Catalog.get_tire_profile(str(v.get("tire_type", "all_terrain")))
	var cstat := _cargo_stats(v)

	var total_mass: float = float(spec.get("mass_kg", 1500.0)) + float(cstat["mass"])
	var tire_radius: float = float(v.get("tire_size", 32)) * 0.0127 # yaricap metre
	var clearance: float = effective_clearance(v, spec)
	var has_fuel: bool = float(v.get("fuel", 0.0)) > 0.05
	var dmg: float = clampf(float(v.get("damage", 0.0)), 0.0, 1.0)
	var awd: bool = bool(v.get("awd_on", false))
	var difflock: bool = bool(v.get("difflock_on", false))
	if str(spec.get("awd_mode", "")) == "always_on":
		awd = true
		v["awd_on"] = true
	if str(spec.get("difflock_mode", "")) == "always_on":
		difflock = true
		v["difflock_on"] = true
	elif difflock and gear_mode not in ["L-", "L", "L+", "R"]:
		# Kilitli diferansiyel acilabilir araclarda dusuk/geri viteslerde en verimli
		pass

	# Arazi orneklemesi
	var samp := terrain.sample(pos.x, pos.y)
	surface_type = int(samp["surface"])
	var mud_d: float = float(samp["mud_depth"])
	var water_d: float = float(samp["water_depth"])
	var slope: Vector2 = samp["slope"]

	var fwd := Vector2(cos(heading), sin(heading))
	var right := Vector2(-fwd.y, fwd.x)
	var v_fwd: float = vel.dot(fwd)
	var v_lat: float = vel.dot(right)

	# Yuzey tutunma katsayisi (Lastik profili dogrudan etki eder!)
	var grip: float = float(tprof.get("dirt", 0.85))
	match surface_type:
		TerrainMap.Surf.ASPHALT, TerrainMap.Surf.BRIDGE:
			grip = float(tprof.get("asphalt", 0.95))
		TerrainMap.Surf.GRAVEL, TerrainMap.Surf.ROCK:
			grip = lerpf(float(tprof.get("asphalt", 0.95)), float(tprof.get("dirt", 0.85)), 0.65)
		TerrainMap.Surf.MUD, TerrainMap.Surf.WATER:
			grip = float(tprof.get("mud", 0.55))

	# AWD ve Diff-Lock cekis etkisi
	var axles: int = int(spec.get("axles", 2))
	var traction_mult: float = 1.0 if awd else 0.56
	if axles >= 3 and awd:
		traction_mult *= 1.18
	if axles >= 4 and awd:
		traction_mult *= 1.12
	if difflock:
		traction_mult *= (1.34 if surface_type in [TerrainMap.Surf.MUD, TerrainMap.Surf.WATER, TerrainMap.Surf.ROCK] else 1.08)

	# Vites orani & Otomatik vites secimi
	var ratios: Dictionary = gbx.get("ratios", {"R": -4.2, "L": 4.8, "A1": 3.8, "A2": 2.4, "A3": 1.5, "A4": 1.0})
	var max_a_gear: int = 4
	for k in ratios:
		if str(k).begins_with("A"):
			max_a_gear = maxi(max_a_gear, int(str(k).substr(1)))
	var abs_speed: float = absf(v_fwd)
	if gear_mode == "A":
		if abs_speed < 4.5: auto_gear = 1
		elif abs_speed < 9.5: auto_gear = mini(2, max_a_gear)
		elif abs_speed < 15.0: auto_gear = mini(3, max_a_gear)
		elif abs_speed < 21.0: auto_gear = mini(4, max_a_gear)
		elif abs_speed < 27.0: auto_gear = mini(5, max_a_gear)
		else: auto_gear = max_a_gear

	var active_key: String = ("A%d" % auto_gear) if gear_mode == "A" else gear_mode
	var gear_ratio: float = float(ratios.get(active_key, 0.0))

	# Gaz / Fren yorumu
	var gas: float = 0.0
	var brake: float = 0.0
	if gear_mode == "R":
		gas = maxf(0.0, -throttle_in) if throttle_in < 0.0 else maxf(0.0, throttle_in)
		brake = 0.0
		if throttle_in < -0.1:
			gas = absf(throttle_in)
		elif throttle_in > 0.1 and v_fwd < -0.5:
			brake = throttle_in; gas = 0.0
	elif gear_mode == "N":
		gas = absf(throttle_in)
		brake = 1.0 if handbrake else 0.0
	else:
		if throttle_in >= 0.0:
			gas = throttle_in
		else:
			if v_fwd > 0.8:
				brake = absf(throttle_in)
			else:
				# A modunda dururken S'ye basinca otomatik geri manevra kolayligi
				if gear_mode == "A":
					gear_ratio = float(ratios.get("R", -4.2))
					gas = absf(throttle_in)
				else:
					brake = absf(throttle_in)
	if not has_fuel:
		gas = 0.0

	# Motor devri & Tork egrisi
	var peak_torque: float = float(eng.get("peak_torque_nm", 220.0)) * (1.0 - dmg * 0.45)
	var peak_rpm: float = float(eng.get("peak_rpm", 2200.0))
	var redline: float = float(eng.get("redline_rpm", 4800.0))
	var final_drive: float = 3.9
	var target_rpm: float = 750.0 + absf(v_fwd) / maxf(0.25, tire_radius) * absf(gear_ratio) * final_drive * 9.55
	if gear_mode == "N" or absf(gear_ratio) < 0.01:
		target_rpm = 750.0 + gas * (redline - 900.0)
	else:
		target_rpm = maxf(target_rpm, 800.0 + gas * (peak_rpm * 0.92))
	rpm = lerpf(rpm, clampf(target_rpm, 700.0, redline), dt * 7.0)

	# Tork egrisi (peak_rpm cevresinde zirve)
	var rpm_norm: float = clampf((rpm - 700.0) / maxf(100.0, redline - 700.0), 0.0, 1.0)
	var peak_pos: float = clampf((peak_rpm - 700.0) / maxf(100.0, redline - 700.0), 0.2, 0.8)
	var torque_shape: float = 0.72 + 0.28 * (1.0 - pow((rpm_norm - peak_pos) / 0.75, 2.0))
	var eng_torque: float = gas * peak_torque * clampf(torque_shape, 0.45, 1.05)

	# Tekerlek itme kuvveti
	var drive_force: float = 0.0
	if absf(gear_ratio) > 0.01 and has_fuel:
		drive_force = (eng_torque * gear_ratio * final_drive * 0.82) / maxf(0.28, tire_radius)
		# Dusuk viteslerde hiz limitleme (patinaji kontrol altinda tutar)
		var max_gear_speed: float = (redline / (absf(gear_ratio) * final_drive * 9.55)) * tire_radius * 1.15
		if gear_mode == "L-": max_gear_speed = minf(max_gear_speed, 3.2)
		elif gear_mode == "L": max_gear_speed = minf(max_gear_speed, 5.8)
		elif gear_mode == "L+": max_gear_speed = minf(max_gear_speed, 8.8)
		if absf(v_fwd) > max_gear_speed and signf(v_fwd) == signf(gear_ratio):
			drive_force *= 0.08

	# Maksimum tekerlek tutunma kuvveti
	var max_traction: float = total_mass * GRAVITY * grip * traction_mult * 0.88
	var clamped_drive: float = clampf(drive_force, -max_traction, max_traction)
	wheel_slip = clampf((absf(drive_force) - absf(clamped_drive)) / maxf(1200.0, max_traction), 0.0, 1.0)

	# Camur batmasi, kalici teker izi ve govde surtmesi (belly drag)
	var target_sink: float = mud_d * (0.38 + wheel_slip * 0.52) * clampf(total_mass / 4500.0, 0.55, 1.35) / maxf(0.55, grip)
	mud_sink = lerpf(mud_sink, target_sink, dt * 3.0)
	if mud_d > 0.12 and (abs_speed > 0.4 or wheel_slip > 0.15):
		terrain.add_rut(pos.x, pos.y, (0.008 + wheel_slip * 0.045) * dt * clampf(total_mass / 3000.0, 0.5, 2.0))
	belly_drag = mud_sink > clearance * 0.92

	# Direnc kuvvetleri (yuvarlanma, camur, govde oturma, hava, egim)
	var mud_drag_k: float = (1.0 + mud_sink * 6.8 + (5.5 if belly_drag else 0.0)) / maxf(0.45, grip)
	var rolling_drag: float = total_mass * GRAVITY * (0.025 + mud_d * 0.24 * mud_drag_k)
	var slope_force: Vector2 = -slope * total_mass * GRAVITY * 0.85

	# Su akintisi ve snorkel kontrolu
	var intake_h: float = float(spec.get("snorkel_height_m", 1.7)) if bool(v.get("snorkel", false)) else float(spec.get("intake_height_m", 0.85))
	water_warning = water_d > intake_h * 0.78
	if water_d > intake_h and realistic_dmg:
		v["damage"] = clampf(dmg + dt * 0.08, 0.0, 1.0)
	var water_drag: Vector2 = -vel * water_d * 2.8 + (samp["flow"] as Vector2) * water_d * (2200.0 / maxf(1200.0, total_mass)) * 3.0

	# Toplam kuvvet
	var net_force: Vector2 = fwd * clamped_drive + slope_force + water_drag * total_mass * 0.15
	if vel.length() > 0.08:
		net_force -= vel.normalized() * rolling_drag
	elif absf(clamped_drive) < rolling_drag * 0.7:
		vel *= 0.82

	# Fren & El Freni
	var brake_force: float = total_mass * GRAVITY * (1.15 if handbrake else 0.85 * brake)
	if brake_force > 10.0 and vel.length() > 0.05:
		var decel: float = minf(vel.length() / maxf(0.01, dt), brake_force / total_mass)
		vel -= vel.normalized() * decel * dt

	# Vinc kuvveti
	if winch_active and winch_pulling:
		var to_a: Vector2 = winch_anchor - Vector2(pos.x, pos.y)
		var dist: float = to_a.length()
		if dist < 2.2 or dist > 28.0:
			winch_active = false
			winch_pulling = false
		else:
			var winch_f: float = total_mass * GRAVITY * 0.62
			net_force += to_a.normalized() * winch_f
			# Aracin burnunu hafifce vinc yonune dogrult
			var target_ang: float = to_a.angle()
			heading = lerp_angle(heading, target_ang, dt * 0.9)

	# Hiz integrasyonu + yana kayma sönümü
	vel += (net_force / total_mass) * dt
	v_fwd = vel.dot(fwd)
	v_lat = vel.dot(right)
	var lat_damp: float = clampf(grip * (6.5 if not handbrake else 2.2), 1.4, 9.0)
	v_lat = lerpf(v_lat, 0.0, clampf(lat_damp * dt, 0.0, 1.0))
	vel = fwd * v_fwd + right * v_lat

	# Direksiyon (Diff-Lock aciksa donus yaricapi buyur, hiz arttikca direksiyon yumusar)
	var max_steer: float = 0.62 if axles == 2 else (0.50 if axles == 3 else 0.42)
	if difflock and surface_type in [TerrainMap.Surf.ASPHALT, TerrainMap.Surf.BRIDGE]:
		max_steer *= 0.72
		if realistic_dmg and absf(steer_in) > 0.4 and abs_speed > 3.0:
			v["damage"] = clampf(float(v["damage"]) + dt * 0.008, 0.0, 1.0)
	steer_angle = lerpf(steer_angle, steer_in * max_steer * clampf(steer_sens * 1.35, 0.55, 1.35), dt * 8.0)
	var wheelbase: float = 3.2 if axles == 2 else (4.6 if axles == 3 else 5.8)
	if absf(v_fwd) > 0.15:
		var yaw_rate: float = (v_fwd / wheelbase) * tan(steer_angle)
		heading = wrapf(heading + yaw_rate * dt, -PI, PI)

	# Konum guncelleme & harita siniri
	var old_xy := Vector2(pos.x, pos.y)
	var next_xy := old_xy + vel * dt
	var margin: float = 18.0
	var max_x: float = float(TerrainMap.W) * Iso.TILE_METERS - margin
	var max_y: float = float(TerrainMap.H) * Iso.TILE_METERS - margin
	next_xy.x = clampf(next_xy.x, margin, max_x)
	next_xy.y = clampf(next_xy.y, margin, max_y)

	# Yikik kopru bosluguna dusmeyi engelle (gercekci bariyer)
	var next_tx: int = int(next_xy.x / Iso.TILE_METERS)
	var next_ty: int = int(next_xy.y / Iso.TILE_METERS)
	var bridge_block := terrain._check_infra_override(next_tx, next_ty)
	if bool(bridge_block.get("blocked", false)):
		next_xy = old_xy
		vel *= -0.2

	var moved: float = old_xy.distance_to(next_xy)
	GameState.s["total_km"] = float(GameState.s.get("total_km", 0.0)) + moved / 1000.0
	var new_s := terrain.sample(next_xy.x, next_xy.y)
	pos = Vector3(next_xy.x, next_xy.y, float(new_s["z"]))

	# Gorsel suspansiyon, egim ve teker donusu
	pitch = lerpf(pitch, clampf(-slope.dot(fwd) * 1.4 - (clamped_drive / (total_mass * 25.0)) * 0.12, -0.45, 0.45), dt * 6.0)
	roll = lerpf(roll, clampf(-slope.dot(right) * 1.3 + float(cstat["cog"]) * steer_angle * 0.18, -0.45, 0.45), dt * 6.0)
	susp_squat = lerpf(susp_squat, clampf(float(cstat["mass"]) / 5500.0, 0.0, 1.0), dt * 4.0)
	wheel_spin += (v_fwd / maxf(0.28, tire_radius) + wheel_slip * 8.0 * signf(gear_ratio)) * dt
	speed_kmh = vel.length() * 3.6

	# Yakit tuketimi (L/dk)
	var f_idle: float = float(eng.get("fuel_idle_lpm", 0.5))
	var f_load: float = float(eng.get("fuel_load_lpm", 3.5))
	var awd_mult: float = float(gbx.get("awd_fuel_mult", 1.28)) if awd else 1.0
	fuel_lpm = (f_idle + f_load * gas * (rpm / redline)) * awd_mult if has_fuel else 0.0
	v["fuel"] = maxf(0.0, float(v.get("fuel", 0.0)) - (fuel_lpm / 60.0) * dt)
	v["x"] = pos.x
	v["y"] = pos.y
	v["heading"] = heading

	# Motor sesi guncellemesi
	if has_fuel:
		RetroAudio.set_engine(rpm, clampf(gas * 0.8 + wheel_slip * 0.4, 0.08, 1.0), axles >= 3)
