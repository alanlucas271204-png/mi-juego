class_name MatchHUD
extends CanvasLayer
## In-match scoreboard, player bar, 2D radar minimap, event banners, and pause/fulltime panels.

signal resume_requested
signal rematch_requested
signal main_menu_requested
signal next_half_requested
signal next_cup_round_requested
signal substitution_requested(starter_slot: int, bench_idx: int)

const UI := preload("res://scripts/ui/fifa_ui.gd")
const Hub := preload("res://scripts/ui/prematch_hub.gd")
const HUD_BG := Color(0.03, 0.05, 0.12, 0.86)

var _score_label: Label
var _home_abbr_lbl: Label
var _away_abbr_lbl: Label
var _clock_label: Label
var _half_label: Label
var _added_badge: PanelContainer
var _pos_badge: Label
var _player_label: Label
var _card_badge: ColorRect
var _stamina_bar: ProgressBar
var _power_bar: ProgressBar
var _p2_panel: PanelContainer
var _p2_pos_badge: Label
var _p2_player_label: Label
var _p2_card_badge: ColorRect
var _p2_stamina_bar: ProgressBar
var _p2_power_bar: ProgressBar
var _banner_panel: PanelContainer
var _banner_label: Label
var _overlay_panel: PanelContainer
var _overlay_title: Label
var _overlay_score: Label
var _stats_box: VBoxContainer
var _overlay_dim: ColorRect
var _btn_primary: Button
var _btn_rematch: Button
var _btn_menu: Button
var _sub_box: HBoxContainer
var _sub_out_opt: OptionButton
var _sub_in_opt: OptionButton
var _btn_sub: Button
var _radar: RadarWidget
var _log_panel: PanelContainer
var _log_label: Label
var _replay_badge: Label
var _tactic_badge: Label
var _pk_panel: PanelContainer
var _pk_home_lbl: Label
var _pk_away_lbl: Label
var _prematch_panel: PanelContainer
var _prematch_label: Label
var _card_toast: PanelContainer
var _card_toast_rect: ColorRect
var _card_toast_label: Label
var _card_toast_timer: float = 0.0

var _banner_timer: float = 0.0
var _banner_state: int = 0   # func_8004F82C: 0 = slide in, 1 = hold, 2 = slide out
var _banner_y: float = -70.0
var _players_ref: Array[Player] = []
var _ball_ref: Ball = null
var _controlled_ref: Player = null
var _controlled_p2_ref: Player = null

func _ready() -> void:
	_build_ui()
	MatchState.event_logged.connect(_on_event_logged)
	_refresh_log()

func _on_event_logged(entry: String) -> void:
	_refresh_log()
	if _card_toast == null:
		return
	if "RED CARD!" in entry:
		_card_toast_rect.color = Color(0.95, 0.16, 0.16)
		_card_toast_label.text = _card_text(entry)
		_card_toast.visible = true
		_card_toast_timer = 2.6
	elif "YELLOW CARD:" in entry:
		_card_toast_rect.color = Color(0.98, 0.84, 0.12)
		_card_toast_label.text = _card_text(entry)
		_card_toast.visible = true
		_card_toast_timer = 2.2

func _card_text(entry: String) -> String:
	var text := entry.substr(entry.find("]") + 2) if "]" in entry else entry
	return text.replace("SECOND YELLOW CARD", "DOBLE AMARILLA").replace("YELLOW CARD", "TARJETA AMARILLA").replace("RED CARD", "TARJETA ROJA")

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if (event as InputEventKey).keycode == KEY_F12 and _log_panel != null:
			_log_panel.visible = not _log_panel.visible

func _refresh_log() -> void:
	if _log_label != null:
		_log_label.text = "EVENT LOG (F12)\n" + "\n".join(MatchState.event_log)

func bind_entities(players: Array[Player], ball: Ball) -> void:
	_players_ref = players
	_ball_ref = ball
	if _radar != null:
		_radar.players = players
		_radar.ball = ball

func set_controlled_player(p: Player) -> void:
	_controlled_ref = p

func set_controlled_player_p2(p: Player) -> void:
	_controlled_p2_ref = p

