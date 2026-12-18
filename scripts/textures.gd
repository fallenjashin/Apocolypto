class_name Textures
extends RefCounted
## Procedural textures: there are no image files in this project, so the surfaces are
## painted in code from noise when the level is built. Every texture tiles seamlessly and
## is cached, so each one is only made once per run.
##
## Most are used "triplanar" in world space: the texture is projected onto a surface from
## whichever axis faces it, so a box of any size gets the same texel density with no
## stretching. Only use them on things that stay put (moving things would look like the
## texture swims over them).

const SIZE := 256

## Photo-scanned surfaces from Poly Haven (CC0, see Credits and assets/LICENSES.md). Each was
## shrunk to a 512 px grey detail map plus a normal map, so the game's own colours still tint
## them. kind: [file name in assets/textures, metres one copy covers, roughness, metallic].
## Floors, inside walls, ceilings, doors and furniture: the surfaces you look at most.
const PHOTO := {
	"plaster": ["grey_plaster", 2.0, 0.9, 0.0],
	"floor_tile": ["interior_tiles", 1.9, 0.35, 0.0],
	"floor_marble": ["marble_01", 3.0, 0.18, 0.0],
	"floor_wood": ["laminate_floor_02", 1.7, 0.55, 0.0],
	"floor_carpet": ["dirty_carpet", 1.2, 0.95, 0.0],
	"floor_metal": ["metal_plate", 1.0, 0.45, 0.5],
	"asphalt": ["asphalt_02", 6.0, 0.95, 0.0],
	"sidewalk": ["concrete_tiles", 3.7, 0.9, 0.0],
	"floor_concrete": ["concrete_floor_worn_001", 3.0, 0.85, 0.0],
	"plaster_clean": ["painted_plaster_wall", 2.0, 0.85, 0.0],
	"ceiling": ["ceiling_interior", 2.0, 0.9, 0.0],
	# Doors, furniture and fittings. Without their files they keep the painted-in-code look.
	"wood": ["fine_grained_wood", 0.9, 0.62, 0.0],
	"metal": ["rusty_painted_metal", 1.6, 0.55, 0.35],
	"cloth": ["denim_fabric_03", 0.35, 0.95, 0.0],
	"hide": ["brown_leather", 0.4, 0.72, 0.0],   # monster skin (see skin())
}
## If a photo file is ever missing, these kinds fall back to the painted-in-code look.
## (wood, metal and cloth aren't listed: their own painted versions below take over.)
const PHOTO_FALLBACK := {"plaster": "", "floor_tile": "tile", "floor_marble": "tile", "floor_wood": "wood",
	"floor_carpet": "cloth", "floor_metal": "metal", "floor_concrete": "", "plaster_clean": "",
	"ceiling": ""}
const PHOTO_DIR := "res://assets/textures/"

static var _tex := {}
static var _mat := {}


# --- helpers -----------------------------------------------------------------

static func _noise(seed_: int, freq: float, octaves := 4, kind := FastNoiseLite.TYPE_SIMPLEX_SMOOTH) -> PackedByteArray:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = kind
	n.frequency = freq
	n.fractal_octaves = octaves
	return n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true).get_data()


## Thin bright lines where cells meet: cracks. 0..1 per pixel (1 = right on a crack).
static func _cracks(seed_: int, freq: float, width := 0.07) -> PackedFloat32Array:
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = freq
	n.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	n.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
	var d := n.get_seamless_image(SIZE, SIZE, false, false, 0.1, true).get_data()
	var out := PackedFloat32Array()
	out.resize(SIZE * SIZE)
	for i in SIZE * SIZE:
		out[i] = clampf(1.0 - float(d[i]) / 255.0 / width, 0.0, 1.0)
	return out


static func _rgb(pix: PackedByteArray) -> ImageTexture:
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_RGB8, pix)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _l8(pix: PackedByteArray) -> ImageTexture:
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, pix)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


## A normal map from a height field (one byte per pixel, 0..255).
static func _normal_from(height: PackedByteArray, strength: float) -> ImageTexture:
	var img := Image.create_from_data(SIZE, SIZE, false, Image.FORMAT_L8, height)
	img.bump_map_to_normal_map(strength)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


