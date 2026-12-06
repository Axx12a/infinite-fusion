extends CanvasLayer

const Build = preload("res://builds.gd")
const PanelArt = preload("res://panel_art.gd")
const INK := Color("#161520")
const INSET := Color("#232130")
const SOCKET := Color("#15141f")
const COPPER := Color("#8a6852")
const BRONZE_DIM := Color("#5c4437")
const GOLD := Color("#ebb778")
const GOLD_HI := Color("#fce4b8")
const PAPER := Color("#faf0df")
const MUTED := Color("#b8aa9e")
const TEAL := Color("#65b0a8")
const TABS = ["装备", "天赋", "技能", "合成"]
const ROLE_SUBS = ["近战剑盾", "远程弓矢", "元素法术"]
const KEY_NAMES = [["1", "2", "3", "4"], ["N1", "N2", "N3", "N4"], ["7", "8", "9", "0"], ["Z", "X", "C", "V"]]

var game
var root := Control.new()
var surface: Control
var regular: Font
var serif: Font
var icons := {}
var health_bars := []
var mana_bars := []
var hp_labels := []
var mp_labels := []
var statuses := []
var hud_avatars := []
var cast_keys := []
var objective: Label
var notice: Label
var owner_index := 0
var tab := 0
var slot := 0
var selected := 0
var filter := -1
var page := 0
var materials: Array = [0, 0]
var active_material := 0
var message := ""
var ai_name := ""
var ai_focus := ""
var ai_wait := false
var ai_sequence := 0
var requests := HTTPRequest.new()

func setup(host):
	game = host
	add_child(root)
	surface = root
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bundled: Font = load("res://art/font_sc.ttf")
	if OS.has_feature("web") and bundled != null:
		regular = bundled
		serif = bundled
	else:
		var r_sys := SystemFont.new()
		r_sys.font_names = PackedStringArray(["Microsoft YaHei UI", "Noto Sans CJK SC", "Noto Sans SC", "Droid Sans Fallback", "sans-serif"])
		if bundled != null:
			r_sys.fallbacks = [bundled]
		var s_sys := SystemFont.new()
		s_sys.font_names = PackedStringArray(["SimSun", "Noto Serif CJK SC", "Noto Serif SC", "serif"])
		if bundled != null:
			s_sys.fallbacks = [bundled]
		regular = r_sys
		serif = s_sys
	add_child(requests)
	requests.timeout = 12
	for row in Build.ITEMS:
		if not icons.has(row[3]):
			icons[row[3]] = load("res://art/i_" + row[3] + ".png")

func clear():
	surface = root
	for node in root.get_children():
		node.queue_free()

func place(node: Control, x: float, y: float, w: float, h: float):
	node.position = Vector2(x, y)
	node.size = Vector2(w, h)
	surface.add_child(node)

func art(kind: String, x, y, w, h, accent := Color("#c97a4b")):
	var a = PanelArt.new()
	a.kind = kind
	a.accent = accent
	a.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(a, x, y, w, h)
	return a

func compact_layer(factor: float):
	var layer := Control.new()
	layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(layer, 640.0 * (1.0 - factor), 360.0 * (1.0 - factor), 1280.0, 720.0)
	layer.scale = Vector2.ONE * factor
	surface = layer

func style(bg: Color, edge: Color, width := 1, chamfer := 7, elevated := false) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = edge
	s.set_border_width_all(width)
	s.corner_radius_top_left = 2
	s.corner_radius_top_right = chamfer
	s.corner_radius_bottom_left = chamfer
	s.corner_radius_bottom_right = 2
	s.corner_detail = 1
	if elevated:
		s.shadow_color = Color(0.04, 0.02, 0.05, 0.45)
		s.shadow_size = 3
		s.shadow_offset = Vector2(0, 2)
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		s.set_content_margin(side, 6)
	return s

func box(x, y, w, h, bg := INK, edge := COPPER, width := 1, chamfer := 6):
	var panel := Panel.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", style(bg, edge, width, chamfer))
	place(panel, x, y, w, h)
	return panel

func label(value, x, y, w, h, px := 18, color := PAPER, heading := false, center := false) -> Label:
	var l := Label.new()
	l.text = str(value)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", serif if heading else regular)
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", color)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if center else HORIZONTAL_ALIGNMENT_LEFT
	l.clip_text = true
	place(l, x, y, w, h)
	return l

func pill(value: String, x, y, w, h, bg: Color, edge: Color, color := PAPER, px := 13) -> Label:
	box(x, y, w, h, bg, edge, 1, 4)
	return label(value, x + 2, y, w - 4, h, px, color, false, true)

func button(value, x, y, w, h, action: Callable, active := false, px := 17, icon: Texture2D = null) -> Button:
	var b := Button.new()
	b.text = value
	b.icon = icon
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", mini(36, int(h) - 8))
	b.add_theme_font_override("font", regular)
	b.add_theme_font_size_override("font_size", px)
	b.add_theme_color_override("font_color", GOLD_HI if active else PAPER)
	b.add_theme_color_override("font_hover_color", GOLD_HI)
	b.add_theme_color_override("font_disabled_color", Color("#7c7274"))
	var n_bg := Color("#6b3c25") if active else Color("#242230")
	var n_edge := GOLD if active else COPPER
	b.add_theme_stylebox_override("normal", style(n_bg, n_edge, 2 if active else 1, 7, true))
	b.add_theme_stylebox_override("hover", style(Color("#824a2e") if active else Color("#342e40"), GOLD_HI if active else GOLD, 2 if active else 1, 7, true))
	b.add_theme_stylebox_override("pressed", style(Color("#542f1e"), GOLD_HI, 2, 7, false))
	b.add_theme_stylebox_override("disabled", style(Color("#1d1b26"), BRONZE_DIM, 1, 7, false))
	b.add_theme_stylebox_override("focus", style(Color.TRANSPARENT, GOLD, 1, 7, false))
	b.focus_mode = Control.FOCUS_ALL
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(action)
	b.clip_text = true
	place(b, x, y, w, h)
	return b

