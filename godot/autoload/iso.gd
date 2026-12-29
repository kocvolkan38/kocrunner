extends Node
## True 2:1 Diamond Isometric projection with 2.5D elevation (meters -> isometric pixels).
## Physics runs in logical 3D meters (x, y, z); rendering projects cleanly via Iso.

const TILE_METERS: float = 6.0
const HALF_W: float = 32.0          ## 1 iso tile = 64x32 world px (32x16 art px @ 2x)
const HALF_H: float = 16.0
const PX_PER_METER_Z: float = 0.0   ## z-yukseklik fizik ve pismis kabartma golgede kullanilir; zemin chunk'lariyla %100 kilitli hiza

func world_to_iso(wx: float, wy: float, wz: float = 0.0) -> Vector2:
	var gx: float = wx / TILE_METERS
	var gy: float = wy / TILE_METERS
	return Vector2((gx - gy) * HALF_W, (gx + gy) * HALF_H - wz * PX_PER_METER_Z)

func vec3_to_iso(pos: Vector3) -> Vector2:
	return world_to_iso(pos.x, pos.y, pos.z)

func grid_to_iso(gx: float, gy: float, gz_m: float = 0.0) -> Vector2:
	return Vector2((gx - gy) * HALF_W, (gx + gy) * HALF_H - gz_m * PX_PER_METER_Z)

func iso_to_world(ix: float, iy: float) -> Vector2:
	var gx: float = (ix / HALF_W + iy / HALF_H) * 0.5
	var gy: float = (iy / HALF_H - ix / HALF_W) * 0.5
	return Vector2(gx * TILE_METERS, gy * TILE_METERS)

func world_dir_to_iso_dir(wdir: Vector2) -> Vector2:
	if wdir.length_squared() < 0.00001:
		return Vector2.RIGHT
	var ix: float = (wdir.x - wdir.y) * HALF_W
	var iy: float = (wdir.x + wdir.y) * HALF_H
	return Vector2(ix, iy).normalized()

func depth_of(wx: float, wy: float, bias: float = 0.0) -> float:
	return (wx + wy) * 0.5 + bias

func ease_out_cubic(t: float) -> float:
	var u: float = 1.0 - clampf(t, 0.0, 1.0)
	return 1.0 - u * u * u
