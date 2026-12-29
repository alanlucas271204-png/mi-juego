extends Control
## Menu de pausa / medio tiempo / final, al estilo de los juegos de futbol actuales:
## marcador arriba, alineacion (o estadisticas) a la izquierda y botones en cuadros a la derecha.

signal primary_pressed
signal camera_requested
signal rematch_requested
signal main_menu_requested
signal substitution_requested(starter_slot: int, bench_idx: int)

const UI := preload("res://scripts/ui/fifa_ui.gd")
const Hub := preload("res://scripts/ui/prematch_hub.gd")
const PANEL := Color(0.80, 0.88, 0.91, 0.96)
const HEADER := Color(0.62, 0.76, 0.82, 0.96)
const INK := Color("17222e")
const TEAL := Color("14a3b4")
const SIZE := Vector2(1160, 624)

var players: Array[Player] = []

var _root: Control
var _info: Label
var _time: Label
var _score: Label
var _names: Array[Label] = []
var _flags: Array[TextureRect] = []
var _view_title: Label
var _view_sub: Label
var _pitch: PitchView
var _stats: VBoxContainer
var _sub_box: HBoxContainer
var _sub_out: OptionButton
var _sub_in: OptionButton
var _btn_sub: Button
var _primary: Tile
var _subs: Tile
var _facts: Tile
var _hint: Label
var _allow_subs := false

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(0.01, 0.03, 0.07, 0.60)
	add_child(UI.full_rect(dim))
	_root = Control.new()
	add_child(_root)
	_root.set_anchors_preset(Control.PRESET_CENTER)
	_root.offset_left = -SIZE.x * 0.5
	_root.offset_right = SIZE.x * 0.5
	_root.offset_top = -SIZE.y * 0.5
	_root.offset_bottom = SIZE.y * 0.5
	_build_header()
	_build_left()
	_build_tiles()
	_hint = UI.label("", 15, Color.WHITE, 0.4)
	_place(_hint, Rect2(4, 602, 800, 22))
	visible = false

# ---------------------------------------------------------------- apertura
## primary: texto del boton principal ("" = no hay). kind: "pause", "break" o "end".
func open(title: String, primary: String, kind: String) -> void:
	_allow_subs = kind != "end" and not GameData.is_ai_vs_ai and MatchState.subs_used[_side()] < 5 and not players.is_empty()
	var stadium := str(Hub.STADIUM_LABELS.get(GameData.selected_stadium, GameData.selected_stadium))
	_info.text = "%s  |  %s" % [stadium, title]
	_time.text = "%02d:00" % MatchState.get_display_minutes()
	_score.text = "%d  -  %d" % [MatchState.home_score, MatchState.away_score]
	for i in 2:
		var tid := GameData.home_team_id if i == 0 else GameData.away_team_id
		_names[i].text = str(GameData.get_team(tid).get("team_name", "?")).to_upper()
		_flags[i].texture = GameData.get_team_flag_texture(tid)
	_primary.title = primary if primary != "" else "PARTIDO\nTERMINADO"
	_primary.disabled = primary == ""
	_primary.focus_mode = Control.FOCUS_NONE if primary == "" else Control.FOCUS_ALL
	_subs.disabled = not _allow_subs
	_subs.focus_mode = Control.FOCUS_ALL if _allow_subs else Control.FOCUS_NONE
	_hint.text = "ENTER / A: elegir" + ("      ESC / START: reanudar" if kind == "pause" else "")
	_show_view("stats" if kind == "end" else "lineup")
	for c in _root.get_children():
		c.queue_redraw()
	visible = true
	(_primary if primary != "" else _facts).grab_focus.call_deferred()

## El que juega contra la CPU ve su equipo; con dos jugadores, el local.
func _side() -> int:
	return 1 if (GameData.human_side == 1 and not GameData.is_two_player) else 0