static func _put(pix: PackedByteArray, i: int, c: Color) -> void:
	pix[i * 3] = int(clampf(c.r, 0.0, 1.0) * 255.0)
	pix[i * 3 + 1] = int(clampf(c.g, 0.0, 1.0) * 255.0)
	pix[i * 3 + 2] = int(clampf(c.b, 0.0, 1.0) * 255.0)


static func _blank_rgb() -> PackedByteArray:
	var p := PackedByteArray()
	p.resize(SIZE * SIZE * 3)
	return p


static func _blank_l8() -> PackedByteArray:
	var p := PackedByteArray()
	p.resize(SIZE * SIZE)
	return p


static func _f(b: int) -> float:
	return float(b) / 255.0


# --- the textures ------------------------------------------------------------

## Fine concrete grain: the default look of every plain surface (tinted by its colour).
static func grain() -> Array:
	if _tex.has("grain"):
		return _tex.grain
	var a := _noise(1, 0.012, 3)
	var b := _noise(2, 0.35, 1)
	var pix := _blank_l8()
	var rgb := _blank_rgb()
	for i in SIZE * SIZE:
		var v := 0.74 + 0.18 * _f(a[i]) + 0.08 * _f(b[i])
		pix[i] = int(v * 255.0)
		_put(rgb, i, Color(v, v, v))
	_tex.grain = [_rgb(rgb), _normal_from(pix, 1.5)]
	return _tex.grain


static func asphalt() -> Array:
	if _tex.has("asphalt"):
		return _tex.asphalt
	var low := _noise(3, 0.01, 3)
	var speck := _noise(4, 0.6, 1)
	var cr := _cracks(5, 0.012)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	for i in SIZE * SIZE:
		var s := _f(speck[i])
		var v := 0.15 + 0.07 * _f(low[i]) + 0.14 * maxf(0.0, s - 0.6) * 2.5
		v *= 1.0 - 0.7 * cr[i]
		_put(rgb, i, Color(v, v, v * 1.03))
		h[i] = int(clampf(0.5 + 0.3 * s - 0.4 * cr[i], 0.0, 1.0) * 255.0)
	_tex.asphalt = [_rgb(rgb), _normal_from(h, 2.5)]
	return _tex.asphalt


## Pavement slabs: one metre each, with grooves, stains and the odd crack.
static func sidewalk() -> Array:
	if _tex.has("sidewalk"):
		return _tex.sidewalk
	var low := _noise(6, 0.015, 3)
	var fine := _noise(7, 0.4, 1)
	var cr := _cracks(8, 0.008, 0.04)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var groove := 1.0 if (x % 64 < 2 or y % 64 < 2) else 0.0
			var slab := float(absi(hash(Vector2i(x / 64, y / 64))) % 100) / 100.0   # each slab a slightly different grey
			var v := 0.40 + 0.12 * _f(low[i]) + 0.05 * _f(fine[i]) + 0.05 * slab
			v *= 1.0 - 0.45 * groove - 0.5 * cr[i]
			_put(rgb, i, Color(v, v * 0.99, v * 0.96))
			h[i] = int(clampf(0.6 + 0.2 * _f(fine[i]) - 0.5 * groove - 0.3 * cr[i], 0.0, 1.0) * 255.0)
	_tex.sidewalk = [_rgb(rgb), _normal_from(h, 2.0)]
	return _tex.sidewalk


## Roof surface: dark tar with gravel.
static func roof() -> Array:
	if _tex.has("roof"):
		return _tex.roof
	var low := _noise(9, 0.02, 3)
	var g := _noise(10, 0.8, 1)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	for i in SIZE * SIZE:
		var s := _f(g[i])
		var v := 0.34 + 0.10 * _f(low[i]) + 0.24 * smoothstep(0.55, 0.85, s)
		_put(rgb, i, Color(v, v, v * 0.97))
		h[i] = int(s * 255.0)
	_tex.roof = [_rgb(rgb), _normal_from(h, 3.0)]
	return _tex.roof


