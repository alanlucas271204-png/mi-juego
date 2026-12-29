class_name IntroCinematic
extends CanvasLayer
## Intro estilo FIFA: estadio, salida al campo, VS, formaciones, saludo y figuras.
## Enter / Espacio / Esc / Start salta toda la intro.

signal finished

const UI := preload("res://scripts/ui/fifa_ui.gd")
const GREEN := Color("17d65c")
## Animaciones usadas. Las marcadas PROVISIONAL se cambian aqui cuando tengas la correcta.
const A_WALK := "ending_walk"
const A_STAND := "ending_idle"    # PROVISIONAL: firmes / himno
const A_GREET := "ending_bow"     # PROVISIONAL: apreton de manos
const A_POSE := "idle"            # PROVISIONAL: pose de presentacion (brazos cruzados)
const A_HYPE := "celebrate"       # PROVISIONAL: aplaudir / saludar a la hinchada

var mm: MatchManager
var cam: Camera3D
var _home: Array[Player] = []
var _away: Array[Player] = []
var _refs: Array[Referee] = []
var _shots: Array[Dictionary] = []
var _i := -1
var _t := 0.0
var _ui: Control
var _fade: ColorRect
var _done := false

func _init(manager: MatchManager) -> void:
	mm = manager
	layer = 20

func _ready() -> void:
	cam = mm.cam
	for p in mm.players:
		(_home if p.team_side == 0 else _away).append(p)
		p.set_controlled(false)
	_refs.append(mm._main_ref)
	_refs.append_array(mm._linesmen)
	mm.ball.visible = false
	mm.hud.visible = false
	for y in [0.0, 1.0]:  # barras de cine
		var bar := ColorRect.new()
		bar.color = Color.BLACK
		bar.set_anchors_preset(Control.PRESET_TOP_WIDE if y == 0.0 else Control.PRESET_BOTTOM_WIDE)
		bar.offset_top = 0.0 if y == 0.0 else -54.0
		bar.offset_bottom = 54.0 if y == 0.0 else 0.0
		add_child(bar)
	_ui = Control.new()
	add_child(UI.full_rect(_ui))
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	add_child(UI.full_rect(_fade))
	var skip := UI.label("ENTER / ESPACIO: saltar", 15, UI.MUTED)
	skip.position = Vector2(24, 16)
	add_child(skip)
	_build_shots()
	_next()

## Cada toma: duracion, camara inicial -> final (posicion, punto de mira, fov).
func _shot(dur: float, p0: Vector3, p1: Vector3, l0: Vector3, l1: Vector3, fov: float, setup: Callable = Callable(), move: Callable = Callable()) -> void:
	_shots.append({"d": dur, "p0": p0, "p1": p1, "l0": l0, "l1": l1, "fov": fov, "setup": setup, "move": move})

func _build_shots() -> void:
	var hid := GameData.home_team_id
	var aid := GameData.away_team_id
	# 1-2: estadio (detras del arco y panoramica)
	_shot(3.5, Vector3(-61, 3, 14), Vector3(-59, 4, -8), Vector3(-40, 2, -4), Vector3(-10, 3, -10), 55, _walk_start)
	_shot(3.5, Vector3(-30, 30, 46), Vector3(20, 26, 44), Vector3(0, 0, -4), Vector3(0, 0, -4), 52)
	# 3: salida al campo
	_shot(6.0, Vector3(9, 2.2, 5), Vector3(5, 1.8, 2), Vector3(0, 1, -16), Vector3(0, 1, -9), 45, _walk_start, _walk)
	# 4: VS
	_shot(4.0, Vector3(0, 8, 30), Vector3(0, 5, 22), Vector3(0, 1, 0), Vector3(0, 1, 0), 45, func(): _line_up(); _card_vs())
	# 5: recorrido por la fila
	_shot(6.0, Vector3(-15, 1.8, 5.5), Vector3(13, 1.8, 5.5), Vector3(-13, 1.1, 0), Vector3(12, 1.1, 0), 40, _line_up)
	# 6: once local
	_team_shots(hid, 0, -1.0)
	# 7: saludo
	_shot(7.0, Vector3(-3, 2.4, 8), Vector3(-10, 2.2, 7), Vector3(-4, 1, 0), Vector3(-9, 1, 0), 45, _greet_start, _greet)
	# 8: once visitante
	_team_shots(aid, 1, 1.0)
	# 9: figuras
	_star_shot(_home, hid)
	_star_shot(_away, aid)