func tab_button(value: String, x, y, w, h, action: Callable, active: bool) -> Button:
	var b := button(value, x, y, w, h, action, active, 18)
	if active:
		b.add_theme_stylebox_override("normal", style(Color("#4d3228"), GOLD, 1, 6, false))
		box(x + 8, y + h - 3, w - 16, 3, GOLD_HI, GOLD_HI, 0, 1)
	else:
		b.add_theme_stylebox_override("normal", style(Color("#1f1d2a"), Color(BRONZE_DIM, 0.7), 1, 6, false))
	return b

func image(tex: Texture2D, x, y, w, h, cover := false):
	var view := TextureRect.new()
	view.texture = tex
	view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	place(view, x, y, w, h)
	return view

func _mini_actor(role: int, build = null, lv := 1) -> Dictionary:
	return {
		"role": role, "build": build, "rig": game.Puppet.init_rig(role), "pos": Vector2.ZERO, "dir": Vector2.RIGHT,
		"hp": 100.0, "mp": 70.0, "xp": 0, "lv": lv, "cd": [0.0, 0.0, 0.0, 0.0], "auto": 0.0, "shield": 0.0,
		"hurt": 0.0, "revive": 0.0, "walk": 0.0, "stride": 0.0, "step": 0.0, "pace": 1.0,
		"act": "", "act_t": 0.0, "act_hit": 0.0, "act_dur": 0.0, "act_fired": true, "act_slot": -1, "act_foe": {}, "act_traits": {}, "pop": 0.0
	}

func menu():
	game.phase = "menu"
	clear()
	game.rewards.clear()
	game.camera.position = game.Terrain.CENTER
	game.camera.zoom = Vector2.ONE * 2.15
	game.camera.force_update_scroll()
	game.sync_menu_party()
	art("menu", 0, 0, 520, 720, Color("#ba5b3b"))
	label("赤陶铸庭   ·   无尽守波", 54, 52, 390, 30, 18, GOLD)
	var title_sh := label("无限合成", 51, 88, 420, 96, 72, Color("#0a0810a8"), true)
	title_sh.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label("无限合成", 48, 85, 420, 96, 72, PAPER, true)
	art("divider", 52, 188, 386, 12)
	label("组建小队", 54, 214, 175, 38, 22, PAPER, true)
	button("−", 268, 214, 42, 38, func(): resize_team(-1), false, 20)
	pill("%d 人" % game.party.size(), 316, 214, 72, 38, SOCKET, BRONZE_DIM, GOLD_HI, 18)
	button("＋", 394, 214, 42, 38, func(): resize_team(1), false, 20)
	for i in game.party.size():
		var cy: int = 274 + i * 58
		var role: int = game.party[i]
		var col: Color = game.COLORS[i]
		var card := button("", 52, cy, 386, 50, func(): cycle_role(i), false, 18)
		card.add_theme_stylebox_override("normal", style(Color("#201e2cf0"), Color(BRONZE_DIM, 0.95), 1, 8, true))
		card.add_theme_stylebox_override("hover", style(Color("#2d293bf5"), GOLD, 1, 8, true))
		# 左侧玩家色饰条 + 头像框
		box(54, cy + 6, 4, 38, col, col, 0, 1)
		label("P%d" % (i + 1), 65, cy + 8, 34, 34, 17, col, true, true)
		box(103, cy + 5, 40, 40, SOCKET, Color(col, 0.72), 1, 5)
		var badge = art("rig_preview", 103, cy + 5, 40, 40, col)
		badge.clip_contents = true
		badge.preview_scale = 0.96
		badge.preview_anchor = Vector2(0.46 if role == 0 else 0.5, 0.92)
		badge.preview_actor = _mini_actor(role)
		label(Build.ROLES[role], 155, cy + 4, 130, 26, 19, PAPER, true)
		label(ROLE_SUBS[role], 155, cy + 27, 150, 18, 12, MUTED)
		pill("切换 ›", 358, cy + 12, 68, 26, Color("#2a2636"), Color(COPPER, 0.75), GOLD, 13)
	var start := button("进入铸庭    →", 52, 536, 386, 58, game.start_run, true, 23)
	start.grab_focus()
	button("操作与设置", 52, 610, 176, 42, options, false, 16)
	pill("本地同屏  ·  1–4 人", 240, 610, 198, 42, Color("#1a1924cc"), BRONZE_DIM, MUTED, 15)
	game.queue_redraw()

func resize_team(delta: int):
	if delta > 0 and game.party.size() < 4:
		game.party.append(game.party.size() % 3)
	if delta < 0 and game.party.size() > 1:
		game.party.pop_back()
	menu()

func cycle_role(i: int):
	game.party[i] = (game.party[i] + 1) % 3
	menu()