func show_prematch_card(home_name: String, away_name: String, home_form: String, away_form: String, stadium_name: String) -> void:
	if _prematch_panel == null or _prematch_label == null:
		return
	var arrows: Array[String] = ["↓", "↘", "→", "↗", "↑"]
	var hc: String = arrows[clampi(GameData.team_condition[0], 0, 4)]
	var ac: String = arrows[clampi(GameData.team_condition[1], 0, 4)]
	_prematch_label.text = "%s  %s %s    VS    %s %s  %s\n%s" % [home_name.to_upper(), home_form, hc, ac, away_form, away_name.to_upper(), Hub.STADIUM_LABELS.get(stadium_name, stadium_name)]
	_prematch_panel.visible = true

func hide_prematch_card() -> void:
	if _prematch_panel != null:
		_prematch_panel.visible = false

func set_replay_badge(active: bool) -> void:
	if _replay_badge != null:
		_replay_badge.visible = active

func update_tactics(tactic_level: int, offside_trap: bool) -> void:
	if _tactic_badge == null:
		return
	var tags: Array[String] = ["DEF", "BAL", "ATK"]
	var txt: String = tags[clampi(tactic_level, 0, 2)]
	if offside_trap:
		txt += "+TRAP"
	_tactic_badge.text = txt

func update_pk_board(results: Array, active: bool) -> void:
	if _pk_panel == null:
		return
	_pk_panel.visible = active
	if not active or results.size() < 2:
		return
	var h_res: Array = results[0]
	var a_res: Array = results[1]
	var slots := maxi(5, maxi(h_res.size(), a_res.size()))
	var h_abbr := GameData.get_team_abbr(GameData.home_team_id)
	var a_abbr := GameData.get_team_abbr(GameData.away_team_id)
	_pk_home_lbl.text = "%-3s %s  (%d)" % [h_abbr, _format_pk_dots(h_res, slots), h_res.count("O")]
	_pk_away_lbl.text = "%-3s %s  (%d)" % [a_abbr, _format_pk_dots(a_res, slots), a_res.count("O")]

func _format_pk_dots(res: Array, slots: int) -> String:
	var out: Array[String] = []
	for i in range(slots):
		if i < res.size():
			out.append("●" if res[i] == "O" else "✕")
		else:
			out.append("○")
	return " ".join(out)

func show_banner(text: String, duration: float = 2.0) -> void:
	if _banner_panel == null or _banner_label == null:
		return
	_banner_label.text = text
	_banner_panel.visible = true
	_banner_timer = duration
	_banner_state = 0
	_banner_y = -70.0
	_banner_panel.offset_top = _banner_y
	_banner_panel.offset_bottom = _banner_y + 66.0

func show_pause_menu(show_panel: bool) -> void:
	if _overlay_panel == null:
		return
	_overlay_panel.visible = show_panel
	_overlay_dim.visible = show_panel
	if show_panel:
		_overlay_title.text = "PAUSA"
		_build_stats()
		_btn_primary.text = "REANUDAR PARTIDO"
		_btn_primary.visible = true
		_btn_rematch.visible = true
		_refresh_sub_controls(true)
		_btn_primary.grab_focus.call_deferred()

func show_half_or_full_time(is_fulltime: bool) -> void:
	if _overlay_panel == null:
		return
	_overlay_panel.visible = true
	_overlay_dim.visible = true
	var can_advance_cup := false
	if is_fulltime and GameData.cup_active:
		var won := MatchState.home_score > MatchState.away_score
		if won and GameData.cup_round < 2:
			_overlay_title.text = "%s: ¡GANASTE!" % GameData.get_cup_round_name()
			can_advance_cup = true
		elif won:
			_overlay_title.text = "¡CAMPEÓN!"
		else:
			_overlay_title.text = "ELIMINADO (%s)" % GameData.get_cup_round_name()
	elif is_fulltime:
		_overlay_title.text = "FINAL DEL PARTIDO"
	elif MatchState.current_half == 2:
		_overlay_title.text = "FIN DE LOS 90 — PRÓRROGA"
	elif MatchState.current_half == 3:
		_overlay_title.text = "DESCANSO DE LA PRÓRROGA"
	else:
		_overlay_title.text = "MEDIO TIEMPO"
	_build_stats()
	if can_advance_cup:
		_btn_primary.text = "SIGUIENTE RONDA"
		_btn_primary.visible = true
	else:
		_btn_primary.text = "JUGAR PRÓRROGA" if (not is_fulltime and MatchState.current_half >= 2) else "SEGUNDO TIEMPO"
		_btn_primary.visible = not is_fulltime
	_btn_rematch.visible = true
	_refresh_sub_controls(not is_fulltime)
	(_btn_primary if _btn_primary.visible else _btn_rematch).grab_focus.call_deferred()

