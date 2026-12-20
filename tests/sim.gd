extends SceneTree
## ヘッドレスで大量に回して出目制御と機械割・連チャン分布を確認する。
## godot --headless --path . -s tests/sim.gd
## 7 の目押しは「狙えば揃う」想定（ボーナス成立後は 7 が窓に入れば揃える）で、
## 小役は適当打ち。
const Role := SlotData.Role

func _init() -> void:
	seed(12345)
	var N := 300000
	var g := SlotGame.new()
	g.credit = 1 << 40
	var start := g.credit
	var bad := 0
	var chains := {}
	var renchan_hits := 0
	for i in N:
		var b := g.begin_game()
		if b["one_g"]:
			renchan_hits += 1
		var stopped := {}
		var order := [0, 1, 2]
		order.shuffle()
		for r in order:
			var press := randi() % 21
			var slip := SlotData.choose_slip(r, press, stopped, g.aim, g.allowed)
			stopped[r] = posmod(press - slip, 21)
		var windows := [SlotData.window_at(0, stopped[0]), SlotData.window_at(1, stopped[1]), SlotData.window_at(2, stopped[2])]
		var res := g.finish_game(windows)
		for w in res["wins"]:
			if not (w["role"] in g.allowed) and w["role"] != res["started"]:
				bad += 1
		if res["zone_end"]:
			var c: int = res["chain_result"]
			chains[c] = chains.get(c, 0) + 1
	var bet := N * 3.0
	print("games=%d payout=%.1f%% BIG=1/%.0f REG=1/%.0f 1G連=%d max_chain=%d unflagged_wins=%d" % [
		N, 100.0 + 100.0 * float(g.credit - start) / bet, float(N) / g.big_count, float(N) / g.reg_count,
		renchan_hits, g.max_chain, bad])
	for role in SlotData.DUP_RATE:
		var hits: int = g.rare_hits.get(role, 0)
		var dup: int = g.rare_dup.get(role, 0)
		print("%s: 1/%.0f  ボーナス重複 %.1f%%" % [SlotData.ROLE_NAMES[role], float(N) / max(hits, 1), 100.0 * dup / max(hits, 1)])
	var total_bonus := g.big_count + g.reg_count
	var dup_total := 0
	for role in g.rare_dup: dup_total += g.rare_dup[role]
	print("ボーナスのうちレア役重複: %.1f%%" % (100.0 * dup_total / max(total_bonus, 1)))
	var keys := chains.keys()
	keys.sort()
	var total := 0
	for k in keys: total += chains[k]
	var line := "連チャン分布: "
	for k in keys:
		line += "%d連 %.1f%%  " % [k, 100.0 * chains[k] / total]
	print(line)
	quit()