func options():
	clear()
	art("modal_card", 140, 66, 1000, 590, Color("#ba5b3b"))
	label("操作与设置", 186, 86, 650, 52, 34, PAPER, true)
	button("返回", 974, 92, 118, 38, menu)
	art("divider", 186, 146, 906, 10)
	label("默认奔跑。P1–P4 慢走键为 Shift / Ctrl / U / R；轻推摇杆可慢走。", 186, 166, 908, 36, 17, PAPER)
	box(186, 210, 906, 86, SOCKET, BRONZE_DIM, 1, 6)
	label("键盘　P1   WASD / 1234　　　 P2   方向键 / 小键盘 1234", 206, 218, 868, 34, 16, PAPER)
	label("　　　P3   IJKL / 7890　　　　 P4   TFGH / ZXCV", 206, 252, 868, 34, 16, PAPER)
	label("手柄　左摇杆移动，四个面键施法。Tab / B 打开构筑，Esc 暂停或返回，F11 全屏。", 186, 306, 908, 36, 16, MUTED)
	label("靠近敌人自动普攻，靠近倒地队友可救援。每四波挑战首领，清场后每人选一个天赋。", 186, 342, 908, 34, 15, MUTED)
	label("AI 合成服务地址（可选）", 186, 398, 615, 32, 17, GOLD)
	var endpoint := LineEdit.new()
	endpoint.text = game.ai_endpoint
	endpoint.placeholder_text = "https://你的服务地址/fusion"
	endpoint.add_theme_font_override("font", regular)
	endpoint.add_theme_stylebox_override("normal", style(SOCKET, COPPER, 1, 6))
	place(endpoint, 186, 438, 650, 44)
	var toggle := CheckButton.new()
	toggle.text = "音效"
	toggle.add_theme_font_override("font", regular)
	toggle.button_pressed = game.sound_enabled
	place(toggle, 858, 438, 160, 44)
	var save_status := label("", 392, 548, 680, 50, 15, MUTED)
	button("保存并返回", 186, 548, 188, 50, func():
		if game.set_options(endpoint.text, toggle.button_pressed):
			menu()
		else:
			save_status.text = "设置已在本次生效；用户目录和游戏目录均不可写。"
	, true, 18)

func bar(x, y, w, color: Color, h := 14) -> ProgressBar:
	var b := ProgressBar.new()
	b.show_percentage = false
	b.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_theme_stylebox_override("background", style(Color("#12111b"), Color("#56433c"), 1, 3))
	b.add_theme_stylebox_override("fill", style(color, Color(color.lightened(0.25), 0.8), 1, 3))
	place(b, x, y, w, h)
	return b

func battle():
	clear()
	health_bars.clear()
	mana_bars.clear()
	hp_labels.clear()
	mp_labels.clear()
	statuses.clear()
	hud_avatars.clear()
	cast_keys.clear()
	var count: int = game.players.size()
	var lane := 1170.0 / count
	for i in count:
		var p: Dictionary = game.players[i]
		var col: Color = game.COLORS[i]
		var x := 16.0 + i * lane
		art("hud", x, 10, 254, 62, col)
		# 左侧微型角色实景头像框
		box(x + 11, 18, 44, 44, SOCKET, Color(col, 0.78), 1, 5)
		var av = art("rig_preview", x + 11, 18, 44, 44, col)
		av.clip_contents = true
		av.preview_scale = 1.02
		av.preview_anchor = Vector2(0.45 if p.role == 0 else 0.5, 0.92)
		av.preview_actor = _mini_actor(p.role, p.build, p.lv)
		hud_avatars.append(av)
		label("P%d %s" % [i + 1, Build.ROLES[p.role]], x + 62, 12, 92, 18, 13, PAPER, true)
		var st_lbl := label("", x + 148, 12, 92, 18, 11, col)
		st_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		statuses.append(st_lbl)
		health_bars.append(bar(x + 62, 32, 180, Color("#cc4d3f"), 15))
		var h_lbl := label("", x + 62, 31, 180, 16, 11, Color.WHITE, false, true)
		h_lbl.add_theme_constant_override("outline_size", 3)
		h_lbl.add_theme_color_override("font_outline_color", INK)
		hp_labels.append(h_lbl)
		mana_bars.append(bar(x + 62, 50, 166, Color("#3e87ad"), 15))
		var m_lbl := label("", x + 62, 49, 166, 16, 11, Color.WHITE, false, true)
		m_lbl.add_theme_constant_override("outline_size", 3)
		m_lbl.add_theme_color_override("font_outline_color", INK)
		mp_labels.append(m_lbl)
		# 整张卡片可点击打开构筑
		var click_card := Button.new()
		click_card.flat = true
		click_card.focus_mode = Control.FOCUS_NONE
		click_card.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		click_card.tooltip_text = "点击打开 P%d %s 的构筑" % [i + 1, Build.ROLES[p.role]]
		click_card.add_theme_stylebox_override("hover", style(Color(1.0, 0.92, 0.8, 0.08), Color(GOLD, 0.65), 1, 6))
		click_card.pressed.connect(func(): open_build(i))
		place(click_card, x, 10, 254, 62)

		# 底部技能托盘与键帽
		cast_keys.append([])
		var left := x + (lane - 178.0) * 0.5
		art("skill_dock", left - 42, 648, 224, 64, col)
		pill("P%d" % (i + 1), left - 35, 661, 29, 26, SOCKET, Color(col, 0.8), col, 12)
		for j in 4:
			var id: int = p.build.slots[2][j]
			var icon: Texture2D = icons[p.build.bag[id].icon] if id else null
			var sx := left + j * 44
			var key := button("", sx, 654, 40, 40, func(): game.cast(i, j), false, 14, icon)
			key.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			key.add_theme_constant_override("icon_max_width", 30)
			key.add_theme_stylebox_override("normal", style(SOCKET, Color(COPPER, 0.9), 1, 5, false))
			key.add_theme_stylebox_override("hover", style(Color("#2d2838"), GOLD, 1, 5, false))
			key.tooltip_text = p.build.bag[id].name if id else "空槽"
			cast_keys[i].append(key)
			var clock_label := label("", sx, 654, 40, 40, 16, GOLD_HI, true, true)
			clock_label.add_theme_constant_override("outline_size", 4)
			clock_label.add_theme_color_override("font_outline_color", INK)
			key.set_meta("cooldown_label", clock_label)
			pill(KEY_NAMES[i][j], sx + 4, 696, 32, 14, Color("#12111b"), Color(BRONZE_DIM, 0.8), MUTED, 10)

	# 右下角精致古铜青锈合成徽章按钮
	var fuse := button("", 1208, 644, 54, 54, func(): open_build(mini(owner_index, count - 1), 3))
	fuse.add_theme_stylebox_override("normal", style(Color.TRANSPARENT, Color.TRANSPARENT, 0, 8, false))
	fuse.add_theme_stylebox_override("hover", style(Color(GOLD, 0.14), GOLD, 1, 10, false))
	fuse.tooltip_text = "打开合成（Tab / B）"
	art("ring", 1208, 644, 54, 54)
	pill("合成", 1212, 697, 46, 15, Color("#171622e0"), BRONZE_DIM, GOLD, 11)

	# 右上角暂停按钮
	button("Ⅱ", 1220, 14, 42, 40, pause_menu, false, 17)

	# 左上角波次信息横幅
	art("wave_banner", 16, 78, 368, 30, Color("#cc653d"))
	objective = label("", 38, 78, 336, 30, 14, PAPER)

	notice = label("", 290, 566, 700, 42, 22, GOLD_HI, true, true)
	notice.add_theme_constant_override("outline_size", 5)
	notice.add_theme_color_override("font_outline_color", INK)
	refresh_hud()