## A building face: one tile is 12 m x 12 m, 3 floors by 3 window bays. Returns
## [albedo, window mask]. The mask is white on the glass so the shader can light windows.
static func facade() -> Array:
	if _tex.has("facade"):
		return _tex.facade
	var low := _noise(11, 0.015, 3)
	var fine := _noise(12, 0.5, 1)
	var streak := _noise(13, 0.03, 2)
	var rgb := _blank_rgb()
	var mask := _blank_l8()
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var u := float(x) / SIZE * 3.0
			var w := float(y) / SIZE * 3.0
			var fx := u - floorf(u)
			var fy := w - floorf(w)
			# concrete between the windows, with dirt running down from each sill
			var grime := _f(streak[(y / 6 * 6 % SIZE) * SIZE + x])   # stretched vertically
			var v := 0.60 + 0.12 * _f(low[i]) + 0.05 * _f(fine[i]) - 0.16 * smoothstep(0.55, 1.0, grime) * smoothstep(0.1, 1.0, fy)
			var c := Color(v, v * 0.98, v * 0.94)
			var in_glass := fx > 0.17 and fx < 0.83 and fy > 0.2 and fy < 0.76
			var in_frame := fx > 0.14 and fx < 0.86 and fy > 0.17 and fy < 0.79
			if in_glass:
				var sky := 0.10 + 0.10 * (1.0 - (fy - 0.2) / 0.56)   # lighter at the top, like a sky reflection
				var refl := smoothstep(0.0, 1.0, 1.0 - absf((fx + fy * 0.6) * 3.0 - floorf((fx + fy * 0.6) * 3.0) - 0.5) * 6.0) * 0.07
				c = Color(sky * 0.8 + refl, sky * 0.95 + refl, sky * 1.25 + refl)
				mask[i] = 255
				if absf(fx - 0.5) < 0.012:   # the mullion down the middle
					c = Color(0.16, 0.16, 0.17)
					mask[i] = 0
			elif in_frame:
				c = Color(0.15, 0.15, 0.16)
			elif fy >= 0.79 and fy < 0.83 and fx > 0.12 and fx < 0.88:
				c = Color(v * 1.15, v * 1.15, v * 1.1)   # the sill catches the light
			_put(rgb, i, c)
	_tex.facade = [_rgb(rgb), _l8(mask)]
	return _tex.facade


## Grime for creature skin: dark blotches and streaks, multiplied over the skin colour.
static func grime() -> Array:
	if _tex.has("grime"):
		return _tex.grime
	var big := _noise(31, 0.012, 4)
	var fine := _noise(32, 0.09, 3)
	var rgb := _blank_rgb()
	for i in SIZE * SIZE:
		var v := 1.0 - 0.5 * smoothstep(0.5, 0.78, _f(big[i])) - 0.14 * _f(fine[i])
		_put(rgb, i, Color(v, v * 0.97, v * 0.93))
	_tex.grime = [_rgb(rgb)]
	return _tex.grime


## Rust and road dirt for car paint (multiplied by the car's colour).
static func car_dirt() -> Array:
	if _tex.has("car"):
		return _tex.car
	var rust := _noise(14, 0.03, 4)
	var dirt := _noise(15, 0.2, 2)
	var rgb := _blank_rgb()
	for i in SIZE * SIZE:
		var r := smoothstep(0.66, 0.82, _f(rust[i]))
		var d := 0.82 + 0.18 * _f(dirt[i])
		_put(rgb, i, Color(1, 1, 1).lerp(Color(0.5, 0.28, 0.16), r * 0.85) * d)
	_tex.car = [_rgb(rgb)]
	return _tex.car


## Brushed metal: streaks along one direction.
static func metal() -> Array:
	if _tex.has("metal"):
		return _tex.metal
	var n := _noise(16, 0.05, 3)
	var rgb := _blank_rgb()
	for y in SIZE:
		for x in SIZE:
			var v := 0.62 + 0.3 * _f(n[(y / 24 * 24 % SIZE) * SIZE + x])
			_put(rgb, y * SIZE + x, Color(v, v, v * 1.03))
	_tex.metal = [_rgb(rgb)]
	return _tex.metal