func _team_shots(tid: int, side: int, s: float) -> void:
	var a := Vector3(s * 64, 3.0, 7)
	var b := Vector3(s * 62, 3.4, -3)
	var look := Vector3(s * 45, 1.8, 0)
	var squad: Array[Player] = _home if side == 0 else _away
	var groups := [[Player.Role.GK, "ARQUERO"], [Player.Role.DF, "DEFENSA"], [Player.Role.MF, "MEDIOCAMPO"], [Player.Role.FW, "DELANTERA"]]
	for g in groups:
		var line := squad.filter(func(p): return p.role == g[0])
		_shot(2.0, a, b, look, look, 45, _card_line.bind(tid, side, str(g[1]), line))
	_shot(4.5, b, a, look, look, 45, _card_squad.bind(tid, side))

func _star_shot(squad: Array[Player], tid: int) -> void:
	var star: Player = squad[squad.size() - 1]
	for p in squad:
		if p.role != Player.Role.GK and int(p.stats["offense"]) + int(p.stats["technique"]) > int(star.stats["offense"]) + int(star.stats["technique"]):
			star = p
	var x := -3.0 if tid == GameData.home_team_id else 3.0
	_shot(3.0, Vector3(x + 1.2, 1.6, 4.2), Vector3(x - 0.6, 1.6, 3.2), Vector3(x, 1.25, 0), Vector3(x, 1.35, 0), 34, _star_setup.bind(star, tid, x))

# ---------- movimientos ----------
func _place(n: Node3D, pos: Vector3, yaw: float, anim: String) -> void:
	n.visible = true
	n.global_position = pos
	n.rotation.y = yaw
	n._play_anim(anim, 0.0)

func _walk_start() -> void:
	for i in 11:
		_place(_home[i], Vector3(-1.4, 0, -10.0 - i * 1.6), PI, A_WALK)
		_place(_away[i], Vector3(1.4, 0, -10.0 - i * 1.6), PI, A_WALK)
	for i in _refs.size():
		_place(_refs[i], Vector3([0.0, -1.0, 1.0][i % 3], 0, -7.5 - (0.6 if i > 0 else 0.0)), PI, A_WALK)

func _walk(delta: float) -> void:
	for n in _everyone():
		n.global_position.z += 1.7 * delta

func _line_up() -> void:
	for i in 11:
		_place(_home[i], Vector3(-2.6 - i * 1.25, 0, 0), PI, A_STAND)
		_place(_away[i], Vector3(2.6 + i * 1.25, 0, 0), PI, A_STAND)
	for i in _refs.size():
		_place(_refs[i], Vector3([0.0, -1.1, 1.1][i % 3], 0, 0), PI, A_STAND)

func _greet_start() -> void:
	_line_up()
	for i in 11:
		_place(_away[i], Vector3(-1.5 + i * 1.25, 0, 1.0), PI * 0.5, A_WALK)

func _greet(delta: float) -> void:
	for p in _away:
		p.global_position.x -= 1.9 * delta
	for h in _home:
		var near := _away.any(func(a): return absf(a.global_position.x - h.global_position.x) < 0.5)
		h._play_anim(A_GREET if near else A_STAND, 0.15)

func _star_setup(star: Player, tid: int, x: float) -> void:
	_line_up()
	for n in _everyone():
		n.visible = n == star
	_place(star, Vector3(x, 0, 0), PI, A_HYPE if tid == GameData.home_team_id else A_POSE)
	var box := _panel(Vector2(70, 500), Vector2(520, 0), Color(0.03, 0.05, 0.12, 0.9))
	box.add_child(UI.label("%d  %s" % [star.shirt_number, _pname(star).to_upper()], 38, UI.TEXT, 1.2, 0.2))
	box.add_child(UI.label(_team(tid), 20, GREEN, 0.8))

func _everyone() -> Array:
	var out: Array = []
	out.append_array(_home)
	out.append_array(_away)
	out.append_array(_refs)
	return out

# ---------- tarjetas ----------
func _team(tid: int) -> String:
	return str(GameData.get_team(tid).get("team_name", "?")).to_upper()

func _pname(p: Player) -> String:
	var rec := GameData.get_player_record(p.team_id, p.roster_slot)
	return str(rec.get("name", "Jugador %d" % p.shirt_number))

func _panel(pos: Vector2, min_size: Vector2, color: Color) -> VBoxContainer:
	var pc := PanelContainer.new()
	pc.position = pos
	pc.custom_minimum_size = min_size
	pc.add_theme_stylebox_override("panel", UI.box(color, GREEN, 3, 6, 20))
	_ui.add_child(pc)
	var v := VBoxContainer.new()
	pc.add_child(v)
	return v