func refresh_hud():
	for i in game.players.size():
		var p: Dictionary = game.players[i]
		health_bars[i].value = p.hp
		mana_bars[i].value = p.mp
		var hp_val: int = 0 if p.hp <= 0.0 else clampi(ceili(p.hp), 1, 100)
		var mp_val: int = clampi(floori(p.mp), 0, 100)
		hp_labels[i].text = "HP %d / 100" % hp_val
		mp_labels[i].text = "MP %d / 100" % mp_val
		statuses[i].text = "Lv.%d · %d/%d" % [p.lv, p.xp, p.lv + 2] if p.hp > 0 else "等待救援"
		for j in 4:
			var b: Button = cast_keys[i][j]
			var cd: Label = b.get_meta("cooldown_label")
			cd.text = str(ceili(p.cd[j])) if p.cd[j] > 0 else ""
			b.modulate = Color("#8f878a") if p.cd[j] > 0 or p.mp < 12 else Color.WHITE
	var encounter := "守炉甲虫" if game.is_boss_wave() else "窑甲虫群"
	var status := "余敌 %d" % (game.wave_left + game.bugs.size())
	for foe in game.bugs:
		if foe.boss:
			status += "  ·  首领 %d%%" % ceili(foe.hp * 100.0 / foe.max)
			break
	objective.text = "第 %d 波  /  %s  ·  %s" % [game.wave, encounter, status]
	notice.text = game.note if game.note_time > 0 else ""

func reward_view():
	clear()
	var picked := 0
	for pad in game.rewards:
		if pad.picked != 0:
			picked += 1
	art("modal_card", 422, 14, 436, 76, Color("#c97242"))
	label("第 %d 波已守住   ·   %d / %d 人已选" % [game.wave, picked, game.players.size()], 436, 20, 408, 22, 13, GOLD, false, true)
	label("选择你的天赋", 436, 42, 408, 38, 25, PAPER, true, true)
	button("Ⅱ", 1220, 14, 42, 40, pause_menu, false, 17)
	for i in game.rewards.size():
		var pad: Dictionary = game.rewards[i]
		var p: Dictionary = game.players[i]
		var at: Vector2 = game.get_canvas_transform() * pad.center
		var x := at.x - 170
		var y := at.y - 62
		var tint: Color = game.COLORS[i]
		art("modal_card", x, y, 340, 124, tint)
		box(x + 2, y + 8, 4, 24, tint, tint, 0, 1)
		label("P%d  %s" % [i + 1, Build.ROLES[p.role]], x + 14, y + 6, 149, 26, 16, tint, true)
		var status := "选中即装入" if 0 in p.build.slots[1] else "天赋槽满 · 入公用背包"
		if pad.picked:
			status = "已装入" if p.build.equipped_self(pad.picked) else "已收入公用背包"
		var caption := label(status, x + 152, y + 6, 174, 26, 12, MUTED)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if pad.picked:
			var item: Dictionary = p.build.bag[pad.picked]
			box(x + 26, y + 44, 54, 54, SOCKET, GOLD, 1, 6)
			image(icons[item.icon], x + 31, y + 49, 44, 44)
			label(item.name, x + 94, y + 42, 224, 34, 22, GOLD_HI, true)
			label("等待其余玩家选择…", x + 95, y + 78, 220, 22, 13, MUTED)
			continue
		for k in pad.choices.size():
			var entry: Array = Build.ITEMS[pad.choices[k]]
			var left: float = x + 10 + k * 108
			var card := button("", left, y + 36, 102, 78, game.choose_talent.bind(i, k))
			card.focus_mode = Control.FOCUS_NONE
			card.tooltip_text = entry[0] + " · " + Build.INFO[entry[4]]
			image(icons[entry[3]], left + 38, y + 40, 26, 26)
			pill(KEY_NAMES[i][k], left + 5, y + 39, 22, 17, SOCKET, Color(tint, 0.7), tint, 11)
			label(entry[0], left + 2, y + 66, 98, 22, 16, PAPER, true, true)
			label(Build.INFO[entry[4]], left + 2, y + 88, 98, 19, 11, MUTED, false, true)
	art("wave_banner", 354, 662, 572, 36, GOLD)
	label("鼠标点选   /   各自前三个技能键   /   手柄 A、B、X", 364, 662, 552, 36, 14, PAPER, false, true)