## Floor tiles: 1 m squares with grout and a slightly different shade each.
static func tile() -> Array:
	if _tex.has("tile"):
		return _tex.tile
	var low := _noise(17, 0.02, 3)
	var fine := _noise(18, 0.5, 1)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	for y in SIZE:
		for x in SIZE:
			var i := y * SIZE + x
			var grout := 1.0 if (x % 64 < 2 or y % 64 < 2) else 0.0
			var shade := float(absi(hash(Vector2i(x / 64, y / 64) + Vector2i(7, 3))) % 100) / 100.0
			var v := 0.55 + 0.10 * shade + 0.08 * _f(low[i]) + 0.03 * _f(fine[i])
			v = lerpf(v, 0.28, grout)
			_put(rgb, i, Color(v, v, v * 0.98))
			h[i] = int((0.3 if grout > 0.0 else 0.75 + 0.1 * _f(fine[i])) * 255.0)
	_tex.tile = [_rgb(rgb), _normal_from(h, 2.0)]
	return _tex.tile


## Asteroid rock: dark and pitted, split by cracks. Returns [albedo, normal, glow], where
## glow is bright along the cracks.
static func rock() -> Array:
	if _tex.has("rock"):
		return _tex.rock
	var big := _noise(19, 0.012, 5)
	var mid := _noise(20, 0.06, 3)
	var cr := _cracks(21, 0.014, 0.16)
	var cr2 := _cracks(22, 0.03, 0.09)
	var pulse := _noise(23, 0.02, 2)
	var rgb := _blank_rgb()
	var glow := _blank_l8()
	var h := _blank_l8()
	for i in SIZE * SIZE:
		var hh := 0.6 * _f(big[i]) + 0.4 * _f(mid[i])
		var crack := maxf(cr[i], cr2[i] * 0.7)
		var c := Color(0.10, 0.085, 0.075).lerp(Color(0.34, 0.30, 0.26), hh)
		c *= 1.0 - 0.7 * crack
		_put(rgb, i, c)
		var g := crack * (0.5 + 0.5 * _f(pulse[i]))
		glow[i] = int(g * 255.0)
		h[i] = int(clampf(hh * 0.9 - crack * 0.6, 0.0, 1.0) * 255.0)
	_tex.rock = [_rgb(rgb), _normal_from(h, 4.0), glow]
	return _tex.rock


## White tablecloth: a fine woven grid with faint folds.
static func cloth() -> Array:
	if _tex.has("cloth"):
		return _tex.cloth
	var fold := _noise(31, 0.02, 2)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	for y in SIZE:
		for x in SIZE:
			var weave := 0.5 + 0.5 * sin(float(x) * TAU / 4.0) * sin(float(y) * TAU / 4.0)
			var v := 0.9 + 0.05 * _f(fold[y * SIZE + x]) - 0.05 * weave
			_put(rgb, y * SIZE + x, Color(v, v, v * 0.98))
			h[y * SIZE + x] = int((0.5 + 0.4 * weave) * 255.0)
	_tex.cloth = [_rgb(rgb), _normal_from(h, 1.2)]
	return _tex.cloth


## Wooden deck: 2 m tile of eight planks with grain, dark gaps and a different shade each.
static func wood() -> Array:
	if _tex.has("wood"):
		return _tex.wood
	var low := _noise(32, 0.03, 3)
	var fine := _noise(33, 0.25, 2)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	var plank := SIZE / 8
	for y in SIZE:
		var pi := y / plank
		var shade := 0.82 + 0.18 * fposmod(sin(float(pi) * 12.9898) * 43758.5453, 1.0)
		var edge := minf(float(y % plank), float(plank - 1 - y % plank))
		var gap := 1.0 if edge < 1.5 else 0.0
		for x in SIZE:
			var i := y * SIZE + x
			var ring := 0.5 + 0.5 * sin(float(y) * 0.7 + _f(low[i]) * 14.0 + float(pi) * 3.0)
			var v := (0.66 + 0.1 * ring + 0.08 * _f(fine[i])) * shade
			v *= 1.0 - 0.75 * gap
			_put(rgb, i, Color(v * 1.0, v * 0.74, v * 0.5))
			h[i] = int(clampf(0.6 + 0.08 * ring - 0.5 * gap, 0.0, 1.0) * 255.0)
	_tex.wood = [_rgb(rgb), _normal_from(h, 1.0)]
	return _tex.wood


