extends Node2D
## Scene manager: title -> city -> race, plus the menus that connect them.

enum Mode { TITLE, CITY, RACE }

var mode: int = Mode.TITLE
var cam: Camera2D
var city: Node2D
var race: Node2D
var hud: Control
var title_t := 0.0
var shot_at := Vector2.INF   # dev helper: camera pinned on a world point for screenshots
var viewer := {}             # dev helper: the event viewer (PIZZA_DEBUG=eventviewer), see _debug_viewer
var outdoors: Array = []     # the weather and the night layers


func _ready() -> void:
	get_tree().auto_accept_quit = false   # closing the window goes through _quit, so the game gets saved
	# fill the screen (the dev helpers keep the plain window so screenshots stay predictable)
	if not OS.has_environment("PIZZA_DEBUG") and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	cam = Camera2D.new()
	add_child(cam)
	city = preload("res://scripts/city.gd").new()
	add_child(city)
	race = preload("res://scripts/race.gd").new()
	race.visible = false
	add_child(race)
	var sky := CanvasLayer.new()   # falling snow, leaves and petals, under the HUD
	sky.layer = 5
	add_child(sky)
	var weather := preload("res://scripts/weather.gd").new()
	weather.cam = cam
	sky.add_child(weather)
	if OS.has_environment("PIZZA_SEASON"):   # dev helper: PIZZA_SEASON=spring|summer|fall|winter
		Season.set_choice(OS.get_environment("PIZZA_SEASON"))
	var dusk := CanvasLayer.new()   # night and rain clouds over the world and the weather, under the HUD
	dusk.layer = 6
	add_child(dusk)
	outdoors = [sky, dusk]   # (hidden under the Velodoughm's roof, see _process)
	var night := preload("res://scripts/night.gd").new()
	night.source = func(): return city.night_lights() if mode == Mode.CITY else race.night_lights() if mode == Mode.RACE else []
	dusk.add_child(night)
	var fx_layer := CanvasLayer.new()   # fireworks, bright over the dark
	fx_layer.layer = 7
	add_child(fx_layer)
	var fx := preload("res://scripts/sky_fx.gd").new()
	fx.city = city
	fx_layer.add_child(fx)
	var layer := CanvasLayer.new()
	layer.layer = 10
	add_child(layer)
	hud = preload("res://scripts/hud.gd").new()
	layer.add_child(hud)
	hud.setup(self)
	city.interact.connect(_on_interact)
	race.finished.connect(_on_race_finished)
	cam.position = Iso.to_screen(Vector2(80, 76))
	_show_title()
	# Dev helper: PIZZA_DEBUG=city|race auto-starts with the W key held (used for screenshots).
	match OS.get_environment("PIZZA_DEBUG"):
		"city":
			_start_game()
			Input.action_press("pedal")
		"city_fast":
			_start_game()
			Input.action_press("pedal")
			Input.action_press("steer_right")
			Engine.time_scale = 15.0
		"race":
			_start_game()
			_start_race(1)
			Input.action_press("pedal")
		"race_fast":
			Trainer._autostart_clock = 0.0   # leave a real trainer alone (it would let go of the held pedal key)
			_start_game()
			_start_race(OS.get_environment("PIZZA_COURSE").to_int())
			Input.action_press("pedal")
			Engine.time_scale = 40.0
		"shop":
			Game.money = 3000
			_start_game()
			_on_interact("bike")
		"er":
			_start_game()
			city._hit_by_car({"speed": 0.0})
		"flow":
			_debug_flow()
		"overview":
			hud.close_menu()
		"rails":
			_debug_rails()
		"trainer":
			_debug_trainer()
		"roads":
			_debug_roads()
		"latch":
			_debug_latch()
		"shot":
			_debug_shot()
		"race_shot":
			_debug_race_shot()
		"race_at":
			_debug_race_at()
		"video":
			_debug_video()
		"race_arrow":
			_debug_race_arrow()
		"readme":
			_debug_readme()
		"powerups":
			_debug_powerups()
		"gears":
			_debug_gears()
		"ride":
			_debug_ride()
		"session":
			_debug_session()
		"events":
			_debug_events()
		"eventviewer":
			_debug_viewer()
		"wipeout":
			_debug_wipeout()
		"animals":
			_debug_animals()
		"buildings":
			_start_game()
			var count := {}
			for b in city.buildings:
				var key := "%s %dx%d" % [b["kind"], int(b["size"].x), int(b["size"].y)]
				count[key] = int(count.get(key, 0)) + 1
			print("BUILDINGS total=%d %s" % [city.buildings.size(), count])
			for kind in ["race", "crit", "velo"]:
				print("  %s entrance at %s" % [kind, city.zone_anchor(kind).get("pos", "?")])
			get_tree().quit()
		"seasons":
			_debug_seasons()
		"link":
			await get_tree().create_timer(3.0).timeout
			print("LINK: ", Trainer.status_text(), " power=", int(Trainer.power()), " cadence=", int(Trainer.cadence()),
				" gear=", Trainer.gear, " ratio=", snappedf(Trainer.gear_ratio(), 0.001))
			Trainer.send_grade(5.5)
			for i in 20:
				await get_tree().process_frame
			get_tree().quit()


## Feeds fake shifter presses through the link and prints gear, ratio and keyboard watts.
func _debug_gears() -> void:
	var packet := func(buttons: Array) -> void:
		Trainer._on_message({"type": "data", "trainer": false, "controller": true, "buttons": buttons})
		await get_tree().process_frame
	for b in [["RS1"], [], ["RS1"], ["RS1"], ["RS1", "A"], [], ["LS2"], ["LS1"], []]:
		await packet.call(b)
	print("GEARS: after RS1,RS1(held),RS1,LS2(no shift),LS1 -> gear ", Trainer.gear, " (want 12)")
	for i in 30:
		await packet.call(["RS1"] if i % 2 == 0 else [])
	print("GEARS: top gear ", Trainer.gear, " ratio ", snappedf(Trainer.gear_ratio(), 0.001))
	for g in [1, 6, 11, 16, 21]:
		Trainer.gear = g
		Input.action_press("pedal")
		for i in 240:
			await get_tree().process_frame
		print("GEARS: gear %2d ratio %.3f  keyboard %3d W  %3d rpm" % [g, Trainer.gear_ratio(), int(Trainer.kb_power), int(Trainer.kb_cadence)])
	get_tree().quit()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_quit()


## Quitting (the title screen's Quit or closing the window) saves the game. A ride that wasn't posted is thrown away:
## rides are only kept once they're on Strava.
func _quit() -> void:
	if not viewer.is_empty():   # the event viewer never saves (Game.no_save), so there's nothing to put back
		get_tree().quit()
		return
	Game.save_game()
	get_tree().quit()


func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not viewer.is_empty() and k != null and k.pressed and not k.echo:
		match k.keycode:
			KEY_BRACKETRIGHT, KEY_N, KEY_PAGEDOWN:
				_viewer_go(int(viewer["i"]) + 1)
				get_viewport().set_input_as_handled()
				return
			KEY_BRACKETLEFT, KEY_P, KEY_PAGEUP:
				_viewer_go(int(viewer["i"]) - 1)
				get_viewport().set_input_as_handled()
				return
			KEY_R:
				_viewer_go(int(viewer["i"]))
				get_viewport().set_input_as_handled()
				return
	if k != null and k.pressed and not k.echo and (k.keycode == KEY_F11 or (k.keycode == KEY_ENTER and k.alt_pressed)):
		var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_viewport().set_input_as_handled()


## How far the rider's sprite reaches from where it stands on the ground (world px, at normal size; measured over
## every rider sheet, falls included), and the gap kept between it and the WEEHOO.
const RIDER_HALF_W := 34.0
const RIDER_UP := 68.0
const RIDER_DOWN := 12.0
const WEEHOO_CLEAR := 10.0


## Slides the camera (never the rider) so the rider is never under the WEEHOO in the top-left corner: riding right,
## the city camera looks ahead and puts you left of centre, towards it. Keeps at least WEEHOO_CLEAR px between them.
func _keep_rider_clear() -> void:
	if shot_at != Vector2.INF:
		return
	var foot: Vector2
	var k := 1.0
	if mode == Mode.CITY and city.active:
		foot = Iso.to_screen(city.p_pos)
		k = city._bread_k(city.bread_t)
	elif mode == Mode.RACE and race.active and not race.riders.is_empty():
		var p: Dictionary = race._pose(race.riders[0]["s"], race.riders[0]["lat"])
		foot = Iso.to_screen(p["pos"], p["z"])
	else:
		return
	var z := cam.zoom.x
	var half := get_viewport().get_visible_rect().size * 0.5
	var box: Rect2 = hud.weehoo_case().grow(WEEHOO_CLEAR)
	var on := half + (foot - cam.position) * z   # where the rider stands on screen
	var top := on.y - RIDER_UP * k * z
	var bot := on.y + RIDER_DOWN * k * z
	if bot < box.position.y or top > box.end.y:
		return
	var push := box.end.x - (on.x - RIDER_HALF_W * k * z)
	if push > 0.0:
		cam.position.x -= push / z


func _process(delta: float) -> void:
	title_t += delta
	if OS.has_environment("PIZZA_FPS") and Engine.get_process_frames() % 60 == 0:   # dev helper: print the frame rate
		print("fps %d" % Engine.get_frames_per_second())
	var target: Vector2
	match mode:
		Mode.TITLE:
			target = Iso.to_screen(Vector2(80.0 + 30.0 * cos(title_t * 0.05), 76.0 + 30.0 * sin(title_t * 0.05)))
		Mode.CITY:
			target = city.cam_target() if shot_at == Vector2.INF else Iso.to_screen(shot_at, 12.0 + Iso.ground_z(shot_at))
		_:
			target = race.cam_target()
	cam.position = cam.position.lerp(target, 1.0 - exp(-6.0 * delta))
	call_deferred("_keep_rider_clear")   # after the city / race have moved the rider this frame
	for l in outdoors:
		l.visible = not (mode == Mode.RACE and race.velo)
	# flat road on the trainer whenever you're not riding (title, menus, the bike shop, the ER)
	if mode == Mode.TITLE or (mode == Mode.CITY and (not city.active or city.er_timer > 0.0)):
		Trainer.send_grade(0.0)
	# log the ride for Strava (the dev helpers don't, so they never leave fake rides behind)
	if OS.get_environment("PIZZA_DEBUG") in ["", "ride"]:
		if mode == Mode.CITY and city.active and city.er_timer <= 0.0:
			Ride.tick(delta, city.p_speed / (city.TILES_PER_MS * city.PACE), city.grade)
		elif mode == Mode.RACE and race.active and not race.over:
			Ride.tick(delta, race.riders[0]["v"], race._grade_at(race.riders[0]["s"]))
	# the freewheel ticks while you roll along without pedalling
	var coast_v := 0.0
	if not hud.menu_open and Trainer.power() < 20.0:
		if mode == Mode.CITY and city.active and city.er_timer <= 0.0 and city.p_down <= 0.0:
			coast_v = city.p_speed / (city.TILES_PER_MS * city.PACE)
		elif mode == Mode.RACE and race.active and not race.over and race.countdown <= 0.0 and not race.riders.is_empty() and float(race.riders[0]["down"]) <= 0.0:
			coast_v = float(race.riders[0]["v"])
	Sfx.coast(coast_v > 1.5, coast_v)
	var z := 1.0 if mode == Mode.TITLE else (1.8 if mode == Mode.RACE else 1.75)
	if OS.has_environment("PIZZA_ZOOM"):  # dev helper for overview screenshots
		z = OS.get_environment("PIZZA_ZOOM").to_float()
		cam.zoom = Vector2(z, z)
	cam.zoom = cam.zoom.lerp(Vector2(z, z), 1.0 - exp(-3.0 * delta))
	if not hud.menu_open and Input.is_action_just_pressed("act_back"):
		if mode == Mode.CITY and city.er_timer <= 0.0:
			_open_pause()
		elif mode == Mode.RACE and race.active:
			_open_race_pause()


func on_menu_closed() -> void:
	if mode == Mode.TITLE:
		Trainer.scan(false)
		_show_title()
	elif mode == Mode.CITY:
		city.active = true
	elif mode == Mode.RACE and not race.over:
		race.active = true


# ---- title / pause ------------------------------------------------------

