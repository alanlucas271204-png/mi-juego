extends Control
## Selector de equipos estilo FIFA. Paso 1: equipos. Paso 2: ajustes del partido y tacticas.

const UI := preload("res://scripts/ui/fifa_ui.gd")
const BG_DIR := "res://assets/textures/ui_and_bg/BACKGROUNDS/"
const STADIUM_LABELS := {
	"GRDM_C": "National Stadium", "GRDM_D": "Euro Arena", "GRDM_E": "South Dome",
	"GRDM_F": "Olympic Park", "GRDM_FN": "Night Cup Arena", "GRDM_G": "Classic Ground",
	"GRDM_H": "World Bowl", "GRDM_I": "Training Pitch", "GRDM_J": "Grand Finale",
}

# Continentes segun los team_id de la base de datos actual
const REGIONS := [
	{"name": "EUROPA", "from": 0, "to": 21},
	{"name": "ÁFRICA", "from": 22, "to": 26},
	{"name": "SUDAMÉRICA", "from": 30, "to": 34},
	{"name": "CENTRO Y NORTEAMÉRICA", "from": 27, "to": 29},
	{"name": "ASIA Y OCEANÍA", "from": 35, "to": 39},
	{"name": "ALL STARS", "from": 40, "to": 42},
]

var _cards: Array[Dictionary] = [{}, {}]
var _teams_page: Control
var _setup_page: Control
var _side_page: Control
var _kit_page: Control
var _kit_btn: Button
var _kit_views: Array[Dictionary] = []
var _pad1: PadIcon
var _pad2: PadIcon
var _choice: int = -1  # -1 = local, 0 = CPU vs CPU, 1 = visitante
var _p2_joined: bool = false
var _p1_tag: Label
var _p2_tag: Label
var _tac_title: Label
var _tactic_opt: OptionButton
var _trap_chk: CheckButton
var _title: Label
var _next_btn: Button
var _kickoff_btn: Button
var _form_opt: OptionButton
var _pitch: FormationMiniPitch
var _xi_labels: Array[Label] = []

func _ready() -> void:
	UI.add_background(self, BG_DIR + "we3_bg_stadium_night.png")
	var margin := MarginContainer.new()
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 48)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	add_child(UI.full_rect(margin))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	margin.add_child(root)
	_title = UI.label("", 34, UI.TEXT, 1.2, 0.2)
	root.add_child(_title)

	_teams_page = _build_teams_page()
	root.add_child(_teams_page)
	_setup_page = _build_setup_page()
	root.add_child(_setup_page)

	SoundFX.play_music("08SELECT")
	_kit_page = _build_kit_page()
	root.add_child(_kit_page)
	_kit_page.visible = false
	_side_page = _build_side_page()
	root.add_child(_side_page)
	_choice = 0 if GameData.is_ai_vs_ai else (1 if GameData.human_side == 1 else -1)
	_p2_joined = GameData.is_two_player
	_refresh()
	if GameData.game_mode == "option":
		_show_page(true)
	elif _has_side_screen():
		_show_sides()
	else:
		_set_side(-1)
		_show_page(false)

func _input(event: InputEvent) -> void:
	if event.is_echo() or not event.is_pressed():
		return
	if _side_page.visible:
		_side_input(event)
		return
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _setup_page.visible:
			_show_kits()
		elif _kit_page.visible:
			_show_page(false)
		elif _has_side_screen():
			_show_sides()
		else:
			_back_to_menu()
		return
	if not _teams_page.visible:
		return
	var side := -1
	if event is InputEventKey:
		match (event as InputEventKey).keycode:
			KEY_Q: side = 0
			KEY_E: side = 1
	elif event is InputEventJoypadButton:
		match (event as InputEventJoypadButton).button_index:
			JOY_BUTTON_LEFT_SHOULDER: side = 0
			JOY_BUTTON_RIGHT_SHOULDER: side = 1
	if side >= 0:
		get_viewport().set_input_as_handled()
		(_cards[side]["team_row"] as Control).grab_focus()

# ---------- Paso 0: elegir lado ----------

func _has_side_screen() -> bool:
	# En copas el jugador siempre es local (asi avanza el torneo)
	return not GameData.game_mode in ["cup", "world_cup", "option"]