## Brushed stainless steel: fine horizontal streaks, a little lighter and darker row by row.
static func steel() -> Array:
	if _tex.has("steel"):
		return _tex.steel
	var fine := _noise(36, 0.35, 2)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	for y in SIZE:
		var row := fposmod(sin(float(y) * 78.233) * 43758.5453, 1.0)
		for x in SIZE:
			var i := y * SIZE + x
			var v := 0.7 + 0.2 * row + 0.05 * _f(fine[i])
			_put(rgb, i, Color(v, v * 1.01, v * 1.03))
			h[i] = int(clampf(0.5 + 0.3 * row, 0.0, 1.0) * 255.0)
	_tex.steel = [_rgb(rgb), _normal_from(h, 0.6)]
	return _tex.steel


## Leaves and grass: a mottled green.
static func leaf() -> Array:
	if _tex.has("leaf"):
		return _tex.leaf
	var a := _noise(34, 0.04, 3)
	var b := _noise(35, 0.3, 2)
	var rgb := _blank_rgb()
	var h := _blank_l8()
	for i in SIZE * SIZE:
		var m := 0.45 + 0.4 * _f(a[i])
		var sp := _f(b[i])
		_put(rgb, i, Color(0.55 * m + 0.1 * sp, 0.85 * m + 0.1 * sp, 0.4 * m))
		h[i] = int(clampf(0.3 + 0.7 * sp, 0.0, 1.0) * 255.0)
	_tex.leaf = [_rgb(rgb), _normal_from(h, 2.0)]
	return _tex.leaf


# --- photo textures ------------------------------------------------------------

## [albedo, normal] for a PHOTO kind, or [] if its files aren't in the project.
static func photo(kind: String) -> Array:
	if not PHOTO.has(kind):
		return []
	var key := "photo:" + kind
	if _tex.has(key):
		return _tex[key]
	var base: String = PHOTO_DIR + String(PHOTO[kind][0])
	var out: Array = []
	if ResourceLoader.exists(base + "_albedo.jpg") and ResourceLoader.exists(base + "_normal.jpg"):
		var a: Texture2D = load(base + "_albedo.jpg")
		var n: Texture2D = load(base + "_normal.jpg")
		if a != null and n != null:
			out = [a, n]
	_tex[key] = out
	return out


# --- materials ---------------------------------------------------------------

## Puts a photo texture on a monster's body material: grain and bumps laid on in each part's own
## space (so they move with the creature, not slide over it), `copies` times across a part.
## The glow that shows its state follows the same grain. Does nothing if the files are missing.
static func skin(m: StandardMaterial3D, kind: String, copies: float) -> void:
	var ph := photo(kind)
	if ph.is_empty():
		return
	m.albedo_texture = ph[0]
	m.emission_texture = ph[0]
	m.normal_enabled = true
	m.normal_texture = ph[1]
	m.normal_scale = 1.0
	m.uv1_triplanar = true
	m.uv1_world_triplanar = false
	m.uv1_scale = Vector3.ONE * copies
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.detail_enabled = true   # dark grime on top, so nothing looks freshly painted
	m.detail_blend_mode = BaseMaterial3D.BLEND_MODE_MUL
	m.detail_albedo = grime()[0]


static func _std(tex: Array, normal: bool, metres: float, tint: Color, rough: float, metal := 0.0, world := true) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex[0]
	m.albedo_color = tint
	if normal and tex.size() > 1:
		m.normal_enabled = true
		m.normal_texture = tex[1]
		m.normal_scale = 0.8
	m.uv1_triplanar = true
	m.uv1_world_triplanar = world
	m.uv1_scale = Vector3.ONE / metres
	m.roughness = rough
	m.metallic = metal
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m