func _refresh_sub_controls(allow: bool) -> void:
	if _sub_box == null:
		return
	var side := 1 if (GameData.human_side == 1 and not GameData.is_two_player) else 0
	var can_sub: bool = allow and not GameData.is_ai_vs_ai and MatchState.subs_used[side] < 3 and not _players_ref.is_empty()
	_sub_box.visible = can_sub
	if not can_sub:
		return
	_sub_out_opt.clear()
	var on_pitch: Array = []
	for p in _players_ref:
		if p.team_side != side:
			continue
		on_pitch.append(p.roster_slot)
		if not p.is_sent_off:
			_sub_out_opt.add_item("Sale: %d %s (%d%%)" % [p.shirt_number, p.player_name, int(p.stamina)], p.slot_index)
	_sub_in_opt.clear()
	var tid := GameData.home_team_id if side == 0 else GameData.away_team_id
	var roster: Array = GameData.get_team(tid).get("players", [])
	for idx in range(roster.size()):
		if idx in on_pitch or idx in MatchState.subbed_out[side]:
			continue
		var rec: Dictionary = roster[idx]
		_sub_in_opt.add_item("Entra: %d %s (%s)" % [int(rec.get("shirt_number", idx + 1)), str(rec.get("name", "")), str(rec.get("pos_group", ""))], idx)
	_btn_sub.text = "CAMBIAR (%d/3)" % MatchState.subs_used[side]

## Comparacion de estadisticas con barras, como en FIFA.
func _build_stats() -> void:
	_overlay_score.text = "%s   %d - %d   %s" % [GameData.get_team_abbr(GameData.home_team_id), MatchState.home_score, MatchState.away_score, GameData.get_team_abbr(GameData.away_team_id)]
	for c in _stats_box.get_children():
		_stats_box.remove_child(c)
		c.queue_free()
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
		bar.home_color = _team_color(0)
		bar.away_color = _team_color(1)
		_stats_box.add_child(bar)

## Color de equipo legible sobre fondo oscuro; si ambos se parecen, la visita va en celeste.
func _team_color(side: int) -> Color:
	var home := GameData.get_team_primary_color(GameData.home_team_id)
	if side == 0:
		return home
	var away := GameData.get_team_primary_color(GameData.away_team_id)
	var diff := absf(home.r - away.r) + absf(home.g - away.g) + absf(home.b - away.b)
	return away if diff > 0.45 else (UI.CYAN if diff < 0.45 and home.b < 0.8 else Color.WHITE)