func _build_side_page() -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(row)
	row.add_child(_side_text("LOCAL", -PI / 2))
	var lanes := VBoxContainer.new()
	lanes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lanes.alignment = BoxContainer.ALIGNMENT_CENTER
	lanes.add_theme_constant_override("separation", 60)
	row.add_child(lanes)
	row.add_child(_side_text("VISITA", PI / 2))

	for player in [1, 2]:
		var lane := Control.new()
		lane.custom_minimum_size = Vector2(0, 130)
		lanes.add_child(lane)
		var pad := PadIcon.new()
		pad.size = Vector2(240, 130)
		lane.add_child(pad)
		var tag := _centered("", 18)
		tag.position = Vector2(0, 100)
		tag.size = Vector2(240, 26)
		pad.add_child(tag)
		lane.resized.connect(_place_pads)
		if player == 1:
			_pad1 = pad
			_p1_tag = tag
		else:
			_pad2 = pad
			_p2_tag = tag
			pad.gui_input.connect(func(e: InputEvent):
				if e is InputEventMouseButton and e.pressed:
					_set_p2(not _p2_joined))
	_pad1.gui_input.connect(func(e: InputEvent):
		if e is InputEventMouseButton and e.pressed:
			var x: float = (e as InputEventMouseButton).position.x
			_set_side(_choice + (-1 if x < 120.0 else 1)))

	var hint := _centered("← → elegir lado   ·   Jugador 2: segundo mando o teclado numérico 6 (entrar) / 4 (salir)   ·   ENTER confirmar   ·   ESC volver", 14, UI.MUTED, 0.4)
	page.add_child(hint)
	return page

func _side_input(event: InputEvent) -> void:
	if not event is InputEventMouse:
		get_viewport().set_input_as_handled()
	var pad2 := event is InputEventJoypadButton and event.device == 1
	if pad2 or (event is InputEventKey and (event as InputEventKey).keycode in [KEY_KP_4, KEY_KP_6]) or (event is InputEventJoypadMotion and event.device == 1):
		if event.is_action_pressed("p2_move_right") or (pad2 and (event as InputEventJoypadButton).button_index in [JOY_BUTTON_DPAD_RIGHT, JOY_BUTTON_A]):
			_set_p2(true)
		elif event.is_action_pressed("p2_move_left") or (pad2 and (event as InputEventJoypadButton).button_index in [JOY_BUTTON_DPAD_LEFT, JOY_BUTTON_B]):
			_set_p2(false)
		return
	if event.is_action_pressed("ui_cancel"):
		_back_to_menu()
	elif event.is_action_pressed("ui_left"):
		_set_side(_choice - 1)
	elif event.is_action_pressed("ui_right"):
		_set_side(_choice + 1)
	elif event.is_action_pressed("ui_accept"):
		SoundFX.play_sfx("whistle")
		_show_page(false)

func _set_side(choice: int) -> void:
	_choice = clampi(choice, -1, 1)
	if _choice != -1:
		_p2_joined = false  # con 2 jugadores, el 1 siempre es local
	_apply_sides()
	SoundFX.play_sfx("kick")

func _set_p2(joined: bool) -> void:
	_p2_joined = joined
	if joined:
		_choice = -1
	_apply_sides()
	SoundFX.play_sfx("kick")

func _apply_sides() -> void:
	GameData.is_ai_vs_ai = _choice == 0
	GameData.is_two_player = _p2_joined
	GameData.human_side = 1 if _choice == 1 else 0
	_p1_tag.text = "CPU vs CPU" if _choice == 0 else "JUGADOR 1"
	_p2_tag.text = "JUGADOR 2" if _p2_joined else "CPU"
	_pad1.color = Color("8a91a8") if _choice == 0 else UI.ACCENT
	_pad2.color = UI.CYAN if _p2_joined else Color("565d75")
	_pad1.queue_redraw()
	_pad2.queue_redraw()
	_place_pads()
	for side in range(2):
		var who := "CPU"
		if _p2_joined:
			who = "JUGADOR %d" % (side + 1)
		elif _choice != 0 and side == GameData.human_side:
			who = "TÚ"
		(_cards[side]["who"] as Label).text = who

## Mueve cada mando a la izquierda (local), al centro o a la derecha (visita).
func _place_pads() -> void:
	if _pad1 == null or _pad2 == null:
		return
	for pair in [[_pad1, _choice], [_pad2, 1 if _p2_joined else 0]]:
		var pad: Control = pair[0]
		var lane := pad.get_parent() as Control
		pad.position.x = (lane.size.x - pad.size.x) * (0.5 + 0.38 * pair[1])

func _show_sides() -> void:
	_side_page.visible = true
	_kit_page.visible = false
	_teams_page.visible = false
	_setup_page.visible = false
	_title.text = "ELIGE TU LADO"
	get_viewport().gui_release_focus()
	_apply_sides()