## The surface for a box of a given kind. Kinds: "" (plain concrete grain), asphalt,
## sidewalk, roof, metal, tile, paint (cars), cloth, wood, leaf, glass, tire, rock, facade (optionally
## "facade:<number>" so each building gets its own pattern of lit windows).
static func surface(kind: String, c: Color, emit := 0.0) -> Material:
	if emit > 0.0:
		return Level.mat(c, emit)   # lights stay plain and glowing
	var key := "%s|%s" % [kind, c.to_html()]
	if _mat.has(key):
		return _mat[key]
	var m: Material
	var parts := kind.split(":")
	if PHOTO.has(parts[0]):
		var ph := photo(parts[0])
		if not ph.is_empty():
			var spec: Array = PHOTO[parts[0]]
			var pm := _std(ph, true, float(spec[1]), c, float(spec[2]), float(spec[3]))
			if parts[0] == "cloth":
				pm.cull_mode = BaseMaterial3D.CULL_DISABLED   # curtains and sheets are seen from both sides
			m = pm
			_mat[key] = m
			return m
		if PHOTO_FALLBACK.has(parts[0]) and PHOTO_FALLBACK[parts[0]] != parts[0]:
			m = surface(String(PHOTO_FALLBACK[parts[0]]), c)
			_mat[key] = m
			return m
	match parts[0]:
		"asphalt":
			m = _std(asphalt(), true, 6.0, c, 0.95)
		"sidewalk":
			m = _std(sidewalk(), true, 4.0, c, 0.9)
		"roof":
			m = _std(roof(), true, 3.0, c.lerp(Color.WHITE, 0.7), 0.95)
		"metal":
			m = _std(metal(), false, 2.0, c, 0.5, 0.45)
		"tile":
			m = _std(tile(), true, 4.0, c, 0.45)
		"paint":
			var sm := _std(car_dirt(), false, 3.0, c, 0.32, 0.55, false)
			sm.clearcoat_enabled = true
			sm.clearcoat = 0.7
			sm.clearcoat_roughness = 0.15
			m = sm
		"cloth":
			var cm := _std(cloth(), true, 0.5, c, 0.95)
			cm.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = cm
		"wood":
			m = _std(wood(), true, 2.0, c, 0.65)
		"leaf":
			m = _std(leaf(), true, 1.2, c, 0.85)
		"steel":
			m = _std(steel(), true, 2.0, c, 0.3, 0.85)
		"glass":
			var gm := StandardMaterial3D.new()
			gm.albedo_color = Color(0.05, 0.07, 0.1)
			gm.metallic = 0.9
			gm.roughness = 0.08
			m = gm
		"clear_glass":
			# Shop windows you can see through.
			var cg := StandardMaterial3D.new()
			cg.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			cg.albedo_color = Color(c.r, c.g, c.b, 0.16)
			cg.metallic = 0.4
			cg.roughness = 0.05
			cg.cull_mode = BaseMaterial3D.CULL_DISABLED
			m = cg
		"tire":
			var tm := StandardMaterial3D.new()
			tm.albedo_color = Color(0.04, 0.04, 0.045)
			tm.roughness = 0.95
			m = tm
		"rock":
			m = rock_material(Color(0.3, 1.0, 0.45), 1.2, c)
		"facade":
			m = _facade_material(c, int(parts[1]) if parts.size() > 1 else 0)
		_:
			m = _std(grain(), true, 4.0, c, 0.9)
	_mat[key] = m
	return m


## Rock with glowing cracks. The asteroid uses orange (it's still hot); the crater's
## rubble uses alien green.
static func rock_material(glow: Color, energy: float, tint := Color(1, 1, 1)) -> StandardMaterial3D:
	var t := rock()
	var m := _std(t, true, 7.0, tint, 0.9, 0.0, false)
	m.emission_enabled = true
	# Godot adds the emission colour to the emission texture, so the colour goes in the
	# texture (bright only along the cracks) and the material's own emission colour stays black.
	var key := "glow|" + glow.to_html()
	if not _tex.has(key):
		var bytes: PackedByteArray = t[2]
		var rgb := _blank_rgb()
		for i in SIZE * SIZE:
			_put(rgb, i, glow * _f(bytes[i]))
		_tex[key] = _rgb(rgb)
	m.emission_texture = _tex[key]
	m.emission = Color.BLACK
	m.emission_energy_multiplier = energy
	return m


