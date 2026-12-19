extends Control
## 台全体の進行（メダル・レバー・停止ボタン・ボーナス・告知）を管理する。
## 画面はすべてコードで組み立てている（縦 720x1280 基準）。

const Role := SlotData.Role
const SAVE_PATH := "user://save.cfg"

enum State { IDLE, SPIN }

var state := State.IDLE
var credit := SlotData.START_CREDIT
var games := 0
var big_count := 0
var reg_count := 0

var flag := Role.NONE        # このゲームの小役フラグ
var bonus_held := Role.NONE  # 内部成立中（持ち越し中）のボーナス
var announced := false       # 告知ランプ点灯済みか
var bonus_type := Role.NONE  # 消化中のボーナス
var bonus_left := 0
var replay_next := false
var aim := Role.NONE
var allowed: Array = []
var stop_targets := {}       # リール番号 -> 停止位置
var stops_done := 0
var stops_ready := false

var reels: Array[Reel] = []
var stop_buttons: Array[Button] = []
var lever_button: Button
var refill_button: Button
var lamp: PanelContainer
var lamp_label: Label
var lamp_tween: Tween
var message_label: Label
var credit_label: Label
var pay_label: Label
var game_label: Label
var count_label: Label
var sound: SlotSound

func _ready() -> void:
	randomize()
	_load()
	sound = SlotSound.new()
	add_child(sound)
	_build_ui()
	if bonus_held != Role.NONE:
		# 内部成立を持ち越したまま終了していたら告知ランプを点け直す
		announced = true
		_set_lamp(true)
	_refresh()
	_set_message("レバーを叩いてスタート")

# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	add_child(margin)

	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.add_theme_constant_override("separation", 18)
	margin.add_child(col)

	var title := _label("息抜きスロット", 46, Color(1, 0.82, 0.3))
	col.add_child(title)

	# 告知ランプ + メッセージ
	var top_row := HBoxContainer.new()
	top_row.alignment = BoxContainer.ALIGNMENT_CENTER
	top_row.add_theme_constant_override("separation", 16)
	col.add_child(top_row)
	lamp = PanelContainer.new()
	lamp.custom_minimum_size = Vector2(170, 72)
	lamp_label = _label("BONUS", 34, Color(0.35, 0.3, 0.35))
	lamp.add_child(lamp_label)
	top_row.add_child(lamp)
	message_label = _label("", 28, Color.WHITE)
	message_label.custom_minimum_size = Vector2(440, 72)
	message_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	top_row.add_child(message_label)
	_set_lamp(false)

	# リール窓
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", _box(Color(0.15, 0.1, 0.2), Color(0.95, 0.75, 0.25), 6, 16))
	frame.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	col.add_child(frame)
	var reel_row := HBoxContainer.new()
	reel_row.add_theme_constant_override("separation", 10)
	frame.add_child(reel_row)
	for i in 3:
		var r := Reel.new()
		r.setup(i)
		r.stopped.connect(_on_reel_stopped)
		reel_row.add_child(r)
		reels.append(r)

	# 数値表示
	var info := HBoxContainer.new()
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	info.add_theme_constant_override("separation", 14)
	col.add_child(info)
	credit_label = _counter(info, "CREDIT")
	pay_label = _counter(info, "PAY")
	game_label = _counter(info, "GAME")

	# 停止ボタン
	var stop_row := HBoxContainer.new()
	stop_row.alignment = BoxContainer.ALIGNMENT_CENTER
	stop_row.add_theme_constant_override("separation", 14)
	col.add_child(stop_row)
	for i in 3:
		var b := _button("STOP", Color(0.85, 0.15, 0.2), Vector2(196, 120), 34)
		b.pressed.connect(_stop.bind(i))
		stop_row.add_child(b)
		stop_buttons.append(b)

	# レバー
	lever_button = _button("レバー（3枚BET）", Color(0.2, 0.55, 0.95), Vector2(612, 130), 38)
	lever_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	lever_button.pressed.connect(_lever)
	col.add_child(lever_button)

	refill_button = _button("メダル補充", Color(0.4, 0.4, 0.45), Vector2(300, 70), 26)
	refill_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	refill_button.pressed.connect(_refill)
	col.add_child(refill_button)

	count_label = _label("", 24, Color(0.8, 0.8, 0.9))
	col.add_child(count_label)

	_set_stop_buttons(false)

func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l