func _process(delta: float) -> void:
	_home_abbr_lbl.text = GameData.get_team_abbr(GameData.home_team_id)
	_away_abbr_lbl.text = GameData.get_team_abbr(GameData.away_team_id)
	_score_label.text = "%d - %d" % [MatchState.home_score, MatchState.away_score]
	# Reloj de partido (0-45, 45-90...) como en la television
	var half := MatchState.current_half
	var half_dur := maxf(GameData.half_duration_seconds * (0.3333 if half >= 3 else 1.0), 10.0)
	var start_min: int = [0, 45, 90, 105][clampi(half - 1, 0, 3)]
	var length_min := 45 if half <= 2 else 15
	var secs := start_min * 60 + int(clampf(MatchState.match_elapsed_real / half_dur, 0.0, 1.0) * length_min * 60)
	_clock_label.text = "%02d:%02d" % [secs / 60, secs % 60]
	var half_names := {1: "1T", 2: "2T", 3: "P1", 4: "P2"}
	_half_label.text = str(half_names.get(half, "2T")) + (" x2" if Engine.time_scale > 1.5 else "")
	_added_badge.visible = MatchState.match_elapsed_real > half_dur and MatchState.phase == MatchState.Phase.OPEN_PLAY

	var shown_player: Player = _controlled_ref
	if (shown_player == null or not is_instance_valid(shown_player)) and _ball_ref != null:
		if _ball_ref.owner_player is Player and is_instance_valid(_ball_ref.owner_player):
			shown_player = _ball_ref.owner_player as Player
		elif _ball_ref.last_touch_player is Player and is_instance_valid(_ball_ref.last_touch_player):
			shown_player = _ball_ref.last_touch_player as Player

	if shown_player != null and is_instance_valid(shown_player):
		_update_nameplate(shown_player, _pos_badge, _player_label, _card_badge, _stamina_bar, _power_bar)
	elif GameData.is_ai_vs_ai:
		if _pos_badge != null:
			_pos_badge.visible = true
			_pos_badge.text = "CPU"
			_pos_badge.add_theme_color_override("font_color", Color(0.95, 0.82, 0.22))
		_player_label.text = "AI vs AI"
		if _card_badge != null:
			_card_badge.visible = false
		_stamina_bar.visible = false
		_power_bar.visible = false

	if _p2_panel != null:
		var shown_right: Player = null
		if GameData.is_two_player and _controlled_p2_ref != null and is_instance_valid(_controlled_p2_ref):
			shown_right = _controlled_p2_ref
		elif not GameData.is_ai_vs_ai and _ball_ref != null:
			# Authentic WE3: right nameplate shows opponent ball-carrier or closest opponent to ball
			if _ball_ref.owner_player is Player and is_instance_valid(_ball_ref.owner_player) and (_ball_ref.owner_player as Player).team_side == 1:
				shown_right = _ball_ref.owner_player as Player
			else:
				var best_d2 := INF
				for p in _players_ref:
					if p != null and is_instance_valid(p) and not p.is_sent_off and p.team_side == 1:
						var d2 := p.global_position.distance_squared_to(_ball_ref.global_position)
						if d2 < best_d2:
							best_d2 = d2
							shown_right = p
		_p2_panel.visible = shown_right != null
		if _p2_panel.visible:
			_update_nameplate(shown_right, _p2_pos_badge, _p2_player_label, _p2_card_badge, _p2_stamina_bar, _p2_power_bar)

	# func_8004F82C: 3-state vertical slide-in / hold / slide-out HUD banner
	if _banner_panel != null and _banner_panel.visible:
		match _banner_state:
			0:
				_banner_y = move_toward(_banner_y, 90.0, 960.0 * delta)
				if _banner_y >= 89.5:
					_banner_y = 90.0
					_banner_state = 1
			1:
				_banner_timer -= delta
				if _banner_timer <= 0.0:
					_banner_state = 2
			2:
				_banner_y = move_toward(_banner_y, -70.0, 960.0 * delta)
				if _banner_y <= -69.5:
					_banner_panel.visible = false
		_banner_panel.offset_top = _banner_y
		_banner_panel.offset_bottom = _banner_y + 66.0

	if _card_toast_timer > 0.0:
		_card_toast_timer -= delta
		if _card_toast_timer <= 0.0 and _card_toast != null:
			_card_toast.visible = false

	if _radar != null:
		_radar.queue_redraw()

func _update_nameplate(p: Player, pos_lbl: Label, name_lbl: Label, card_rect: ColorRect, stam_bar: ProgressBar, pow_bar: ProgressBar) -> void:
	var role_names: Array[String] = ["POR", "DEF", "MED", "DEL"]
	pos_lbl.visible = true
	pos_lbl.text = "%d  %s" % [p.shirt_number if p.shirt_number > 0 else p.slot_index + 1, role_names[clampi(p.role, 0, 3)]]
	name_lbl.text = p.player_name.to_upper()
	card_rect.visible = p.yellow_cards > 0
	stam_bar.visible = true
	stam_bar.value = p.stamina
	stam_bar.modulate = UI.ACCENT if p.stamina > 50.0 else (Color(0.98, 0.80, 0.15) if p.stamina > 22.0 else Color(0.95, 0.25, 0.20))
	pow_bar.visible = p.is_charging_shot
	pow_bar.value = p.shot_charge * 100.0
	pow_bar.modulate = UI.CYAN if p.shot_charge < 0.45 else (Color(0.98, 0.82, 0.16) if p.shot_charge < 0.78 else Color(1.0, 0.26, 0.18))

