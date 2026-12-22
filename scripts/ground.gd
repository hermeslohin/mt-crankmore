class_name Ground
extends RefCounted
## Textured ground for the town and the mountain: seamless 16-bit pixel-art textures (art/ground_<name>.png, from
## PixelLab, see sprites/ground/) mapped in screen space, so their pixels stay square and crisp whatever the slope.
## Each patch of ground is tinted by a light level that comes in a few hard steps (no smooth gradients: the SNES look),
## so a slope reads as bands of lighter and darker ground and you can see the grade at a glance. Without the texture
## a patch is drawn in its plain colour.

const STEPS := 7                 # light levels
const LO := 0.68                 # darkest and brightest light level
const HI := 1.22
const UV_SCALE := 1.0            # texture pixels per screen pixel

## Textures that are made brighter or darker than mid-tone get their light scaled, so slopes still show on them.
const GAIN := {"snow": 0.86, "sand": 0.92, "sidewalk": 0.94}

static var _tex := {}


## The texture for a ground kind ("grass_meadow", "asphalt", ...), or null.
static func tex(name: String) -> Texture2D:
	if not _tex.has(name):
		_tex[name] = Sprites.sheet("ground_" + name)
	return _tex[name]


static func reload() -> void:
	_tex.clear()


## A light level (1 = flat ground in plain light) snapped to one of the STEPS bands.
static func band(light: float) -> float:
	var u := clampf((light - LO) / (HI - LO), 0.0, 1.0)
	return lerpf(LO, HI, roundf(u * (STEPS - 1)) / (STEPS - 1))


## Fills the screen-space polygon `pts` with ground `name`, lit by `light` (already banded, or pass band(x)) and
## multiplied by `tint`. `fallback` is the colour used when there is no texture.
static func fill(ci: CanvasItem, pts: PackedVector2Array, name: String, light: float, fallback: Color, tint := Color.WHITE) -> void:
	if pts.size() == 4:   # (a piece of road or pavement: drawn as a quad, so one that folds on a tight bend still fills)
		quad(ci, pts, name, light, fallback, tint)
		return
	var t := tex(name)
	if t == null:
		ci.draw_colored_polygon(pts, Iso.shade(fallback, light) * tint)
		return
	light *= float(GAIN.get(name, 1.0))
	var c := Color(light * tint.r, light * tint.g, light * tint.b, tint.a)
	var sz := t.get_size() * UV_SCALE
	var uvs := PackedVector2Array()
	uvs.resize(pts.size())
	for i in pts.size():
		uvs[i] = pts[i] / sz
	ci.draw_polygon(pts, PackedColorArray([c]), uvs, t)


## The same for a four-cornered patch that may fold over on a steep slope (draw_polygon would need to triangulate it).
static func quad(ci: CanvasItem, pts: PackedVector2Array, name: String, light: float, fallback: Color, tint := Color.WHITE) -> void:
	var t := tex(name)
	if t == null:
		ci.draw_primitive(pts, PackedColorArray([Iso.shade(fallback, light) * tint]), PackedVector2Array())
		return
	light *= float(GAIN.get(name, 1.0))
	var c := Color(light * tint.r, light * tint.g, light * tint.b, tint.a)
	var sz := t.get_size() * UV_SCALE
	var uvs := PackedVector2Array([pts[0] / sz, pts[1] / sz, pts[2] / sz, pts[3] / sz])
	ci.draw_primitive(pts, PackedColorArray([c, c, c, c]), uvs, t)


# ---------------------------------------------------------------------
# Road art that runs along the road
# ---------------------------------------------------------------------

## A piece of road from `a` to `b` (world, normals `na` and `nb`, half width `hw`, ground heights `za` and `zb`, `sa` and
## `sb` its distance along the road) for art that runs along the road (art/road_<name>.png, from PixelLab): across, the
## art spans the road; along, it repeats every road-width or so, keeping its shape. Draw it with draw_strip.
static func strip(a: Vector2, b: Vector2, na: Vector2, nb: Vector2, hw: float, za: float, zb: float, sa: float, sb: float) -> Dictionary:
	var va := sa / (2.0 * hw)
	var vb := sb / (2.0 * hw)
	return {"base": PackedVector2Array([Iso.to_screen(a - na * hw, za), Iso.to_screen(b - nb * hw, zb), Iso.to_screen(b + nb * hw, zb),
		Iso.to_screen(a + na * hw, za)]), "uv": PackedVector2Array([Vector2(0, va), Vector2(0, vb), Vector2(1, vb), Vector2(1, va)])}