# ---------- Paso 1: equipos ----------

func _build_teams_page() -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)

	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 28)
	page.add_child(row)
	row.add_child(_side_text("LOCAL", -PI / 2))
	row.add_child(_build_card(0))
	var vs := UI.label("VS", 54, UI.ACCENT, 1.4, 0.25)
	vs.custom_minimum_size = Vector2(150, 0)
	vs.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(vs)
	row.add_child(_build_card(1))
	row.add_child(_side_text("VISITA", PI / 2))

	var hint_text := "↑ ↓ elegir fila   ·   ← → cambiar   ·   Q / E (LB / RB) local o visita   ·   ENTER elegir equipo   ·   ESC volver"
	if GameData.game_mode in ["cup", "world_cup"]:
		hint_text = "En torneo el rival se sortea al empezar   ·   ← → cambiar   ·   ESC volver"
	var hint := UI.label(hint_text, 14, UI.MUTED)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	page.add_child(hint)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 14)
	page.add_child(btns)
	var back := UI.button("VOLVER", 20)
	back.custom_minimum_size = Vector2(180, 50)
	back.pressed.connect(func():
		if _has_side_screen():
			_show_sides()
		else:
			_back_to_menu())
	btns.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(spacer)
	_next_btn = UI.button("CONTINUAR  ›", 22, true)
	_next_btn.custom_minimum_size = Vector2(260, 50)
	_next_btn.pressed.connect(_show_kits)
	btns.add_child(_next_btn)
	return page

func _side_text(text: String, angle: float) -> Control:
	var holder := Control.new()
	holder.custom_minimum_size = Vector2(80, 0)
	var l := UI.label(text, 62, Color(1, 1, 1, 0.55), 1.4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.size = Vector2(380, 80)
	l.pivot_offset = l.size * 0.5
	l.rotation = angle
	holder.add_child(l)
	holder.resized.connect(func(): l.position = (holder.size - l.size) * 0.5)
	return holder

## Fila enfocable con flechas: izquierda/derecha cambia el valor, ENTER o clic la confirma.
func _selector_row(height: float, on_step: Callable) -> Dictionary:
	var row := Button.new()
	row.custom_minimum_size = Vector2(0, height)
	var normal := UI.box(UI.PANEL, Color(1, 1, 1, 0.08), 1, 12, 0)
	var active := UI.box(UI.PANEL_LIGHT, UI.CYAN, 3, 12, 0)
	row.add_theme_stylebox_override("normal", normal)
	row.add_theme_stylebox_override("hover", normal)
	row.add_theme_stylebox_override("pressed", active)
	row.add_theme_stylebox_override("focus", active)
	row.gui_input.connect(func(event: InputEvent):
		for dir in [-1, 1]:
			if event.is_action_pressed("ui_left" if dir < 0 else "ui_right", true):
				row.accept_event()
				on_step.call(dir)
	)
	for dir in [-1, 1]:
		var arrow := Button.new()
		arrow.text = "◀" if dir < 0 else "▶"
		arrow.flat = true
		arrow.focus_mode = Control.FOCUS_NONE
		arrow.add_theme_font_size_override("font_size", 20)
		row.add_child(arrow)
		arrow.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE if dir < 0 else Control.PRESET_RIGHT_WIDE)
		if dir < 0:
			arrow.offset_right = 56
		else:
			arrow.offset_left = -56
		arrow.pressed.connect(func():
			row.grab_focus()
			on_step.call(dir)
		)
	var body := VBoxContainer.new()
	body.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_theme_constant_override("separation", 8)
	body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(body)
	body.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return {"row": row, "body": body}