func _show_title() -> void:
	mode = Mode.TITLE
	Music.play("title")
	city.active = false
	city.visible = true
	race.visible = false
	hud.open_menu(func():
		return {"title": "Welcome to Mt. Crankmore", "sub": "%s.\n%s in Crankmore Village. %s. One mountain. Just pedal: your bike follows the road. At junctions pick LEFT / RIGHT or UP for straight (DOWN = U-turn). Shifters change gear (1-21). Keyboard: %s pedal, %s sprint, %s / %s shift gear, arrows choose, %s brake, %s use power-up, %s shout, %s select (change them in Controls)." % [Game.SLOGAN, Season.NAMES[Season.current], _cap(_rivals_text()),
			Controls.key("pedal"), Controls.key("sprint"), Controls.key("shift_down"), Controls.key("shift_up"), Controls.key("brake"), Controls.key("powerup"), Controls.key("honk"), Controls.key("act_select")],
			"items": [
				{"label": "Continue game", "fn": _start_or_setup, "enabled": Game.has_save(),
					"detail": "$%d  |  %d deliveries" % [Game.money, Game.deliveries] if Game.has_save() else "No saved game yet"},
				{"label": "New game", "fn": _new_game, "detail": "Start over with $%d. Deletes your save." % Game.START_MONEY},
				{"label": "Rider setup", "fn": _open_setup.bind(_show_title),
					"detail": "FTP %d W  |  %s  |  %.1f W/kg  |  %s  |  %d rival%s" % [int(Game.ftp), Game.weight_text(), Game.wkg(),
						Game.DIFFICULTIES[Game.difficulty]["label"], Game.rival_count, "" if Game.rival_count == 1 else "s"]},
				_season_item(),
				{"label": "Controls", "fn": _open_controls.bind(_show_title), "detail": "Change the keyboard keys and the handlebar controller buttons."},
				{"label": "Connect Trainer", "fn": _open_trainer_menu, "detail": Trainer.status_text()},
				{"label": "Strava", "fn": _open_strava_menu.bind(_show_title), "detail": "%s  |  last session: %s" % [Strava.status_text(), Ride.summary()]},
				{"label": "Quit", "fn": _quit, "detail": "Saves the game. A ride you haven't posted to Strava is thrown away." if Ride.seconds() > 0 else "Saves the game."},
			], "live": true}, true)
	if not Game.has_save():
		hud.menu_index = 1  # nothing to continue: start on "New game"
		hud._rebuild_menu()


# ---- Trainer connection screen -------------------------------------------

func _open_trainer_menu() -> void:
	if Trainer.bridge_live:
		Trainer.scan(true)
	hud.open_menu(_trainer_menu)


## A device's name as the player sees it: Wi-Fi trainers (Direct Connect) say so, Bluetooth ones don't.
func _device_name(dev_name: String, address: String) -> String:
	return dev_name + " (Wi-Fi)" if address.begins_with("wifi:") else dev_name


## Disconnecting a connected device takes two presses within 4 s, so a stray press doesn't drop your trainer.
var _disconnect_armed := ""
var _disconnect_at := 0
func _confirm_disconnect(role: String) -> void:
	if _disconnect_armed == role and Time.get_ticks_msec() - _disconnect_at < 4000:
		_disconnect_armed = ""
		Trainer.disconnect_device(role)
	else:
		_disconnect_armed = role
		_disconnect_at = Time.get_ticks_msec()


func _role_line(label: String, role: String, live_text: String) -> String:
	var info := Trainer.role_info(role)
	var st: String = info.get("state", "idle")
	var nm := _device_name(info.get("name", ""), info.get("address", ""))
	match st:
		"connected":
			return "%s: %s - CONNECTED %s" % [label, nm, live_text]
		"connecting":
			return "%s: connecting to %s..." % [label, nm]
		"searching":
			return "%s: looking for %s... (wake it up)" % [label, nm if nm != "" else "your device"]
		"failed":
			return "%s: couldn't connect to %s - retrying" % [label, nm]
	return "%s: not connected" % label


## What a device is used as, for its line's detail on the Connect Trainer screen.
func _role_use(role: String, power_meter: bool) -> String:
	match role:
		"trainer":
			return "power meter (power and cadence; hills and gears won't change how hard it feels, so shift your real bike)" if power_meter else "trainer (power, cadence, climbs)"
		"hrm":
			return "heart rate monitor (shown on the WEEHOO, logged and posted to Strava)"
	return "handlebar controllers (buttons)"


## The heart rate status line: a strap of its own, or the one the trainer relays (an ANT+ strap paired to a Wahoo
## KICKR comes this way, over Bluetooth or Wi-Fi).
func _hr_line() -> String:
	if Trainer.hr_live and Trainer.hr_source == "trainer":
		return "Heart rate: %d bpm, from your trainer" % Trainer.heart_rate
	return _role_line("Heart rate", "hrm", "(%d bpm)" % Trainer.heart_rate if Trainer.hr_live else "")


func _trainer_menu() -> Dictionary:
	var items: Array = []
	var lines: Array = []
	if not Trainer.bridge_live:
		lines.append("Your game talks to your bicycle trainer through a small Bluetooth helper (it finds Wi-Fi trainers too).")
		if Trainer.helper_state == "installing" or Trainer.helper_state == "starting":
			items.append({"label": "Please wait...", "fn": func(): pass, "enabled": false})
		elif not Trainer.helper_installed():
			items.append({"label": "Install Bluetooth helper (one time)", "fn": Trainer.install_helper,
				"detail": "Sets up a private copy of the Bluetooth library in bridge/.venv. Needs Python 3 and internet, about a minute."})
		else:
			items.append({"label": "Start Bluetooth helper", "fn": func():
				Trainer.start_helper()
				Trainer.scan(true),
				"detail": "Starts scanning for your trainer and handlebar controllers."})
		if Trainer.helper_msg != "":
			lines.append(Trainer.helper_msg)
	else:
		var trainer_live := "(%dW %drpm)" % [int(Trainer.trainer_power), int(Trainer.trainer_cadence)] if Trainer.trainer_live else ""
		var pressed := "  buttons: " + " ".join(Trainer.pressed_names) if not Trainer.pressed_names.is_empty() else ""
		lines.append(_role_line("Trainer", "trainer", trainer_live))
		lines.append(_role_line("Controls", "controller", pressed))
		lines.append(_hr_line())
		var err: String = Trainer.status.get("error", "")
		if err != "":
			lines.append("! " + err)
		var scanning: bool = Trainer.status.get("scanning", false)
		items.append({"label": "Scanning..." if scanning else "Scan for devices", "fn": func(): Trainer.scan(true),
			"detail": "Pedal or press a button so the devices wake up, and put your heart rate strap on. Close any other trainer app first: trainers only accept one connection. Wi-Fi trainers show up when they're on the same network as this computer. An ANT+ strap: pair it to your Wahoo trainer and its heart rate comes through the trainer."})
		var shown := {}
		for d in Trainer.devices():
			var role: String = d["kind"]
			var addr: String = d["address"]
			shown[addr] = true
			var info := Trainer.role_info(role)
			var connected: bool = info.get("address", "") == addr and info.get("state", "") in ["connected", "connecting", "searching"]
			var pm: bool = d.get("power_meter", false)   # power and cadence only: no resistance for hills or gears
			var wifi: bool = d.get("wifi", false)         # Direct Connect over the network: no signal strength to show
			var tag: String = {"trainer": "POWER   " if pm else "TRAINER ", "hrm": "HEART   "}.get(role, "CONTROLS")
			var nm := _device_name(d["name"], addr) + (" + heart rate" if role == "trainer" and d.get("heart_rate", false) else "")
			var signal_bars := "" if wifi else "  " + "|".repeat(clampi(int((float(d["rssi"]) + 100.0) / 12.0), 1, 5))
			if connected and info.get("state", "") != "connected":
				# still connecting (it can take 10 s): selecting it again must not cancel it
				items.append({"label": "%s  %s  [connecting...]" % [tag, nm], "fn": func(): pass,
					"detail": "Connecting - give it a few seconds. (Pedal or press a button if it's asleep.)"})
			elif connected:
				var armed: bool = _disconnect_armed == role and Time.get_ticks_msec() - _disconnect_at < 4000
				items.append({"label": "%s  %s  [connected%s]" % [tag, nm, " - select again to disconnect" if armed else ""],
					"fn": _confirm_disconnect.bind(role), "detail": "Select twice to disconnect this device."})
			else:
				items.append({"label": "%s  %s%s" % [tag, nm, signal_bars], "fn": Trainer.connect_device.bind(role, addr),
					"detail": "Select to use this as your %s. It will reconnect automatically next time." % _role_use(role, pm)
						+ (" Connects over your network (Wi-Fi / Ethernet)." if wifi else "")
						+ (" It also passes on the heart rate strap paired to it (ANT+ or Bluetooth)." if role == "trainer" and d.get("heart_rate", false) else "")})
		for role in ["trainer", "controller", "hrm"]:
			var info := Trainer.role_info(role)
			if info.get("address", "") != "" and not shown.has(info["address"]) and info.get("state", "idle") != "idle":
				items.append({"label": "%s  %s  [forget]" % [{"trainer": "TRAINER ", "hrm": "HEART   "}.get(role, "CONTROLS"), _device_name(info.get("name", "device"), info.get("address", ""))],
					"fn": Trainer.disconnect_device.bind(role), "detail": "Stop using this device."})
		if Trainer.devices().is_empty():
			lines.append("No trainers, power meters, handlebar controllers or heart rate monitors found yet.")
	items.append({"label": "Back", "fn": func():
		Trainer.scan(false)
		_show_title(), "detail": ""})
	return {"title": "Connect Trainer", "sub": "\n".join(lines), "items": items, "live": true}


# ---- Strava ----------------------------------------------------------------

## Link a Strava account and post the ride. `back` reopens the screen this was opened from (title or pause).
func _open_strava_menu(back: Callable) -> void:
	if Strava.state in ["done", "error"]:
		Strava.state = "idle"
		Strava.msg = ""
	hud.open_menu(_strava_menu.bind(back))


func _strava_menu(back: Callable) -> Dictionary:
	var items: Array = []
	var lines: Array = ["This ride: " + Ride.summary()]
	if not Strava.has_app():
		lines.append("One-time setup: on strava.com/settings/api create an app (any name and website; Authorization Callback Domain: localhost). Copy its Client ID, pick Paste Client ID, then do the same for the Client Secret.")
		items.append({"label": "Open Strava API settings", "fn": func(): OS.shell_open(Strava.SETTINGS_URL),
			"detail": "Opens %s in your browser." % Strava.SETTINGS_URL})
		items.append({"label": "Paste Client ID" + ("  (%s)" % Strava.client_id if Strava.client_id != "" else ""), "fn": Strava.paste_client_id,
			"detail": "Copy the Client ID from the Strava page first."})
		items.append({"label": "Paste Client Secret" + ("  (set)" if Strava.client_secret != "" else ""), "fn": Strava.paste_client_secret,
			"detail": "On the Strava page click Show next to Client Secret, copy it, then pick this. It's kept only on this computer."})
	elif not Strava.linked():
		items.append({"label": "Waiting for Strava..." if Strava.state == "linking" else "Link Strava account", "fn": Strava.start_link,
			"enabled": Strava.state != "linking", "detail": "Opens Strava in your browser. Approve Mt. Crankmore (leave \"Upload your activities\" ticked) and come back."})
		items.append({"label": "Change Client ID / Secret", "fn": func():
			Strava.client_secret = ""
			Strava._save(), "detail": "Clears the Client Secret so you can paste new app details."})
	else:
		lines.append(Strava.status_text() + ". Post your ride here or from the pause menu before you quit: an unposted ride isn't kept.")
		var post_label := "Uploading..." if Strava.busy() else "Post this ride to Strava"
		items.append({"label": post_label, "fn": Strava.post_ride, "enabled": not Strava.busy() and Ride.can_post(),
			"detail": ("Posts a Virtual Ride with your distance, speed, power, cadence and heart rate, and the pizzas and races in the notes:\n%s" % Ride.description()) if Ride.can_post() else "Ride for at least a minute first."})
		if not Strava.last_activity.is_empty():
			var shots_dir: String = Strava.last_activity.get("shots_dir", "")
			items.append({"label": "Add screenshots to the last ride" if shots_dir != "" else "Open the last ride on Strava", "fn": Strava.open_last_activity,
				"detail": "Strava doesn't let games attach photos, so this opens the activity and the folder with its screenshots: drag them onto the activity." if shots_dir != "" else "Opens the activity in your browser."})
		items.append({"label": "Unlink Strava", "fn": Strava.unlink, "enabled": not Strava.busy(), "detail": "Disconnects the game from your Strava account."})
	if Ride.seconds() > 0:
		items.append({"label": "Discard this ride", "fn": func(): Ride.reset(), "enabled": not Strava.busy(),
			"detail": "Throws away the ride recorded so far (and its screenshots) and starts a new one."})
	if Strava.msg != "":
		lines.append(("! " if Strava.state == "error" else "") + Strava.msg)
	items.append({"label": "Back", "fn": back, "detail": ""})
	return {"title": "Strava", "sub": "\n".join(lines), "items": items, "live": true}