func _center(l: Label) -> Label:
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _card_vs() -> void:
	var v := _panel(Vector2(190, 440), Vector2(900, 0), Color(0.03, 0.05, 0.12, 0.9))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	var hid := GameData.home_team_id
	var aid := GameData.away_team_id
	row.add_child(UI.picture(GameData.get_team_flag_texture(hid), Vector2(96, 60)))
	row.add_child(UI.label(_team(hid), 30, UI.TEXT, 1.2))
	row.add_child(UI.label("VS", 46, GREEN, 1.4, 0.25))
	row.add_child(UI.label(_team(aid), 30, UI.TEXT, 1.2))
	row.add_child(UI.picture(GameData.get_team_flag_texture(aid), Vector2(96, 60)))
	var stadium := str(MatchHUD.Hub.STADIUM_LABELS.get(GameData.selected_stadium, GameData.selected_stadium))
	v.add_child(_center(UI.label(stadium, 18, UI.MUTED)))

func _header(tid: int, side: int) -> VBoxContainer:
	var v := _panel(Vector2(70, 110), Vector2(300, 440), Color(0.93, 0.95, 0.93, 0.96))
	v.add_child(UI.picture(GameData.get_team_flag_texture(tid), Vector2(130, 84)))
	v.add_child(_center(UI.label(_team(tid), 24, UI.DARK, 1.3)))
	v.add_child(_center(UI.label(GameData.resolve_formation(side), 40, UI.DARK, 1.4)))
	# Espacio del DT: se llenara cuando exista la base de datos de entrenadores.
	v.add_child(_center(UI.label("\nDIRECTOR TÉCNICO", 15, UI.DARK, 0.8)))
	v.add_child(_center(UI.label("—", 24, UI.DARK, 0.8)))
	return v

func _card_line(tid: int, side: int, title: String, line: Array) -> void:
	_header(tid, side)
	var v := _panel(Vector2(400, 180), Vector2(810, 300), GREEN)
	v.add_child(_center(UI.label(title, 30, UI.DARK, 1.4, 0.2)))
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 14)
	v.add_child(row)
	for p in line:
		var cell := VBoxContainer.new()
		cell.custom_minimum_size = Vector2(140, 0)
		row.add_child(cell)
		cell.add_child(_center(UI.label(str(p.shirt_number), 80, UI.DARK, 1.6, 0.2)))
		var n := _center(UI.label(_pname(p), 17, UI.DARK, 0.9))
		n.clip_text = true
		cell.add_child(n)

func _card_squad(tid: int, side: int) -> void:
	_header(tid, side)
	var roster: Array = GameData.get_team(tid).get("players", [])
	var lineup: Array[int] = MatchManager.lineup_for(tid, GameData.resolve_formation(side))
	var subs: Array = []
	for i in roster.size():
		if not lineup.has(i):
			subs.append(i)
	var v := _panel(Vector2(400, 110), Vector2(810, 440), Color(0.93, 0.95, 0.93, 0.96))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	v.add_child(row)
	for col in [["TITULARES", lineup], ["SUPLENTES", subs.slice(0, 12)]]:
		var c := VBoxContainer.new()
		c.custom_minimum_size = Vector2(360, 0)
		row.add_child(c)
		c.add_child(UI.label(col[0], 24, UI.DARK, 1.4))
		for i in col[1]:
			var r: Dictionary = roster[i]
			c.add_child(UI.label("%2d   %s" % [int(r.get("shirt_number", 0)), str(r.get("name", "?"))], 19, UI.DARK, 0.6))

# ---------- control ----------
func _next() -> void:
	_i += 1
	_t = 0.0
	if _i >= _shots.size():
		_finish()
		return
	for c in _ui.get_children():
		c.queue_free()
	for n in _everyone():
		n.visible = true
	var setup: Callable = _shots[_i]["setup"]
	if setup.is_valid():
		setup.call()

func _process(delta: float) -> void:
	if _done:
		return
	_t += delta
	var s: Dictionary = _shots[_i]
	var k := smoothstep(0.0, 1.0, clampf(_t / float(s["d"]), 0.0, 1.0))
	cam.global_position = (s["p0"] as Vector3).lerp(s["p1"], k)
	cam.look_at((s["l0"] as Vector3).lerp(s["l1"], k), Vector3.UP)
	cam.fov = s["fov"]
	_fade.color.a = clampf(1.0 - minf(_t, float(s["d"]) - _t) / 0.25, 0.0, 1.0)
	var move: Callable = s["move"]
	if move.is_valid():
		move.call(delta)
	if _t >= float(s["d"]):
		_next()

func _unhandled_input(event: InputEvent) -> void:
	var skip := event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel") or event.is_action_pressed("pause")
	if event is InputEventJoypadButton and event.pressed and event.button_index == JOY_BUTTON_START:
		skip = true
	if skip:
		get_viewport().set_input_as_handled()
		_finish()

func _finish() -> void:
	if _done:
		return
	_done = true
	for n in _everyone():
		n.visible = true
	mm.ball.visible = true
	mm.hud.visible = true
	finished.emit()
	queue_free()