func _centered(text: String, size: int, color: Color = UI.TEXT, bold: float = 0.8) -> Label:
	var l := UI.label(text, size, color, bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _build_card(side: int) -> Control:
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(380, 0)
	v.add_theme_constant_override("separation", 8)

	var region := _selector_row(62, func(dir): _cycle_region(side, dir))
	v.add_child(region["row"])
	var region_name := _centered("", 20)
	region["body"].add_child(region_name)

	var team := _selector_row(0, func(dir): _cycle(side, dir))
	(team["row"] as Button).size_flags_vertical = Control.SIZE_EXPAND_FILL
	(team["row"] as Button).pressed.connect(func(): _confirm(side))
	(region["row"] as Button).pressed.connect(func(): (team["row"] as Control).grab_focus())
	v.add_child(team["row"])
	var body: VBoxContainer = team["body"]
	var who := _centered("", 15, UI.CYAN, 1.0)
	body.add_child(who)
	var team_name := _centered("", 26, UI.TEXT, 1.0)
	body.add_child(team_name)
	var flag := UI.picture(null, Vector2(220, 138))
	body.add_child(flag)
	var stars := HalfStars.new()
	stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	body.add_child(stars)

	var stats := HBoxContainer.new()
	stats.alignment = BoxContainer.ALIGNMENT_CENTER
	stats.add_theme_constant_override("separation", 34)
	stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body.add_child(stats)
	var nums: Array[Label] = []
	for stat_name in ["ATQ", "MED", "DEF"]:
		var col := VBoxContainer.new()
		col.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(_centered(stat_name, 14, UI.MUTED))
		var num := _centered("", 30)
		col.add_child(num)
		stats.add_child(col)
		nums.append(num)
	var ready := _centered("✔ ELEGIDO", 18, UI.ACCENT, 1.0)
	ready.modulate.a = 0.0
	body.add_child(ready)

	_cards[side] = {"region": region_name, "team_row": team["row"], "name": team_name, "flag": flag, "stars": stars, "nums": nums, "ready": ready, "who": who}
	return v

# ---------- Uniformes: capitan en 3D ----------

func _build_kit_page() -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 10)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 12)
	page.add_child(row)
	row.add_child(_side_text("LOCAL", -PI / 2))

	var views: Array[Dictionary] = []
	for side in range(2):
		var col := VBoxContainer.new()
		col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var holder := SubViewportContainer.new()
		holder.stretch = true
		holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
		col.add_child(holder)
		var vp := SubViewport.new()
		vp.own_world_3d = true
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		holder.add_child(vp)
		var cam := Camera3D.new()
		cam.fov = 30.0
		cam.position = Vector3(0.0, 1.0, 4.4)
		vp.add_child(cam)
		var captain := _centered("", 20, UI.TEXT, 1.0)
		col.add_child(captain)
		views.append({"col": col, "vp": vp, "captain": captain, "player": null})

	var kits := HBoxContainer.new()
	kits.add_theme_constant_override("separation", 24)
	for side in range(2):
		var box := VBoxContainer.new()
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.custom_minimum_size = Vector2(200, 0)
		var head := _centered("", 17, UI.MUTED, 1.0)
		box.add_child(head)
		var shirt := UI.Shirt.new()
		box.add_child(shirt)
		var team := _centered("", 20, UI.TEXT, 1.0)
		box.add_child(team)
		kits.add_child(box)
		views[side]["head"] = head
		views[side]["shirt"] = shirt
		views[side]["team"] = team
	row.add_child(views[0]["col"])
	row.add_child(kits)
	row.add_child(views[1]["col"])
	row.add_child(_side_text("VISITA", PI / 2))
	_kit_views = views

	var btns := HBoxContainer.new()
	page.add_child(btns)
	var back := UI.button("‹  EQUIPOS", 20)
	back.custom_minimum_size = Vector2(180, 50)
	back.pressed.connect(func(): _show_page(false))
	btns.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(spacer)
	_kit_btn = UI.button("CONTINUAR  ›", 22, true)
	_kit_btn.custom_minimum_size = Vector2(260, 50)
	_kit_btn.pressed.connect(func(): _show_page(true))
	btns.add_child(_kit_btn)
	return page

func _show_kits() -> void:
	_side_page.visible = false
	_teams_page.visible = false
	_setup_page.visible = false
	_kit_page.visible = true
	_title.text = "UNIFORMES"
	_clear_captains()
	for side in range(2):
		var view: Dictionary = _kit_views[side]
		var tid := GameData.home_team_id if side == 0 else GameData.away_team_id
		# En copas el rival se sortea al empezar
		var unknown := side == 1 and GameData.game_mode in ["cup", "world_cup"]
		var shirt: Control = view["shirt"]
		shirt.main_color = Color("565d75") if unknown else GameData.get_team_primary_color(tid)
		shirt.trim_color = Color("333950") if unknown else GameData.get_team_secondary_color(tid)
		shirt.queue_redraw()
		(view["head"] as Label).text = "UNIFORME " + ("LOCAL" if side == 0 else "VISITA")
		(view["team"] as Label).text = "Por sortear" if unknown else str(GameData.get_team(tid).get("team_name", ""))
		(view["captain"] as Label).text = ""
		if not unknown:
			_spawn_captain(side, tid)
	_kit_btn.grab_focus.call_deferred()