func _rivals_text() -> String:
	var words := ["", "one", "two", "three", "four", "five", "six", "seven"]
	var n: int = Talk.rivals.size()
	return "%s rival pizza biker%s" % [words[n] if n < words.size() else str(n), "" if n == 1 else "s"]


func _cap(s: String) -> String:
	return s.substr(0, 1).to_upper() + s.substr(1)


## First ride: ask for FTP / weight / difficulty before heading out.
func _new_game() -> void:
	Game.new_game()
	_start_or_setup()


func _start_or_setup() -> void:
	var into_town := func(): _pick_bike("Head into town", _start_game, _show_title)
	if Game.setup_done:
		into_town.call()
	else:
		_open_setup(into_town)


# ---- rider setup ---------------------------------------------------------

## Rider (boy or girl), FTP, weight (kg or lbs), difficulty and how many rivals ride. Everything is changed with LEFT / RIGHT,
## so it works from the handlebar D-pad as well as the keyboard. `done` runs when the rider confirms.
func _open_setup(done: Callable) -> void:
	var before := {"n": Game.rival_count}
	var finish := func():
		Game.setup_done = true
		Game.save_game()
		if Game.rival_count != before["n"]:
			city.respawn_rivals()
		else:
			city.refresh_rivals()
		done.call()
	hud.open_menu(func(): return _setup_menu(finish))


func _setup_menu(finish: Callable) -> Dictionary:
	var lbs := Game.units == "lbs"
	var diff: Dictionary = Game.DIFFICULTIES[Game.difficulty]
	var names: Array = Talk.rivals.map(func(r): return r["short"])
	var items: Array = [
		{"label": "Rider: %s" % Game.RIDERS[Game.rider]["label"], "fn": func(): Game.set_rider("girl" if Game.rider == "boy" else "boy"),
			"adjust": func(_d: int): Game.set_rider("girl" if Game.rider == "boy" else "boy"),
			"detail": "Who you ride as: Rookie Boy or Rookie Girl."},
		{"label": "FTP: %d W" % int(Game.ftp), "fn": func(): pass,
			"adjust": func(d: int): Game.ftp = clampf(Game.ftp + d * 5.0, 50.0, 600.0),
			"detail": "Your Functional Threshold Power: roughly the best power you can hold for an hour. Hold LEFT / RIGHT to change it faster. Your W/kg sets how strong the rivals are."},
		{"label": "Weight: %s" % Game.weight_text(), "fn": func(): pass,
			"adjust": func(d: int): Game.weight_kg = clampf((roundf(Game.weight_kg * Game.LB_PER_KG) + d) / Game.LB_PER_KG if lbs else roundf(Game.weight_kg) + d, 30.0, 200.0),
			"detail": "Your body weight. It matters on the climbs, just like outside."},
		{"label": "Units: %s" % ("lbs" if lbs else "kg"), "fn": func(): Game.units = "kg" if lbs else "lbs",
			"adjust": func(_d: int): Game.units = "kg" if Game.units == "lbs" else "lbs",
			"detail": "Show weight in kilograms or pounds."},
		{"label": "Difficulty: %s" % diff["label"], "fn": func(): pass,
			"adjust": func(d: int): Game.difficulty = Game.DIFF_ORDER[clampi(Game.DIFF_ORDER.find(Game.difficulty) + d, 0, Game.DIFF_ORDER.size() - 1)],
			"detail": diff["blurb"]},
		{"label": "Rival bikers: %d" % Game.rival_count, "fn": func(): pass,
			"adjust": func(d: int): Game.set_rival_count(Game.rival_count + d),
			"detail": "Riding against you in town: %s. Every race has all %d racers." % [", ".join(names), Talk.roster.size()]},
		{"label": "Done", "fn": finish, "detail": ""},
	]
	return {"title": "Rider setup", "sub": "%.2f W/kg. Rivals ride at a share of your W/kg set by difficulty." % Game.wkg(), "items": items}


## Starts a session (New game or Continue game): the ride for Strava starts over with it.
func _start_game() -> void:
	Ride.reset()
	hud.close_menu()
	mode = Mode.CITY
	Music.town()
	city.reset_player()
	city.active = true
	Game.toast.emit("Ride to a glowing pizza window to grab an order!", Color(1.0, 0.9, 0.4))
	Talk.say_random("trash_bike" if Game.equipped == 0 else "idle", true)


func _open_pause() -> void:
	city.active = false
	hud.open_menu(func():
		return {"title": "Paused", "sub": "Money: $%d    Deliveries: %d    Races won: %d" % [Game.money, Game.deliveries, Game.race_wins],
			"items": [
				{"label": "Resume", "fn": func(): hud.close_menu(); on_menu_closed()},
				{"label": "My bikes", "fn": _open_garage, "detail": "Riding the %s. Pick any bike you own." % Game.bike()["name"]},
				{"label": "Rider setup", "fn": _open_setup.bind(_open_pause)},
				_season_item(),
				{"label": "Controls", "fn": _open_controls.bind(_open_pause), "detail": "Change the keyboard keys and the handlebar controller buttons."},
				{"label": "Post session to Strava", "fn": _open_strava_menu.bind(_open_pause), "detail": Ride.summary()},
				{"label": "Quit to title", "fn": _end_session, "detail": "Saves the game and shows this session's ride, ready to post to Strava."},
			]})


## Quitting to the title ends the session: save, then show what you rode (power, cadence, heart rate and speed over time, with
## the pizzas, challenges and race placings on it) with the option to post just this session to Strava.
func _end_session() -> void:
	Game.save_game()
	if Ride.samples.size() < 2:
		_show_title()
		return
	session = Ride.snapshot()
	if Strava.state in ["done", "error"]:
		Strava.state = "idle"
		Strava.msg = ""
	mode = Mode.TITLE
	Music.play("title")
	city.active = false
	hud.open_menu(_session_menu, true)
	Ride.add_session_shot(await _session_image())


## A picture of the Session over screen from its title down to the chart's legend (no buttons), at full screen
## resolution, for the ride's screenshots.
func _session_image() -> Image:
	for i in 3:   # let the menu lay out and centre itself
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var chart: Control = null
	for c in hud.menu_box.get_children():
		if c.get_script() == preload("res://scripts/session_chart.gd"):
			chart = c
	var top: Rect2 = hud.menu_panel.get_global_rect()
	var bottom: float = chart.get_global_rect().end.y + 6.0 if chart != null else top.end.y
	var k := Vector2(img.get_size()) / get_viewport().get_visible_rect().size
	var r := Rect2i(Rect2(top.position * k, Vector2(top.size.x, bottom - top.position.y) * k).grow(2.0 * k.x))
	return img.get_region(r.intersection(Rect2i(Vector2i.ZERO, img.get_size())))


var session := {}   # the Ride.snapshot() of the session just ended, kept for its screen after the ride is posted

func _session_menu() -> Dictionary:
	var s: int = session["seconds"]
	var bits: Array = ["%.1f km in %s" % [float(session["distance"]) / 1000.0, "%d:%02d:%02d" % [s / 3600, s / 60 % 60, s % 60] if s >= 3600 else "%d:%02d" % [s / 60, s % 60]],
		"%d pizza%s" % [session["pizzas"], "" if session["pizzas"] == 1 else "s"],
		"challenges %d won, %d lost" % [session["won"], session["lost"]]]
	if not session["races"].is_empty():
		bits.append("races: " + ", ".join(session["races"]))
	var lines: Array = ["  |  ".join(bits)]
	var items: Array = []
	if Strava.state == "done":
		items.append({"label": "Posted! Open it on Strava", "fn": Strava.open_last_activity,
			"detail": "Opens the activity, and the folder with its screenshots to drag onto it." if Strava.last_activity.get("shots_dir", "") != "" else "Opens the activity in your browser."})
	elif Strava.linked():
		items.append({"label": "Uploading..." if Strava.busy() else "Post this session to Strava", "fn": Strava.post_ride,
			"enabled": not Strava.busy() and Ride.can_post(),
			"detail": "Posts just this session (since you hit New game / Continue game) as a Virtual Ride with its distance, speed, power, cadence and heart rate." if Ride.can_post() else "Ride for at least a minute to post a session."})
	else:
		items.append({"label": "Set up Strava to post this session", "fn": _open_strava_menu.bind(func(): hud.open_menu(_session_menu, true)),
			"detail": "Link your Strava account, then post this session. It's kept until you start the next one."})
	items.append({"label": "Back to title", "fn": _show_title,
		"detail": "This session stays postable from Strava on the title screen until you start a new one." if Ride.can_post() and Strava.state != "done" else ""})
	if Strava.msg != "":
		lines.append(("! " if Strava.state == "error" else "") + Strava.msg)
	return {"title": "Session over", "sub": "\n".join(lines), "chart": session, "items": items, "live": true}


## The garage: every bike you own, the one you're riding marked; pick one to ride it.
func _open_garage() -> void:
	hud.open_menu(func():
		var items: Array = []
		for i in Game.owned:
			var b: Dictionary = Game.bikes[i]
			var riding: bool = i == Game.equipped
			items.append({"label": ("%s   [riding]" if riding else "%s") % b["name"], "enabled": not riding,
				"fn": func():
					Game.equipped = i
					Game.save_game()
					Game.toast.emit("Now riding the %s" % b["name"], Color(0.5, 1.0, 0.6))
					_open_garage(),
				"image": _bike_image(b), "detail": _owned_bike_detail(i)})
		items.append({"label": "Back", "fn": _open_pause, "detail": ""})
		return {"title": "My bikes", "sub": "%d bike%s in the garage. Riding: %s" % [Game.owned.size(), "" if Game.owned.size() == 1 else "s", Game.bike()["name"]], "items": items})


## An owned bike's line in My bikes and the bike picker: blurb, weight, HP left, speed at your FTP, handling, gravel drag,
## and what it's good and bad at.
func _owned_bike_detail(i: int) -> String:
	var b: Dictionary = Game.bikes[i]
	var at_ftp: float = Game.speed_from_power(Game.ftp, b["mass"], b["cda"], b["crr"], 0.0) * 3.6
	return "%s%s\n%.1f kg  |  HP %d / %d  |  ~%.0f km/h at your FTP  |  handling x%.2f  |  gravel drag x%.2f%s" % [b["blurb"],
		"  One gear, no brakes." if b.get("fixed", false) else "", b["mass"], int(Game.hp.get(i, 0.0)), int(b["hp"]), at_ftp, b["turn"],
		b["gravel"], _bike_good_bad(b)]


## Heading into town or to a start line: pick which bike from the garage to ride, starting on the one you rode last.
## `go` runs once it's picked; `back` is the menu's Back. Skipped with only one bike. On race day (`race_day`), bikes with
## 10% HP or less stay in the garage.
func _pick_bike(title: String, go: Callable, back: Callable, race_day := false) -> void:
	if Game.owned.size() < 2:
		go.call()
		return
	hud.open_menu(func():
		var items: Array = []
		for i in Game.owned:
			var b: Dictionary = Game.bikes[i]
			var fit: bool = not race_day or Game.hp_ratio(i) > 0.1
			items.append({"label": ("%s   [last ridden]" if i == Game.equipped else "%s") % b["name"] + ("" if fit else "   (too broken to race)"),
				"enabled": fit, "image": _bike_image(b), "detail": _owned_bike_detail(i),
				"fn": func():
					Game.equipped = i
					Game.save_game()
					go.call()})
		items.append({"label": "Back", "fn": back, "detail": ""})
		return {"title": title, "sub": "Which bike from the garage? %d to choose from." % Game.owned.size(), "items": items})
	var at := Game.owned.find(Game.equipped)
	if at > 0:
		hud.menu_index = at
		hud._rebuild_menu()


## Pick a bike for race `i` (from the menu `back` builds), then line up, against a visiting champion (`champ`: Game.CHAMPION
## or Game.YOLANDA) if one's given.
func _race_bike(i: int, back: Callable, champ := {}) -> void:
	_pick_bike("Pick your bike: %s" % race.COURSES[i]["name"], _start_race.bind(i, champ), func(): hud.open_menu(back), true)


## LEFT / RIGHT picks the season (or select to step through them). "Today" follows the date.
func _season_item() -> Dictionary:
	var change := func(d: int):
		Season.step(d)
		Game.save_game()
	return {"label": "Season: %s" % Season.label(), "fn": change.bind(1), "adjust": change,
		"detail": "Snow, snowmen and skiers in winter; blossom, tulips and butterflies in spring; kites, frisbees and beach volleyball in summer; orange trees, pumpkins and falling leaves in fall. \"Today\" follows the date (it's %s)." % Season.NAMES[Season.today()].to_lower()}


