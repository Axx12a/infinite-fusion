extends Control

const Puppet = preload("res://puppet.gd")
# 赤陶铸庭 · 曜石鎏金几何风矢量 UI 表面系统
var kind := "frame"
const INDIGO = preload("res://art/indigo.png")
const RIM = preload("res://art/panel_rim.png")
var accent := Color("#c97a4b")
var preview_actor: Dictionary = {}
var preview_clock := 0.0
var preview_scale := 4.8
var preview_anchor := Vector2(0.5, 0.87)

const OBSIDIAN := Color("#1a1924")
const OBSIDIAN_DEEP := Color("#12111a")
const OBSIDIAN_LIGHT := Color("#262434")
const BRONZE_DARK := Color("#664838")
const BRONZE := Color("#9e7556")
const GOLD := Color("#e8b474")
const GOLD_HI := Color("#fae0b4")
const TURQUOISE := Color("#5aa39b")
const SHADOW := Color(0.05, 0.03, 0.06, 0.42)

func _process(dt: float):
	if kind != "rig_preview" or preview_actor.is_empty():
		return
	preview_clock += dt
	Puppet.step_rig(preview_actor, Vector2.ZERO, dt, preview_clock)
	queue_redraw()

func _diamond(c: Vector2, r: float, col: Color):
	draw_colored_polygon(PackedVector2Array([
		c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)
	]), col)

func _chamfer_rect(x: float, y: float, w: float, h: float, c_tl: float, c_tr: float, c_br: float, c_bl: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(x + c_tl, y),
		Vector2(x + w - c_tr, y),
		Vector2(x + w, y + c_tr),
		Vector2(x + w, y + h - c_br),
		Vector2(x + w - c_br, y + h),
		Vector2(x + c_bl, y + h),
		Vector2(x, y + h - c_bl),
		Vector2(x, y + c_tl)
	])

func _outline_poly(pts: PackedVector2Array, col: Color, width := 1.2):
	var closed := pts.duplicate()
	closed.append(pts[0])
	draw_polyline(closed, col, width, true)