func _show_view(view: String) -> void:
	var side := _side()
	var tid := GameData.home_team_id if side == 0 else GameData.away_team_id
	var team := str(GameData.get_team(tid).get("team_name", "?"))
	_pitch.visible = view != "stats"
	_stats.visible = view == "stats"
	_sub_box.visible = view == "subs"
	_facts.title = "ALINEACIÓN" if view == "stats" else "DATOS DEL\nPARTIDO"
	_facts.set_meta("view", view)
	_facts.queue_redraw()
	if view == "stats":
		_view_title.text = "Datos del partido"
		_view_sub.text = "%s  /  %s" % [_names[0].text, _names[1].text]
		_fill_stats()
	else:
		_view_title.text = "Cambios" if view == "subs" else team
		_view_sub.text = "%s   %d/5 cambios" % [GameData.resolve_formation(side), MatchState.subs_used[side]]
		_pitch.size.y = 318 if view == "subs" else 366
		_pitch.side = side
		_pitch.players = players
		_pitch.queue_redraw()
	if view == "subs":
		_fill_subs()

# ---------------------------------------------------------------- construccion
func _place(c: Control, r: Rect2, parent: Control = null) -> void:
	(parent if parent != null else _root).add_child(c)
	c.position = r.position
	c.size = r.size

func _panel(r: Rect2, color: Color) -> void:
	var p := Panel.new()
	p.add_theme_stylebox_override("panel", UI.box(color, Color.TRANSPARENT, 0, 3, 0))
	_place(p, r)

func _text(r: Rect2, size_px: int, bold: float = 0.3, centered: bool = true) -> Label:
	var l := UI.label("", size_px, INK, bold)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	_place(l, r)
	return l

func _build_header() -> void:
	_panel(Rect2(0, 0, SIZE.x, 134), HEADER)
	_info = _text(Rect2(160, 10, 840, 24), 16)
	_time = _text(Rect2(480, 38, 200, 24), 18, 0.6)
	_score = _text(Rect2(480, 64, 200, 54), 42, 0.8)
	_names.append(_text(Rect2(150, 64, 330, 54), 30, 0.5))
	_names.append(_text(Rect2(680, 64, 330, 54), 30, 0.5))
	for x in [26.0, 1024.0]:
		var flag := UI.picture(null, Vector2.ZERO)
		_place(flag, Rect2(x, 26, 110, 82))
		_flags.append(flag)

func _build_left() -> void:
	_panel(Rect2(0, 144, 580, 448), PANEL)
	_view_title = _text(Rect2(18, 152, 544, 30), 24, 0.6, false)
	_view_sub = _text(Rect2(18, 182, 544, 22), 16, 0.3, false)
	_pitch = PitchView.new()
	_place(_pitch, Rect2(10, 214, 560, 366))
	_stats = VBoxContainer.new()
	_stats.add_theme_constant_override("separation", 22)
	_place(_stats, Rect2(30, 232, 520, 340))

	_sub_box = HBoxContainer.new()
	_sub_box.add_theme_constant_override("separation", 6)
	_place(_sub_box, Rect2(12, 540, 556, 42))
	_sub_out = OptionButton.new()
	_sub_in = OptionButton.new()
	for opt: OptionButton in [_sub_out, _sub_in]:
		UI.style_button(opt, 14)
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.clip_text = true
		_sub_box.add_child(opt)
	_btn_sub = UI.button("CAMBIAR", 14, true)
	_btn_sub.pressed.connect(func():
		if _sub_out.item_count > 0 and _sub_in.item_count > 0:
			substitution_requested.emit(_sub_out.get_selected_id(), _sub_in.get_selected_id())
			_allow_subs = MatchState.subs_used[_side()] < 5
			_subs.disabled = not _allow_subs
			_show_view("subs" if _allow_subs else "lineup")
			if not _allow_subs:
				_primary.grab_focus()
	)
	_sub_box.add_child(_btn_sub)

func _tile(col: int, row: int, title: String, icon: String) -> Tile:
	var t := Tile.new()
	t.title = title
	t.icon_kind = icon
	_place(t, Rect2(590 + col * 289, 144 + row * 151, 281, 146))
	return t