func _open_race_pause() -> void:
	race.active = false
	hud.open_menu(func():
		var done: bool = not race.rescue and race.riders[0]["done"] and not race.over
		return {"title": "Race paused", "sub": "You've finished: your prize is yours either way." if done else "Forfeiting loses your entry fee.",
			"items": [
				{"label": "Back to the climb", "fn": func(): hud.close_menu(); on_menu_closed()},
				{"label": "Controls", "fn": _open_controls.bind(_open_race_pause), "detail": "Change the keyboard keys and the handlebar controller buttons."},
				{"label": "Collect prize and return to town" if done else "Forfeit and return to town",
					"fn": _exit_finished_race if done else _leave_race},
			]})


# ---- controls (remapping) ------------------------------------------------

## The remap screens: a hub, then a page per device and group of actions. LEFT / RIGHT on an action picks which of its
## slots to change (a key or button each, up to Controls.MAX_SLOTS); select then waits for the new key / button.
var _remap_slot := {}   # "device:action" -> the slot LEFT / RIGHT has picked

func _open_controls(back: Callable) -> void:
	hud.open_menu(func():
		var items: Array = []
		for device in ["key", "pad"]:
			for g in Controls.GROUPS.size():
				var group: Dictionary = Controls.GROUPS[g]
				items.append({"label": "%s: %s" % ["Keyboard" if device == "key" else "Controller", group["name"]],
					"fn": _open_remap.bind(device, g, back),
					"detail": "Press select, pick an action, then press the new %s." % ("key" if device == "key" else "controller button")})
		items.append({"label": "Reset everything to default", "enabled": not Controls.is_default(),
			"fn": func():
				Controls.reset_all()
				Game.toast.emit("Controls reset", Color(0.5, 1.0, 0.6)),
			"detail": "Puts every key and button back the way the game shipped."})
		items.append({"label": "Back", "fn": back, "detail": ""})
		return {"title": "Controls", "sub": "Changes are saved straight away. F11 (fullscreen) can't be changed.", "items": items})


func _open_remap(device: String, g: int, back: Callable) -> void:
	var group: Dictionary = Controls.GROUPS[g]
	hud.open_menu(func():
		var items: Array = []
		for action in group["actions"]:
			var slot_key: String = device + ":" + action
			var list: Array = Controls.table(device)[action]
			var slot: int = clampi(int(_remap_slot.get(slot_key, 0)), 0, mini(list.size(), Controls.MAX_SLOTS - 1))
			var parts: Array = []
			for i in Controls.MAX_SLOTS:
				if i > list.size():
					break   # one empty slot to add to, no more
				var t: String = Controls.name_of(device, list[i]) if i < list.size() else "-"
				if not hud.capture.is_empty() and hud.capture["device"] == device and hud.capture["action"] == action and hud.capture["slot"] == i:
					t = "?"
				parts.append("[%s]" % t if i == slot else t)
			items.append({"label": "%s:  %s" % [Controls.LABELS[action], "  /  ".join(parts)],
				"fn": func(): hud.begin_capture(device, action, slot),
				"adjust": func(d: int): _remap_slot[slot_key] = clampi(slot + d, 0, mini(list.size(), Controls.MAX_SLOTS - 1)),
				"detail": ("Select to set the [bracketed] %s; LEFT / RIGHT picks another slot (an action can have up to %d). DEL clears a slot, ESC cancels." % ["key" if device == "key" else "button", Controls.MAX_SLOTS])})
		items.append({"label": "Back", "fn": _open_controls.bind(back), "detail": ""})
		var sub := "Pick an action, then press the new %s." % ("key" if device == "key" else "controller button (needs the bridge: see Connect Trainer)")
		return {"title": "%s: %s" % ["Keyboard" if device == "key" else "Controller", group["name"]], "sub": sub, "items": items})


# ---- interactions -------------------------------------------------------

func _on_interact(kind: String) -> void:
	city.active = false
	match kind:
		"bike":
			_job = {}
			hud.open_menu(_bike_shop_menu)
			if Game.needs_repair():
				_mechanic_says(_repair_job()["says"], JOB_MOOD[Game.repair_tier()])
			else:
				_mechanic_says(["Welcome to Spokes & Stuff! Mind the grease.", "Back again? Bike's fine, so what did YOU break?",
					"Looking for something faster? Or something that still has two wheels?", "Ah, my favourite customer. Kind of."].pick_random())
		"race":
			hud.open_menu(_race_menu)
		"crit":
			hud.open_menu(_crit_menu)
		"velo":
			hud.open_menu(_velo_menu)
			Game.racer_says.emit("mcgee", Game.THUNDER["name"], Game.THUNDER["sig"].pick_random(), "smug", Game.THUNDER["color"])
		"rescue":
			_start_rescue()


var _job := {}         # what the mechanic says is broken on the bike, picked once per visit (see _repair_job)
var _job_key := ""     # ...for which bike and how bad: a new one is picked if either changes
const JOB_MOOD := {"small": "happy", "medium": "annoyed", "huge": "shocked"}


## What the mechanic finds wrong with the bike you're riding: a part from Game.REPAIR_JOBS, bigger the worse the damage.
## The same one for the whole visit, unless you swap bikes.
func _repair_job() -> Dictionary:
	var key := "%d:%s" % [Game.equipped, Game.repair_tier()]
	if _job.is_empty() or key != _job_key:
		_job = Game.REPAIR_JOBS[Game.repair_tier()].pick_random()
		_job_key = key
	return _job


## The mechanic at Spokes & Stuff says something, in the message box with his face (art/face_mechanic.png).
func _mechanic_says(text: String, mood := "happy") -> void:
	Game.racer_says.emit("mechanic", "Mechanic", text, mood, Color(0.6, 0.9, 1.0))


func _bike_shop_menu() -> Dictionary:
	var items: Array = []
	# cheapest first (the list itself stays in save order, so saved garages keep their bikes)
	var order: Array = range(Game.bikes.size())
	order.sort_custom(func(a, b): return int(Game.bikes[a]["price"]) < int(Game.bikes[b]["price"]))
	for i in order:
		var b: Dictionary = Game.bikes[i]
		var owned := Game.owned.has(i)
		if b.get("gift", false) and not owned:
			continue   # not for sale
		var label := ""
		var enabled := true
		var fn := func(): pass
		if i == Game.equipped:
			label = "%s   [riding]" % b["name"]
			enabled = false
		elif owned:
			label = "%s   [equip]" % b["name"]
			fn = func():
				Game.equipped = i
				Talk.say_random("idle")
		else:
			label = "%s   $%d" % [b["name"], b["price"]]
			enabled = Game.money >= int(b["price"])
			fn = func():
				if Game.buy_bike(i):
					Game.toast.emit("New ride: %s!" % b["name"], Color(0.5, 1.0, 0.6))
					_mechanic_says(["She's a beauty. Try not to get her hit by a car.", "Good choice! Tyres are pumped, chain's oiled.",
						"Ooh, the %s. Ride it like you stole it. But you didn't. You paid." % b["name"]].pick_random(), "happy")
					Talk.say_random("new_bike", true)
		var at_ftp: float = Game.speed_from_power(Game.ftp, b["mass"], b["cda"], b["crr"], 0.0) * 3.6
		var detail := "%s%s\n%.1f kg  |  %.0f HP  |  ~%.0f km/h at your FTP  |  handling x%.2f  |  gravel drag x%.2f%s" % [b["blurb"], "  One gear, no brakes." if b.get("fixed", false) else "", b["mass"], b["hp"], at_ftp, b["turn"], b["gravel"], _bike_good_bad(b)]
		items.append({"label": label, "fn": fn, "enabled": enabled, "detail": detail, "image": _bike_image(b)})
	var hurt := Game.needs_repair()
	var rc := Game.repair_cost()
	var pity := hurt and Game.equipped == 0   # the Rusty Trash Bike: the mechanic fixes it for nothing
	var job: Dictionary = _repair_job() if hurt else {}
	var hp_line := "Bike HP %d / %d." % [int(Game.bike_hp()), int(Game.bike()["hp"])]
	var repair_fn := func():
		if Game.repair():
			_job = {}
			if pity:
				_mechanic_says(Game.MECHANIC_PITY.pick_random(), "shocked")
			else:
				_mechanic_says(job["done"], "smug")
	var repair_detail := "Not much to do. Fresh tape, fresh grease. " + hp_line
	if hurt:
		repair_detail = "%s job: %s.\n\"%s\"\n%s%s" % [Game.repair_tier().capitalize(), job["part"], job["says"], hp_line,
			"\nThe mechanic looks at you, then at the Rusty Trash Bike, and winces. No charge." if pity else ""]
	items.append({"label": ("Repair bike   FREE" if pity else "Repair bike   $%d" % rc) if hurt else "Repair bike   (already perfect)",
		"fn": repair_fn, "enabled": hurt and Game.money >= rc, "detail": repair_detail})
	items.append({"label": "Leave", "fn": func(): hud.close_menu(); on_menu_closed(), "detail": ""})
	return {"title": "Spokes & Stuff Bike Shop", "sub": "Cash: $%d.   \"Careful out there. The cars don't brake for dreams.\"" % Game.money, "items": items}


## A bike's picture for the shop and My bikes (art/shop_bike_<art>.png), or "" if it has none.
func _bike_image(b: Dictionary) -> String:
	var path := "res://art/shop_bike_%s.png" % b.get("art", "")
	return path if ResourceLoader.exists(path) else ""


## What a bike is good and bad at, as two lines to add to its details.
func _bike_good_bad(b: Dictionary) -> String:
	return "\nGood: %s\nBad: %s" % [b["good"], b["bad"]] if b.has("good") else ""


func _race_menu() -> Dictionary:
	var items: Array = []
	if city.champion_left > 0.0:   # the Tour de Crankmore champion is in town (see City._update_champion)
		items.append({"label": "RACE %s, THE TOUR DE CRANKMORE CHAMPION!" % Game.CHAMPION["name"].to_upper(), "fn": func(): hud.open_menu(_champion_menu),
			"detail": "He's waiting at the line in the yellow jersey, and he rides 10% harder than anyone else. Pick your mountain."})
	if city.yolanda_left > 0.0:   # Yellow Jersey Yolanda is in town (see City._update_yolanda): she races the road race
		var y: Dictionary = Game.YOLANDA
		var ri: int = race.COURSES.find_custom(func(c): return c["name"] == y["course"])
		var rc: Dictionary = race.COURSES[ri]
		items.append({"label": "RACE %s ON %s!    entry $%d" % [String(y["name"]).to_upper(), String(y["course"]).to_upper(), rc["entry"]],
			"fn": func(): _race_bike(ri, _race_menu, y), "enabled": Game.money >= int(rc["entry"]) and Game.can_race(),
			"detail": "%s, %s, is at the line in her yellow jersey, and she rides 10%% harder than anyone else. Finish ahead of her for a $%d bonus and her tri bike, the Baguette Blade.\n%s" % [
				y["name"], y["title"], int(y["bonus"]), rc["blurb"]]})
	for i in race.COURSES.size():
		var c: Dictionary = race.COURSES[i]
		if c.get("crit", false) or c.get("velo", false):
			continue   # raced from their own entrances (see _crit_menu, _velo_menu)
		items.append({"label": "%s    entry $%d   prize pool $%d" % [c["name"], c["entry"], c["prize"]],
			"fn": func(): _race_bike(i, _race_menu), "enabled": Game.money >= int(c["entry"]) and Game.can_race(),
			"detail": "%s\nPayouts: 1st 100%%, 2nd 50%%, 3rd 30%%, 4th 15%%. Your bike only loses HP if a rival knocks you off (5 HP a time)." % c["blurb"]})
	items.append({"label": "Not today", "fn": func(): hud.close_menu(); on_menu_closed(), "detail": ""})
	return {"title": "Mt. Crankmore Race HQ", "sub": "All %d racers in town are warming up. You can hear them talking about you." % Talk.roster.size(), "items": items}


func _champion_menu() -> Dictionary:
	var items: Array = []
	for i in race.COURSES.size():
		var c: Dictionary = race.COURSES[i]
		if c.get("crit", false) or c.get("velo", false) or c.get("road", false):
			continue   # (the road race is Yellow Jersey Yolanda's)
		items.append({"label": "%s vs %s    entry $%d   prize pool $%d" % [c["name"], Game.CHAMPION["short"], c["entry"], c["prize"]],
			"fn": func(): _race_bike(i, _champion_menu, Game.CHAMPION), "enabled": Game.money >= int(c["entry"]) and Game.can_race(),
			"detail": "%s\n%s and all %d racers in town line up with you." % [c["blurb"], Game.CHAMPION["name"], Talk.roster.size()]})
	items.append({"label": "Back", "fn": func(): hud.open_menu(_race_menu), "detail": ""})
	return {"title": "Race the champion", "sub": "%s: \"%s\"" % [Game.CHAMPION["name"], Game.CHAMPION["sig"].pick_random()], "items": items}