func pause_menu():
	if game.phase not in ["reward", "play"]:
		return
	game.paused_from = game.phase
	game.phase = "pause"
	game.fingers.clear()
	clear()
	box(0, 0, 1280, 720, Color("#0d0b1485"), Color.TRANSPARENT, 0, 0)
	art("modal_card", 432, 200, 416, 308, Color("#c97242"))
	label("暂停", 464, 226, 352, 56, 36, PAPER, true, true)
	art("divider", 482, 286, 316, 10)
	button("继续选择" if game.paused_from == "reward" else "继续战斗", 498, 318, 284, 52, resume, true, 19)
	button("返回标题", 498, 392, 284, 48, menu, false, 18)

func resume():
	game.phase = game.paused_from
	if game.phase == "reward":
		reward_view()
	else:
		battle()

func result():
	clear()
	box(0, 0, 1280, 720, Color("#0d0b1485"), Color.TRANSPARENT, 0, 0)
	art("modal_card", 360, 168, 560, 376, Color("#c95a3d"))
	label("赤陶铸庭   /   第 %d 波" % game.wave, 406, 198, 468, 32, 18, GOLD, false, true)
	label("小队倒下了", 396, 244, 488, 72, 46, PAPER, true, true)
	art("divider", 420, 324, 440, 10)
	label("守住 %d 波   ·   队伍等级 %d   ·   %d 人同屏" % [game.wave - 1, game.players[0].lv, game.players.size()], 392, 346, 496, 38, 18, MUTED, false, true)
	button("再次挑战", 424, 428, 196, 54, game.start_run, true, 19)
	button("返回标题", 660, 428, 196, 54, menu, false, 19)

func reset_choice():
	slot = 0
	selected = 0
	filter = -1
	page = 0
	materials = [0, 0]
	active_material = 0
	invalidate_ai()
	message = ""

func invalidate_ai():
	ai_sequence += 1
	ai_wait = false
	ai_name = ""
	ai_focus = ""
	if requests.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		requests.cancel_request()
	for connection in requests.request_completed.get_connections():
		requests.request_completed.disconnect(connection.callable)

func open_build(who: int, which := 0):
	if game.phase != "play":
		return
	owner_index = who
	tab = which
	game.phase = "build"
	game.fingers.clear()
	reset_choice()
	panel()

func close_build():
	invalidate_ai()
	game.phase = "play"
	battle()

func switch_tab(i: int):
	tab = i
	reset_choice()
	panel()

func switch_owner():
	owner_index = (owner_index + 1) % game.players.size()
	reset_choice()
	panel()

func panel():
	battle()
	box(0, 0, 1280, 720, Color("#0d0b1482"), Color.TRANSPARENT, 0, 0)
	var blocker := Button.new()
	blocker.flat = true
	for group in cast_keys:
		for key in group:
			key.focus_mode = Control.FOCUS_NONE
	for child in root.get_children():
		if child is Button:
			child.focus_mode = Control.FOCUS_NONE
	blocker.focus_mode = Control.FOCUS_NONE
	blocker.mouse_default_cursor_shape = Control.CURSOR_ARROW
	blocker.add_theme_stylebox_override("hover", StyleBoxEmpty.new())
	place(blocker, 0, 0, 1280, 720)
	compact_layer(0.86)
	art("frame", 92, 74, 1096, 572, Color("#c47546"))
	label("构筑", 122, 88, 118, 50, 38, PAPER, true)
	var p: Dictionary = game.players[owner_index]
	var p_col: Color = game.COLORS[owner_index]
	var sw_btn := button("   P%d  %s   ›" % [owner_index + 1, Build.ROLES[p.role]], 242, 96, 174, 38, switch_owner, false, 17)
	sw_btn.add_theme_stylebox_override("normal", style(Color("#242232"), Color(p_col, 0.8), 1, 7, true))
	box(245, 103, 4, 24, p_col, p_col, 0, 1)
	button("×", 1128, 92, 40, 38, close_build, false, 22)
	for i in 4:
		var nav := tab_button(TABS[i], 122 + i * 102, 152, 94, 36, func(): switch_tab(i), i == tab)
		if i == tab and Input.get_connected_joypads().size() > 0:
			nav.grab_focus()
	art("divider", 118, 196, 1044, 10)
	if tab == 3:
		fusion_view(p.build)
	else:
		loadout(p)
	if not message.is_empty():
		pill(message, 122, 604, 1036, 28, Color("#241e27e0"), Color(GOLD, 0.65), GOLD_HI, 14)