func _build_tiles() -> void:
	_primary = _tile(0, 0, "REANUDAR\nPARTIDO", "resume")
	_primary.pressed.connect(func(): primary_pressed.emit())
	_subs = _tile(1, 0, "CAMBIOS", "subs")
	_subs.pressed.connect(func():
		_show_view("subs")
		_sub_out.grab_focus()
	)
	_facts = _tile(0, 1, "DATOS DEL\nPARTIDO", "stats")
	_facts.pressed.connect(func(): _show_view("lineup" if _facts.get_meta("view", "") == "stats" else "stats"))
	var camera := _tile(1, 1, "CÁMARA", "camera")
	camera.pressed.connect(func(): camera_requested.emit())
	var again := _tile(0, 2, "REINICIAR\nPARTIDO", "restart")
	again.pressed.connect(func(): rematch_requested.emit())
	var leave := _tile(1, 2, "SALIR DEL\nPARTIDO", "exit")
	leave.pressed.connect(func(): main_menu_requested.emit())

# ---------------------------------------------------------------- contenido
func _fill_subs() -> void:
	var side := _side()
	_sub_out.clear()
	var on_pitch: Array = []
	for p in players:
		if p.team_side != side:
			continue
		on_pitch.append(p.roster_slot)
		if not p.is_sent_off:
			_sub_out.add_item("Sale: %d %s (%d%%)" % [p.shirt_number, p.player_name, int(p.stamina)], p.slot_index)
	_sub_in.clear()
	var tid := GameData.home_team_id if side == 0 else GameData.away_team_id
	var roster: Array = GameData.get_team(tid).get("players", [])
	for idx in range(roster.size()):
		if idx in on_pitch or idx in MatchState.subbed_out[side]:
			continue
		var rec: Dictionary = roster[idx]
		_sub_in.add_item("Entra: %d %s (%s)" % [int(rec.get("shirt_number", idx + 1)), str(rec.get("name", "")), str(rec.get("pos_group", ""))], idx)

func _fill_stats() -> void:
	for c in _stats.get_children():
		_stats.remove_child(c)
		c.queue_free()
	var colors := [GameData.get_team_primary_color(GameData.home_team_id), GameData.get_team_primary_color(GameData.away_team_id)]
	var diff := absf(colors[0].r - colors[1].r) + absf(colors[0].g - colors[1].g) + absf(colors[0].b - colors[1].b)
	if diff < 0.45:
		colors[1] = INK
	var rows := [
		["Posesión %", MatchState.get_possession_percent(0), MatchState.get_possession_percent(1)],
		["Tiros", MatchState.shots[0], MatchState.shots[1]],
		["Tiros al arco", MatchState.shots_on_target[0], MatchState.shots_on_target[1]],
		["Pases completados", MatchState.passes_completed[0], MatchState.passes_completed[1]],
		["Atajadas", MatchState.gk_saves[0], MatchState.gk_saves[1]],
	]
	for r in rows:
		var bar := StatBar.new()
		bar.title = r[0]
		bar.home = r[1]
		bar.away = r[2]
		bar.home_color = colors[0]
		bar.away_color = colors[1]
		_stats.add_child(bar)


