extends Control
## 台全体の進行（メダル・レバー・停止ボタン・ボーナス・告知）を管理する。
## 画面はすべてコードで組み立てている（縦 720x1280 基準）。

const Role := SlotData.Role
const SAVE_PATH := "user://save.cfg"

enum State { IDLE, SPIN }

var state := State.IDLE
var game := SlotGame.new()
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
var zone_label: Label
var flash: ColorRect
var big_text: Label
var sound: SlotSound

func _ready() -> void:
	randomize()
	game.load_from(SAVE_PATH)
	sound = SlotSound.new()
	add_child(sound)
	_build_ui()
	if game.bonus_held != Role.NONE:
		# 内部成立を持ち越したまま終了していたら告知ランプを点け直す
		game.announced = true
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

	zone_label = _label("", 28, Color(1, 0.55, 0.2))
	zone_label.custom_minimum_size = Vector2(0, 40)
	col.add_child(zone_label)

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

	# 1G連などの全画面演出
	flash = ColorRect.new()
	flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	flash.color = Color(1, 1, 1, 0)
	flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash)
	big_text = _label("", 120, Color(1, 0.9, 0.2))
	big_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	big_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
	big_text.add_theme_color_override("font_outline_color", Color(0.6, 0, 0))
	big_text.add_theme_constant_override("outline_size", 24)
	big_text.modulate.a = 0.0
	add_child(big_text)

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
	credit_label.text = str(game.credit)
	game_label.text = str(game.games)
	count_label.text = "BIG %d回　REG %d回　最高 %d連" % [game.big_count, game.reg_count, game.max_chain]
	lever_button.text = "レバー（リプレイ）" if game.replay_next else "レバー（3枚BET）"
	lever_button.disabled = state != State.IDLE
	refill_button.visible = state == State.IDLE and not game.can_start()
	var z := ""
	if game.chain > 0:
		z = "%d連中（%+d枚）" % [game.chain, game.chain_payout]
		if game.in_zone():
			z += "　連チャンゾーン 残り%dG" % game.zone_left
	zone_label.text = z

func _bonus_text() -> String:
	return "%s 残り %dG" % ["BIG" if game.bonus_type == Role.BIG else "REG", game.bonus_left]

## 画面全体を光らせて大きな文字を出す演出
func _show_big(text: String, color: Color) -> void:
	big_text.text = text
	big_text.pivot_offset = big_text.size / 2.0
	big_text.add_theme_color_override("font_color", color)
	var t := create_tween()
	flash.color = Color(color.r, color.g, color.b, 0.0)
	t.tween_property(flash, "color:a", 0.7, 0.08)
	t.parallel().tween_property(big_text, "modulate:a", 1.0, 0.08)
	t.tween_property(flash, "color:a", 0.0, 0.4)
	for i in 3:
		t.tween_property(big_text, "scale", Vector2(1.08, 1.08), 0.12)
		t.tween_property(big_text, "scale", Vector2.ONE, 0.12)
	t.tween_property(big_text, "modulate:a", 0.0, 0.3)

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
	if not game.can_start():
		_set_message("メダルが足りません")
		return
	if not game.replay_next:
		sound.play("bet")
	state = State.SPIN
	pay_label.text = "0"
	sound.play("lever")
	var b := game.begin_game()

	if b["one_g"]:
		# 1G連：BIG終了直後のレバーオンで告知
		_show_big("1G連!!", Color(1, 0.85, 0.1))
		sound.play("renchan")
		_announce()
	elif b["new_bonus"] and not b["dup"] and (randf() < 0.3 or game.in_zone()):
		# レア役との重複は、レア役を見せてから停止後に告知する
		# 先告知（単独当選は3割、連チャンゾーン中は必ず）
		_announce()

	if game.in_bonus():
		_set_message(_bonus_text())
	elif game.bonus_held != Role.NONE:
		_set_message("7を狙え！")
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
	var slip := SlotData.choose_slip(i, r.press_base(), stop_targets, game.aim, game.allowed)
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
	game.credit += SlotData.START_CREDIT
	_set_message("メダルを補充しました")
	_refresh()
	game.save(SAVE_PATH)

# ---------------------------------------------------------------- 判定

func _finish_game() -> void:
	var windows := []
	for r in reels:
		windows.append(r.window())
	var res := game.finish_game(windows)

	for w in res["wins"]:
		var line: Array = SlotData.LINES[w["line"]]
		for ri in 3:
			var rows: Array[int] = reels[ri].highlight_rows.duplicate()
			rows.append(line[ri])
			reels[ri].set_highlight(rows)

	var pay: int = res["pay"]
	pay_label.text = str(pay)
	if pay > 0:
		sound.play("pay")
		_set_message("%s %d枚" % [SlotData.ROLE_NAMES[res["first_role"]], pay])
	elif res["replay"]:
		sound.play("replay")
		_set_message("リプレイ")
	elif game.in_bonus():
		_set_message(_bonus_text())

	if res["bonus_end"] != Role.NONE:
		_set_message("ボーナス終了　連チャンゾーン突入！")
		sound.play("end")
	if res["zone_end"]:
		_set_message("連チャン終了　%d連" % res["chain_result"])

	if res["started"] != Role.NONE:
		_set_lamp(false)
		var is_big: bool = res["started"] == Role.BIG
		var head := ("BIG BONUS！" if is_big else "REG BONUS！")
		if game.chain > 1:
			head = "%d連目 %s" % [game.chain, head]
			_show_big("%d連!" % game.chain, Color(1, 0.4, 0.2))
		_set_message("%s %dG" % [head, game.bonus_left])
		sound.play("fanfare")
	elif game.should_announce():
		_announce()

	state = State.IDLE
	_set_stop_buttons(false)
	_refresh()
	game.save(SAVE_PATH)

func _announce() -> void:
	game.announced = true
	_set_lamp(true)
	sound.play("lamp")
	Input.vibrate_handheld(120)