func _box(bg: Color, border: Color, border_w: int, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(border_w)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(10)
	return s

func _button(text: String, color: Color, min_size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.add_theme_stylebox_override("normal", _box(color, color.lightened(0.4), 4, 18))
	b.add_theme_stylebox_override("hover", _box(color.lightened(0.1), color.lightened(0.5), 4, 18))
	b.add_theme_stylebox_override("pressed", _box(color.darkened(0.3), color.lightened(0.2), 4, 18))
	b.add_theme_stylebox_override("disabled", _box(color.darkened(0.6), color.darkened(0.3), 4, 18))
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))
	return b

func _counter(parent: Control, caption: String) -> Label:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.05, 0.02, 0.02), Color(0.4, 0.1, 0.1), 3, 10))
	p.custom_minimum_size = Vector2(194, 0)
	var v := VBoxContainer.new()
	v.add_child(_label(caption, 20, Color(0.9, 0.7, 0.7)))
	var value := _label("0", 44, Color(1, 0.25, 0.2))
	v.add_child(value)
	p.add_child(v)
	parent.add_child(p)
	return value

func _set_message(t: String) -> void:
	message_label.text = t

func _set_stop_buttons(on: bool) -> void:
	for i in 3:
		stop_buttons[i].disabled = not on or not reels[i].spinning or reels[i].stopping

func _set_lamp(on: bool) -> void:
	if lamp_tween:
		lamp_tween.kill()
		lamp_tween = null
	lamp.modulate = Color.WHITE
	if on:
		lamp.add_theme_stylebox_override("panel", _box(Color(1, 0.25, 0.4), Color(1, 0.9, 0.3), 5, 36))
		lamp_label.add_theme_color_override("font_color", Color.WHITE)
		lamp_tween = create_tween().set_loops()
		lamp_tween.tween_property(lamp, "modulate", Color(1.4, 1.4, 1.4), 0.25)
		lamp_tween.tween_property(lamp, "modulate", Color.WHITE, 0.25)
	else:
		lamp.add_theme_stylebox_override("panel", _box(Color(0.18, 0.15, 0.2), Color(0.3, 0.25, 0.3), 5, 36))
		lamp_label.add_theme_color_override("font_color", Color(0.35, 0.3, 0.35))

func _refresh() -> void:
	credit_label.text = str(credit)
	game_label.text = str(games)
	count_label.text = "BIG %d回　REG %d回" % [big_count, reg_count]
	lever_button.text = "レバー（リプレイ）" if replay_next else "レバー（3枚BET）"
	lever_button.disabled = state != State.IDLE
	refill_button.visible = state == State.IDLE and credit < SlotData.BET and not replay_next

# ---------------------------------------------------------------- 入力

func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	match event.keycode:
		KEY_SPACE, KEY_ENTER, KEY_DOWN: _lever()
		KEY_Z, KEY_1, KEY_LEFT: _stop(0)
		KEY_X, KEY_2, KEY_UP: _stop(1)
		KEY_C, KEY_3, KEY_RIGHT: _stop(2)

func _lever() -> void:
	if state != State.IDLE:
		return
	if replay_next:
		replay_next = false
	elif credit < SlotData.BET:
		_set_message("メダルが足りません")
		return
	else:
		credit -= SlotData.BET
		sound.play("bet")
	state = State.SPIN
	games += 1
	pay_label.text = "0"
	sound.play("lever")

	# 内部抽選
	var new_bonus := false
	if bonus_type != Role.NONE:
		flag = Role.BELL
	else:
		flag = SlotData.draw_lottery(bonus_held)
		if flag == Role.BIG or flag == Role.REG:
			bonus_held = flag
			new_bonus = true
			flag = Role.NONE
	if flag != Role.NONE:
		aim = flag
		allowed = [flag]
	elif bonus_held != Role.NONE:
		aim = bonus_held
		allowed = [bonus_held]
	else:
		aim = Role.NONE
		allowed = []

	# 先告知（成立ゲームのレバーオンで3割点灯）
	if new_bonus and randf() < 0.3:
		_announce()

	if bonus_type != Role.NONE:
		_set_message("%s 残り %dG" % ["BIG" if bonus_type == Role.BIG else "REG", bonus_left])
	else:
		_set_message("")
	stop_targets.clear()
	stops_done = 0
	stops_ready = false
	for r in reels:
		r.start()
	_refresh()
	_set_stop_buttons(false)
	await get_tree().create_timer(0.3).timeout
	stops_ready = true
	_set_stop_buttons(true)