## Cuadro del menu: titulo arriba a la izquierda e icono abajo a la derecha.
class Tile extends Button:
	var title := ""
	var icon_kind := ""

	func _init() -> void:
		var normal := UI.box(PANEL, Color.TRANSPARENT, 0, 3, 0)
		var active := UI.box(TEAL, Color.WHITE, 3, 3, 0)
		add_theme_stylebox_override("normal", normal)
		add_theme_stylebox_override("disabled", UI.box(Color(PANEL, 0.55), Color.TRANSPARENT, 0, 3, 0))
		for k in ["hover", "pressed", "focus"]:
			add_theme_stylebox_override(k, active)
		mouse_entered.connect(func():
			if not disabled:
				grab_focus()
		)

	func _draw() -> void:
		var on := has_focus()
		var color := Color.WHITE if on else Color(INK, 0.4 if disabled else 1.0)
		var f := UI.font(0.6)
		var y := 36.0
		for line in title.split("\n"):
			draw_string(f, Vector2(16, y), line, HORIZONTAL_ALIGNMENT_LEFT, size.x - 24, 24, color)
			y += 28.0
		_draw_icon(Vector2(size.x - 56, size.y - 46), color)

	func _draw_icon(c: Vector2, col: Color) -> void:
		match icon_kind:
			"resume":
				draw_colored_polygon(PackedVector2Array([c + Vector2(-16, -26), c + Vector2(26, 0), c + Vector2(-16, 26)]), col)
			"subs":
				for s in [-1.0, 1.0]:
					var y: float = s * 12.0
					draw_line(c + Vector2(-24, y), c + Vector2(20, y), col, 6.0)
					var tip := c + Vector2(30 * -s, y)
					draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(14 * s, -12), tip + Vector2(14 * s, 12)]), col)
			"stats":
				for i in 3:
					var h: float = [24.0, 44.0, 34.0][i]
					draw_rect(Rect2(c.x - 24 + i * 19, c.y + 24 - h, 13, h), col)
			"camera":
				draw_rect(Rect2(c + Vector2(-28, -16), Vector2(40, 32)), col)
				draw_colored_polygon(PackedVector2Array([c + Vector2(12, 0), c + Vector2(32, -16), c + Vector2(32, 16)]), col)
			"restart":
				draw_arc(c, 22.0, -PI * 0.1, PI * 1.55, 32, col, 7.0, true)
				draw_colored_polygon(PackedVector2Array([c + Vector2(2, -34), c + Vector2(20, -22), c + Vector2(2, -10)]), col)
			"exit":
				draw_polyline(PackedVector2Array([c + Vector2(0, -24), c + Vector2(-26, -24), c + Vector2(-26, 24), c + Vector2(0, 24)]), col, 6.0)
				draw_line(c + Vector2(-10, 0), c + Vector2(18, 0), col, 6.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(30, 0), c + Vector2(14, -13), c + Vector2(14, 13)]), col)