func loadout(p: Dictionary):
	var b = p.build
	var slots: Array = b.slots[tab]
	var p_col: Color = game.COLORS[owner_index]
	label(["角色穿戴", "当前天赋", "当前技能"][tab], 126, 212, 300, 32, 21, PAPER, true)
	art("stage", 206, 252, 248, 250, p_col)
	var rig_view = art("rig_preview", 206, 252, 248, 250, p_col)
	rig_view.clip_contents = true
	rig_view.preview_scale = 4.45 if p.role == 0 else 5.0
	rig_view.preview_anchor = Vector2(0.43 if p.role == 0 else 0.5, 0.86)
	rig_view.preview_actor = _mini_actor(p.role, p.build, p.lv)
	label("Lv.%d   %s" % [p.lv, Build.ROLES[p.role]], 206, 508, 248, 32, 22, PAPER, true, true)
	# 精致四维属性胶囊条
	pill("攻 +%d" % roundi(b.bonus("power")), 130, 548, 94, 28, SOCKET, Color("#8a5740"), Color("#f7be83"), 13)
	pill("甲 +%d" % roundi(b.bonus("armor")), 230, 548, 94, 28, SOCKET, Color("#56707d"), Color("#b8d7e6"), 13)
	pill("速 +%d" % roundi(b.bonus("haste")), 330, 548, 94, 28, SOCKET, Color("#5a7d6c"), Color("#b4e3c8"), 13)
	pill("蓝 +%d" % roundi(b.bonus("mana")), 430, 548, 94, 28, SOCKET, Color("#4c688c"), Color("#9fc7f7"), 13)

	var half := ceili(slots.size() / 2.0)
	for i in slots.size():
		var id: int = slots[i]
		var name_slot: String = Build.PARTS[i] if tab == 0 else ("%s %d" % [TABS[tab], i + 1])
		var x := 124 if i < half else 468
		var y := 252 + (i % half) * 82
		var is_sel: bool = (slot == i)
		var sbtn := button("＋" if id == 0 else "", x, y, 68, 56, func(): slot = i; selected = 0; page = 0; message = ""; panel(), is_sel, 22, icons[b.bag[id].icon] if id else null)
		sbtn.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sbtn.add_theme_constant_override("icon_max_width", 40)
		if not is_sel:
			sbtn.add_theme_stylebox_override("normal", style(SOCKET, GOLD if id != 0 else BRONZE_DIM, 1, 6, false))
		if id != 0 and int(b.bag[id].get("rank", 1)) >= 2:
			pill("★%d" % int(b.bag[id].rank), x + 38, y + 38, 28, 16, Color("#3a2417eb"), GOLD, GOLD_HI, 10)
		label(name_slot, x - 4, y + 57, 76, 20, 13, GOLD if is_sel else MUTED, false, true)

	art("divider", 554, 212, 10, 382)
	var ids: Array = []
	for id in b.bag:
		if b.bag[id].kind == tab:
			ids.append(id)
	label(["公用背包装备", "公用背包天赋", "公用背包技能"][tab], 574, 212, 260, 32, 21, PAPER, true)
	pill("共 %d 件" % ids.size(), 1072, 215, 76, 24, SOCKET, BRONZE_DIM, MUTED, 12)
	if tab == 0:
		ids.sort_custom(func(a_id, b_id):
			var ia: Dictionary = b.bag[a_id]
			var ib: Dictionary = b.bag[b_id]
			var sa := (0 if (ia.part == slot and b.role_matches(ia)) else (1 if b.role_matches(ia) else 2))
			var sb := (0 if (ib.part == slot and b.role_matches(ib)) else (1 if b.role_matches(ib) else 2))
			if sa != sb:
				return sa < sb
			var oa: int = b.owner_of(a_id)
			var ob: int = b.owner_of(b_id)
			var pa := 0 if oa == owner_index else (1 if oa < 0 else 2)
			var pb := 0 if ob == owner_index else (1 if ob < 0 else 2)
			if pa != pb:
				return pa < pb
			return int(a_id) < int(b_id)
		)
	item_grid(b, ids, 574, 250, 4, 2, 145, 70, false)

	var old: int = slots[slot]
	var old_name: String = b.bag[old].name if old else "空位"
	art("detail_card", 574, 428, 574, 168, GOLD)
	label("当前" + TABS[tab], 592, 434, 180, 26, 14, MUTED)
	box(590, 466, 56, 56, SOCKET, GOLD if old else BRONZE_DIM, 1, 6)
	if old:
		image(icons[b.bag[old].icon], 595, 471, 46, 46)
	label(old_name, 656, 466, 174, 54, 19, PAPER, true)
	if selected and selected != old and b.bag.has(selected):
		var it: Dictionary = b.bag[selected]
		var can_fit: bool = b.fits(selected, tab, slot)
		var holder: int = b.owner_of(selected)
		label("→", 814, 470, 46, 44, 28, GOLD, false, true)
		var state_hint: String = "准备" + ("替换" if old else "装入")
		var hint_col: Color = MUTED
		if not can_fit:
			state_hint = "仅限%s" % Build.ROLES[int(it.get("role_only", 0))]
			hint_col = Color("#ea7b66")
		elif holder >= 0 and holder != owner_index:
			state_hint = "由 P%d 穿戴中" % (holder + 1)
			hint_col = game.COLORS[holder]
		label(state_hint, 874, 434, 250, 26, 14, hint_col)
		box(872, 466, 56, 56, SOCKET, hint_col if not can_fit else GOLD, 1, 6)
		image(icons[it.icon], 877, 471, 46, 46)
		label(it.name, 938, 466, 196, 54, 19, GOLD_HI if can_fit else MUTED, true)
		var desc := label(b.describe(it), 592, 532, 354, 54, 15, MUTED)
		desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc.tooltip_text = b.describe(it)
		if not can_fit:
			var locked := button("职业不符", 960, 542, 170, 40, func(): pass, false, 16)
			locked.disabled = true
		else:
			var act_text: String = ("从 P%d 换装" % (holder + 1)) if (holder >= 0 and holder != owner_index) else (("替换" if old else "装入") + str(TABS[tab]))
			button(act_text, 960, 542, 170, 40, func():
				if b.equip(selected, tab, slot):
					selected = 0
					message = "已更新" + str(TABS[tab]) + "槽"
				else:
					message = "该物品无法装备到当前职业"
				panel()
			, true, 16)
	elif old:
		var old_desc := label(b.describe(b.bag[old]), 592, 532, 354, 52, 15, MUTED)
		old_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button("卸下", 974, 542, 156, 40, func(): slots[slot] = 0; message = "已移回公用背包"; panel(), false, 16)
	else:
		label("从公用背包选择要装入的" + TABS[tab], 592, 536, 520, 36, 16, MUTED)