func _stop(i: int) -> void:
	if state != State.SPIN or not stops_ready:
		return
	var r := reels[i]
	if not r.spinning or r.stopping:
		return
	var slip := SlotData.choose_slip(i, r.press_base(), stop_targets, aim, allowed)
	r.request_stop(slip)
	stop_targets[i] = posmod(r.target, SlotData.STRIPS[i].size())
	sound.play("stop")
	Input.vibrate_handheld(25)
	_set_stop_buttons(true)

func _on_reel_stopped(_r: Reel) -> void:
	stops_done += 1
	if stops_done == 3:
		_finish_game()

func _refill() -> void:
	credit += SlotData.START_CREDIT
	_set_message("メダルを補充しました")
	_refresh()
	_save()

# ---------------------------------------------------------------- 判定

func _finish_game() -> void:
	var windows := []
	for r in reels:
		windows.append(r.window())
	var wins := SlotData.evaluate(windows)

	var was_bonus := bonus_type != Role.NONE
	if was_bonus:
		bonus_left -= 1

	var pay := 0
	var msg := ""
	var started := Role.NONE
	for w in wins:
		var role: int = w["role"]
		var line: Array = SlotData.LINES[w["line"]]
		match role:
			Role.BELL:
				pay += SlotData.BONUS_BELL_PAY if was_bonus else SlotData.PAY[role]
			Role.MELON, Role.CHERRY:
				pay += SlotData.PAY[role]
			Role.REPLAY:
				replay_next = true
			Role.BIG, Role.REG:
				if role != bonus_held:
					continue
				started = role
		for ri in 3:
			var rows: Array[int] = reels[ri].highlight_rows.duplicate()
			rows.append(line[ri])
			reels[ri].set_highlight(rows)
		if msg == "" and role != Role.BIG and role != Role.REG:
			msg = SlotData.ROLE_NAMES[role]
	pay = mini(pay, SlotData.MAX_PAY)
	credit += pay
	pay_label.text = str(pay)

	if pay > 0:
		sound.play("pay")
		_set_message("%s %d枚" % [msg, pay])
	elif replay_next:
		sound.play("replay")
		_set_message("リプレイ")

	if was_bonus and bonus_left <= 0:
		_set_message("ボーナス終了")
		sound.play("end")
		bonus_type = Role.NONE
	elif was_bonus and pay == 0 and not replay_next:
		_set_message("%s 残り %dG" % ["BIG" if bonus_type == Role.BIG else "REG", bonus_left])

	if started != Role.NONE:
		_start_bonus(started)
	elif bonus_held != Role.NONE and not announced:
		_announce()

	state = State.IDLE
	_set_stop_buttons(false)
	_refresh()
	_save()

func _announce() -> void:
	announced = true
	_set_lamp(true)
	sound.play("lamp")
	Input.vibrate_handheld(120)

func _start_bonus(role: int) -> void:
	bonus_type = role
	bonus_left = SlotData.BIG_GAMES if role == Role.BIG else SlotData.REG_GAMES
	bonus_held = Role.NONE
	announced = false
	_set_lamp(false)
	if role == Role.BIG:
		big_count += 1
		_set_message("BIG BONUS！ %dG" % bonus_left)
	else:
		reg_count += 1
		_set_message("REG BONUS！ %dG" % bonus_left)
	sound.play("fanfare")

# ---------------------------------------------------------------- セーブ

func _save() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("slot", "credit", credit)
	cfg.set_value("slot", "games", games)
	cfg.set_value("slot", "big", big_count)
	cfg.set_value("slot", "reg", reg_count)
	cfg.set_value("slot", "bonus_held", bonus_held)
	cfg.set_value("slot", "bonus_type", bonus_type)
	cfg.set_value("slot", "bonus_left", bonus_left)
	cfg.set_value("slot", "replay_next", replay_next)
	cfg.save(SAVE_PATH)

func _load() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	credit = cfg.get_value("slot", "credit", SlotData.START_CREDIT)
	games = cfg.get_value("slot", "games", 0)
	big_count = cfg.get_value("slot", "big", 0)
	reg_count = cfg.get_value("slot", "reg", 0)
	bonus_held = cfg.get_value("slot", "bonus_held", Role.NONE)
	bonus_type = cfg.get_value("slot", "bonus_type", Role.NONE)
	bonus_left = cfg.get_value("slot", "bonus_left", 0)
	replay_next = cfg.get_value("slot", "replay_next", false)