## La base de datos no marca capitan: se usa el titular de campo con mejor media.
func _captain_index(tid: int) -> int:
	var players: Array = GameData.get_team(tid).get("players", [])
	var best := 0
	var best_ovr := -1
	for i in range(mini(11, players.size())):
		if str(players[i].get("pos_group", "")) != "GK" and _player_ovr(players[i]) > best_ovr:
			best_ovr = _player_ovr(players[i])
			best = i
	return best

## Usa el mismo modelo, texturas y animacion que el jugador tiene en el partido.
func _spawn_captain(side: int, tid: int) -> void:
	var idx := _captain_index(tid)
	var record := GameData.get_player_record(tid, idx)
	var player := Player.new()
	var nobody: Array[Player] = []
	player.setup(side, tid, idx, str(record.get("name", "")), Player.Role.MF, Vector3.ZERO, null, nobody)
	player.apply_profile(record, idx)
	player.rotation.y = PI + (0.25 if side == 0 else -0.25)
	(_kit_views[side]["vp"] as SubViewport).add_child(player)
	player.set_physics_process(false)
	_kit_views[side]["player"] = player
	(_kit_views[side]["captain"] as Label).text = "%d  %s" % [player.shirt_number, player.player_name]

func _clear_captains() -> void:
	for view in _kit_views:
		if view["player"] != null:
			(view["player"] as Node).queue_free()
			view["player"] = null

# ---------- Paso 2: ajustes ----------

func _build_setup_page() -> Control:
	var page := VBoxContainer.new()
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	var row := HBoxContainer.new()
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 16)
	page.add_child(row)

	var match_col := _panel(row, "PARTIDO")
	var halves := [60.0, 120.0, 180.0]
	_option(match_col, "Duración por tiempo", ["1 minuto", "2 minutos", "3 minutos"], maxi(0, halves.find(GameData.half_duration_seconds)), func(i): GameData.half_duration_seconds = halves[i])
	_option(match_col, "Dificultad", ["Fácil", "Normal", "Difícil"], GameData.ai_difficulty, func(i): GameData.ai_difficulty = i)
	var stadiums: Array = []
	for s in GameData.STADIUM_NAMES:
		stadiums.append(STADIUM_LABELS.get(s, s))
	_option(match_col, "Estadio", stadiums, GameData.STADIUM_NAMES.find(GameData.selected_stadium), func(i): GameData.selected_stadium = GameData.STADIUM_NAMES[i])
	_option(match_col, "Horario", ["Día", "Noche"], int(GameData.stadium_is_night), func(i): GameData.stadium_is_night = (i == 1))
	_option(match_col, "Clima", ["Despejado", "Lluvia"], int(GameData.stadium_is_rain), func(i): GameData.stadium_is_rain = (i == 1))

	var tac_col := _panel(row, "TÁCTICAS")
	_tac_title = tac_col.get_child(0) as Label
	_form_opt = _option(tac_col, "Formación", GameData.FORMATIONS, 0, func(i):
		if GameData.human_side == 1:
			GameData.away_formation = GameData.FORMATIONS[i]
			GameData.away_formation_manual = true
		else:
			GameData.home_formation = GameData.FORMATIONS[i]
			GameData.home_formation_manual = true
		_refresh())
	_pitch = FormationMiniPitch.new()
	_pitch.custom_minimum_size = Vector2(0, 150)
	tac_col.add_child(_pitch)
	_tactic_opt = _option(tac_col, "Mentalidad", ["Defensiva", "Normal", "Ofensiva"], 1, func(i):
		if GameData.human_side == 1:
			GameData.away_tactic_level = i
		else:
			GameData.home_tactic_level = i)
	var trap := CheckButton.new()
	_trap_chk = trap
	trap.text = "Trampa del fuera de juego"
	trap.toggled.connect(func(on):
		if GameData.human_side == 1:
			GameData.away_offside_trap = on
		else:
			GameData.home_offside_trap = on)
	tac_col.add_child(trap)
	var forms := ["Muy mala", "Mala", "Normal", "Buena", "Óptima"]
	_option(tac_col, "Estado local", forms, GameData.team_condition[0], func(i): GameData.team_condition[0] = i)
	_option(tac_col, "Estado visitante", forms, GameData.team_condition[1], func(i): GameData.team_condition[1] = i)

	var xi_col := _panel(row, "ALINEACIONES")
	var xi_row := HBoxContainer.new()
	xi_row.add_theme_constant_override("separation", 20)
	xi_col.add_child(xi_row)
	for side in range(2):
		var l := UI.label("", 14, UI.TEXT, 0.2)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.clip_text = true
		xi_row.add_child(l)
		_xi_labels.append(l)

	var btns := HBoxContainer.new()
	page.add_child(btns)
	var back := UI.button("‹  UNIFORMES", 20)
	back.custom_minimum_size = Vector2(180, 50)
	back.pressed.connect(_show_kits)
	btns.add_child(back)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btns.add_child(spacer)
	_kickoff_btn = UI.button("¡SAQUE INICIAL!", 24, true)
	_kickoff_btn.custom_minimum_size = Vector2(300, 50)
	_kickoff_btn.pressed.connect(_kickoff)
	btns.add_child(_kickoff_btn)
	return page