## Draws a strip (see strip, or a plowed piece) in art/road_<name>.png, lit by `light`. False when there is no such art.
static func draw_strip(ci: CanvasItem, d: Dictionary, name: String, light := 1.0, tint := Color.WHITE) -> bool:
	var art: Texture2D = Sprites.sheet("road_" + name)
	if art == null or not d.has("uv"):
		return false
	var uv: PackedVector2Array = d["uv"]
	var k := float(art.get_width()) / float(art.get_height())   # (the art's length to its width: it repeats sooner if it's short)
	if not is_equal_approx(k, 1.0):
		uv = PackedVector2Array([Vector2(uv[0].x, uv[0].y * k), Vector2(uv[1].x, uv[1].y * k), Vector2(uv[2].x, uv[2].y * k), Vector2(uv[3].x, uv[3].y * k)])
	var c := Color(light * tint.r, light * tint.g, light * tint.b, tint.a)
	if d.has("fade") or d.has("lights"):   # [the a end, the b end]: fading out into a junction; the light along a slope
		var f: Vector2 = d.get("fade", Vector2.ONE)
		var l: Vector2 = d.get("lights", Vector2(light, light)) / maxf(light, 0.001)
		var ca := Color(c.r * l.x, c.g * l.x, c.b * l.x, c.a * f.x)
		var cb := Color(c.r * l.y, c.g * l.y, c.b * l.y, c.a * f.y)
		ci.draw_primitive(d["base"], PackedColorArray([ca, cb, cb, ca]), uv, art)
	else:
		ci.draw_primitive(d["base"], PackedColorArray([c, c, c, c]), uv, art)
	return true


# ---------------------------------------------------------------------
# Winter roads: plowed, then driven on
# ---------------------------------------------------------------------

const PLOW_KERB := 0.4         # tiles the snow banks reach out over the kerb
const PLOW_TRACK_W := 0.12      # half a tyre track's width (tiles)
const PLOW_SLUSH := Color(0.27, 0.28, 0.33, 0.72)    # where the tyres have worn through to wet road
const PLOW_PACKED := Color(0.86, 0.89, 0.95, 0.5)    # the thin layer the plow left
const PLOW_RIDGE := Color(0.93, 0.95, 1.0, 0.45)     # the snow left standing between the tyre tracks
const PLOW_BANK := Color(0.97, 0.98, 1.0)            # the bank the plow pushed up at the edge
const PLOW_CHURNED := Color(0.4, 0.43, 0.48, 0.95)    # a junction, with the art: churned slush