func item_grid(b, ids: Array, x, y, cols, rows, cw, ch, fusion: bool):
	var capacity: int = cols * rows
	var pages := maxi(1, ceili(float(ids.size()) / capacity))
	page = clampi(page, 0, pages - 1)
	for local in mini(capacity, ids.size() - page * capacity):
		var id: int = ids[page * capacity + local]
		var it: Dictionary = b.bag[id]
		var cell_x: float = x + (local % cols) * cw
		var cell_y: float = y + floori(float(local) / cols) * ch
		var cell_w: float = cw - 8
		var cell_h: float = ch - 7
		var chosen := (id == selected) or (id in materials)
		var rank: int = int(it.get("rank", 1))
		var holder: int = b.owner_of(id)
		var req: int = int(it.get("role_only", -1))
		var ok_role: bool = true if fusion or req < 0 else b.role_matches(it)
		var card := button("", cell_x, cell_y, cell_w, cell_h, func(): pick(id, fusion), chosen)
		card.tooltip_text = it.name + "  ·  " + b.describe(it)
		if not chosen:
			var edge_col := GOLD if rank >= 2 else (TEAL if holder == owner_index else BRONZE_DIM)
			card.add_theme_stylebox_override("normal", style(Color("#1f1d2c"), edge_col, 1, 6, true))
		# 顶部阶数/品质细饰条
		var top_bar_col := GOLD_HI if rank >= 3 else (GOLD if rank == 2 else (TEAL if holder == owner_index else Color(COPPER, 0.45)))
		box(cell_x + 4, cell_y + 1, cell_w - 14, 2, top_bar_col, top_bar_col, 0, 1)
		var icon_size := 44 if fusion else 34
		var ix := cell_x + (cell_w - icon_size) * 0.5
		var iy := cell_y + (9 if fusion else 6)
		box(ix - 2, iy - 2, icon_size + 4, icon_size + 4, SOCKET, Color(BRONZE_DIM, 0.7), 1, 4)
		var img = image(icons[it.icon], ix, iy, icon_size, icon_size)
		var name_lbl := label(it.name, cell_x + 4, cell_y + cell_h - 22, cell_w - 8, 20, 14, GOLD_HI if rank >= 2 else PAPER, false, true)
		if not fusion and req >= 0:
			var tag := pill(Build.ROLE_TAGS[req], cell_x + cell_w - 26, cell_y + 4, 22, 18, SOCKET, GOLD if ok_role else Color("#e37b66"), GOLD if ok_role else Color("#e37b66"), 11)
			tag.tooltip_text = "仅限%s" % Build.ROLES[req]
			if not ok_role:
				card.modulate = Color(0.68, 0.64, 0.66, 0.90)
				img.modulate = Color(0.68, 0.64, 0.66, 0.90)
				name_lbl.modulate = Color(0.74, 0.70, 0.72, 0.92)
		if rank >= 2:
			pill("★%d" % rank, cell_x + cell_w - 31, cell_y + 24, 27, 15, Color("#3a2417eb"), GOLD, GOLD_HI, 10)
		if fusion and id in materials:
			pill(str(materials.find(id) + 1), cell_x + 5, cell_y + 5, 20, 18, Color("#5e3620"), GOLD, GOLD_HI, 12)
		elif not fusion:
			if holder == owner_index:
				pill("✓", cell_x + 5, cell_y + 5, 20, 18, Color("#1c3834"), TEAL, Color("#9ef0e4"), 12)
			elif holder >= 0:
				pill("P%d" % (holder + 1), cell_x + 5, cell_y + 5, 26, 18, SOCKET, game.COLORS[holder], game.COLORS[holder], 11)

	if ids.is_empty():
		label("此类物品为空", x, y + 10, 270, 42, 16, MUTED)
	if pages > 1:
		var py: float = float(y) + float(ch) * float(rows) + 3.0
		button("‹", x, py, 38, 30, func(): page -= 1; panel(), false, 18)
		pill("%d / %d" % [page + 1, pages], x + 44, py, 82, 30, SOCKET, BRONZE_DIM, PAPER, 14)
		button("›", x + 132, py, 38, 30, func(): page += 1; panel(), false, 18)