# ---------- Construccion (estilo FIFA) ----------

func _flat(color: Color, radius: int = 4, margin: int = 0, border: Color = Color.TRANSPARENT, width: int = 0) -> StyleBoxFlat:
	return UI.box(color, border, width, radius, margin)

func _pin(c: Control, preset: Control.LayoutPreset, left: float, top: float, right: float, bottom: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = left
	c.offset_top = top
	c.offset_right = right
	c.offset_bottom = bottom
	add_child(c)

func _cell(parent: Control, text: String, size: int, bg: Color, fg: Color, width: float) -> Label:
	var box := PanelContainer.new()
	box.add_theme_stylebox_override("panel", _flat(bg, 0, 4))
	box.custom_minimum_size = Vector2(width, 36)
	parent.add_child(box)
	var l := UI.label(text, size, fg, 1.1)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(l)
	return l

func _flag(parent: Control, tid: int, size: Vector2) -> void:
	parent.add_child(UI.picture(GameData.get_team_flag_texture(tid), size))

func _bar(height: float) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.max_value = 100.0
	bar.value = 100.0
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(200, height)
	bar.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.16), 2))
	bar.add_theme_stylebox_override("fill", _flat(Color.WHITE, 2))
	return bar

## Barra del jugador (abajo). El lado derecho va en espejo.
func _nameplate(right: bool) -> Dictionary:
	var panel := PanelContainer.new()
	var style := _flat(HUD_BG, 6, 10, GameData.get_team_primary_color(GameData.away_team_id if right else GameData.home_team_id))
	style.set_border_width_all(0)
	if right:
		style.border_width_right = 7
	else:
		style.border_width_left = 7
	panel.add_theme_stylebox_override("panel", style)
	_pin(panel, Control.PRESET_BOTTOM_RIGHT if right else Control.PRESET_BOTTOM_LEFT, -296 if right else 24, -88, -24 if right else 296, -20)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 5)
	panel.add_child(box)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_END if right else BoxContainer.ALIGNMENT_BEGIN
	box.add_child(row)
	var pos := UI.label("", 14, UI.ACCENT, 1.0)
	var player_name := UI.label("", 19, UI.TEXT, 1.1, 0.18)
	var card := ColorRect.new()
	card.color = Color(0.98, 0.84, 0.12)
	card.custom_minimum_size = Vector2(10, 14)
	card.visible = false
	var order: Array = [card, player_name, pos] if right else [pos, player_name, card]
	for c: Control in order:
		row.add_child(c)
	var stamina := _bar(7)
	box.add_child(stamina)
	var power := _bar(9)
	power.value = 0.0
	power.visible = false
	box.add_child(power)
	return {"panel": panel, "pos": pos, "name": player_name, "card": card, "stamina": stamina, "power": power}