const FACADE_SHADER := """
shader_type spatial;

uniform sampler2D facade_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D mask_tex : filter_linear_mipmap, repeat_enable;
uniform sampler2D roof_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 tint = vec3(1.0);
uniform vec2 offset = vec2(0.0);
uniform float seed = 0.0;
uniform float lit_chance = 0.08;
uniform float tile_m = 12.0;

varying vec3 wpos;
varying vec3 wnorm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnorm = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	if (abs(wnorm.y) > 0.7) {
		// roofs and undersides: gravel, not windows
		ALBEDO = texture(roof_tex, wpos.xz / 3.0).rgb * tint * 0.9;
		ROUGHNESS = 0.95;
	} else {
		vec2 uv = abs(wnorm.x) > abs(wnorm.z) ? vec2(wpos.z, -wpos.y) : vec2(wpos.x, -wpos.y);
		uv = uv / tile_m + offset;
		vec3 f = texture(facade_tex, uv).rgb;
		float m = texture(mask_tex, uv).r;
		vec2 cell = floor(uv * 3.0) + vec2(seed);
		float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float lit = step(h, lit_chance) * m;
		ALBEDO = f * mix(tint, vec3(1.0), m);
		ROUGHNESS = mix(0.92, 0.1, m);
		METALLIC = m * 0.5;
		EMISSION = lit * vec3(1.0, 0.78, 0.45) * 1.1;
	}
}
"""

static var _facade_shader: Shader


static func _facade_material(tint: Color, seed_: int) -> ShaderMaterial:
	if _facade_shader == null:
		_facade_shader = Shader.new()
		_facade_shader.code = FACADE_SHADER
	var f := facade()
	var m := ShaderMaterial.new()
	m.shader = _facade_shader
	m.set_shader_parameter("facade_tex", f[0])
	m.set_shader_parameter("mask_tex", f[1])
	m.set_shader_parameter("roof_tex", roof()[0])
	# Pull the tint towards the middle so the concrete never goes too dark or too saturated.
	m.set_shader_parameter("tint", Vector3(0.55 + tint.r * 1.2, 0.55 + tint.g * 1.2, 0.55 + tint.b * 1.2))
	var r := RandomNumberGenerator.new()
	r.seed = seed_ * 7919 + 13
	m.set_shader_parameter("offset", Vector2(r.randf(), r.randf()))
	m.set_shader_parameter("seed", float(seed_ % 97))
	m.set_shader_parameter("lit_chance", 0.04)
	return m


# --- meshes ------------------------------------------------------------------

## A lumpy rock instead of a smooth ball (the asteroid, the crater's boulder).
static func rock_mesh(radius: float, seed_: int, lumpiness := 0.22, segments := 48, rings := 24) -> ArrayMesh:
	var sphere := SphereMesh.new()
	sphere.radius = radius
	sphere.height = radius * 2.0
	sphere.radial_segments = segments
	sphere.rings = rings
	var arrays := sphere.get_mesh_arrays()
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var big := FastNoiseLite.new()
	big.seed = seed_
	big.frequency = 0.9 / radius
	big.fractal_octaves = 3
	var small := FastNoiseLite.new()
	small.seed = seed_ + 1
	small.frequency = 3.0 / radius
	for i in verts.size():
		var v := verts[i]
		var bump := big.get_noise_3dv(v) * 0.75 + small.get_noise_3dv(v) * 0.25
		verts[i] = v * (1.0 + bump * lumpiness)
	arrays[Mesh.ARRAY_VERTEX] = verts
	var raw := ArrayMesh.new()
	raw.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	var st := SurfaceTool.new()
	st.create_from(raw, 0)
	st.generate_normals()
	st.generate_tangents()
	return st.commit()
