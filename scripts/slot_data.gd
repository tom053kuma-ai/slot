class_name SlotData
extends RefCounted
## 図柄・リール配列・有効ライン・抽選確率・配当をまとめた定義ファイル。
## 台のスペックを変えたいときはここを編集する。

enum Sym { SEVEN, BAR, BELL, MELON, CHERRY, REPLAY }

## 内部抽選で成立するフラグ（役）
enum Role { NONE, REPLAY, BELL, MELON, CHERRY, BIG, REG }

const SYM_NAMES := ["7", "BAR", "ベル", "スイカ", "チェリー", "リプレイ"]
const ROLE_NAMES := ["ハズレ", "リプレイ", "ベル", "スイカ", "チェリー", "BIG", "REG"]

# リール配列（各21コマ）。index が大きいほど下の図柄。
const _7 := Sym.SEVEN
const _B := Sym.BAR
const _L := Sym.BELL
const _W := Sym.MELON
const _C := Sym.CHERRY
const _R := Sym.REPLAY

const STRIPS := [
	[_L, _7, _R, _C, _L, _B, _R, _W, _L, _C, _R, _7, _L, _W, _R, _C, _L, _B, _R, _W, _C],
	[_R, _L, _7, _W, _R, _L, _C, _B, _R, _L, _W, _C, _R, _L, _7, _W, _R, _L, _C, _B, _W],
	[_L, _R, _W, _7, _L, _R, _C, _B, _L, _R, _W, _C, _L, _R, _7, _B, _L, _R, _W, _C, _B],
]

## 有効ライン（各リールの段: 0=上段 1=中段 2=下段）。3枚掛け5ライン。
const LINES := [
	[1, 1, 1],
	[0, 0, 0],
	[2, 2, 2],
	[0, 1, 2],
	[2, 1, 0],
]

## 役ごとの図柄の組み合わせ（左・中・右）
const PATTERNS := {
	Role.BIG: [_7, _7, _7],
	Role.REG: [_7, _7, _B],
	Role.BELL: [_L, _L, _L],
	Role.MELON: [_W, _W, _W],
	Role.CHERRY: [_C, _C, _C],
	Role.REPLAY: [_R, _R, _R],
}

const BET := 3
const MAX_PAY := 15
const MAX_SLIP := 4

## 通常時の配当
const PAY := {
	Role.BELL: 8,
	Role.MELON: 6,
	Role.CHERRY: 2,
}
## ボーナス中のベル配当
const BONUS_BELL_PAY := 15

## ボーナスの消化ゲーム数
const BIG_GAMES := 20
const REG_GAMES := 8

## 通常時の当選確率（1/x）。上から順に抽選範囲を割り当てる。
const ODDS := [
	[Role.BIG, 1000.0],
	[Role.REG, 1200.0],
	[Role.REPLAY, 7.3],
	[Role.BELL, 7.0],
	[Role.MELON, 80.0],
	[Role.CHERRY, 36.0],
]

const START_CREDIT := 500

## 1G連（吉宗風の連チャン）
## BIG終了時にこの確率で「次ゲームでBIG確定」を抽選する。
const RENCHAN_RATE := 0.25
## レア役のボーナス重複当選（レア役を引いたらボーナス期待度アップ）
## 役 -> 重複確率。重複したボーナスのうち BIG の割合は DUP_BIG_SHARE。
const DUP_RATE := {
	Role.CHERRY: 0.06,
	Role.MELON: 0.10,
}
const DUP_BIG_SHARE := 0.65

## ボーナス終了後の連チャンゾーン（BIGが当たりやすい区間）
const ZONE_GAMES := 32
const ZONE_BIG_ODDS := 128.0

static func symbol_at(reel: int, index: int) -> int:
	var s: Array = STRIPS[reel]
	return s[posmod(index, s.size())]

## base コマ目を上段に止めたときの [上, 中, 下]
static func window_at(reel: int, base: int) -> Array:
	return [symbol_at(reel, base), symbol_at(reel, base + 1), symbol_at(reel, base + 2)]

## 図柄の間隔（最大）。MAX_SLIP+1 以下ならどこで押しても任意の段に引き込める。
static func max_gap(reel: int, sym: int) -> int:
	var s: Array = STRIPS[reel]
	var pos: Array[int] = []
	for i in s.size():
		if s[i] == sym:
			pos.append(i)
	if pos.is_empty():
		return 9999
	var gap := 0
	for i in pos.size():
		var nxt: int = pos[(i + 1) % pos.size()] + (s.size() if i == pos.size() - 1 else 0)
		gap = max(gap, nxt - pos[i])
	return gap

static func is_always_reachable(reel: int, sym: int) -> bool:
	return max_gap(reel, sym) <= MAX_SLIP + 1

## 内部抽選。bonus_held が NONE 以外ならボーナスは抽選しない（持ち越し中）。
## in_zone のときは BIG の確率が ZONE_BIG_ODDS に上がる。
static func draw_lottery(bonus_held: int, in_zone := false) -> int:
	var r := randf()
	var acc := 0.0
	for entry in ODDS:
		var odds: float = entry[1]
		if in_zone and entry[0] == Role.BIG:
			odds = ZONE_BIG_ODDS
		acc += 1.0 / odds
		if r < acc:
			var role: int = entry[0]
			if (role == Role.BIG or role == Role.REG) and bonus_held != Role.NONE:
				return Role.NONE
			return role
	return Role.NONE

## レア役成立時の重複ボーナス抽選。戻り値は BIG / REG / NONE。
static func draw_duplicate(role: int) -> int:
	if not DUP_RATE.has(role) or randf() >= DUP_RATE[role]:
		return Role.NONE
	return Role.BIG if randf() < DUP_BIG_SHARE else Role.REG

## 停止出目から揃った役を判定。戻り値: [{ "line": int, "role": int }]
static func evaluate(windows: Array) -> Array:
	var wins := []
	for li in LINES.size():
		var line: Array = LINES[li]
		var syms := [windows[0][line[0]], windows[1][line[1]], windows[2][line[2]]]
		for role in PATTERNS:
			if PATTERNS[role] == syms:
				wins.append({"line": li, "role": role})
	return wins

## 出目制御：reel を押した位置 (slip0 の上段コマ) から何コマ滑らせるか決める。
## stopped は 停止済みリール番号 -> 停止位置(base)。
## aim は今回狙う役、allowed は揃ってもよい役の配列。
static func choose_slip(reel: int, press_base: int, stopped: Dictionary, aim: int, allowed: Array) -> int:
	var best_slip := 0
	var best_score := -INF
	for slip in range(MAX_SLIP + 1):
		var b := press_base - slip
		var windows := {}
		for r in stopped:
			windows[r] = window_at(r, stopped[r])
		windows[reel] = window_at(reel, b)
		var score := -0.01 * slip
		for line in LINES:
			for role in PATTERNS:
				var pat: Array = PATTERNS[role]
				var ok := true
				var unknown: Array[int] = []
				for r in 3:
					if windows.has(r):
						if windows[r][line[r]] != pat[r]:
							ok = false
							break
					else:
						unknown.append(r)
				if not ok:
					continue
				if unknown.is_empty():
					score += 100.0 if role in allowed else -1000.0
				else:
					var reachable := true
					for r in unknown:
						if not is_always_reachable(r, pat[r]):
							reachable = false
					if role == aim:
						score += 100.0 if reachable else 10.0
					elif not (role in allowed):
						score -= 5.0 if reachable else 1.0
		if score > best_score:
			best_score = score
			best_slip = slip
	return best_slip
