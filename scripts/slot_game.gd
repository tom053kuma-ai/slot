class_name SlotGame
extends RefCounted
## 台の中身（メダル・抽選・ボーナス・1G連）。画面とは切り離してあり、
## main.gd とシミュレーション(tests/sim.gd)の両方から同じものを使う。

const Role := SlotData.Role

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

# 1G連・連チャン
var renchan_pending := false # 次ゲーム BIG 確定（BIG終了時に抽選、内緒）
var zone_left := 0           # 連チャンゾーン残りG数
var chain := 0               # 現在の連チャン数
var max_chain := 0
var held_in_chain := false   # 持ち越し中ボーナスが連チャン扱いか
var chain_payout := 0        # 現在の連チャンでの獲得枚数

# 統計（シミュレーション・データ表示用）
var rare_hits := {}          # 役 -> 成立回数
var rare_dup := {}           # 役 -> ボーナス重複回数

func in_bonus() -> bool:
	return bonus_type != Role.NONE

func in_zone() -> bool:
	return zone_left > 0

func can_start() -> bool:
	return replay_next or credit >= SlotData.BET

## レバーオン。戻り値: { "new_bonus": bool, "one_g": bool, "dup": bool }
## dup はレア役とボーナスの重複当選。
func begin_game() -> Dictionary:
	var res := {"new_bonus": false, "one_g": false, "dup": false}
	if replay_next:
		replay_next = false
	else:
		credit -= SlotData.BET
	games += 1

	if in_bonus():
		flag = Role.BELL
	elif renchan_pending:
		renchan_pending = false
		zone_left = 0
		flag = Role.NONE
		bonus_held = Role.BIG
		held_in_chain = true
		res["new_bonus"] = true
		res["one_g"] = true
	else:
		var zone := in_zone()
		flag = SlotData.draw_lottery(bonus_held, zone)
		if flag == Role.BIG or flag == Role.REG:
			bonus_held = flag
			held_in_chain = zone
			res["new_bonus"] = true
			flag = Role.NONE
		elif SlotData.DUP_RATE.has(flag):
			rare_hits[flag] = rare_hits.get(flag, 0) + 1
			if bonus_held == Role.NONE:
				var dup := SlotData.draw_duplicate(flag)
				if dup != Role.NONE:
					rare_dup[flag] = rare_dup.get(flag, 0) + 1
					bonus_held = dup
					held_in_chain = zone
					res["new_bonus"] = true
					res["dup"] = true
		if zone:
			zone_left -= 1

	if flag != Role.NONE:
		aim = flag
		allowed = [flag]
	elif bonus_held != Role.NONE:
		aim = bonus_held
		allowed = [bonus_held]
	else:
		aim = Role.NONE
		allowed = []
	return res

## 全リール停止後の判定。windows は各リールの [上,中,下]。
## 戻り値: wins, pay, replay, started(役), bonus_end(役), zone_end(bool), chain_result(int)
func finish_game(windows: Array) -> Dictionary:
	var wins := SlotData.evaluate(windows)
	var res := {"wins": wins, "pay": 0, "replay": false, "started": Role.NONE,
		"bonus_end": Role.NONE, "zone_end": false, "chain_result": 0, "first_role": Role.NONE}
	var was_bonus := in_bonus()
	if was_bonus:
		bonus_left -= 1

	var pay := 0
	for w in wins:
		var role: int = w["role"]
		match role:
			Role.BELL:
				pay += SlotData.BONUS_BELL_PAY if was_bonus else SlotData.PAY[role]
			Role.MELON, Role.CHERRY:
				pay += SlotData.PAY[role]
			Role.REPLAY:
				replay_next = true
			Role.BIG, Role.REG:
				if role == bonus_held:
					res["started"] = role
		if res["first_role"] == Role.NONE and role != Role.BIG and role != Role.REG:
			res["first_role"] = role
	pay = mini(pay, SlotData.MAX_PAY)
	credit += pay
	res["pay"] = pay
	res["replay"] = replay_next
	if was_bonus:
		chain_payout += pay - SlotData.BET

	if was_bonus and bonus_left <= 0:
		res["bonus_end"] = bonus_type
		if bonus_type == Role.BIG:
			renchan_pending = randf() < SlotData.RENCHAN_RATE
		zone_left = SlotData.ZONE_GAMES
		bonus_type = Role.NONE
	elif not was_bonus and zone_left == 0 and chain > 0 and bonus_held == Role.NONE and not renchan_pending:
		# ゾーンを抜けたら連チャン終了
		res["zone_end"] = true
		res["chain_result"] = chain
		chain = 0

	if res["started"] != Role.NONE:
		_start_bonus(res["started"])
	return res

## 告知ランプを点けるべきか（成立済みで未告知）
func should_announce() -> bool:
	return bonus_held != Role.NONE and not announced

func _start_bonus(role: int) -> void:
	bonus_type = role
	bonus_left = SlotData.BIG_GAMES if role == Role.BIG else SlotData.REG_GAMES
	bonus_held = Role.NONE
	announced = false
	zone_left = 0
	if held_in_chain and chain > 0:
		chain += 1
	else:
		chain = 1
		chain_payout = 0
	max_chain = maxi(max_chain, chain)
	if role == Role.BIG:
		big_count += 1
	else:
		reg_count += 1

const _SAVE_KEYS := ["credit", "games", "big_count", "reg_count", "bonus_held", "bonus_type",
	"bonus_left", "replay_next", "renchan_pending", "zone_left", "chain", "max_chain",
	"held_in_chain", "chain_payout"]

func save(path: String) -> void:
	var cfg := ConfigFile.new()
	for k in _SAVE_KEYS:
		cfg.set_value("slot", k, get(k))
	cfg.save(path)

func load_from(path: String) -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	for k in _SAVE_KEYS:
		if cfg.has_section_key("slot", k):
			set(k, cfg.get_value("slot", k))
	# 旧セーブ（"big"/"reg"）からの移行
	if cfg.has_section_key("slot", "big"):
		big_count = cfg.get_value("slot", "big")
		reg_count = cfg.get_value("slot", "reg", 0)
