extends RefCounted
## Sample the server's compact-kernel-v1 field in double precision. Only small
## chunk-local offsets and the final sample are converted to rendering floats.
const SIZE := 32
const STEP := 4
const ROW := 1 + SIZE / STEP

var samples := PackedVector4Array()
var start: Vector2i


static func sample_field(terrain: Dictionary, east: float, north: float) -> Vector4:
	var meadow := 0.0
	var forest := 0.0
	var heath := 0.0
	var fen := 0.0
	var elevation := 0.0
	var radius_sq: float = terrain.radius * terrain.radius
	for site in terrain.sites:
		var dx: float = east - site.x
		var dy: float = north - site.y
		var t := 1.0 - (dx * dx + dy * dy) / radius_sq
		if t <= 0.0:
			continue
		var weight := t * t * t * t
		elevation += site.elevation * weight
		match site.biome:
			"meadow": meadow += weight
			"forest": forest += weight
			"heath": heath += weight
			"fen": fen += weight
	var total := meadow + forest + heath + fen
	var result := Vector4(meadow / total, forest / total, heath / total, elevation / total)
	if terrain.has("mix"):
		var u := fposmod(east, 800.0) / 800.0
		var v := fposmod(north, 800.0) / 800.0
		var taper := 16.0 * u * (1.0 - u) * v * (1.0 - v)
		var mix: Dictionary = terrain.mix
		result = result.lerp(Vector4(mix.meadow, mix.forest, mix.heath, result.w), taper * taper)
	return result


static func fen_weight(s: Vector4) -> float:
	# Four normalized weights sum to one. Keep elevation in the fourth component.
	return clampf(1.0 - s.x - s.y - s.z, 0, 1)


static func is_fen(s: Vector4) -> bool:
	return fen_weight(s) > maxf(s.x, maxf(s.y, s.z))


func _init(key: Vector2i, recipe: Dictionary) -> void:
	start = key * SIZE
	for j in ROW:
		for i in ROW:
			samples.append(sample_field(recipe.terrain, start.x + i * STEP, start.y + j * STEP))


func at(x: float, y: float) -> Vector4:
	# Interpolate on the same triangles used by the visible surface.
	var i := clampi(floori(x / STEP), 0, ROW - 2)
	var j := clampi(floori(y / STEP), 0, ROW - 2)
	var h := i + j * ROW
	var u := x / STEP - i
	var v := y / STEP - j
	var b := samples[h + 1]
	var c := samples[h + ROW]
	if u + v <= 1:
		return samples[h] * (1 - u - v) + b * u + c * v
	return samples[h + ROW + 1] * (u + v - 1) + b * (1 - v) + c * (1 - u)


func mesh() -> ArrayMesh:
	var vertices := PackedVector3Array()
	var colors := PackedColorArray()
	var uv := PackedVector2Array()
	var indices := PackedInt32Array()
	# Each sector is centered on its landmark. The path formulas are periodic
	# over a full sector so these UVs meet on both sides of every seam.
	var base := Vector2i(posmod(start.x, 800), posmod(start.y, 800)) - Vector2i(400, 400)
	for j in ROW:
		for i in ROW:
			var index := j * ROW + i
			var s := samples[index]
			vertices.append(Vector3(i * STEP, s.w, -j * STEP))
			colors.append(Color(s.x, s.y, s.z, fen_weight(s)))
			uv.append(Vector2(base.x + i * STEP, base.y + j * STEP))
			if i < ROW - 1 and j < ROW - 1:
				indices.append_array([index, index + ROW, index + 1,
					index + ROW, index + ROW + 1, index + 1])
	return build_mesh(vertices, colors, indices, uv)


static func build_mesh(vertices: PackedVector3Array, colors: PackedColorArray,
		indices := PackedInt32Array(), uv := PackedVector2Array()) -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_COLOR] = colors
	if not indices.is_empty():
		arrays[Mesh.ARRAY_INDEX] = indices
	if not uv.is_empty():
		arrays[Mesh.ARRAY_TEX_UV] = uv
	var result := ArrayMesh.new()
	result.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return result