func _build_ui() -> void:
	# Marcador arriba a la izquierda: reloj | bandera LOC 0 - 0 VIS bandera
	var top := VBoxContainer.new()
	top.position = Vector2(24, 20)
	top.add_theme_constant_override("separation", 3)
	add_child(top)
	var score := HBoxContainer.new()
	score.add_theme_constant_override("separation", 0)
	top.add_child(score)
	_clock_label = _cell(score, "00:00", 19, UI.ACCENT, UI.DARK, 76)
	for side in range(2):
		var tid := GameData.home_team_id if side == 0 else GameData.away_team_id
		if side == 1:
			_score_label = _cell(score, "0 - 0", 21, Color("070b1c"), Color.WHITE, 72)
		var team := PanelContainer.new()
		team.add_theme_stylebox_override("panel", _flat(Color(0.96, 0.97, 1.0, 0.97), 0, 6))
		score.add_child(team)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 7)
		team.add_child(line)
		var stripe := ColorRect.new()
		stripe.color = GameData.get_team_primary_color(tid)
		stripe.custom_minimum_size = Vector2(5, 22)
		var abbr := UI.label("", 19, UI.DARK, 1.1)
		abbr.custom_minimum_size = Vector2(46, 0)
		abbr.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		if side == 0:
			_flag(line, tid, Vector2(28, 20))
			line.add_child(abbr)
			line.add_child(stripe)
			_home_abbr_lbl = abbr
		else:
			line.add_child(stripe)
			line.add_child(abbr)
			_flag(line, tid, Vector2(28, 20))
			_away_abbr_lbl = abbr

	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 3)
	top.add_child(under)
	var half_box := PanelContainer.new()
	half_box.add_theme_stylebox_override("panel", _flat(HUD_BG, 2, 3))
	half_box.custom_minimum_size = Vector2(76, 0)
	under.add_child(half_box)
	_half_label = UI.label("1T", 13, UI.TEXT, 1.0)
	_half_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	half_box.add_child(_half_label)
	var tac_box := PanelContainer.new()
	tac_box.add_theme_stylebox_override("panel", _flat(HUD_BG, 2, 3))
	under.add_child(tac_box)
	_tactic_badge = UI.label("", 13, UI.CYAN, 1.0)
	tac_box.add_child(_tactic_badge)
	update_tactics(GameData.home_tactic_level, GameData.home_offside_trap)
	_added_badge = PanelContainer.new()
	_added_badge.add_theme_stylebox_override("panel", _flat(Color("e11d48"), 2, 3))
	_added_badge.add_child(UI.label(" + TIEMPO AÑADIDO ", 13, Color.WHITE, 1.0))
	_added_badge.visible = false
	under.add_child(_added_badge)

	_replay_badge = UI.label("  REPETICIÓN  ", 18, UI.DARK, 1.2, 0.18)
	_replay_badge.add_theme_stylebox_override("normal", _flat(UI.ACCENT, 3, 6))
	_replay_badge.visible = false
	_pin(_replay_badge, Control.PRESET_TOP_RIGHT, -190, 20, -24, 56)

	# Tanda de penales
	_pk_panel = PanelContainer.new()
	_pk_panel.add_theme_stylebox_override("panel", _flat(HUD_BG, 6, 10, UI.ACCENT, 2))
	_pk_panel.visible = false
	_pin(_pk_panel, Control.PRESET_TOP_LEFT, 24, 96, 340, 156)
	var pk := VBoxContainer.new()
	pk.add_theme_constant_override("separation", 2)
	_pk_panel.add_child(pk)
	_pk_home_lbl = UI.label("", 16, UI.TEXT, 0.8)
	_pk_away_lbl = UI.label("", 16, UI.TEXT, 0.8)
	pk.add_child(_pk_home_lbl)
	pk.add_child(_pk_away_lbl)

	# Presentacion del partido
	_prematch_panel = PanelContainer.new()
	_prematch_panel.add_theme_stylebox_override("panel", _flat(HUD_BG, 6, 10, UI.ACCENT, 2))
	_prematch_panel.visible = false
	_pin(_prematch_panel, Control.PRESET_CENTER_BOTTOM, -330, -240, 330, -172)
	_prematch_label = UI.label("", 17, UI.TEXT, 0.9, 0.12)
	_prematch_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_prematch_panel.add_child(_prematch_label)

	_log_panel = PanelContainer.new()
	_log_panel.visible = false
	_log_panel.add_theme_stylebox_override("panel", _flat(HUD_BG, 6, 8))
	_pin(_log_panel, Control.PRESET_TOP_RIGHT, -340, 70, -24, 320)
	_log_label = UI.label("", 11, UI.TEXT, 0.0)
	_log_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_log_panel.add_child(_log_label)

	var left := _nameplate(false)
	_pos_badge = left["pos"]
	_player_label = left["name"]
	_card_badge = left["card"]
	_stamina_bar = left["stamina"]
	_power_bar = left["power"]
	var right := _nameplate(true)
	_p2_panel = right["panel"]
	_p2_panel.visible = false
	_p2_pos_badge = right["pos"]
	_p2_player_label = right["name"]
	_p2_card_badge = right["card"]
	_p2_stamina_bar = right["stamina"]
	_p2_power_bar = right["power"]

	_radar = RadarWidget.new()
	_pin(_radar, Control.PRESET_CENTER_BOTTOM, -110, -146, 110, -16)

	# Franja de eventos (GOL, saque de banda...)
	_banner_panel = PanelContainer.new()
	_banner_panel.visible = false
	var ban := _flat(HUD_BG, 4, 8, UI.ACCENT)
	ban.set_border_width_all(0)
	ban.border_width_left = 10
	ban.border_width_right = 10
	ban.skew = Vector2(0.25, 0)
	_banner_panel.add_theme_stylebox_override("panel", ban)
	_pin(_banner_panel, Control.PRESET_CENTER_TOP, -300, 90, 300, 156)
	_banner_label = UI.label("", 28, UI.TEXT, 1.3, 0.2)
	_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_banner_panel.add_child(_banner_label)

	_card_toast = PanelContainer.new()
	_card_toast.visible = false
	_card_toast.add_theme_stylebox_override("panel", _flat(HUD_BG, 6, 10))
	_pin(_card_toast, Control.PRESET_TOP_RIGHT, -400, 66, -24, 112)
	var toast := HBoxContainer.new()
	toast.add_theme_constant_override("separation", 10)
	_card_toast.add_child(toast)
	_card_toast_rect = ColorRect.new()
	_card_toast_rect.custom_minimum_size = Vector2(16, 24)
	toast.add_child(_card_toast_rect)
	_card_toast_label = UI.label("", 15, UI.TEXT, 0.8)
	toast.add_child(_card_toast_label)

	_build_overlay()