## The Crusty Crit's entrance on the west edge of town: a flat loop raced for CRIT_TIME and then CRIT_EXTRA more laps,
## against every racer in town (race.gd, a course with "crit").
func _crit_menu() -> Dictionary:
	var i: int = race.COURSES.find_custom(func(c): return c.get("crit", false))
	var c: Dictionary = race.COURSES[i]
	return {"title": "Crusty Crit", "sub": "%s\nAll %d racers in town are signing on." % [c["blurb"], Talk.roster.size()],
		"items": [
			{"label": "Enter the Crusty Crit    entry $%d   prize pool $%d" % [c["entry"], c["prize"]], "fn": func(): _race_bike(i, _crit_menu),
				"enabled": Game.money >= int(c["entry"]) and Game.can_race(),
				"detail": "Most laps wins; on the same lap, whoever crosses the line first. Payouts: 1st 100%%, 2nd 50%%, 3rd 30%%, 4th 15%%."},
			{"label": "Not today", "fn": func(): hud.close_menu(); on_menu_closed(), "detail": ""},
		]}


## The Velodoughm's entrance on the east edge of town: one lap of the indoor wooden track against Thunder Thighs McGee,
## who puts out Game.THUNDER_PACE of your FTP on his own bike (race.gd, a course with "velo").
func _velo_menu() -> Dictionary:
	var i: int = race.COURSES.find_custom(func(c): return c.get("velo", false))
	var c: Dictionary = race.COURSES[i]
	return {"title": "The Velodoughm", "sub": "%s\n%s is stretching his quads by the rail. Loudly." % [c["blurb"], Game.THUNDER["name"]],
		"items": [
			{"label": "Race %s    entry $%d   win $%d" % [Game.THUNDER["name"], c["entry"], c["prize"]], "fn": _velo_enter.bind(i),
				"enabled": Game.money >= int(c["entry"]) and Game.can_race(),
				"detail": ("McGee won't race anyone on the Rusty Trash Bike: come back on something better (My bikes, or the bike shop). " if _velo_rusty() else "") + "He pushes %d W (%d%% of your FTP) on his %s. On your %s, hold more than %d W for the whole lap to beat him. Winner takes it all." % [
					roundi(Game.ftp * Game.THUNDER_PACE), roundi(Game.THUNDER_PACE * 100.0), Game.rival_bike()["name"], Game.bike()["name"], roundi(Game.thunder_watts())]},
			{"label": "Not today", "fn": func(): hud.close_menu(); on_menu_closed(), "detail": ""},
		]}


## The Velodoughm turns the Rusty Trash Bike away at the door.
func _velo_rusty() -> bool:
	return Game.bike()["name"] == "Rusty Trash Bike"


func _velo_enter(i: int) -> void:
	_pick_bike("Pick your bike: %s" % race.COURSES[i]["name"], func():
		if _velo_rusty():
			hud.open_menu(_velo_menu)
			Game.racer_says.emit("mcgee", Game.THUNDER["name"], "With that bike? Get out of here!!", "smug", Game.THUNDER["color"])
			return
		_start_race(i), func(): hud.open_menu(_velo_menu), true)


## A mountain rescue: up Mt. Crankmore on your own (no entry fee, no rivals) with a medical kit for an injured skier a
## quarter of the way up; afterwards you're back where you were in town.
var rescue_from := {}
var skip_results := false    # leaving a finished race early: no results screen

func _start_rescue() -> void:
	rescue_from = {"road": city.rr, "s": city.rs}
	hud.close_menu()
	mode = Mode.RACE
	city.active = false
	city.visible = false
	race.visible = true
	race.rescue = true
	race.setup(0)
	Music.race(race.course)
	race.active = true
	cam.position = race.cam_target()


## Line up for race `i`, against a visiting champion (`champ`: Game.CHAMPION or Game.YOLANDA) if one's given.
func _start_race(i: int, champ := {}) -> void:
	race.rescue = false
	race.guest = champ if not champ.is_empty() else (Game.THUNDER if race.COURSES[i].get("velo", false) else {})
	if champ == Game.CHAMPION:
		city.champion_left = 0.0   # he's raced you: off he goes after
	elif champ == Game.YOLANDA:
		city.yolanda_left = 0.0
	var c: Dictionary = race.COURSES[i]
	Game.add_money(-int(c["entry"]))
	hud.close_menu()
	mode = Mode.RACE
	city.active = false
	city.visible = false
	race.visible = true
	race.setup(i)
	Music.race(race.course)
	race.active = true
	cam.position = race.cam_target()


## Leaving after you've crossed the line: the race is scored and paid as usual, just without the results screen.
func _exit_finished_race() -> void:
	skip_results = true
	race._end_race()
	skip_results = false
	_leave_race()


func _on_race_finished(result: Dictionary) -> void:
	if result.get("rescue", false):
		Ride.mark("won", "Mountain rescue")
	else:
		Ride.on_race_finished(result["place"], result["course"])
	if skip_results:
		Game.toast.emit("Placed #%d. Prize: $%d" % [result["place"], result["prize"]], Color(1.0, 0.9, 0.3))
		return
	if result.get("rescue", false):
		hud.open_menu(func():
			var t: float = result["time"]
			return {"title": "You saved the skier on Mt. Crankmore!",
				"sub": "The ski patrol take it from here.\nUp the mountain in %d:%04.1f.     Reward: $%d" % [int(t) / 60, fmod(t, 60.0), result["prize"]],
				"items": [{"label": "Back to town", "fn": _leave_race}]}, true)
		return
	hud.open_menu(func():
		var lines := ""
		for i in result["order"].size():
			lines += "%d. %s\n" % [i + 1, result["order"][i]]
		var t: float = result["time"]
		var title := "%s: you placed #%d!" % [result["course"], result["place"]]
		var reward := ""
		var champ: Dictionary = race.guest
		if result.get("beat_champion", false) and champ == Game.YOLANDA:
			title = "You beat %s, %s! #%d on %s" % [champ["name"], champ["title"], result["place"], result["course"]]
			reward = "\nChampion's bonus: $%d" % int(champ["bonus"])
			reward += ("\nShe hands you her tri bike: the BAGUETTE BLADE is yours, and you're riding it now (switch in the pause menu: My bikes)." if result.get("champion_bike", false)
				else "\n(You've already got her Baguette Blade.)")
		elif result.get("beat_champion", false):
			title = "You beat %s, the Tour de Crankmore champion! #%d on %s" % [Game.CHAMPION["name"], result["place"], result["course"]]
			reward = "\nChampion's bonus: $%d" % Game.CHAMPION_BONUS
			reward += ("\nHe hands you his bike: the CHAMPION'S BIKE is yours, and you're riding it now (switch in the pause menu: My bikes)." if result.get("champion_bike", false)
				else "\n(You've already got his bike.)")
		elif result.get("beat_thunder", false):
			title = "You beat %s at the Velodoughm!" % Game.THUNDER["name"]
		elif result.get("thunder", false):
			title = "%s wins at the Velodoughm. Flex for the crowd." % Game.THUNDER["name"]
		elif result.get("champion", false):
			title = "%s: #%d. %s takes the win in the yellow jersey." % [result["course"], result["place"], champ.get("name", "The champion")] if result["place"] != 1 else title
		return {"title": title,
			"sub": "%sTime %d:%04.1f     Prize: $%d%s\n\n%s" % ["Laps: %d     " % result["laps"] if int(result.get("laps", 0)) > 0 and not result.get("thunder", false) else "",
				int(t) / 60, fmod(t, 60.0), result["prize"], reward, lines],
			"items": [{"label": "Back to town", "fn": _leave_race}]}, true)


func _leave_race() -> void:
	hud.close_menu()
	Trainer.send_grade(0.0)
	race.active = false
	race.visible = false
	city.visible = true
	mode = Mode.CITY
	Music.town()
	city.active = true
	var from := "crit" if race.course.get("crit", false) else ("velo" if race.course.get("velo", false) else "race")
	city.place_on(rescue_from if race.rescue and not rescue_from.is_empty() else city.zone_anchor(from))
	race.rescue = false
	rescue_from = {}
	city.invuln = 1.5
	cam.position = city.cam_target()


## Dev helper: PIZZA_DEBUG=ride [PIZZA_OUT=dir] rides the town for a few seconds, then writes the Strava TCX file to
## PIZZA_OUT (default user://shots) and prints the ride summary and notes.
func _debug_ride() -> void:
	Ride.reset()
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	_start_game()
	Input.action_press("pedal")
	await get_tree().create_timer(6.0).timeout
	Game.deliveries += 2
	Ride.on_race_finished(1)
	await get_tree().create_timer(1.5).timeout
	print("RIDE: ", Ride.summary(), "  samples=", Ride.samples.size(), "  can_post=", Ride.can_post())
	print("RIDE title: ", Ride.title())
	print("RIDE notes:\n", Ride.description())
	FileAccess.open(out.path_join("ride.tcx"), FileAccess.WRITE).store_string(Ride.to_tcx())
	print("RIDE tcx: ", ProjectSettings.globalize_path(out.path_join("ride.tcx")))
	Ride.save_shots(out)
	for s in Ride.shots:
		print("RIDE shot: ", s["kind"])
	Game.deliveries -= 2
	Ride.reset()
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=session [PIZZA_TRAINER=0] [PIZZA_HR=0] [PIZZA_OUT=dir] fakes a 40-minute session (with or
## without trainer power and cadence and heart rate, plus pizzas, challenges and race placings), quits to the title and
## saves the end-of-session screen as session.png.
func _debug_session() -> void:
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	_start_game()
	city.active = false
	var trainer := OS.get_environment("PIZZA_TRAINER") != "0"
	var heart := OS.get_environment("PIZZA_HR") != "0"
	var t := int(Time.get_unix_time_from_system()) - 2400
	var bpm := 95.0
	for i in 2400:
		if i > 900 and i < 1020:
			continue   # a pause in the menus
		var w := 180.0 + 60.0 * sin(i / 90.0) + (140.0 if i > 1500 and i < 1800 else 0.0) + randf_range(-25.0, 25.0)
		var v := 6.0 + w / 40.0 + randf_range(-0.5, 0.5)
		Ride.distance += v
		Ride._riding += 1.0
		bpm = move_toward(bpm, 75.0 + w * 0.3, 0.6)   # a heart follows the effort, a little behind
		Ride.samples.append([t + i, Ride.distance, 1250.0, v, roundi(w) if trainer else -1, roundi(85.0 + 10.0 * sin(i / 60.0)) if trainer else -1,
			roundi(bpm) if heart else -1])
	for e in [[200, "pizza", "Pizza delivered", 0], [520, "won", "Catch The Thief", 0], [700, "pizza", "Pizza delivered", 0], [710, "pizza", "Pizza delivered", 0],
			[1300, "lost", "Beat The Hot Rod", 0], [1800, "race", "Flour Run: #2", 2], [2100, "won", "Hill Sprint: Bakers Hill", 0], [2300, "race", "Mt. Crankmore: #1", 1]]:
		Ride.events.append({"t": t + e[0], "kind": e[1], "text": e[2], "place": e[3]})
	Ride.pizzas = 3
	_end_session()
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out.path_join("session.png"))
	(await _session_image()).save_png(out.path_join("session_chart.png"))
	print("SESSION: ", ProjectSettings.globalize_path(out.path_join("session.png")), "  notes:\n", Ride.description())
	Ride.reset()
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=seasons [PIZZA_OUT=dir] saves, for each season, the title view and a close-up of each
## kind of that season's scenery in town. The player's save file is put back afterwards.
func _debug_seasons() -> void:
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	for se in Season.ORDER:
		Season.set_choice(se)
		_show_title()
		await get_tree().create_timer(1.5).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s_title.png" % [out, se])
		_start_game()
		var seen := {}
		for e in city.season_props:
			if e["season"] != se or seen.has(e["kind"]):
				continue
			seen[e["kind"]] = true
			shot_at = city._sprop_pos(e)
			cam.position = Iso.to_screen(shot_at, 12.0 + Iso.ground_z(shot_at))
			await get_tree().create_timer(0.8).timeout
			await RenderingServer.frame_post_draw
			get_viewport().get_texture().get_image().save_png("%s/%s_%s.png" % [out, se, e["kind"]])
		shot_at = Vector2.INF
		print("SEASON %s: %s" % [se, seen.keys()])
	if backup != "" and not Game.no_save:   # saving off: nothing was written, and the file may now be newer than our copy
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(backup)
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=wipeout [PIZZA_OUT=dir] knocks the player and the first rival down (a frisbee-style hit), then
## runs the player over with a car, saving a screenshot at several moments of each wipe-out animation.
## Dev helper: PIZZA_DEBUG=events [PIZZA_OUT=dir] [PIZZA_EVENTS=fire,crime,...] sets off every kind of town happening (see TownEvents) right next to
## the player and saves a screenshot of each. The player's save file is put back afterwards.
func _debug_events() -> void:
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	Trainer._autostart_clock = 0.0
	_start_game()
	await get_tree().create_timer(1.0).timeout
	city.events.near = 2.5
	city.events.far = 5.0
	city.events.allow_in_view = true
	city.events.next_t = 999.0
	var kinds: Array = ["crowd", "dog", "pigeons", "cat", "band", "busker", "mime", "truck", "ball", "balloon", "siren", "parade", "soapbox", "group_ride", "fire", "ambulance", "crime", "fireworks"]
	if OS.has_environment("PIZZA_EVENTS"):   # just these (comma separated)
		kinds = Array(OS.get_environment("PIZZA_EVENTS").split(",", false))
	for kind in kinds:
		city.events.events.clear()
		city.events.start(kind)
		print("event %s: %s" % [kind, "started" if not city.events.events.is_empty() else "skipped (no art or no spot)"])
		# the call-outs take a while to get going: wait for the truck / ambulance / police car
		await get_tree().create_timer({"fire": 14.0, "ambulance": 16.0, "crime": 6.0, "hayride": 6.0, "fireworks": 5.0, "group_ride": 2.0}.get(kind, 1.2)).timeout
		cam.position = city.cam_target()
		if not city.events.events.is_empty():   # look at where it's happening (the fire, the robber)
			var ev: Dictionary = city.events.events[0]
			var focus: Vector2 = (ev["b"]["pos"] + ev["b"]["size"] * 0.5) if ev.has("b") else ev["actors"][1]["pos"] if kind == "crime" \
				else (ev["car"]["pos"] if ev.has("car") and not (ev["car"] as Dictionary).is_empty() else Vector2.INF)
			if focus != Vector2.INF:
				cam.position = Iso.to_screen(focus, 12.0 + Iso.ground_z(focus))
				await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/event_%s.png" % [out, kind])
	if backup != "" and not Game.no_save:   # saving off: nothing was written, and the file may now be newer than our copy
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=eventviewer (or tools/event_viewer.sh) is the event viewer: ride around town and step
## through every happening, call-out and challenge one at a time with ] / N (next), [ / P (back) and R (again).
## Each starts right by you, in the season and at the time of day it needs, at its place (the town hall, the lake...)
## if it has one. Nothing in here is saved.
const VIEWER_SEASON := {"snowball_fight": "winter", "sledding": "winter", "tree_lighting": "winter", "egg_hunt": "spring",
	"duck_crossing": "spring", "volleyball": "summer", "fishing": "summer", "lemonade": "summer", "trick_or_treat": "fall",
	"hayride": "fall", "harvest_festival": "fall", "zombie_kids": "fall", "santa": "winter"}