## Cancha en perspectiva con los once, su numero, nombre y energia.
class PitchView extends Control:
	var players: Array[Player] = []
	var side := 0

	## u = de banda a banda (0..1), v = profundidad (0 = arco rival, 1 = arco propio)
	func _at(u: float, v: float) -> Vector2:
		var half := lerpf(size.x * 0.40, size.x * 0.49, v)
		return Vector2(size.x * 0.5 + (u - 0.5) * 2.0 * half, lerpf(8.0, size.y - 8.0, v))

	func _quad(u0: float, v0: float, u1: float, v1: float) -> PackedVector2Array:
		return PackedVector2Array([_at(u0, v0), _at(u1, v0), _at(u1, v1), _at(u0, v1)])

	func _draw() -> void:
		for i in 8:
			draw_colored_polygon(_quad(0, i / 8.0, 1, (i + 1) / 8.0), Color("3f8f2f") if i % 2 == 0 else Color("4a9e37"))
		var line := Color(1, 1, 1, 0.55)
		for r in [[0.0, 0.0, 1.0, 1.0], [0.22, 0.0, 0.78, 0.16], [0.22, 0.84, 0.78, 1.0], [0.37, 0.93, 0.63, 1.0]]:
			var q := _quad(r[0], r[1], r[2], r[3])
			q.append(q[0])
			draw_polyline(q, line, 1.5, true)

		var form: Array = MatchManager.FORMATION_TEMPLATES.get(GameData.resolve_formation(side), MatchManager.FORMATION_TEMPLATES["4-4-2"])
		var low := INF
		var high := -INF
		for slot in form:
			low = minf(low, float(slot["x"]))
			high = maxf(high, float(slot["x"]))
		var tid := GameData.home_team_id if side == 0 else GameData.away_team_id
		var shirt := GameData.get_team_primary_color(tid)
		var f := UI.font(0.5)
		# de atras hacia adelante para que los de abajo queden encima
		var mine: Array = players.filter(func(p): return is_instance_valid(p) and p.team_side == side)
		var depth := func(p: Player) -> float: return float(form[p.slot_index % form.size()]["x"])
		mine.sort_custom(func(a, b): return depth.call(a) > depth.call(b))
		for p: Player in mine:
			var slot: Dictionary = form[p.slot_index % form.size()]
			var v := 0.90 - (float(slot["x"]) - low) / maxf(high - low, 1.0) * 0.80
			var u := clampf(0.5 + float(slot["z"]) / 62.0, 0.08, 0.92)
			var c := _at(u, v) + Vector2(0, -12)
			var body := Color("8a8f98") if p.is_sent_off else (Color("26292f") if p.role == Player.Role.GK else shirt)
			var pts := PackedVector2Array()
			for q in [Vector2(-8, -17), Vector2(-3, -17), Vector2(0, -14), Vector2(3, -17), Vector2(8, -17), Vector2(18, -9), Vector2(13, -2), Vector2(10, -5), Vector2(10, 13), Vector2(-10, 13), Vector2(-10, -5), Vector2(-13, -2), Vector2(-18, -9)]:
				pts.append(c + q)
			draw_colored_polygon(pts, body)
			pts.append(pts[0])
			draw_polyline(pts, Color(1, 1, 1, 0.8), 1.2, true)
			var num_color := INK if body.get_luminance() > 0.55 else Color.WHITE
			draw_string(f, c + Vector2(-20, 6), str(p.shirt_number), HORIZONTAL_ALIGNMENT_CENTER, 40, 15, num_color)
			if p.yellow_cards > 0 or p.is_sent_off:
				draw_rect(Rect2(c + Vector2(17, -19), Vector2(8, 12)), Color("e11d48") if p.is_sent_off else Color("facc15"))
			draw_rect(Rect2(c + Vector2(-18, 16), Vector2(36, 4)), Color(0, 0, 0, 0.45))
			var stam := clampf(p.stamina / 100.0, 0.0, 1.0)
			draw_rect(Rect2(c + Vector2(-18, 16), Vector2(36 * stam, 4)), UI.ACCENT if stam > 0.5 else (Color("facc15") if stam > 0.22 else Color("e11d48")))
			draw_string_outline(f, c + Vector2(-55, 34), p.player_name, HORIZONTAL_ALIGNMENT_CENTER, 110, 14, 4, Color(0, 0, 0, 0.7))
			draw_string(f, c + Vector2(-55, 34), p.player_name, HORIZONTAL_ALIGNMENT_CENTER, 110, 14, Color.WHITE)


## Fila de estadistica: valor local, nombre, valor visita y barra repartida.
class StatBar extends Control:
	var title := ""
	var home := 0
	var away := 0
	var home_color := Color.WHITE
	var away_color := Color.CYAN

	func _init() -> void:
		custom_minimum_size = Vector2(0, 40)

	func _draw() -> void:
		var f := UI.font(0.5)
		var w := size.x
		draw_string(f, Vector2(0, 18), str(home), HORIZONTAL_ALIGNMENT_LEFT, -1, 22, INK)
		draw_string(f, Vector2(0, 18), str(away), HORIZONTAL_ALIGNMENT_RIGHT, w, 22, INK)
		draw_string(f, Vector2(0, 17), title.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 15, Color(INK, 0.75))
		var total := home + away
		var share := 0.5 if total == 0 else float(home) / total
		draw_rect(Rect2(0, 28, w, 8), Color(INK, 0.15))
		if total > 0:
			draw_rect(Rect2(0, 28, maxf(0.0, w * share - 2.0), 8), home_color)
			draw_rect(Rect2(w * share + 2.0, 28, maxf(0.0, w * (1.0 - share) - 2.0), 8), away_color)