## Pantalla de pausa, medio tiempo y final.
func _build_overlay() -> void:
	_overlay_dim = ColorRect.new()
	_overlay_dim.color = Color(0.01, 0.02, 0.06, 0.62)
	_overlay_dim.visible = false
	_pin(_overlay_dim, Control.PRESET_FULL_RECT, 0, 0, 0, 0)
	_overlay_panel = PanelContainer.new()
	_overlay_panel.visible = false
	_overlay_panel.add_theme_stylebox_override("panel", _flat(Color(0.04, 0.06, 0.14, 0.97), 10, 18, UI.ACCENT, 2))
	_overlay_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_pin(_overlay_panel, Control.PRESET_CENTER, -320, -300, 320, 300)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 9)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	_overlay_panel.add_child(box)

	_overlay_title = UI.label("", 22, UI.ACCENT, 1.2, 0.2)
	_overlay_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_overlay_title)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 22)
	box.add_child(head)
	_flag(head, GameData.home_team_id, Vector2(64, 42))
	_overlay_score = UI.label("", 36, UI.TEXT, 1.3, 0.15)
	head.add_child(_overlay_score)
	_flag(head, GameData.away_team_id, Vector2(64, 42))
	_stats_box = VBoxContainer.new()
	_stats_box.add_theme_constant_override("separation", 4)
	box.add_child(_stats_box)

	_sub_box = HBoxContainer.new()
	_sub_box.add_theme_constant_override("separation", 6)
	_sub_box.visible = false
	box.add_child(_sub_box)
	_sub_out_opt = OptionButton.new()
	_sub_in_opt = OptionButton.new()
	for opt: OptionButton in [_sub_out_opt, _sub_in_opt]:
		UI.style_button(opt, 14)
		opt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		opt.clip_text = true
		_sub_box.add_child(opt)
	_btn_sub = UI.button("CAMBIAR (0/3)", 14)
	_btn_sub.pressed.connect(func():
		if _sub_out_opt.item_count > 0 and _sub_in_opt.item_count > 0:
			substitution_requested.emit(_sub_out_opt.get_selected_id(), _sub_in_opt.get_selected_id())
			_refresh_sub_controls(true)
	)
	_sub_box.add_child(_btn_sub)

	_btn_primary = UI.button("REANUDAR PARTIDO", 19, true)
	_btn_primary.pressed.connect(func():
		if MatchState.phase == MatchState.Phase.HALFTIME:
			next_half_requested.emit()
		elif MatchState.phase == MatchState.Phase.FULLTIME and GameData.cup_active:
			next_cup_round_requested.emit()
		else:
			resume_requested.emit()
	)
	box.add_child(_btn_primary)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	_btn_rematch = UI.button("REINICIAR PARTIDO", 16)
	_btn_rematch.pressed.connect(func(): rematch_requested.emit())
	_btn_menu = UI.button("MENÚ PRINCIPAL", 16)
	_btn_menu.pressed.connect(func(): main_menu_requested.emit())
	for b: Button in [_btn_rematch, _btn_menu]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)


