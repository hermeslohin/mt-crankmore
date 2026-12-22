extends SceneTree
## Saves a picture of a vehicle and a rider drawn at headings all the way round (to check the in-between views):
##   godot --path . -s tools/turn_preview.gd -- <out.png> [vehicle sheet] [rider sheet, e.g. rookie_boy] [summer|winter]
## Each column is a screen heading 7.5 degrees on from the last, starting at screen right. Not headless: it renders.

const COLS := 48
const CELL := 72

var out := ""
var veh := "vehicle_sedan_police"
var rider := "rookie_boy"
var frames := 0
var winter := false


func _initialize() -> void:
	var a := OS.get_cmdline_user_args()
	out = a[0] if a.size() > 0 else "user://turn_preview.png"
	if a.size() > 1:
		veh = a[1]
	if a.size() > 2:
		rider = a[2]
	winter = a.size() > 3 and a[3] == "winter"
	var vp := SubViewport.new()
	vp.size = Vector2i(COLS / 2 * CELL, 4 * CELL + 16)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var n := Node2D.new()
	n.draw.connect(_draw_all.bind(n))
	var bg := ColorRect.new()
	bg.color = Color(0.36, 0.55, 0.36)
	bg.size = Vector2(vp.size)
	vp.add_child(bg)
	vp.add_child(n)
	root.add_child(vp)
	process_frame.connect(func():
		frames += 1
		n.queue_redraw()
		if frames == 8:
			var img := vp.get_texture().get_image()
			img.save_png(out)
			print("saved ", out)
			quit())


func _draw_all(ci: CanvasItem) -> void:
	Sprites.cold = winter   # (the Season autoload sets it from the date every frame)
	for i in COLS:
		var ang := float(i) / COLS * TAU   # screen heading
		var s := Vector2.from_angle(ang)
		var w := Iso.to_world(s).normalized()
		var x := (i % (COLS / 2)) * CELL + CELL * 0.5
		var y := (i / (COLS / 2)) * CELL * 2
		ci.draw_line(Vector2(x, y + CELL * 0.5), Vector2(x, y + CELL * 0.5) + s * 26.0, Color(1, 1, 0.3, 0.6), 1.0)
		Sprites.draw_vehicle(ci, veh, Vector2(x, y + CELL * 0.5), w, Color.WHITE, 0, {})
		ci.draw_line(Vector2(x, y + CELL * 1.6), Vector2(x, y + CELL * 1.6) + s * 26.0, Color(1, 1, 0.3, 0.6), 1.0)
		Sprites.forget_turns(ci)   # each one drawn as is, not turning from the last
		Sprites.draw_rider(ci, Vector2(x, y + CELL * 1.6), w, float(i) * 0.7, false, rider, true)