## The snow on a piece of road from `a` to `b` (world, normals `na` and `nb`, half width `hw`, ground heights `za` and
## `zb`, `sa` and `sb` its distance along the road, so the tracks run on from one piece to the next): a thin packed
## layer, two lanes of tyre tracks worn through it with a ridge of snow between each pair, and a bank along each edge
## where the plow pushed it. Draw it with draw_plowed. Screen-space polygons.
static func plowed(a: Vector2, b: Vector2, na: Vector2, nb: Vector2, hw: float, za: float, zb: float, sa: float, sb: float) -> Dictionary:
	var strip := func(u0a: float, u1a: float, u0b: float, u1b: float, lift: float) -> PackedVector2Array:
		return PackedVector2Array([Iso.to_screen(a + na * u0a, za + lift), Iso.to_screen(b + nb * u0b, zb + lift),
			Iso.to_screen(b + nb * u1b, zb + lift), Iso.to_screen(a + na * u1a, za + lift)])
	var wob := func(s: float, k: int) -> float:   # the tracks wander a little, as cars do
		return 0.05 * sin(s * 0.9 + k * 1.7) + 0.025 * sin(s * 2.3 + k * 0.6)
	# the PixelLab art (art/road_snow.png) runs along the road: across it spans the road, and it repeats every
	# road-width of length so it keeps its shape
	# (the art's banks go up over the kerb, where the plow pushed the snow, so the lanes in it are the road's own)
	var bw := hw + PLOW_KERB
	var va := sa / (2.0 * bw)
	var vb := sb / (2.0 * bw)
	var out := {"base": strip.call(-bw, bw, -bw, bw, 0.2), "uv": PackedVector2Array([Vector2(0, va), Vector2(0, vb), Vector2(1, vb), Vector2(1, va)]), "tracks": [], "ridges": [], "banks": [], "lumps": PackedVector2Array(),
		"tread": PackedVector2Array(), "wear": 0.8 + 0.2 * sin(sa * 0.45 + a.x * 0.1)}
	var lane := hw * 0.5
	var wheel := minf(0.34, hw * 0.22)
	var k := 0
	for side in [-1.0, 1.0]:
		var c: float = side * lane
		var ua: float = c + wob.call(sa, k)
		var ub: float = c + wob.call(sb, k)
		out["ridges"].append(strip.call(ua - wheel + PLOW_TRACK_W, ua + wheel - PLOW_TRACK_W, ub - wheel + PLOW_TRACK_W, ub + wheel - PLOW_TRACK_W, 0.3))
		for w in [-wheel, wheel]:
			out["tracks"].append(strip.call(ua + w - PLOW_TRACK_W, ua + w + PLOW_TRACK_W, ub + w - PLOW_TRACK_W, ub + w + PLOW_TRACK_W, 0.3))
			# tread: short bars across the track, every so often
			var n := maxi(1, roundi((sb - sa) / 0.2))
			for q in n:
				var f := (q + 0.5) / n
				var at := a.lerp(b, f)
				var nn := na.lerp(nb, f)
				var u: float = lerpf(ua, ub, f) + w
				var z := lerpf(za, zb, f) + 0.35
				out["tread"].append(Iso.to_screen(at + nn * (u - PLOW_TRACK_W * 0.75), z))
				out["tread"].append(Iso.to_screen(at + nn * (u + PLOW_TRACK_W * 0.75), z))
		k += 1
	# the banks: wider here, thinner there, as the plow left them
	for side in [-1.0, 1.0]:
		var wa: float = 0.14 + 0.06 * sin(sa * 1.3 + side)
		var wb: float = 0.14 + 0.06 * sin(sb * 1.3 + side)
		out["banks"].append(strip.call(side * hw, side * (hw - wa), side * hw, side * (hw - wb), 0.5))
	# clumps kicked up by the tyres
	var h := int(absf(a.x * 37.0 + a.y * 91.0))
	for q in 3:
		var f := fposmod(h * 0.013 + q * 0.37, 1.0)
		var u: float = (fposmod(h * 0.007 + q * 0.61, 1.0) - 0.5) * 1.8 * hw
		out["lumps"].append(Iso.to_screen(a.lerp(b, f) + na.lerp(nb, f) * u, lerpf(za, zb, f) + 0.4))
	return out


## Draws a piece of plowed road (see plowed) over the road surface, lit by `light`.
static func draw_plowed(ci: CanvasItem, d: Dictionary, light := 1.0) -> void:
	var lit := func(c: Color) -> Color:
		return Color(c.r * light, c.g * light, c.b * light, c.a)
	var base: PackedVector2Array = d["base"]
	if Sprites.sheet("road_snow") != null:
		if d.has("uv"):
			draw_strip(ci, d, "snow", light)
		else:   # a junction: every car turns a different way, so it's churned all over (art/ground_slush.png)
			fill(ci, base, "slush", light, PLOW_CHURNED)
			ci.draw_colored_polygon(base, lit.call(Color(0.42, 0.45, 0.51, 0.6)))   # (softened: busy art, a big patch)
		return
	if tex("snow") != null:
		fill(ci, base, "snow", light, PLOW_PACKED, Color(1, 1, 1, PLOW_PACKED.a))
	else:
		ci.draw_colored_polygon(base, lit.call(PLOW_PACKED))
	var slush: Color = lit.call(PLOW_SLUSH)
	slush.a *= float(d.get("wear", 1.0))   # worn right through here, only part way there
	for p in d["tracks"]:
		ci.draw_colored_polygon(p, slush)
	if d.has("tread") and not (d["tread"] as PackedVector2Array).is_empty():
		ci.draw_multiline(d["tread"], lit.call(Color(0.2, 0.2, 0.25, 0.45)), 1.0)
	for p in d["ridges"]:
		ci.draw_colored_polygon(p, lit.call(PLOW_RIDGE))
	for p in d["banks"]:
		ci.draw_colored_polygon(p, lit.call(PLOW_BANK))
	for p in d["lumps"]:
		ci.draw_rect(Rect2(p, Vector2(2, 1)), lit.call(PLOW_BANK))