## Fila de estadistica: valor local, nombre, valor visita y barra repartida.
class StatBar extends Control:
	var title := ""
	var home := 0
	var away := 0
	var home_color := Color.WHITE
	var away_color := Color.CYAN

	func _init() -> void:
		custom_minimum_size = Vector2(0, 34)

	func _draw() -> void:
		var f := UI.font(0.9)
		var w := size.x
		draw_string(f, Vector2(0, 16), str(home), HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color.WHITE)
		draw_string(f, Vector2(0, 16), str(away), HORIZONTAL_ALIGNMENT_RIGHT, w, 17, Color.WHITE)
		draw_string(f, Vector2(0, 15), title.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, w, 13, Color("93a0c4"))
		var total := home + away
		var share := 0.5 if total == 0 else float(home) / total
		draw_rect(Rect2(0, 23, w, 6), Color(1, 1, 1, 0.14))
		if total > 0:
			draw_rect(Rect2(0, 23, maxf(0.0, w * share - 2.0), 6), home_color)
			draw_rect(Rect2(w * share + 2.0, 23, maxf(0.0, w * (1.0 - share) - 2.0), 6), away_color)


class RadarWidget extends Control:
	var players: Array[Player] = []
	var ball: Ball = null

	func _to_radar(pos: Vector3) -> Vector2:
		var u := (pos.x + PitchBuilder.HALF_LEN) / PitchBuilder.PITCH_LENGTH
		var v := (pos.z + PitchBuilder.HALF_WID) / PitchBuilder.PITCH_WIDTH
		return Vector2(clampf(u, 0.02, 0.98) * size.x, clampf(v, 0.02, 0.98) * size.y)

	func _draw() -> void:
		var w := size.x
		var h := size.y
		# Translucido para no tapar la jugada
		draw_style_box(UI.box(Color(0.03, 0.05, 0.12, 0.45), Color.TRANSPARENT, 0, 8, 0), Rect2(Vector2.ZERO, size))
		var line := Color(1, 1, 1, 0.45)
		draw_rect(Rect2(4, 4, w - 8, h - 8), line, false, 1.0)
		draw_line(Vector2(w * 0.5, 4), Vector2(w * 0.5, h - 4), line, 1.0)
		draw_arc(size * 0.5, h * 0.14, 0.0, TAU, 24, line, 1.0, true)
		for x in [4.0, w - 4.0 - w * 0.14]:
			draw_rect(Rect2(x, h * 0.24, w * 0.14, h * 0.52), line, false, 1.0)

		var c0 := GameData.get_team_primary_color(GameData.home_team_id)
		var c1 := GameData.get_team_primary_color(GameData.away_team_id)
		for p in players:
			if p == null or not is_instance_valid(p) or p.is_sent_off:
				continue
			var pt := _to_radar(p.global_position)
			var col := Color(0.95, 0.85, 0.2) if p.role == Player.Role.GK else (c0 if p.team_side == 0 else c1)
			draw_circle(pt, 4.6, Color(0, 0, 0, 0.9), true, -1.0, true)
			draw_circle(pt, 3.4, col, true, -1.0, true)
			if p.is_controlled or (ball != null and ball.owner_player == p):
				var hi := Color(1.0, 0.35, 0.25) if (p.is_human and p.human_slot == 2) else UI.CYAN
				draw_arc(pt, 6.5, 0.0, TAU, 20, hi, 1.8, true)

		if ball != null and is_instance_valid(ball):
			var bpt := _to_radar(ball.global_position)
			draw_circle(bpt, 3.6, Color.BLACK, true, -1.0, true)
			draw_circle(bpt, 2.4, Color.WHITE, true, -1.0, true)