func _panel(parent: Control, heading: String) -> VBoxContainer:
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UI.box(UI.PANEL, Color(1, 1, 1, 0.08), 1, 14, 16))
	parent.add_child(card)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	card.add_child(v)
	v.add_child(UI.label(heading, 18, UI.ACCENT, 1.0, 0.2))
	return v

func _option(parent: Control, text: String, items: Array, selected: int, on_change: Callable) -> OptionButton:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var l := UI.label(text, 15, UI.MUTED)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var opt := OptionButton.new()
	UI.style_button(opt, 15)
	opt.custom_minimum_size = Vector2(180, 36)
	for item in items:
		opt.add_item(str(item))
	opt.select(clampi(selected, 0, items.size() - 1))
	opt.item_selected.connect(on_change)
	row.add_child(opt)
	return opt

# ---------- Logica ----------

func _show_page(setup: bool) -> void:
	_side_page.visible = false
	_kit_page.visible = false
	_clear_captains()
	if setup:
		var away := GameData.human_side == 1
		_tac_title.text = "TÁCTICAS (%s)" % ("VISITA" if away else "LOCAL")
		_tactic_opt.select(GameData.away_tactic_level if away else GameData.home_tactic_level)
		_trap_chk.set_pressed_no_signal(GameData.away_offside_trap if away else GameData.home_offside_trap)
		_refresh()
	_teams_page.visible = not setup
	_setup_page.visible = setup
	var mode_names := {"world_cup": "COPA DEL MUNDO", "cup": "COPA", "league": "LIGA", "option": "AJUSTES", "exhibition": "PARTIDO RÁPIDO"}
	_title.text = "%s  /  %s" % [mode_names.get(GameData.game_mode, "PARTIDO"), "PREPARACIÓN" if setup else "SELECCIÓN DE EQUIPOS"]
	var target: Control = _kickoff_btn if setup else _cards[GameData.human_side]["team_row"]
	target.grab_focus.call_deferred()

func _region_of(tid: int) -> int:
	for i in range(REGIONS.size()):
		if tid >= REGIONS[i]["from"] and tid <= REGIONS[i]["to"]:
			return i
	return 0

func _region_teams(region: int) -> Array[int]:
	var ids: Array[int] = []
	for t in GameData.teams:
		var tid := int(t.get("team_id", -1))
		if _region_of(tid) == region:
			ids.append(tid)
	return ids

## ENTER: marca el equipo y pasa al rival; con los dos elegidos, pasa a CONTINUAR.
func _confirm(side: int) -> void:
	(_cards[side]["ready"] as Label).modulate.a = 1.0
	SoundFX.play_sfx("whistle")
	var rival := 1 - side
	if (_cards[rival]["ready"] as Label).modulate.a < 1.0:
		(_cards[rival]["team_row"] as Control).grab_focus()
	else:
		_next_btn.grab_focus()

## Cambia de equipo dentro del continente actual, sin repetir el del rival.
func _cycle(side: int, dir: int) -> void:
	var current := GameData.home_team_id if side == 0 else GameData.away_team_id
	var other := GameData.away_team_id if side == 0 else GameData.home_team_id
	var ids := _region_teams(_region_of(current))
	var idx := ids.find(current)
	for i in range(ids.size()):
		idx = posmod(idx + dir, ids.size())
		if ids[idx] != other:
			_set_team(side, ids[idx])
			return

func _cycle_region(side: int, dir: int) -> void:
	var current := GameData.home_team_id if side == 0 else GameData.away_team_id
	var other := GameData.away_team_id if side == 0 else GameData.home_team_id
	var region := _region_of(current)
	for i in range(REGIONS.size()):
		region = posmod(region + dir, REGIONS.size())
		for tid in _region_teams(region):
			if tid != other:
				_set_team(side, tid)
				return