func _draw():
	var w := size.x
	var h := size.y

	if kind == "rig_preview":
		if preview_actor.is_empty():
			return
		var actor := preview_actor.duplicate()
		actor.pos = Vector2(w * preview_anchor.x, h * preview_anchor.y)
		Puppet.draw_player(self, actor, null, accent, 0, preview_clock, {}, preview_scale, false, false)
		return

	if kind == "shadow":
		draw_set_transform(size / 2, 0, Vector2(1, h / w))
		draw_circle(Vector2.ZERO, w / 2, Color("#573b365e"), true, -1, true)
		return

	if kind == "ring":
		# 概念图同款古铜青锈裂环合成徽章
		var c := size / 2
		var r_bg := minf(w, h) * 0.48
		var oct := PackedVector2Array()
		for k in 8:
			var a := float(k) * TAU / 8.0 + PI / 8.0
			oct.append(c + Vector2(cos(a), sin(a)) * r_bg)
		draw_colored_polygon(oct, Color("#1b1a26f2"))
		_outline_poly(oct, BRONZE, 1.3)
		Puppet._draw_ring_poly(self, c, 9.5, 14.5, 0.22, 3.05, 14, Color("#d99452"))
		Puppet._draw_ring_poly(self, c, 9.5, 14.5, 3.35, 6.08, 14, TURQUOISE)
		Puppet._draw_ring_poly(self, c, 10.5, 13.8, 0.4, 2.2, 10, GOLD_HI)
		_diamond(c, 3.4, GOLD_HI)
		_diamond(c + Vector2(12.2, 0), 2.0, Color("#faedda"))
		return

	if kind == "menu":
		# 标题页曜石斜切侧栏：带赤陶投影、双层古铜镶边、斜向铸庭光纹与顶部纹章
		var sh_pts := PackedVector2Array([Vector2(0, 0), Vector2(w + 14, 0), Vector2(w - 36, h), Vector2(0, h)])
		draw_colored_polygon(sh_pts, Color(0.14, 0.07, 0.08, 0.34))
		var face := PackedVector2Array([Vector2.ZERO, Vector2(w, 0), Vector2(w - 50, h), Vector2(0, h)])
		draw_colored_polygon(face, Color("#181722fa"))
		# 柔和斜向金属微光暗纹
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, 0), Vector2(w * 0.65, 0), Vector2(w * 0.32, h * 0.42), Vector2(0, h * 0.42)
		]), Color("#36262a3d"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(0, h * 0.72), Vector2(w - 35, h * 0.56), Vector2(w - 50, h), Vector2(0, h)
		]), Color("#26223344"))
		# 右侧双层古铜与赤陶斜边饰条
		draw_colored_polygon(PackedVector2Array([Vector2(w - 6, 0), Vector2(w + 1, 0), Vector2(w - 49, h), Vector2(w - 55, h)]), BRONZE)
		draw_colored_polygon(PackedVector2Array([Vector2(w - 2, 0), Vector2(w + 1, 0), Vector2(w - 49, h), Vector2(w - 51, h)]), GOLD_HI)
		draw_line(Vector2(w - 13, 0), Vector2(w - 62, h), Color(BRONZE_DARK, 0.65), 1.0, true)
		# 顶部赤陶与青锈饰条
		draw_colored_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w - 1, 6), Vector2(0, 6)]), accent)
		draw_colored_polygon(PackedVector2Array([Vector2(0, 12), Vector2(118, 12), Vector2(106, 21), Vector2(0, 21)]), accent)
		_diamond(Vector2(128, 16.5), 4.2, TURQUOISE)
		draw_line(Vector2(138, 16.5), Vector2(w - 32, 16.5), Color(BRONZE, 0.55), 1.0, true)
		return

	if kind == "hud":
		# 顶部玩家状态卡：切角曜石底板 + 投影 + 左侧玩家色竖条 + 鎏金高光边
		var sh := _chamfer_rect(2, 3, w, h, 4, 4, 14, 4)
		draw_colored_polygon(sh, SHADOW)
		var hull := _chamfer_rect(0, 0, w, h, 4, 4, 14, 4)
		draw_colored_polygon(hull, Color("#1a1925f2"))
		# 顶部柔和暖光条
		draw_colored_polygon(PackedVector2Array([
			Vector2(4, 1), Vector2(w - 4, 1), Vector2(w - 4, 16), Vector2(4, 16)
		]), Color("#2e293866"))
		# 左侧玩家专属色能量竖条
		draw_colored_polygon(PackedVector2Array([
			Vector2(1, 5), Vector2(5, 5), Vector2(5, h - 5), Vector2(1, h - 5)
		]), accent)
		_outline_poly(hull, BRONZE_DARK, 1.1)
		draw_line(Vector2(4, 1), Vector2(w - 4, 1), Color(GOLD, 0.55), 1.0, true)
		# 右下斜切亮铜装饰边
		draw_line(Vector2(w - 15, h - 1), Vector2(w - 1, h - 15), accent, 2.2, true)
		_diamond(Vector2(w - 8, 8), 2.4, Color(accent, 0.85))
		return

	if kind == "wave_banner":
		# 左上波次信息横幅
		var sh := _chamfer_rect(2, 2, w, h, 2, 12, 2, 2)
		draw_colored_polygon(sh, SHADOW)
		var hull := _chamfer_rect(0, 0, w, h, 2, 12, 2, 2)
		draw_colored_polygon(hull, Color("#181722dc"))
		draw_colored_polygon(PackedVector2Array([Vector2(0, 2), Vector2(4, 2), Vector2(4, h - 2), Vector2(0, h - 2)]), GOLD)
		_outline_poly(hull, Color(BRONZE, 0.72), 1.0)
		_diamond(Vector2(16, h * 0.5), 4.0, accent)
		_diamond(Vector2(16, h * 0.5), 1.9, GOLD_HI)
		return

	if kind == "skill_dock":
		# 底部技能栏底座托盘
		var sh := _chamfer_rect(2, 2, w, h, 8, 8, 2, 2)
		draw_colored_polygon(sh, SHADOW)
		var hull := _chamfer_rect(0, 0, w, h, 8, 8, 2, 2)
		draw_colored_polygon(hull, Color("#171622e2"))
		draw_colored_polygon(PackedVector2Array([Vector2(8, 1), Vector2(w - 8, 1), Vector2(w - 4, 4), Vector2(4, 4)]), Color(accent, 0.55))
		_outline_poly(hull, Color(BRONZE_DARK, 0.9), 1.0)
		draw_line(Vector2(8, 1), Vector2(w - 8, 1), Color(GOLD, 0.65), 1.0, true)
		return

	if kind == "stage":
		# 构筑界面的雕塑感赤陶铸庭展示台
		var box_pts := _chamfer_rect(0, 0, w, h, 8, 8, 8, 8)
		draw_colored_polygon(box_pts, Color("#191824"))
		# 斜向暖光聚光束
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.04, h * 0.86), Vector2(w * 0.58, h * 0.04), Vector2(w * 0.94, h * 0.04), Vector2(w * 0.36, h * 0.86)
		]), Color("#40313a88"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(w * 0.16, h * 0.86), Vector2(w * 0.66, h * 0.04), Vector2(w * 0.80, h * 0.04), Vector2(w * 0.28, h * 0.86)
		]), Color("#6e4a3d42"))
		# 角色脚下立体赤陶古铜圆台底座
		var ped_c := Vector2(w * 0.5, h * 0.87)
		draw_set_transform(ped_c + Vector2(0, 4), 0.0, Vector2(1.0, 0.30))
		draw_circle(Vector2.ZERO, w * 0.36, Color("#100e17b0"))
		draw_set_transform(ped_c, 0.0, Vector2(1.0, 0.28))
		draw_circle(Vector2.ZERO, w * 0.35, Color("#3a2b30"))
		Puppet._draw_ring_poly(self, Vector2.ZERO, w * 0.29, w * 0.34, 0.0, TAU, 24, Color("#8f6246"))
		Puppet._draw_ring_poly(self, Vector2.ZERO, w * 0.30, w * 0.33, PI * 0.95, TAU - 0.1, 14, GOLD)
		Puppet._draw_ring_poly(self, Vector2.ZERO, w * 0.19, w * 0.21, 0.0, TAU, 20, Color(TURQUOISE, 0.65))
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# 精致暗金内框与四角 L 型角标
		_outline_poly(box_pts, Color(BRONZE_DARK, 0.85), 1.1)
		var m := 12.0
		for corner in [
			[Vector2(8, 18), Vector2(8, 8), Vector2(18, 8)],
			[Vector2(w - 18, 8), Vector2(w - 8, 8), Vector2(w - 8, 18)],
			[Vector2(8, h - 18), Vector2(8, h - 8), Vector2(18, h - 8)],
			[Vector2(w - 18, h - 8), Vector2(w - 8, h - 8), Vector2(w - 8, h - 18)]
		]:
			draw_polyline(PackedVector2Array(corner), Color(GOLD, 0.65), 1.2, true)
		return

	if kind == "detail_card":
		# 构筑 / 合成底部详卡面板
		var pts := _chamfer_rect(0, 0, w, h, 4, 10, 4, 10)
		draw_colored_polygon(pts, Color("#1c1b27f2"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(4, 1), Vector2(w - 10, 1), Vector2(w - 2, 10), Vector2(w - 2, 34), Vector2(2, 34), Vector2(2, 4)
		]), Color("#2e263480"))
		_outline_poly(pts, Color(BRONZE, 0.72), 1.1)
		draw_line(Vector2(6, 1), Vector2(w - 12, 1), Color(GOLD, 0.6), 1.0, true)
		_diamond(Vector2(w - 14, 14), 2.8, Color(accent, 0.85))
		return

	if kind == "divider":
		# 精致古铜菱形分隔线
		if w >= h:
			var cy := h * 0.5
			draw_line(Vector2(0, cy), Vector2(w * 0.5 - 8, cy), Color(BRONZE, 0.65), 1.0, true)
			draw_line(Vector2(w * 0.5 + 8, cy), Vector2(w, cy), Color(BRONZE, 0.65), 1.0, true)
			_diamond(Vector2(w * 0.5, cy), 3.6, GOLD)
		else:
			var cx := w * 0.5
			draw_line(Vector2(cx, 0), Vector2(cx, h * 0.5 - 8), Color(BRONZE, 0.65), 1.0, true)
			draw_line(Vector2(cx, h * 0.5 + 8), Vector2(cx, h), Color(BRONZE, 0.65), 1.0, true)
			_diamond(Vector2(cx, h * 0.5), 3.6, GOLD)
		return

	if kind == "modal_card":
		# 暂停 / 结算 / 设置 / 奖励精致切角浮窗
		var sh := _chamfer_rect(4, 5, w, h, 14, 4, 14, 4)
		draw_colored_polygon(sh, Color(0.04, 0.02, 0.05, 0.55))
		var pts := _chamfer_rect(0, 0, w, h, 14, 4, 14, 4)
		draw_colored_polygon(pts, Color("#1b1a26fa"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(14, 1), Vector2(w - 4, 1), Vector2(w - 1, 4), Vector2(w - 1, 52), Vector2(1, 52), Vector2(1, 14)
		]), Color("#3c282b88"))
		draw_colored_polygon(PackedVector2Array([Vector2(14, 1), Vector2(104, 1), Vector2(96, 6), Vector2(8, 6)]), accent)
		_outline_poly(pts, BRONZE, 1.4)
		draw_line(Vector2(14, 2), Vector2(w - 6, 2), Color(GOLD_HI, 0.45), 1.0, true)
		_diamond(Vector2(w - 16, 16), 3.4, GOLD)
		return

	# 默认主构筑弹窗 ("frame")
	var f_sh := _chamfer_rect(5, 6, w, h, 14, 4, 14, 4)
	draw_colored_polygon(f_sh, Color(0.04, 0.02, 0.05, 0.58))
	var pts := _chamfer_rect(0, 0, w, h, 14, 4, 14, 4)
	draw_colored_polygon(pts, Color("#1c1b27fc"))
	draw_texture_rect(INDIGO, Rect2(3, 12, w - 6, h - 27), true, Color(1, 1, 1, 0.52))
	# 顶部温暖赤陶铸庭饰带
	draw_colored_polygon(PackedVector2Array([
		Vector2(14, 2), Vector2(310, 2), Vector2(256, 66), Vector2(2, 66), Vector2(2, 14)
	]), Color("#543330a6"))
	draw_colored_polygon(PackedVector2Array([Vector2(14, 2), Vector2(112, 2), Vector2(104, 7), Vector2(8, 7)]), accent)
	_diamond(Vector2(124, 4.5), 3.2, TURQUOISE)
	# 双层鎏金内框线与切角饰线
	_outline_poly(pts, BRONZE, 1.5)
	var inner_pts := _chamfer_rect(5, 5, w - 10, h - 10, 10, 2, 10, 2)
	_outline_poly(inner_pts, Color(BRONZE_DARK, 0.65), 1.0)
	draw_line(Vector2(6, 20), Vector2(20, 6), GOLD, 1.2, true)
	draw_line(Vector2(w - 6, h - 20), Vector2(w - 20, h - 6), GOLD, 1.2, true)
	draw_texture_rect(RIM, Rect2(0, 0, w, h), false, Color(1, 1, 1, 0.85))