const VIEWER_HOUR := {"santa": 22.0, "fireworks": 22.0, "movie_night": 20.5, "hot_air_balloon": 6.5, "tree_lighting": 18.5, "trick_or_treat": 18.0, "outage": 22.0}

func _debug_viewer() -> void:
	Game.no_save = true   # nothing that happens in here touches your save
	city.events.allow_in_view = true   # start everything right where you can see it
	viewer = {"i": -1, "status": "",
		"kinds": ["crowd", "dog", "pigeons", "cat", "band", "busker", "mime", "truck", "ball", "balloon", "siren", "parade",
			"soapbox", "group_ride", "fire", "ambulance", "crime", "bike_theft", "runaway_dog", "hotrod", "fireworks", "pizza_rush", "hill_sprint", "rescue_run"]
			+ city.events.all_kinds()}
	_start_game()
	Game.toast.emit("EVENT VIEWER: ] or N for the next event, [ or P to go back, R to run it again", Color(1.0, 0.85, 0.3))


func _viewer_go(i: int) -> void:
	var kinds: Array = viewer["kinds"]
	i = posmod(i, kinds.size())
	if mode == Mode.RACE:   # back down from the mountain first
		_leave_race()
	viewer["i"] = i
	var kind: String = kinds[i]
	# clear the stage: whatever was going on, any challenge, the clocks for anything else
	for e in city.events.events:
		city.events._end(e)
	city.events.events.clear()
	city.events.leaving.clear()
	city.challenge = {}
	city.outage_t = 0.0
	city.events.next_t = 1e9
	city.events.parade_t = 1e9
	city.events.happen_t = 1e9
	city.events.gulls_t = 1e9
	city.events.kid_t = 1e9
	for k in city.events.SPECIALS:
		city.events.special_t[k] = 1e9
	for k in city.events.CHAOS:
		city.events.chaos_t[k] = 1e9
	city.events.fw_done = true
	city.climb_t = 1e9
	Season.set_choice(VIEWER_SEASON.get(kind, "auto"))
	Skies.hour = VIEWER_HOUR.get(kind, 12.0)
	# go where it happens
	var where := ""
	match kind:
		"wedding":
			where = "Town Hall"
		"arcade_queue":
			where = "Pixel Palace"
		"video_rush":
			where = "Rewind Video"
		"crime":
			where = "Bank"
		"bike_theft":
			where = "Spokes"
	if where != "":
		for b in city.buildings:
			if str(b.get("name", "")).contains(where) and int(b.get("road", -1)) >= 0:
				city.place_on({"road": b["road"], "s": float(b["s"]) + 3.0})
				break
	elif kind in ["parade", "parade_float", "flash_mob", "tree_lighting"]:
		city.place_on({"road": 0, "s": 2.0})
	elif kind == "mountain_rescue" and not city.lifts.is_empty():
		var lb: Vector2 = city.lifts[0]["base"]
		var best := {"road": 0, "s": 0.0}
		var bd := 1e9
		for ri in city.roads.size():
			var r: Dictionary = city.roads[ri]
			var q := 0.0
			while q < float(r["len"]):
				var dd: float = (city._road_at(r, q)[0] as Vector2).distance_to(lb)
				if dd < bd:
					bd = dd
					best = {"road": ri, "s": q}
				q += 1.0
		city.place_on(best)
	elif kind in ["fishing", "volleyball"]:
		city.place_on({"road": 1, "s": 20.0})
	elif kind == "eating_contest":
		city.place_on(city.shops[0])
	match kind:
		"pizza_rush":
			city.orders.clear()
			for _try in 40:
				city._post_order()
				if not city.orders.is_empty() and city.orders[-1].has("rush"):
					break
				city.orders.clear()
			if not city.orders.is_empty():
				city._take_order(city.orders[-1])
		"hill_sprint":
			city.climb_t = 0.0
			city._update_climbs(0.0)
		"rescue_run":   # straight up the mountain with the medical kit
			_start_rescue()
		"seagulls":
			if city.carry.is_empty():
				city._post_order()
				city._take_order(city.orders[-1])
			city.events.start(kind)
		_:
			city.p_speed = maxf(city.p_speed, 1.5)   # a hot rod or a kid only races you on the move
			for _try in 8:   # some need the right bit of road nearby: try a few spots
				city.events.start(kind)
				if not city.events.events.is_empty():
					break
	var on: bool = not city.events.events.is_empty() or not city.challenge.is_empty()
	viewer["status"] = "%d/%d  %s%s" % [i + 1, kinds.size(), kind, "" if on else "  (couldn't start here - ride somewhere else and press R)"]