func pick(id: int, fusion: bool):
	if fusion:
		invalidate_ai()
		if id in materials:
			active_material = materials.find(id)
			materials[active_material] = 0
		else:
			materials[active_material] = id
			active_material = 1 - active_material
	else:
		selected = id
		if tab == 0:
			slot = game.players[owner_index].build.bag[id].part
	message = ""
	panel()

func fusion_view(b):
	label("公用背包材料", 126, 212, 300, 32, 22, PAPER, true)
	for i in 4:
		var idx := i - 1
		button(["全部", "装备", "天赋", "技能"][i], 126 + i * 106, 254, 98, 34, func(): filter = idx; page = 0; panel(), filter == idx, 14)
	var ids := []
	for id in b.bag:
		if not b.equipped(id) and (filter < 0 or b.bag[id].kind == filter):
			ids.append(id)
	item_grid(b, ids, 126, 298, 4, 2, 112, 92, true)
	label("任一队友已穿戴的物品需先卸下再合成", 126, 558, 444, 26, 14, MUTED)
	art("divider", 584, 212, 10, 382)
	label("合成铸炉", 608, 212, 345, 32, 22, PAPER, true)
	for i in 2:
		var id: int = materials[i]
		var x := 612 + i * 276
		label("材料 %d" % (i + 1), x, 254, 210, 24, 14, MUTED)
		var it: Dictionary = b.bag.get(id, {})
		button("选择材料" if it.is_empty() else it.name, x, 282, 220, 58, func(): active_material = i; panel(), active_material == i, 16, icons[it.icon] if id else null)
		if id:
			button("移除", x, 346, 70, 26, func(): materials[i] = 0; active_material = i; invalidate_ai(); panel(), false, 13)
	pill("＋", 844, 294, 34, 34, SOCKET, GOLD, GOLD_HI, 22)
	art("detail_card", 608, 396, 540, 198, GOLD)
	label("结果预览", 626, 404, 210, 26, 15, GOLD)
	var recipe: Dictionary = b.preview(materials[0], materials[1], ai_focus)
	if recipe.is_empty():
		label("从左侧公用背包选择两件材料", 626, 464, 480, 48, 20, MUTED, true)
		return
	box(624, 444, 68, 68, SOCKET, GOLD, 1, 8)
	image(icons[recipe.icon], 630, 450, 56, 56)
	pill("★%d" % int(recipe.rank), 626, 446, 30, 17, Color("#4a2c1ae8"), GOLD, GOLD_HI, 11)
	label(ai_name if not ai_name.is_empty() else recipe.name, 706, 438, 424, 40, 23, GOLD_HI, true)
	var desc := label(Build.TYPES[recipe.kind] + "  ·  " + b.describe(recipe), 708, 478, 420, 50, 15, MUTED)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.tooltip_text = b.describe(recipe)
	button("确认合成", 968, 540, 164, 40, confirm_fusion, true, 16)
	if not game.ai_endpoint.is_empty():
		button("推演中…" if ai_wait else "AI 推演", 790, 540, 164, 40, ask_ai, false, 16)

func confirm_fusion():
	var b = game.players[owner_index].build
	var id: int = b.fuse(materials[0], materials[1], ai_name, ai_focus)
	if id:
		message = "已收入公用背包  ·  " + str(b.bag[id].name)
		materials = [0, 0]
		active_material = 0
		invalidate_ai()
		game.sound("fusion")
	panel()

func ask_ai():
	if ai_wait:
		return
	var b = game.players[owner_index].build
	var recipe: Dictionary = b.preview(materials[0], materials[1])
	if recipe.is_empty():
		return
	var token := ai_sequence
	var body := {"materials": [b.bag[materials[0]].name, b.bag[materials[1]].name], "result": recipe.name, "traits": recipe.traits}
	requests.request_completed.connect(func(status, code, _headers, data):
		if token != ai_sequence or game.phase != "build":
			return
		ai_wait = false
		var reply = JSON.parse_string(data.get_string_from_utf8()) if status == HTTPRequest.RESULT_SUCCESS and code == 200 else null
		if reply is Dictionary and reply.get("name") is String and not reply.name.strip_edges().is_empty() and recipe.traits.has(reply.get("focus", "")):
			ai_name = reply.name.strip_edges().left(18)
			ai_focus = reply.focus
			message = "AI 强化 · " + str(Build.INFO.get(ai_focus, ai_focus)) + "，已计入预览"
		else:
			message = "AI 服务暂不可用，仍可按当前配方合成"
		panel()
	, CONNECT_ONE_SHOT)
	ai_wait = true
	if requests.request(game.ai_endpoint, ["Content-Type: application/json"], HTTPClient.METHOD_POST, JSON.stringify(body)) != OK:
		invalidate_ai()
		message = "服务地址无效，可继续本地合成"
	panel()
