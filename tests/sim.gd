extends SceneTree
## ヘッドレスで大量に回して出目制御と機械割を確認する。
## godot --headless --path . -s tests/sim.gd
const Role := SlotData.Role

func _init() -> void:
	seed(12345)
	for r in 3:
		for s in 6:
			print("reel%d %s maxgap=%d" % [r, SlotData.SYM_NAMES[s], SlotData.max_gap(r, s)])
	var N := 200000
	var bet := 0
	var out := 0
	var miss := {}
	var bad := 0
	var bonus_held := Role.NONE
	var bonus_type := Role.NONE
	var bonus_left := 0
	var replay := false
	var bigs := 0
	var regs := 0
	var held_games := 0
	for g in N:
		if not replay:
			bet += 3
		replay = false
		var was_bonus := bonus_type != Role.NONE
		var flag: int
		if was_bonus:
			flag = Role.BELL
		else:
			flag = SlotData.draw_lottery(bonus_held)
			if flag == Role.BIG or flag == Role.REG:
				bonus_held = flag
				flag = Role.NONE
		var aim := flag
		var allowed := [flag] if flag != Role.NONE else []
		if flag == Role.NONE and bonus_held != Role.NONE:
			aim = bonus_held
			allowed = [bonus_held]
			held_games += 1
		var stopped := {}
		var order := [0, 1, 2]
		order.shuffle()
		for r in order:
			var press := randi() % 21
			var slip := SlotData.choose_slip(r, press, stopped, aim, allowed)
			stopped[r] = posmod(press - slip, 21)
		var windows := [SlotData.window_at(0, stopped[0]), SlotData.window_at(1, stopped[1]), SlotData.window_at(2, stopped[2])]
		var wins := SlotData.evaluate(windows)
		var got := {}
		for w in wins:
			got[w["role"]] = true
			if not (w["role"] in allowed):
				bad += 1
		if flag != Role.NONE and not got.has(flag):
			miss[flag] = miss.get(flag, 0) + 1
		if was_bonus:
			bonus_left -= 1
		var pay := 0
		for w in wins:
			match w["role"]:
				Role.BELL: pay += 15 if was_bonus else 8
				Role.MELON: pay += 6
				Role.CHERRY: pay += 2
				Role.REPLAY: replay = true
		out += mini(pay, 15)
		if was_bonus and bonus_left <= 0:
			bonus_type = Role.NONE
		if got.has(Role.BIG) or got.has(Role.REG):
			bonus_type = Role.BIG if got.has(Role.BIG) else Role.REG
			bonus_left = 20 if bonus_type == Role.BIG else 8
			if bonus_type == Role.BIG: bigs += 1
			else: regs += 1
			bonus_held = Role.NONE
	print("games=%d payout=%.1f%% BIG=1/%.0f REG=1/%.0f unflagged_wins=%d" % [N, 100.0 * out / bet, float(N) / max(bigs, 1), float(N) / max(regs, 1), bad])
	print("missed flags (適当打ち): ", miss)
	print("bonus held games (適当打ちで揃うまで): ", held_games, " avg per bonus ", float(held_games) / max(bigs + regs, 1))
	quit()