func _debug_wipeout() -> void:
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	Trainer._autostart_clock = 0.0
	_start_game()
	Input.action_press("pedal")
	await get_tree().create_timer(1.5).timeout
	Input.action_release("pedal")
	var r: Dictionary = city.rival_state[0]
	r["pos"] = city.p_pos + city.p_fwd * 3.0
	r["path"] = []
	r["state"] = "idle"
	r["idle"] = 99.0
	city._knock_down(0, 5.0, -1, "")
	city._knock_down(-1, 5.0, 0, "beaned you")
	var shot := func(file: String) -> void:
		cam.position = city.cam_target()
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s" % [out, file])
	var at := 0.0
	for t in [0.05, 0.3, 0.6, 1.0, 2.0]:
		await get_tree().create_timer(t - at).timeout
		at = t
		await shot.call("wipe_pu_%.2f.png" % t)
	city.p_down = 0.0
	city._hit_by_car({"speed": 0.0})
	at = 0.0
	for t in [0.05, 0.5, 1.2, 2.5]:
		await get_tree().create_timer(t - at).timeout
		at = t
		await shot.call("wipe_car_%.2f.png" % t)
	print("WIPEOUT: p_fall=%.2f er_timer=%.2f" % [city.p_fall, city.er_timer])
	if backup != "" and not Game.no_save:   # saving off: nothing was written, and the file may now be newer than our copy
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(backup)
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=animals [PIZZA_OUT=dir] lines up one of every animal beside the player in a race (standing,
## then running; the bear also roaring) and saves a screenshot of each.
func _debug_animals() -> void:
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	Trainer._autostart_clock = 0.0
	Game.money = maxi(Game.money, 1000)
	_start_race(0)
	await get_tree().create_timer(0.3).timeout
	var kinds := ["bear", "deer", "moose", "goat", "marmot", "rabbit", "squirrel", "fox", "elk", "wolf", "raccoon", "hedgehog", "chipmunk", "skunk", "bighorn", "badger", "mountain_lion", "porcupine", "otter", "beaver", "coyote", "ram_lamb", "boar", "lynx", "fawn", "hare", "llama", "ermine"]
	var s0 := float(race.riders[0]["s"]) + 4.0
	for look in ["idle", "run", "roar"]:
		race.animals.clear()
		for i in kinds.size():
			var side := 1.0 if i % 2 == 0 else -1.0
			var p: Vector2 = race._pose(s0 + i * 0.9, side * (1.6 + (i % 3) * 0.9))["pos"]
			race.animals.append({"kind": kinds[i], "pos": p, "home": p, "s": s0 + i, "side": side, "state": "roar" if look == "roar" else "idle", "t": 99.0,
				"face": 1.0 if i % 4 < 2 else -1.0, "vel": Vector2.ZERO, "phase": float(i), "run": look == "run", "cross": false, "stag": true,
				"dark": i % 3 == 1, "done": true})
		race.riders[0]["s"] = s0 - 3.0
		race.riders[0]["v"] = 0.0
		for k in 3:
			await get_tree().process_frame
		cam.position = race.cam_target()
		await get_tree().create_timer(0.4).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/animals_%s.png" % [out, look])
	get_tree().quit()


## Dev helper: scripted pickup + delivery to check the order loop headlessly.
func _debug_flow() -> void:
	Game.money = 100
	_start_game()
	Engine.time_scale = 8.0
	for i in 2000:
		await get_tree().process_frame
		if not city.orders.is_empty():
			break
	var o: Dictionary = city.orders[0]
	print("order posted: shop=", city.shops[o["shop"]]["name"], " dest=", city.spots[o["dest"]]["name"], " pay=", o["pay"])
	city.place_on(city.shops[o["shop"]])
	for i in 200:
		await get_tree().process_frame
	print("picked up: ", not city.carry.is_empty(), " order state=", o["state"])
	if not city.carry.is_empty():
		city.place_on(city.spots[city.carry["dest"]])
		for i in 120:
			await get_tree().process_frame
	print("money=", Game.money, " deliveries=", Game.deliveries, " rival scores=", city.rival_score)
	get_tree().quit()


## Dev helper: ride on rails, cycling left/straight/right at each junction, logging the route.
func _debug_rails() -> void:
	_start_game()
	Input.action_press("pedal")
	Engine.time_scale = float(OS.get_environment("PIZZA_TS")) if OS.has_environment("PIZZA_TS") else 6.0
	var hits := [0]
	Game.toast.connect(func(t: String, _c: Color):
		if t.begins_with("HIT BY"):
			hits[0] += 1
			print("  HIT at ", city.roads[city.rr]["name"], " s=", snappedf(city.rs, 0.1), " pending=", not city.pending.is_empty()))
	var last_road := -1
	var last_j := -1
	var turn := 0
	var frames := int(OS.get_environment("PIZZA_FRAMES")) if OS.has_environment("PIZZA_FRAMES") else 2400
	for i in frames:
		await get_tree().process_frame
		if city.rr != last_road:
			last_road = city.rr
			print("on ", city.roads[city.rr]["name"], " s=", snappedf(city.rs, 0.1), " dir=", city.rdir)
		if not city.pending.is_empty() and city.pending["j"] != last_j:
			last_j = city.pending["j"]
			var keys: Array = city.pending["labels"].keys()
			var want: String = ["left", "straight", "right"][turn % 3]
			turn += 1
			if keys.has(want):
				city.pending["choice"] = want
			print("  junction ", last_j, " options=", keys, " gps=", city.pending["gps"], " chose=", city.pending["choice"])
	print("junctions=", city.junctions.size(), " hits=", hits[0], " game_seconds=", snappedf(frames / 60.0 * Engine.time_scale, 1))
	get_tree().quit()


## Dev helper: drive the Connect Trainer screen headlessly and print what the helper reports.
func _debug_trainer() -> void:
	_open_trainer_menu()
	for i in 4000:
		await get_tree().create_timer(0.05).timeout
		if i % 40 == 0:
			print("helper=", Trainer.helper_state, " msg='", Trainer.helper_msg, "' live=", Trainer.bridge_live,
				" scanning=", Trainer.status.get("scanning", false), " devices=", Trainer.devices().size(), " err='", Trainer.status.get("error", ""), "'")
		if Trainer.helper_state in ["stopped", "error"] and not Trainer.helper_installed() and i == 10:
			Trainer.install_helper()
		if Trainer.bridge_live and i % 100 == 0:
			Trainer.scan(true)
		if Trainer.bridge_live and i > 400 and (Trainer.devices().size() > 0 or i > 900):
			break
	for d in Trainer.devices():
		print("  found: ", d)
	print("menu items: ", hud.menu_cache.get("items", []).map(func(it): return it["label"]))
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=shot saves screenshots to PIZZA_OUT (default user://shots). With PIZZA_AT="x,y;x,y"
## the camera visits those world points; otherwise it follows the rider for PIZZA_SHOTS frames, one every second.
## PIZZA_CARRY=1 rides with a pizza on board.
func _debug_shot() -> void:
	_start_game()
	Input.action_press("pedal")
	if OS.has_environment("PIZZA_CARRY"):
		city._post_order()
		city._take_order(city.orders[-1])
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var spots: Array = []
	if OS.get_environment("PIZZA_AT") == "junctions":
		for j in city.junctions:
			spots.append(j["pos"])
	elif OS.get_environment("PIZZA_AT") == "er":
		spots.append(city.zone_anchor("er")["pos"])
	elif OS.get_environment("PIZZA_AT") == "townhall":
		for b in city.buildings:
			if b["kind"] == "townhall":
				spots.append(b["door"])
	elif OS.get_environment("PIZZA_AT") == "nineties":
		for b in city.buildings:
			if city.SHOP_90S.has(str(b.get("name", ""))):
				spots.append(b["door"])
		for p in city.props:
			if p["kind"] == "tube" or str(p.get("art", "")) in ["basketball_hoop", "skate_ramp"]:
				spots.append(p["pos"])
	elif OS.get_environment("PIZZA_AT") == "edges":   # the buildings out by the edge of the map
		for b in city.buildings:
			var c: Vector2 = b["pos"] + b["size"] * 0.5
			if minf(minf(c.x, c.y), minf(city.N - c.x, city.N - c.y)) < 22.0:
				spots.append(c)
	elif OS.get_environment("PIZZA_AT") == "shops":
		for k in 3:
			city._post_order()
		for sh in city.shops:
			spots.append(sh["chef"])
	else:
		for part in OS.get_environment("PIZZA_AT").split(";", false):
			var xy := part.split(",")
			spots.append(Vector2(xy[0].to_float(), xy[1].to_float()))
	var n := spots.size() if not spots.is_empty() else OS.get_environment("PIZZA_SHOTS").to_int() if OS.has_environment("PIZZA_SHOTS") else 8
	for k in n:
		if not spots.is_empty():
			shot_at = spots[k]
			cam.position = Iso.to_screen(shot_at, 12.0 + Iso.ground_z(shot_at))
			for i in 4:
				await get_tree().process_frame
		else:
			await get_tree().create_timer(1.0).timeout
			if OS.has_environment("PIZZA_SHIFT"):   # shift up before each shot, to see the gear pop-up
				Trainer.shift(1)
				await get_tree().process_frame
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/shot_%02d.png" % [out, k])
	print("cast: %d forced doubles" % Sprites.doubles)
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=race_shot [PIZZA_COURSE=0|1] [PIZZA_OUT=dir] saves race screenshots just before the first
## jump, log, creek and bear, and at the finish. The player's save file is put back afterwards.
func _debug_race_shot() -> void:
	Trainer._autostart_clock = 0.0   # leave a real trainer alone
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	_start_game()
	Game.money = maxi(Game.money, 1000)
	_start_race(OS.get_environment("PIZZA_COURSE").to_int())
	Input.action_press("pedal")
	var gmin := 1.0
	var gmax := -1.0
	for g in race.grade_a:
		gmin = minf(gmin, g)
		gmax = maxf(gmax, g)
	print("COURSE %s: %.0f m, gain %.0f m, grade %+.1f%% to %+.1f%%, %d obstacles" % [race.course["name"], race.course["length"],
		race.gain, gmin * 100.0, gmax * 100.0, race.obstacles.size()])
	print("  %d hairpins, %d tunnels, %d steep/drop stretches" % [race.hairpins.size(), race.tunnels.size(), race.ramps.size()])
	print("  %d skiers, chairlift %s, %d groomers, railway %s with %d crossings" % [race.life.skiers.size(), "yes" if not race.life.lift.is_empty() else "no",
		race.life.groomers.size(), "yes" if race.life.rail_x >= 0.0 else "no", race.life.crossings.size()])
	var spots: Array = race.debug_spots()
	for k in spots.size():
		race.debug_place(spots[k])
		cam.position = race.cam_target()
		await get_tree().create_timer(0.9).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/race_%02d.png" % [out, k])
	if backup != "" and not Game.no_save:   # saving off: nothing was written, and the file may now be newer than our copy
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=race_arrow [PIZZA_OUT=dir] starts the hot rod race in town and saves race_arrow.png, with the red
## arrow painted on the road at the first turn. The player's save file is put back afterwards.
func _debug_race_arrow() -> void:
	Trainer._autostart_clock = 0.0
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else ProjectSettings.globalize_path("res://docs")
	_start_game()
	if OS.has_environment("PIZZA_SHOP"):   # start at pizza shop n instead (the race then takes another route)
		city.place_on(city.shops[OS.get_environment("PIZZA_SHOP").to_int() % city.shops.size()])
	Input.action_press("pedal")
	await get_tree().create_timer(1.5).timeout
	city.start_challenge("race")
	await get_tree().create_timer(4.0).timeout
	var k := 0
	while k < 30:   # (the arrow stands on the approach to a turn: ride on, saving a shot a second)
		await get_tree().create_timer(1.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/race_arrow_%d.png" % [out, k])
		k += 1
	if backup != "" and not Game.no_save:
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	get_tree().quit()


## Dev helper for the trailer: PIZZA_DEBUG=video PIZZA_SCENE=title|town|hotrod|race|shop|menu PIZZA_SECS=n plays one scene for n seconds and
## quits, meant to be run as `godot --write-movie out.avi --fixed-fps 30` (PIZZA_COURSE and PIZZA_SPOTS as for race_at:
## the course, and where in it, or "xK" for level crossing K with a train, or "bear"). The player's save file is put back afterwards.
func _debug_video() -> void:
	Trainer._autostart_clock = 0.0
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var secs := OS.get_environment("PIZZA_SECS").to_float() if OS.has_environment("PIZZA_SECS") else 8.0
	match OS.get_environment("PIZZA_SCENE"):
		"title":
			await get_tree().create_timer(secs).timeout
		"event", "challenge", "powerup", "er":
			Game.money = maxi(Game.money, 420)
			_start_game()
			Input.action_press("pedal")
			await get_tree().create_timer(1.5).timeout
			match OS.get_environment("PIZZA_SCENE"):
				"event":
					city.events.near = 2.5
					city.events.far = 5.0
					city.events.allow_in_view = true
					city.events.next_t = 999.0
					city.events.events.clear()
					city.events.start(OS.get_environment("PIZZA_EVENT"))
				"challenge":
					city.start_challenge(OS.get_environment("PIZZA_CHALLENGE"))
				"powerup":
					var r: Dictionary = city.rival_state[0]
					r["pos"] = city.p_pos + city.p_fwd * 1.6
					r["path"] = []
					r["state"] = "idle"
					r["idle"] = 99.0
					r["stun"] = 0.0
					city.pu = OS.get_environment("PIZZA_PU")
					await get_tree().create_timer(1.0).timeout
					city._use_powerup(-1)
				"er":
					await get_tree().create_timer(1.5).timeout
					city._hit_by_car({"speed": 0.0})
			await get_tree().create_timer(secs).timeout
		"town", "hotrod":
			Game.money = maxi(Game.money, 420)
			_start_game()
			Input.action_press("pedal")
			if OS.get_environment("PIZZA_SCENE") == "hotrod":
				await get_tree().create_timer(1.5).timeout
				city.start_challenge("race")
			else:
				var waited := 0
				while city.orders.is_empty() and waited < 300:   # (the time out is for the odd season that never rings the phone)
					await get_tree().process_frame
					waited += 1
				if not city.orders.is_empty():
					city.place_on(city.shops[city.orders[0]["shop"]])
					waited = 0
					while city.carry.is_empty() and waited < 300:
						await get_tree().process_frame
						waited += 1
			await get_tree().create_timer(secs).timeout
		"race":
			Game.money = maxi(Game.money, 1000)
			_start_race(OS.get_environment("PIZZA_COURSE").to_int())
			Input.action_press("pedal")
			var spot := OS.get_environment("PIZZA_SPOTS")
			var at := 0.0
			if spot.begins_with("x"):   # PIZZA_BACK metres short of crossing k, the train PIZZA_TRAIN_IN seconds away
				var c: Dictionary = race.life.crossings[spot.substr(1).to_int()]
				at = float(c["s"]) - (OS.get_environment("PIZZA_BACK").to_float() if OS.has_environment("PIZZA_BACK") else 12.0)
				var train_in := OS.get_environment("PIZZA_TRAIN_IN").to_float() if OS.has_environment("PIZZA_TRAIN_IN") else 5.0
				race.life.t_ = race.life.train_t_at(float(c["y"])) - train_in
				if OS.get_environment("PIZZA_CAM") == "crossing":   # hold the camera on the crossing
					var cp := Vector2(race.life.rail_x, float(c["y"]))
					race.cam_hold = Iso.to_screen(cp, race._tz(cp) + 24.0) + Vector2(-30, 55)
			elif spot == "bear":
				for an in race.animals:
					if an["kind"] == "bear":
						at = float(an["s"]) - 14.0
						break
			elif spot in ["jump", "log", "ford"]:
				for ob in race.obstacles:
					if ob["kind"] == spot:
						at = float(ob["s"]) - (22.0 if spot == "jump" else 16.0)
						break
			elif spot != "":
				at = spot.to_float()
			if at > 0.0:
				race.debug_place(at)
			if OS.get_environment("PIZZA_PEDAL") == "0":   # you wait (and watch); the rivals ride on
				Input.action_release("pedal")
				race.riders[0]["v"] = 0.0
			await get_tree().create_timer(secs).timeout
		"shop", "menu":
			Game.money = 3000
			_start_game()
			_on_interact("bike")
			var t := 0.0
			while t < secs:   # (flick down the list so every bike gets its turn)
				await get_tree().create_timer(0.9).timeout
				t += 0.9
				var n: int = hud.menu_cache["items"].size()
				hud.menu_index = (hud.menu_index + 1) % n
				hud._rebuild_menu()
	if backup != "" and not Game.no_save:
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=race_at PIZZA_COURSE=n PIZZA_SPOTS="s,s,x0,..." [PIZZA_OUT=dir] [PIZZA_WAIT=seconds] saves a race
## screenshot with the bunch at each spot (metres along the course; "x<k>" is level crossing k with a train rolling over it).
## The player's save file is put back afterwards.
func _debug_race_at() -> void:
	Trainer._autostart_clock = 0.0
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var wait := OS.get_environment("PIZZA_WAIT").to_float() if OS.has_environment("PIZZA_WAIT") else 0.9
	_start_game()
	Game.money = maxi(Game.money, 1000)
	_start_race(OS.get_environment("PIZZA_COURSE").to_int())
	Input.action_press("pedal")
	var k := 0
	for spot in OS.get_environment("PIZZA_SPOTS").split(","):
		var at := 0.0
		if spot.begins_with("x"):
			var c: Dictionary = race.life.crossings[spot.substr(1).to_int()]
			at = float(c["s"]) - 7.0
			race.life.t_ = race.life.train_t_at(float(c["y"]) - 2.0)
		elif spot == "bear":   # just short of the first bear
			for an in race.animals:
				if an["kind"] == "bear":
					at = float(an["s"]) - 3.0
					break
		else:
			at = spot.to_float()
		race.debug_place(at)
		cam.position = race.cam_target()
		await get_tree().create_timer(wait).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/at_%02d.png" % [out, k])
		k += 1
	if backup != "" and not Game.no_save:
		var f := FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE)
		f.store_string(backup)
		f.close()
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=powerups [PIZZA_OUT=dir] uses every power-up next to a rival in town and in a race, saving a
## screenshot of each and printing what happened, then lets the town run fast so the rivals grab and use them on
## their own. The player's save file is put back afterwards.
func _debug_powerups() -> void:
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else "user://shots"
	DirAccess.make_dir_recursive_absolute(out)
	var save := func(file: String) -> void:
		if DisplayServer.get_name() == "headless":   # (nothing's drawn: just the printout)
			return
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s" % [out, file])
	Trainer._autostart_clock = 0.0   # leave a real trainer alone
	_start_game()
	Input.action_press("pedal")
	await get_tree().create_timer(1.5).timeout
	Input.action_press("lane_left")   # slide across the lane
	await get_tree().create_timer(0.5).timeout
	Input.action_release("lane_left")
	print("TOWN lane: p_lat=%.2f" % city.p_lat)
	for kind in PowerUps.TOWN:
		var r: Dictionary = city.rival_state[0]
		r["pos"] = city.p_pos + city.p_fwd * 1.0
		r["path"] = []
		r["state"] = "idle"
		r["idle"] = 99.0
		r["stun"] = 0.0
		if kind == "portal" and city.orders.is_empty():
			city._post_order()
		if kind == "wrench":
			Game.hp[Game.equipped] = 10.0
		if kind == "mitt":   # the rival's out delivering a pizza for you to snatch
			city.carry = {}
			if city.orders.is_empty():
				city._post_order()
			var o: Dictionary = city.orders[0]
			o["state"] = "rival"
			o["rival"] = 0
			r["order"] = o["id"]
			r["state"] = "to_dest"
			r["path"] = [city.p_pos + city.p_fwd * 1.0]
		city.pu = kind
		city._use_powerup(-1)
		if kind == "mitt":
			print("TOWN mitt: carry=%s rival_state=%s" % [not city.carry.is_empty(), r["state"]])
		await get_tree().create_timer(0.7).timeout
		cam.position = city.cam_target()
		print("TOWN %s: active=%s used=%s rival_stun=%.1f hp=%d socks=%.1f bread=%.1f mascots=%d carry=%s" % [kind, city.active, city.pu == "",
			r["stun"], int(Game.bike_hp()), city.socks_t, city.bread_t, city.mascots.size(), not city.carry.is_empty()])
		await save.call("pu_town_%s.png" % kind)
		city.socks_t = 0.0
		city.bread_t = 0.0
		city.p_down = 0.0
	# breadsticks run-over: ride into a rival while huge
	var rv: Dictionary = city.rival_state[0]
	rv["stun"] = 0.0
	city.bread_t = PowerUps.BREAD_TIME
	rv["pos"] = city.p_pos
	await get_tree().process_frame
	print("TOWN squash: rival_stun=%.1f" % rv["stun"])
	city.bread_t = 0.0
	# a giver hands over what they're holding up and holds up a different one
	var gv: Dictionary = city.peds.filter(func(q): return q["giver"])[0]
	gv["state"] = "ready"
	gv["pos"] = city.p_pos + city.p_fwd * 0.5
	city.pu = ""
	city.p_down = 0.0
	var held: String = gv["pu"]
	await get_tree().process_frame
	await get_tree().process_frame
	print("TOWN giver: held %s, you got %s, now holds %s (%s)" % [held, city.pu, gv["pu"], gv["state"]])
	await get_tree().create_timer(2.0).timeout
	print("TOWN giver after: %s holding %s" % [gv["state"], gv["pu"]])
	gv["pos"] = city.p_pos + city.p_fwd * 2.5 + Vector2(-city.p_fwd.y, city.p_fwd.x) * 1.2
	city.pu = "socks"
	await save.call("pu_town_giver.png")
	city.pu = ""
	# let the rivals loose: they should grab and use power-ups themselves
	var grabbed := 0
	var seen := {}
	Engine.time_scale = 10.0
	for i in 600:
		await get_tree().create_timer(0.1).timeout
		for k in city.rival_state.size():
			var kind: String = city.rival_state[k]["pu"]
			if kind != "" and not seen.get(k, false):
				grabbed += 1
			seen[k] = kind != ""
	Engine.time_scale = 1.0
	print("TOWN rivals: grabbed=%d player_down=%.1f" % [grabbed, city.p_down])
	# race
	Game.money = maxi(Game.money, 1000)
	_start_race(0)
	Input.action_press("pedal")
	race.debug_place(float(race.givers[1]["s"]) + 3.0)
	race.riders[0]["s"] = float(race.givers[1]["s"]) - 1.0
	race.riders[0]["gv"] = 1
	await get_tree().create_timer(0.5).timeout
	print("RACE giver: player has %s" % race.riders[0]["pu"])
	cam.position = race.cam_target()
	await save.call("pu_race_giver.png")
	for kind in PowerUps.RACE:
		var me: Dictionary = race.riders[0]
		var r: Dictionary = race.riders[1]
		r["s"] = float(me["s"]) + 2.5
		r["lat"] = me["lat"]
		r["down"] = 0.0
		me["down"] = 0.0
		me["pu"] = kind
		if kind == "mitt":
			r["pu"] = "socks"
		race._use_powerup(0)
		if kind == "mitt":
			print("RACE mitt: you have %s, rival has '%s'" % [me["pu"], r["pu"]])
		await get_tree().create_timer(0.7).timeout
		cam.position = race.cam_target()
		var downs: int = race.riders.filter(func(o): return float(o["down"]) > 0.0).size()
		print("RACE %s: used=%s riders_down=%d socks=%.1f bread=%.1f roller=%.1f draft=%d%%" % [kind, me["pu"] == "", downs,
			me["socks"], me["bread"], me["roller"], roundi(float(me["draft"]) * 100.0)])
		await save.call("pu_race_%s.png" % kind)
	if backup != "" and not Game.no_save:   # saving off: nothing was written, and the file may now be newer than our copy
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(backup)
	get_tree().quit()


## Dev helper: PIZZA_DEBUG=readme saves the README screenshots (title screen, then out on a delivery with the
## pizza on the bike) to PIZZA_OUT (default docs/). The player's save file is put back afterwards.
func _debug_readme() -> void:
	var out := OS.get_environment("PIZZA_OUT") if OS.has_environment("PIZZA_OUT") else ProjectSettings.globalize_path("res://docs")
	DirAccess.make_dir_recursive_absolute(out)
	var backup := FileAccess.get_file_as_string(Game.SAVE_PATH)
	var save := func(file: String) -> void:
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("%s/%s" % [out, file])
	Game.money = maxi(Game.money, 420)   # (whatever's in your save, the pictures show a rider with some cash)
	await get_tree().create_timer(2.0).timeout
	await save.call("title.png")
	_start_game()
	Input.action_press("pedal")
	while city.orders.is_empty():
		await get_tree().process_frame
	city.place_on(city.shops[city.orders[0]["shop"]])
	while city.carry.is_empty():
		await get_tree().process_frame
	await get_tree().create_timer(5.0).timeout   # ride off with the box steaming on the bike, toasts faded
	await save.call("delivery.png")
	if backup != "" and not Game.no_save:   # saving off: nothing was written, and the file may now be newer than our copy
		FileAccess.open(Game.SAVE_PATH, FileAccess.WRITE).store_string(backup)
	get_tree().quit()


## Dev helper: graph checks for the road network (junction count, dead ends, unreachable roads).
func _debug_roads() -> void:
	var dead := 0
	for ri in city.roads.size():
		var r: Dictionary = city.roads[ri]
		if r["closed"]:
			continue
		for end_s in [0.0, float(r["len"])]:
			var found := false
			for e in city.road_js[ri]:
				if absf(float(e[0]) - end_s) < 1.6:
					found = true
			if not found:
				dead += 1
				print("DEAD END: ", r["name"], " at s=", end_s)
	# every road reachable from the plaza loop through junctions?
	var seen := {0: true}
	var stack := [0]
	while not stack.is_empty():
		var ri: int = stack.pop_back()
		for e in city.road_js[ri]:
			for l in city.junctions[e[1]]["links"]:
				if not seen.has(l[0]):
					seen[l[0]] = true
					stack.append(l[0])
	# grass gaps: walk between the road points that meet at each junction and check the asphalt covers the way
	var gaps := 0
	for ji in city.junctions.size():
		var links: Array = city.junctions[ji]["links"]
		for a in links:
			for b in links:
				var pa: Vector2 = city._road_at(city.roads[a[0]], a[1])[0]
				var pb: Vector2 = city._road_at(city.roads[b[0]], b[1])[0]
				for k in 9:
					var q := pa.lerp(pb, k / 8.0)
					if city.road_dist(q) > city.ROAD_HW * 0.9:
						gaps += 1
						print("GAP at junction ", ji, " ", city.roads[a[0]]["name"], " / ", city.roads[b[0]]["name"], " ", q, " d=", pa.distance_to(pb))
						break
	# holes in the drawn asphalt: points on the road that no ribbon polygon covers on screen
	Iso.terrain_on = true
	var bad_poly := 0
	for seg in city.road_draw:
		if Geometry2D.triangulate_polygon(seg[2]).is_empty():
			bad_poly += 1
	var holes := 0
	for r in city.roads:
		var s := 0.0
		while s < float(r["len"]):
			var at: Array = city._road_at(r, s)
			var nrm := Vector2(-at[1].y, at[1].x)
			for off in [-0.9, -0.5, 0.0, 0.5, 0.9]:
				var q: Vector2 = at[0] + nrm * off
				var sq := Iso.to_screen(q)
				var covered := false
				for seg in city.road_draw:
					if seg[0].distance_to(sq) < 90.0 and Geometry2D.is_point_in_polygon(sq, seg[2]):
						covered = true
						break
				if not covered:
					holes += 1
					print("HOLE on ", r["name"], " s=", snappedf(s, 0.1), " off=", off, " at ", q)
			s += 0.25
	Iso.terrain_on = false
	# roads that touch or cross away from a junction
	var cross := 0
	for ia in city.roads.size():
		for ib in range(ia + 1, city.roads.size()):
			var pa: PackedVector2Array = city.roads[ia]["pts"]
			var pb: PackedVector2Array = city.roads[ib]["pts"]
			for i in range(0, pa.size(), 2):
				for k in range(0, pb.size(), 2):
					if pa[i].distance_to(pb[k]) < 2.4:
						var near_j := false
						for j in city.junctions:
							if j["pos"].distance_to(pa[i]) < 5.0:
								near_j = true
						if not near_j:
							cross += 1
							print("CLOSE ", city.roads[ia]["name"], " / ", city.roads[ib]["name"], " at ", pa[i], " d=", pa[i].distance_to(pb[k]))
	print("gaps=", gaps, " bad_polys=", bad_poly, " holes=", holes, " close=", cross)
	print("roads=", city.roads.size(), " junctions=", city.junctions.size(), " dead_ends=", dead, " reachable=", seen.size(),
		" buildings=", city.buildings.size(), " shops=", city.shops.size(), " spots=", city.spots.size(), " trees=", city.trees.size(), " cars=", city.cars.size())
	get_tree().quit()


## Dev helper: tap a direction once (press + release) before a junction and check it's used.
func _debug_latch() -> void:
	_start_game()
	Input.action_press("pedal")
	Engine.time_scale = 3.0
	var tests := 0
	var ok := 0
	var tapped := false
	var want := ""
	var road_before := -1
	for i in 6000:
		await get_tree().process_frame
		if not tapped and city.pending.is_empty():
			var nj: Array = city._next_junction()
			if nj[0] >= 0 and nj[1] > 12.0:
				var lab: Dictionary = city._label_options(city._options(nj[0], city.rr, city.rdir))
				if lab.size() > 1:
					want = "left" if lab.has("left") else "right"
					var act := "steer_left" if want == "left" else "steer_right"
					Input.action_press(act)
					await get_tree().process_frame
					Input.action_release(act)
					tapped = true
					road_before = city.rr
		elif tapped and not city.pending.is_empty() and city.pending["dist"] < 0.6:
			tests += 1
			if city.pending["choice"] == want:
				ok += 1
			print("junction ", city.pending["j"], ": tapped ", want, " early, panel choice=", city.pending["choice"])
			tapped = false
			for k in 30:
				await get_tree().process_frame
		if tests >= 6:
			break
	print("latched ", ok, "/", tests)
	get_tree().quit()