func _set_team(side: int, tid: int) -> void:
	var before := [GameData.home_team_id, GameData.away_team_id]
	if side == 0:
		if tid != GameData.home_team_id:
			GameData.home_formation_manual = false
		if tid == GameData.away_team_id:
			GameData.away_team_id = GameData.home_team_id
			GameData.away_formation_manual = false
		GameData.home_team_id = tid
	else:
		if tid != GameData.away_team_id:
			GameData.away_formation_manual = false
		if tid == GameData.home_team_id:
			GameData.home_team_id = GameData.away_team_id
			GameData.home_formation_manual = false
		GameData.away_team_id = tid
	var after := [GameData.home_team_id, GameData.away_team_id]
	for i in range(2):
		if before[i] != after[i]:
			(_cards[i]["ready"] as Label).modulate.a = 0.0
	SoundFX.play_sfx("kick")
	_refresh()

func _refresh() -> void:
	for side in range(2):
		var tid := GameData.home_team_id if side == 0 else GameData.away_team_id
		var card: Dictionary = _cards[side]
		var tname := str(GameData.get_team(tid).get("team_name", "Team"))
		(card["region"] as Label).text = REGIONS[_region_of(tid)]["name"]
		(card["name"] as Label).text = "Secret Team" if tname.begins_with("All Stars /") else tname
		(card["flag"] as TextureRect).texture = GameData.get_team_flag_texture(tid)
		var ratings := _ratings(tid)
		for i in range(3):
			(card["nums"][i] as Label).text = str(ratings[i])
		var stars: Control = card["stars"]
		stars.value = _stars_for(_team_rating(tid))
		stars.queue_redraw()
		_xi_labels[side].text = _starting_xi(tid)
	var formation := GameData.resolve_formation(GameData.human_side)
	_form_opt.select(maxi(0, GameData.FORMATIONS.find(formation)))
	_pitch.formation_name = formation
	_pitch.team_color = GameData.get_team_primary_color(GameData.away_team_id if GameData.human_side == 1 else GameData.home_team_id)
	_pitch.queue_redraw()

# Peso de cada estadistica en la media de un jugador, segun su posicion
const OVR_WEIGHTS := {
	"GK": {"defense": 5, "technique": 1, "speed": 1, "acceleration": 1, "kick_power": 1, "stamina": 1},
	"DF": {"defense": 4, "header_jump": 2, "speed": 2, "acceleration": 1, "stamina": 1, "technique": 1, "kick_power": 1},
	"MF": {"technique": 3, "curve_pass": 2, "stamina": 2, "offense": 2, "defense": 2, "speed": 1, "acceleration": 1},
	"FW": {"offense": 4, "speed": 2, "acceleration": 2, "kick_power": 2, "technique": 2, "header_jump": 1},
}

## Media (40-99) de un jugador a partir de sus estadisticas.
func _player_ovr(p: Dictionary) -> int:
	var weights: Dictionary = OVR_WEIGHTS.get(str(p.get("pos_group", "")), OVR_WEIGHTS["MF"])
	var stats: Dictionary = p.get("stats", {})
	var total := 0.0
	var weight_sum := 0.0
	for key in weights:
		total += float(stats.get(key, 5)) * weights[key]
		weight_sum += weights[key]
	return clampi(roundi(15.0 * total / weight_sum - 22.0), 40, 99)

## Media del equipo al estilo EA FC: 11 titulares + 7 suplentes, con bono para los que superan el promedio.
func _team_rating(tid: int) -> int:
	var players: Array = GameData.get_team(tid).get("players", [])
	var n := mini(18, players.size())
	if n == 0:
		return 0
	var total := 0.0
	var values: Array[int] = []
	for i in range(n):
		values.append(_player_ovr(players[i]))
		total += values[i]
	var average := total / n
	var bonus := 0.0
	for v in values:
		bonus += maxf(0.0, v - average)
	return floori((total + bonus) / n)

## Tabla de estrellas de EA FC.
func _stars_for(rating: int) -> float:
	for row in [[83, 5.0], [79, 4.5], [75, 4.0], [71, 3.5], [69, 3.0], [67, 2.5], [65, 2.0], [63, 1.5], [60, 1.0]]:
		if rating >= row[0]:
			return row[1]
	return 0.5

## [ataque, medio, defensa]: media de los titulares de cada linea (el portero cuenta en defensa).
func _ratings(tid: int) -> Array[int]:
	return [_line_rating(tid, ["FW"]), _line_rating(tid, ["MF"]), _line_rating(tid, ["GK", "DF"])]

func _line_rating(tid: int, groups: Array) -> int:
	var players: Array = GameData.get_team(tid).get("players", [])
	var total := 0.0
	var count := 0
	for i in range(mini(11, players.size())):
		if str(players[i].get("pos_group", "")) in groups:
			total += _player_ovr(players[i])
			count += 1
	return roundi(total / maxi(1, count))

