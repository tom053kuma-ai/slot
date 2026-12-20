class_name SymbolArt
extends RefCounted
## 図柄を画像なしでコード描画する。画像に差し替えたいときは draw_symbol を書き換える。

static func draw_symbol(ci: CanvasItem, sym: int, r: Rect2) -> void:
	var c := r.get_center()
	var u := minf(r.size.x, r.size.y)
	match sym:
		SlotData.Sym.SEVEN:
			_text(ci, "7", c, int(u * 0.85), Color(0.9, 0.08, 0.1), Color(0.35, 0, 0), 8)
		SlotData.Sym.BAR:
			var br := Rect2(c - Vector2(u * 0.55, u * 0.2), Vector2(u * 1.1, u * 0.4))
			ci.draw_rect(br, Color(0.1, 0.1, 0.1))
			ci.draw_rect(br.grow(-5), Color(0.95, 0.95, 0.95), false, 3.0)
			_text(ci, "BAR", c, int(u * 0.3), Color.WHITE, Color.BLACK, 0)
		SlotData.Sym.BELL:
			var pts := PackedVector2Array()
			var top := c + Vector2(0, -u * 0.32)
			for i in 21:
				var t := float(i) / 20.0
				var ang := PI + t * PI
				pts.append(top + Vector2(cos(ang) * u * 0.18, sin(ang) * u * 0.14 + u * 0.14))
			pts.append(c + Vector2(u * 0.22, u * 0.12))
			pts.append(c + Vector2(u * 0.34, u * 0.24))
			pts.append(c + Vector2(-u * 0.34, u * 0.24))
			pts.append(c + Vector2(-u * 0.22, u * 0.12))
			ci.draw_colored_polygon(pts, Color(1.0, 0.8, 0.1))
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color(0.55, 0.35, 0), 3.0)
			ci.draw_circle(c + Vector2(0, u * 0.3), u * 0.07, Color(0.55, 0.35, 0))
		SlotData.Sym.MELON:
			var center := c + Vector2(0, -u * 0.1)
			ci.draw_arc(center, u * 0.4, 0, PI, 32, Color(0.1, 0.5, 0.15), u * 0.1)
			var pts := PackedVector2Array([center + Vector2(-u * 0.35, 0)])
			for i in 21:
				var ang := PI - PI * float(i) / 20.0
				pts.append(center + Vector2(cos(ang), sin(ang)) * u * 0.35)
			ci.draw_colored_polygon(pts, Color(0.95, 0.2, 0.25))
			for p in [Vector2(-0.15, 0.1), Vector2(0.0, 0.18), Vector2(0.15, 0.1), Vector2(-0.05, 0.06), Vector2(0.08, 0.05)]:
				ci.draw_circle(center + p * u, u * 0.025, Color.BLACK)
		SlotData.Sym.CHERRY:
			var a := c + Vector2(-u * 0.17, u * 0.17)
			var b := c + Vector2(u * 0.17, u * 0.2)
			var stem := c + Vector2(u * 0.1, -u * 0.32)
			ci.draw_line(a, stem, Color(0.15, 0.5, 0.1), 5.0)
			ci.draw_line(b, stem, Color(0.15, 0.5, 0.1), 5.0)
			ci.draw_circle(a, u * 0.15, Color(0.85, 0.05, 0.15))
			ci.draw_circle(b, u * 0.15, Color(0.85, 0.05, 0.15))
			ci.draw_circle(a + Vector2(-u * 0.05, -u * 0.05), u * 0.04, Color(1, 1, 1, 0.7))
			ci.draw_circle(b + Vector2(-u * 0.05, -u * 0.05), u * 0.04, Color(1, 1, 1, 0.7))
		SlotData.Sym.REPLAY:
			var rr := Rect2(c - Vector2(u * 0.6, u * 0.2), Vector2(u * 1.2, u * 0.4))
			ci.draw_rect(rr, Color(0.1, 0.45, 0.9))
			_text(ci, "REPLAY", c, int(u * 0.22), Color.WHITE, Color(0, 0.15, 0.4), 0)

static func _text(ci: CanvasItem, s: String, center: Vector2, size: int, col: Color, outline: Color, outline_size: int) -> void:
	var font := ThemeDB.fallback_font
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var pos := center + Vector2(-w / 2.0, (font.get_ascent(size) - font.get_descent(size)) / 2.0)
	if outline_size > 0:
		ci.draw_string_outline(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline_size, outline)
	ci.draw_string(font, pos, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
