class_name Reel
extends Control
## 1本のリール。回転・停止（スベリ）・描画を担当する。

signal stopped(reel: Reel)

const CELL_H := 120.0
const ROWS := 3
const SPEED := 22.0 # コマ/秒（約63回転/分）

var reel_index := 0
var base := 0.0 # 上段に表示されているコマ番号（小数で回転中の位置）
var spinning := false
var stopping := false
var target := 0
var highlight_rows: Array[int] = []
var blink := 0.0

func setup(index: int) -> void:
	reel_index = index
	base = float(randi() % SlotData.STRIPS[index].size())
	clip_contents = true
	custom_minimum_size = Vector2(196, CELL_H * ROWS)

func start() -> void:
	highlight_rows.clear()
	spinning = true
	stopping = false

## スベリ0コマで止まる位置（今から最初に上段に来るコマ）
func press_base() -> int:
	return int(floor(base))

func request_stop(slip: int) -> void:
	target = press_base() - slip
	stopping = true

func stop_base() -> int:
	return posmod(int(round(base)), SlotData.STRIPS[reel_index].size())

func window() -> Array:
	return SlotData.window_at(reel_index, stop_base())

func set_highlight(rows: Array[int]) -> void:
	highlight_rows = rows
	queue_redraw()

func _process(delta: float) -> void:
	if not highlight_rows.is_empty():
		blink += delta
		queue_redraw()
	if not spinning:
		return
	base -= SPEED * delta
	if stopping and base <= float(target):
		base = float(posmod(target, SlotData.STRIPS[reel_index].size()))
		spinning = false
		stopping = false
		stopped.emit(self)
	queue_redraw()

func _draw() -> void:
	var w := size.x
	draw_rect(Rect2(Vector2.ZERO, size), Color(0.98, 0.97, 0.93))
	var fb := floorf(base)
	var frac := base - fb
	for k in range(0, ROWS + 1):
		var y := (float(k) - frac) * CELL_H
		var cell := Rect2(0, y, w, CELL_H)
		SymbolArt.draw_symbol(self, SlotData.symbol_at(reel_index, int(fb) + k), cell.grow(-8))
	if not spinning:
		var on := fmod(blink, 0.5) < 0.3
		for r in highlight_rows:
			if on:
				draw_rect(Rect2(0, r * CELL_H, w, CELL_H), Color(1, 0.9, 0.2, 0.35))
				draw_rect(Rect2(0, r * CELL_H, w, CELL_H).grow(-2), Color(1, 0.6, 0), false, 4.0)
	# 上下の陰影でリールの丸みを表現
	for i in 12:
		var a := 0.35 * (1.0 - float(i) / 12.0)
		draw_rect(Rect2(0, i * 4, w, 4), Color(0, 0, 0, a))
		draw_rect(Rect2(0, size.y - (i + 1) * 4, w, 4), Color(0, 0, 0, a))