func _starting_xi(tid: int) -> String:
	var players: Array = GameData.get_team(tid).get("players", [])
	var lines: PackedStringArray = [GameData.get_team_abbr(tid), ""]
	for i in range(mini(11, players.size())):
		var p: Dictionary = players[i]
		lines.append("%d  %s  %s" % [int(p.get("shirt_number", i + 1)), str(p.get("pos_group", "")), str(p.get("name", ""))])
	return "\n".join(lines)

func _back_to_menu() -> void:
	Engine.set_meta("skip_title", true)
	get_tree().change_scene_to_file("res://scenes/main_menu.tscn")

func _kickoff() -> void:
	GameData.return_scene = "res://scenes/main_menu.tscn"
	GameData.preview_speed = 1.0
	if GameData.game_mode in ["cup", "world_cup"] and not GameData.cup_active:
		GameData.start_cup_tournament(GameData.home_team_id)
	get_tree().change_scene_to_file("res://scenes/match.tscn")


## Mando dibujado (generico).
class PadIcon extends Control:
	var color: Color = Color.WHITE

	func _draw() -> void:
		var c := Vector2(size.x * 0.5, 46)
		for dx in [-44, 44]:
			draw_circle(c + Vector2(dx, 0), 34, color)
			draw_circle(c + Vector2(dx * 1.25, 24), 20, color)
		draw_rect(Rect2(c + Vector2(-44, -34), Vector2(88, 56)), color)
		var dark := Color("070b1c")
		draw_rect(Rect2(c + Vector2(-58, -5), Vector2(28, 9)), dark)
		draw_rect(Rect2(c + Vector2(-48.5, -14.5), Vector2(9, 28)), dark)
		for off in [Vector2(44, -13), Vector2(44, 13), Vector2(31, 0), Vector2(57, 0)]:
			draw_circle(c + off, 5.5, dark)
		var arrow := Color(1, 1, 1, 0.7)
		draw_colored_polygon(PackedVector2Array([Vector2(4, 46), Vector2(20, 34), Vector2(20, 58)]), arrow)
		draw_colored_polygon(PackedVector2Array([Vector2(size.x - 4, 46), Vector2(size.x - 20, 34), Vector2(size.x - 20, 58)]), arrow)


class HalfStars extends Control:
	var value: float = 3.0

	func _init() -> void:
		custom_minimum_size = Vector2(150, 28)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		for i in range(5):
			var c := Vector2(15 + i * 30, 14)
			var pts := PackedVector2Array()
			for k in range(10):
				var r := 13.0 if k % 2 == 0 else 5.6
				pts.append(c + Vector2.from_angle(-PI / 2 + k * PI / 5) * r)
			draw_colored_polygon(pts, Color(1, 1, 1, 0.18))
			var fill := value - i
			if fill >= 1.0:
				draw_colored_polygon(pts, Color("f2d675"))
			elif fill >= 0.5:
				# media estrella: puntas del lado izquierdo (indices 5..9 y 0)
				var half := pts.slice(5)
				half.append(pts[0])
				draw_colored_polygon(half, Color("f2d675"))


class FormationMiniPitch extends Control:
	var formation_name: String = "4-4-2"
	var team_color: Color = Color.CYAN

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.05, 0.28, 0.16), true)
		var line := Color(1, 1, 1, 0.55)
		draw_rect(Rect2(Vector2.ZERO, size), line, false, 1.5)
		draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y), line, 1.0)
		draw_arc(size * 0.5, size.y * 0.18, 0.0, TAU, 24, line, 1.0)
		draw_rect(Rect2(0, size.y * 0.22, size.x * 0.14, size.y * 0.56), line, false, 1.0)
		draw_rect(Rect2(size.x * 0.86, size.y * 0.22, size.x * 0.14, size.y * 0.56), line, false, 1.0)
		# Portero + lineas repartidas segun los numeros de la formacion
		var points: Array[Vector2] = [Vector2(0.07, 0.5)]
		var parts := formation_name.split("-")
		var xs := [0.25, 0.50, 0.78]
		for i in range(mini(3, parts.size())):
			var n := parts[i].to_int()
			for k in range(n):
				points.append(Vector2(xs[i], (k + 1.0) / (n + 1.0)))
		for i in range(points.size()):
			var pt := points[i] * size
			draw_circle(pt, 7.0, Color(0.03, 0.05, 0.1))
			draw_circle(pt, 5.5, Color.YELLOW if i == 0 else team_color)
