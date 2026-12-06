extends RefCounted
## 2D 分件骨骼与程序化动画系统（赤陶铸庭 · 暖色几何奇幻风格）
## TIMING 的每一行是 [普攻出手时刻, 普攻总时长, 技能出手时刻, 技能总时长]，出手时刻即伤害或弹道生效的时刻。

const TIMING := [
	[0.15, 0.40, 0.16, 0.46],
	[0.22, 0.44, 0.18, 0.46],
	[0.26, 0.50, 0.20, 0.50]
]
const BODY := 30.0
const ELEMENT := {
	"ice": Color("#9fe6f7"), "fire": Color("#ff9a4d"), "bolt": Color("#ffe08a"),
	"nova": Color("#b9d8ff"), "ward": Color("#bfe9f2"), "dash": Color("#f3e2c4"),
	"slash": Color("#f5e6cf"), "sweep": Color("#f5e6cf"), "fan": Color("#b0ecfa"),
	"power": Color("#ffe08a"), "mana": Color("#8fb6ff"), "armor": Color("#d8c3a8"),
	"haste": Color("#f3e2c4")
}
const ROLE_TINT := [Color("#f5e6cf"), Color("#b0ecfa"), Color("#ff9a4d")]
const ORDER := ["bolt", "fire", "ice", "nova", "ward", "dash", "slash", "sweep", "fan", "power", "mana", "armor", "haste"]

# 暖色几何奇幻统一色板
const C_INK := Color("#12131f")
const C_NAVY_DARK := Color("#171928")
const C_NAVY := Color("#23283d")
const C_NAVY_MID := Color("#353d58")
const C_NAVY_LIT := Color("#535f82")
const C_SLATE := Color("#3c475e")
const C_SLATE_LIT := Color("#687896")
const C_STEEL := Color("#889bb3")
const C_STEEL_LIT := Color("#e4eef7")
const C_STEEL_DARK := Color("#465369")
const C_CAPE_DARK := Color("#1b1929")
const C_CAPE := Color("#2b2840")
const C_CAPE_LIT := Color("#484366")
const C_BRONZE_DARK := Color("#704126")
const C_BRONZE := Color("#b57442")
const C_BRONZE_LIT := Color("#f0bd7f")
const C_BRONZE_GLINT := Color("#fff3d6")
const C_LEATHER_DARK := Color("#422619")
const C_LEATHER := Color("#6e432b")
const C_LEATHER_LIT := Color("#a16b48")
const C_SKIN := Color("#cf8f6b")
const C_SKIN_DARK := Color("#8a533e")
const C_SHADOW := Color(0.36, 0.19, 0.14, 0.34)

static func smooth(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return t * t * (3.0 - 2.0 * t)

static func out_cubic(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 1.0 - pow(1.0 - t, 3.0)

static func out_back(t: float) -> float:
	t = clampf(t, 0.0, 1.0)
	return 1.0 + 2.70158 * pow(t - 1.0, 3.0) + 1.70158 * pow(t - 1.0, 2.0)

static func init_rig(role: int) -> Dictionary:
	return {
		"role": role,
		"face": 1.0,
		"aim": 0.0,
		"cape_lag": Vector2(-2.0, 0.0),
		"cape_vel": Vector2.ZERO,
		"tail_lag": 0.0,
		"tail_vel": 0.0,
		"recoil": 0.0,
		"slash_side": 1.0,
		"smear": 0.0,
		"smear_angle": 0.0,
		"smear_color": ROLE_TINT[role],
		"afterimages": []
	}

static func step_rig(p: Dictionary, vel: Vector2, dt: float, clock: float) -> void:
	if not p.has("rig"):
		p["rig"] = init_rig(p.role)
	var rig: Dictionary = p.rig
	var dir: Vector2 = p.dir
	if absf(dir.x) > 0.08:
		rig.face = 1.0 if dir.x >= 0.0 else -1.0
	var face: float = float(rig.face)
	var local_dir := Vector2(absf(dir.x), dir.y)
	var target_aim := atan2(local_dir.y, maxf(0.18, local_dir.x))
	var aim_speed := 22.0 if p.act != "" else 11.0
	rig.aim = lerpf(float(rig.aim), clampf(target_aim, -1.05, 0.95), 1.0 - exp(-aim_speed * dt))
	# 披风/斗篷与帽尾二阶弹簧物理
	var wind_x := -2.2 - 1.2 * sin(clock * 2.4 + float(p.role) * 1.7)
	var wind_y := 0.8 * cos(clock * 3.1 + float(p.role))
	var local_vx := vel.x * face
	var target_cape := Vector2(
		clampf(wind_x - local_vx * 0.15, -13.0, 4.0),
		clampf(wind_y - vel.y * 0.07, -4.5, 4.5)
	)
	var cape_lag: Vector2 = rig.cape_lag
	var cape_vel: Vector2 = rig.cape_vel
	cape_vel += ((target_cape - cape_lag) * 46.0 - cape_vel * 8.5) * dt
	cape_lag += cape_vel * dt
	rig.cape_lag = cape_lag
	rig.cape_vel = cape_vel
	var target_tail: float = clampf(-local_vx * 0.012 - vel.y * 0.005 + 0.14 * sin(clock * 3.2 + float(p.role)), -0.65, 0.65)
	var tail_vel: float = float(rig.tail_vel) + ((target_tail - float(rig.tail_lag)) * 54.0 - float(rig.tail_vel) * 7.5) * dt
	rig.tail_vel = tail_vel
	rig.tail_lag = float(rig.tail_lag) + tail_vel * dt
	rig.recoil = maxf(0.0, float(rig.recoil) - dt * 4.5)
	rig.smear = maxf(0.0, float(rig.smear) - dt * 5.2)
	var ghosts: Array = rig.afterimages
	for i in range(ghosts.size() - 1, -1, -1):
		ghosts[i].ttl -= dt
		if ghosts[i].ttl <= 0.0:
			ghosts.remove_at(i)

static func add_afterimage(p: Dictionary, pos: Vector2, color: Color) -> void:
	if not p.has("rig"):
		p["rig"] = init_rig(p.role)
	p.rig.afterimages.append({
		"pos": pos,
		"face": float(p.rig.face),
		"ttl": 0.22,
		"max": 0.22,
		"color": color
	})

static func trigger_action(p: Dictionary) -> void:
	if not p.has("rig"):
		p["rig"] = init_rig(p.role)
	var rig: Dictionary = p.rig
	if p.role == 0:
		rig.slash_side = -float(rig.slash_side)
	rig.cape_vel += Vector2(-24.0, -8.0)

static func trigger_release(p: Dictionary) -> void:
	if not p.has("rig"):
		p["rig"] = init_rig(p.role)
	var rig: Dictionary = p.rig
	rig.recoil = 1.0
	rig.cape_vel += Vector2(-38.0, -10.0)
	if p.role == 0:
		rig.smear = 1.0
		rig.smear_angle = p.dir.angle()
		rig.smear_color = element_color(p)

static func element_color(p: Dictionary) -> Color:
	if p.act == "cast":
		var t: Dictionary = p.act_traits
		for key in ORDER:
			if t.has(key):
				return ELEMENT[key]
	if p.has("build") and p.build != null:
		var wid: int = p.build.slots[0][0]
		if wid != 0 and p.build.bag.has(wid):
			var wt: Dictionary = p.build.bag[wid].traits
			for key in ["bolt", "fire", "ice", "nova", "ward", "dash"]:
				if wt.has(key):
					return ELEMENT[key]
	return ROLE_TINT[p.role]

static func weapon_meta(p: Dictionary) -> Dictionary:
	var rank := 1
	var glow := Color.TRANSPARENT
	var role: int = int(p.role)
	var default_styles := ["sword_shield", "longbow", "ring_staff"]
	var style: String = default_styles[clampi(role, 0, 2)]
	if p.has("build") and p.build != null:
		var wid: int = p.build.slots[0][0]
		if wid == 0:
			style = "none"
		elif p.build.bag.has(wid):
			var item: Dictionary = p.build.bag[wid]
			rank = int(item.get("rank", 1))
			var st_str: String = str(item.get("style", ""))
			if not st_str.is_empty():
				style = st_str
			for key in ["bolt", "fire", "ice", "nova", "ward", "dash"]:
				if item.traits.has(key):
					glow = ELEMENT[key]
					break
			if glow == Color.TRANSPARENT and rank >= 2:
				glow = Color("#f4c47a")
	# 合成高阶不再无上限放大武器（防止遮挡角色），改由纹饰、嵌晶与流光特效体现精致度
	var scale_boost := 1.0 + minf(0.06, float(rank - 1) * 0.015)
	var accent: Color = glow if glow.a > 0.05 else Color("#ffd984")
	return {"rank": rank, "glow": glow, "accent": accent, "scale": scale_boost, "style": style}

static func armor_meta(p: Dictionary) -> Dictionary:
	var style := "default"
	if p.has("build") and p.build != null:
		var aid: int = p.build.slots[0][3]
		if aid == 0:
			style = "none"
		elif p.build.bag.has(aid):
			var item: Dictionary = p.build.bag[aid]
			var st_str: String = str(item.get("style", "default"))
			style = st_str if not st_str.is_empty() else "default"
	if style == "terracotta_plate":
		return {
			"style": style, "has_cape": true, "heavy": true,
			"dark": Color("#2b1716"), "base": Color("#4f2822"), "mid": Color("#7a3e31"), "lit": Color("#b36449"),
			"plate": Color("#75422c"), "plate_lit": Color("#c97e51"),
			"cape_dark": Color("#4a1618"), "cape": Color("#8c2624"), "cape_lit": Color("#cf4d3c"),
			"trim_dark": Color("#7d4c1f"), "trim": Color("#d18f3d"), "trim_lit": Color("#ffd984"), "trim_glint": Color("#fff6d4")
		}
	if style == "jade_garb":
		return {
			"style": style, "has_cape": true, "heavy": false,
			"dark": Color("#132629"), "base": Color("#1d3e42"), "mid": Color("#2d5e61"), "lit": Color("#4c8c8a"),
			"plate": Color("#566f78"), "plate_lit": Color("#9dbbc4"),
			"cape_dark": Color("#112926"), "cape": Color("#1f4d46"), "cape_lit": Color("#3d8578"),
			"trim_dark": Color("#695230"), "trim": Color("#b89358"), "trim_lit": Color("#edd095"), "trim_glint": Color("#fff5d9")
		}
	if style == "gilded_robe":
		return {
			"style": style, "has_cape": true, "heavy": true,
			"dark": Color("#22192e"), "base": Color("#38284a"), "mid": Color("#543d6e"), "lit": Color("#7d619c"),
			"plate": Color("#bfb09b"), "plate_lit": Color("#f5ead6"),
			"cape_dark": Color("#7a6856"), "cape": Color("#c9b59b"), "cape_lit": Color("#f7ebd7"),
			"trim_dark": Color("#85521b"), "trim": Color("#d99838"), "trim_lit": Color("#ffe082"), "trim_glint": Color("#fffbe0")
		}
	if style == "none":
		return {
			"style": style, "has_cape": false, "heavy": false,
			"dark": Color("#241e21"), "base": Color("#3b3135"), "mid": Color("#54464b"), "lit": Color("#736166"),
			"plate": Color("#473b3e"), "plate_lit": Color("#6b595e"),
			"cape_dark": C_CAPE_DARK, "cape": C_CAPE, "cape_lit": C_CAPE_LIT,
			"trim_dark": C_LEATHER_DARK, "trim": C_LEATHER, "trim_lit": C_LEATHER_LIT, "trim_glint": C_BRONZE_LIT
		}
	return {
		"style": "default", "has_cape": true, "heavy": false,
		"dark": C_NAVY_DARK, "base": C_NAVY, "mid": C_NAVY_MID, "lit": C_NAVY_LIT,
		"plate": C_SLATE, "plate_lit": C_SLATE_LIT,
		"cape_dark": C_CAPE_DARK, "cape": C_CAPE, "cape_lit": C_CAPE_LIT,
		"trim_dark": C_BRONZE_DARK, "trim": C_BRONZE, "trim_lit": C_BRONZE_LIT, "trim_glint": C_BRONZE_GLINT
	}

static func _tint(col: Color, flash: float, down: bool) -> Color:
	var out := col
	if down:
		out = out.lerp(Color("#6b6472"), 0.52)
	if flash > 0.0:
		out = out.lerp(Color("#ffd8ce"), flash * 0.72)
	return out

static func _xf_pts(pts: PackedVector2Array, origin: Vector2, angle: float, sx := 1.0, sy := 1.0) -> PackedVector2Array:
	var c := cos(angle)
	var s := sin(angle)
	var out := PackedVector2Array()
	out.resize(pts.size())
	for i in pts.size():
		var v := Vector2(pts[i].x * sx, pts[i].y * sy)
		out[i] = origin + Vector2(v.x * c - v.y * s, v.x * s + v.y * c)
	return out

static func _draw_poly(ci: CanvasItem, pts: PackedVector2Array, col: Color, flash := 0.0, down := false) -> void:
	ci.draw_colored_polygon(pts, _tint(col, flash, down))

## 用锐利分段矩形绘制有厚度的线条/带状结构（支持闭合环与锐角折线闪电，数学上 100% 凸四边形绝不触发三角化失败）
static func _draw_band(ci: CanvasItem, pts: PackedVector2Array, half_w: float, col: Color, flash := 0.0, down := false) -> void:
	var n := pts.size()
	if n < 2 or half_w <= 0.01:
		return
	var final_col := _tint(col, flash, down)
	for i in range(n - 1):
		var a := pts[i]
		var b := pts[i + 1]
		var seg := b - a
		var len_sq := seg.length_squared()
		if len_sq < 0.0004:
			continue
		var d := seg / sqrt(len_sq)
		var perp := Vector2(-d.y, d.x) * half_w
		var ext := d * (half_w * 0.45)
		var quad := PackedVector2Array([
			a - ext + perp,
			b + ext + perp,
			b + ext - perp,
			a - ext - perp
		])
		ci.draw_colored_polygon(quad, final_col)

## 用锐利分段四边形绘制空心圆环/圆弧（支持整圆 0..TAU，100% 凸四边形无三角化风险）
static func _draw_ring_poly(ci: CanvasItem, center: Vector2, r_in: float, r_out: float, a0: float, a1: float, segs: int, col: Color, flash := 0.0, down := false) -> void:
	if segs < 1:
		return
	var final_col := _tint(col, flash, down)
	var prev_v := Vector2(cos(a0), sin(a0))
	for i in range(1, segs + 1):
		var a := lerpf(a0, a1, float(i) / float(segs))
		var cur_v := Vector2(cos(a), sin(a))
		var quad := PackedVector2Array([
			center + prev_v * r_out,
			center + cur_v * r_out,
			center + cur_v * r_in,
			center + prev_v * r_in
		])
		ci.draw_colored_polygon(quad, final_col)
		prev_v = cur_v

static func _draw_tapered_limb(ci: CanvasItem, a: Vector2, b: Vector2, r0: float, r1: float, col: Color, lit_col: Color, flash: float, down: bool) -> void:
	var seg := b - a
	var length := seg.length()
	if length < 0.05:
		return
	var dir := seg / length
	var perp := Vector2(-dir.y, dir.x)
	var pts := PackedVector2Array([
		a + perp * r0,
		b + perp * r1,
		b - perp * r1,
		a - perp * r0
	])
	_draw_poly(ci, pts, col, flash, down)
	var lit_pts := PackedVector2Array([
		a + perp * r0,
		b + perp * r1,
		b + perp * (r1 * 0.12),
		a + perp * (r0 * 0.12)
	])
	_draw_poly(ci, lit_pts, lit_col, flash, down)

static func _solve_2bone(root: Vector2, target: Vector2, l1: float, l2: float, bend_sign: float) -> Vector2:
	var delta := target - root
	var dist := clampf(delta.length(), 0.2, l1 + l2 - 0.05)
	var dir := delta.normalized() if delta.length_squared() > 0.0001 else Vector2.DOWN
	var cos_a := clampf((l1 * l1 + dist * dist - l2 * l2) / (2.0 * l1 * dist), -1.0, 1.0)
	var sin_a := sqrt(maxf(0.0, 1.0 - cos_a * cos_a)) * bend_sign
	var perp := Vector2(-dir.y, dir.x)
	return root + (dir * cos_a + perp * sin_a) * l1

static func _action_state(p: Dictionary, clock: float) -> Dictionary:
	var role: int = p.role
	var wind := 0.0
	var strike := 0.0
	var follow := 0.0
	var is_cast := false
	var t_norm := 0.0
	if p.act != "":
		var row: Array = TIMING[role]
		is_cast = p.act == "cast"
		var hit: float = row[2] if is_cast else row[0]
		var dur: float = row[3] if is_cast else row[1]
		var t: float = p.act_t
		t_norm = clampf(t / maxf(0.01, dur), 0.0, 1.0)
		if t < hit:
			wind = smooth(t / maxf(0.01, hit))
		else:
			var post := t - hit
			strike = 1.0 - smooth(post / 0.13)
			var hold_len := maxf(0.01, dur - hit)
			follow = sin(clampf(post / hold_len, 0.0, 1.0) * PI)
	var stride: float = p.stride
	var pace: float = clampf(p.get("pace", 1.0), 0.0, 1.0)
	var run_mix := clampf((pace - 0.45) / 0.45, 0.0, 1.0) * stride
	var walk_mix := stride * (1.0 - run_mix * 0.5)
	var breath := sin(clock * 2.5 + float(role) * 1.9)
	return {
		"wind": wind, "strike": strike, "follow": follow,
		"is_cast": is_cast, "t_norm": t_norm,
		"stride": stride, "run_mix": run_mix, "walk_mix": walk_mix,
		"breath": breath
	}

static func draw_player(ci: CanvasItem, p: Dictionary, _tex: Texture2D, ring: Color, index: int, clock: float, _sheet: Dictionary = {}, scale_override := 1.0, show_ring := true, show_shadow := true) -> void:
	if not p.has("rig"):
		p["rig"] = init_rig(p.role)
	var rig: Dictionary = p.rig
	var at: Vector2 = p.pos
	var alive: bool = p.hp > 0.0
	var face: float = float(rig.face)
	if absf(p.dir.x) > 0.08:
		face = 1.0 if p.dir.x >= 0.0 else -1.0
	var st := _action_state(p, clock)
	var flash: float = clampf(p.hurt / 0.2, 0.0, 1.0)
	var elem := element_color(p)
	var wmeta := weapon_meta(p)
	var ameta := armor_meta(p)

	# 1. 冲刺残影
	for g in rig.afterimages:
		var q: float = clampf(g.ttl / g.max, 0.0, 1.0)
		var gcol := Color(g.color, 0.28 * q)
		var gx := Transform2D(0.0, Vector2(g.face * scale_override, scale_override), 0.0, g.pos)
		ci.draw_set_transform_matrix(gx)
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(-7, -2), Vector2(-9, -18), Vector2(-3, -27), Vector2(4, -27), Vector2(7, -14), Vector2(5, -2)
		]), gcol)
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. 脚下玩家识别环
	if show_ring:
		var notches := index + 1
		var gap := 0.34
		var span := (TAU - gap * notches) / notches
		ci.draw_set_transform(at, 0.0, Vector2(scale_override, scale_override * 0.54))
		for n in notches:
			var a0 := -PI * 0.5 + n * (span + gap) + gap * 0.5
			_draw_ring_poly(ci, Vector2.ZERO, 8.8, 10.2, a0, a0 + span, 10, Color(ring, 0.88))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var gait_phase: float = p.walk * 0.92
	var step_bounce := absf(sin(gait_phase))
	var lift := 0.0
	if alive:
		lift += step_bounce * (1.2 + 1.4 * float(st.run_mix)) * float(st.stride)
		if p.role == 2 and p.act == "cast":
			lift += (2.8 * float(st.wind) + 1.4 * float(st.follow))
		if p.pop > 0.0:
			lift += sin((1.0 - p.pop / 0.42) * PI) * 4.5
	var hurt_jitter := Vector2(sin(clock * 95.0) * 1.6 * flash, 0.0) if flash > 0.0 else Vector2.ZERO

	# 3. 暖色斜向投射阴影（统一来自左上方的太阳光，投向右下方）
	if show_shadow:
		var sh_scale := clampf(1.0 - lift * 0.045, 0.58, 1.0)
		var sh_w := (10.5 if p.role == 0 else (8.8 if p.role == 1 else 9.4)) * sh_scale
		var sh_h := 4.4 * sh_scale
		if alive:
			var sh_pts := PackedVector2Array([
				Vector2(-sh_w * 0.65, -sh_h * 0.35),
				Vector2(sh_w * 0.45, -sh_h * 0.55),
				Vector2(sh_w * 1.35, sh_h * 0.35),
				Vector2(sh_w * 0.35, sh_h * 0.95),
				Vector2(-sh_w * 0.85, sh_h * 0.45)
			])
			ci.draw_set_transform(at + Vector2(2.5, 1.2) * scale_override, 0.0, Vector2(scale_override, scale_override))
			ci.draw_colored_polygon(sh_pts, C_SHADOW)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		else:
			ci.draw_set_transform(at + Vector2(2.0, 1.5) * scale_override, 0.0, Vector2(scale_override, scale_override * 0.42))
			ci.draw_circle(Vector2.ZERO, 12.0, C_SHADOW)
			ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. 法师施法蓄力脚下几何法阵
	if alive and p.role == 2 and p.act != "" and (float(st.wind) > 0.02 or float(st.strike) > 0.02):
		var ring_alpha: float = maxf(float(st.wind), float(st.strike))
		var r_base: float = 11.0 + 3.0 * float(st.wind) + 5.0 * (1.0 - float(st.strike)) * (1.0 if float(st.strike) > 0.0 else 0.0)
		ci.draw_set_transform(at, 0.0, Vector2(scale_override, scale_override * 0.52))
		for n in 3:
			var a0 := clock * 4.5 + n * TAU / 3.0
			_draw_ring_poly(ci, Vector2.ZERO, r_base - 0.7, r_base + 0.7, a0, a0 + 1.35, 8, Color(elem, 0.82 * ring_alpha))
		var hex := PackedVector2Array()
		for k in 7:
			var a := -clock * 2.4 + k * TAU / 6.0
			hex.append(Vector2(cos(a), sin(a)) * (r_base * 0.72))
		_draw_band(ci, hex, 0.45, Color(elem, 0.52 * ring_alpha))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. 建立角色局部空间矩阵
	var pop_sx := 1.0
	var pop_sy := 1.0
	if p.pop > 0.0:
		var q := sin((1.0 - p.pop / 0.42) * PI)
		pop_sx += 0.18 * q
		pop_sy += 0.22 * q
	if flash > 0.0:
		pop_sx += 0.12 * flash
		pop_sy -= 0.10 * flash
	var body_xf := Transform2D()
	if alive:
		body_xf.x = Vector2(face * pop_sx * scale_override, 0.0)
		body_xf.y = Vector2(0.0, pop_sy * scale_override)
		body_xf.origin = at + hurt_jitter + Vector2(0.0, -lift * scale_override)
	else:
		body_xf.x = Vector2(face * 0.94 * scale_override, 0.0)
		body_xf.y = Vector2(0.0, 0.94 * scale_override)
		body_xf.origin = at + Vector2(0.0, 1.5 * scale_override)
	ci.draw_set_transform_matrix(body_xf)

	# 6. 按职业绘制 2D 分件骨骼角色
	if not alive:
		_draw_downed_rig(ci, p.role, rig, flash)
	elif p.role == 0:
		_draw_warrior_rig(ci, p, rig, st, clock, elem, wmeta, ameta, flash)
	elif p.role == 1:
		_draw_archer_rig(ci, p, rig, st, clock, elem, wmeta, ameta, flash)
	else:
		_draw_mage_rig(ci, p, rig, st, clock, elem, wmeta, ameta, flash)

	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 7. 世界空间施法环、护盾与救援进度
	if alive and p.act != "" and float(st.strike) > 0.02 and bool(st.is_cast):
		var s_val: float = float(st.strike)
		var r_cast := 9.0 + 16.0 * (1.0 - s_val)
		ci.draw_set_transform(at, 0.0, Vector2(scale_override, scale_override * 0.56))
		_draw_ring_poly(ci, Vector2.ZERO, r_cast - 0.9, r_cast + 0.9, 0.0, TAU, 24, Color(elem, 0.72 * s_val))
		ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	if alive and p.shield > 0.0:
		var mid := at + Vector2(0.0, -14.0 * scale_override)
		var r_sh := 16.5 * scale_override
		for n in 2:
			var a1 := clock * 2.8 + n * PI
			_draw_ring_poly(ci, mid, r_sh - 0.8 * scale_override, r_sh + 0.8 * scale_override, a1, a1 + 2.1, 12, Color("#a5deea", 0.85))
			_draw_ring_poly(ci, mid, r_sh - 2.5 * scale_override, r_sh - 1.5 * scale_override, -a1, -a1 + 1.2, 8, Color("#ffffff", 0.42))

	if not alive:
		var mark := at + Vector2(0.0, -21.0 * scale_override)
		_draw_ring_poly(ci, mark, 5.6 * scale_override, 6.6 * scale_override, 0.0, TAU, 18, Color(1.0, 1.0, 1.0, 0.28))
		if p.revive > 0.0:
			_draw_ring_poly(ci, mark, 5.3 * scale_override, 6.9 * scale_override, -PI * 0.5, -PI * 0.5 + TAU * clampf(p.revive / 1.4, 0.0, 1.0), 18, Color("#9bde98"))

static func _leg_targets(gait: float, stride: float, run_mix: float, idle_spread: float, lift_scale: float) -> Array:
	var reach := (3.6 + 3.2 * run_mix) * stride
	var foot_lift := (2.2 + 2.4 * run_mix) * stride * lift_scale
	var s1 := sin(gait)
	var c1 := cos(gait)
	var s2 := sin(gait + PI)
	var c2 := cos(gait + PI)
	var back_foot := Vector2(
		lerpf(-idle_spread, s2 * reach - 0.6, stride),
		-maxf(0.0, c2) * foot_lift
	)
	var front_foot := Vector2(
		lerpf(idle_spread, s1 * reach + 0.6, stride),
		-maxf(0.0, c1) * foot_lift
	)
	return [back_foot, front_foot]

## ============================================================================
## 勇士分件骨骼：支持多武器（剑盾 / 双手重剑 / 熔炉战刀 / 壁垒重盾）与多护甲换装
## ============================================================================
static func _draw_warrior_rig(ci: CanvasItem, p: Dictionary, rig: Dictionary, st: Dictionary, clock: float, elem: Color, wmeta: Dictionary, ameta: Dictionary, flash: float) -> void:
	var gait: float = p.walk * 0.92
	var wind: float = float(st.wind)
	var strike: float = float(st.strike)
	var follow: float = float(st.follow)
	var stride: float = float(st.stride)
	var run_mix: float = float(st.run_mix)
	var breath: float = float(st.breath)
	var is_cast: bool = bool(st.is_cast)
	var slash_dir: float = float(rig.slash_side)
	var wstyle: String = str(wmeta.get("style", "sword_shield"))
	var has_cape: bool = bool(ameta.has_cape)
	var heavy_armor: bool = bool(ameta.heavy)

	var c_dark: Color = ameta.dark
	var c_base: Color = ameta.base
	var c_mid: Color = ameta.mid
	var c_lit: Color = ameta.lit
	var c_plate: Color = ameta.plate
	var c_plate_lit: Color = ameta.plate_lit
	var c_cape_dark: Color = ameta.cape_dark
	var c_cape: Color = ameta.cape
	var c_cape_lit: Color = ameta.cape_lit
	var c_trim_dark: Color = ameta.trim_dark
	var c_trim: Color = ameta.trim
	var c_trim_lit: Color = ameta.trim_lit

	var torso_lean: float = 0.14 * stride + 0.12 * run_mix - 0.24 * wind + 0.32 * strike + 0.14 * follow
	var hip_y: float = -11.2 + 0.35 * breath + 1.2 * wind - 0.6 * strike
	var hip := Vector2(0.4 * stride - 1.2 * wind + 2.6 * strike, hip_y)
	var shoulder_c := hip + Vector2(sin(torso_lean) * 10.4, -cos(torso_lean) * 10.4)
	var cape_lag: Vector2 = rig.cape_lag

	# 1. 背后厚重动态披风（脱掉护甲时收起披风）
	if has_cape:
		var c_top_l := shoulder_c + Vector2(-4.8, 0.2)
		var c_top_r := shoulder_c + Vector2(1.5, 1.0)
		var c_mid_p := c_top_l + Vector2(-4.8, 8.2) + cape_lag * 0.62
		var c_tip_l := c_top_l + Vector2(-8.6, 16.5) + cape_lag * 1.15
		var c_tip_m := c_top_l + Vector2(-3.2, 17.8) + cape_lag * 0.95
		var c_tip_r := c_top_r + Vector2(-1.5, 15.2) + cape_lag * 0.45
		_draw_poly(ci, PackedVector2Array([c_top_l, c_top_r, c_tip_r, c_tip_m, c_tip_l, c_mid_p]), c_cape_dark, flash)
		_draw_poly(ci, PackedVector2Array([c_top_l, c_top_l + Vector2(2.6, 1.2), c_tip_m, c_tip_l, c_mid_p]), c_cape, flash)
		_draw_poly(ci, PackedVector2Array([c_top_l, c_top_l + Vector2(1.4, 0.8), c_mid_p + Vector2(1.8, -0.5), c_mid_p]), c_cape_lit, flash)
		if heavy_armor:
			_draw_band(ci, PackedVector2Array([c_tip_l + Vector2(0.8, -1.2), c_tip_m + Vector2(0.0, -1.2), c_tip_r + Vector2(-0.8, -1.2)]), 0.55, c_trim_lit, flash)

	# 2. 远侧腿
	var feet := _leg_targets(gait, stride, run_mix, 3.6, 0.92)
	var f_back: Vector2 = feet[0] + Vector2(-1.0 * wind + 0.8 * strike, 0.0)
	var f_front: Vector2 = feet[1] + Vector2(-0.6 * wind + 2.4 * strike, 0.0)
	_draw_warrior_leg(ci, hip + Vector2(-2.2, 0.2), f_back, true, ameta, flash)

	# 3. 远侧持剑臂 + 主手武器（双手重剑改为斜扛/前置双手握持，其余在后手）
	var sw_sh := shoulder_c + Vector2(3.6, 1.6)
	var idle_ang := -0.78 if wstyle == "greatsword" else (-0.52 if wstyle == "saber" else -0.62)
	var sw_angle: float = idle_ang + 0.14 * sin(gait + PI) * stride + 0.06 * breath
	var sw_hand := sw_sh + (Vector2(2.4, 3.6) if wstyle == "greatsword" else Vector2(3.6, 4.8))
	if p.act != "":
		if is_cast and p.act_traits.has("ward"):
			sw_angle = -1.25 - 0.3 * wind + 0.2 * follow
			sw_hand = sw_sh + Vector2(3.5, -1.5)
		else:
			var arc_start := -2.15 if slash_dir > 0.0 else 1.05
			var arc_end := 0.85 if slash_dir > 0.0 else -1.18
			if wind > 0.0:
				sw_angle = lerpf(idle_ang, arc_start, wind)
				sw_hand = sw_sh + Vector2(lerpf(3.6, -2.8, wind), lerpf(4.8, -4.4, wind))
			else:
				var sweep_p := out_cubic(clampf((1.0 - strike) * 0.72 + 0.42, 0.0, 1.0))
				sw_angle = lerpf(arc_start, arc_end, sweep_p)
				var hand_dir := Vector2(cos(sw_angle), sin(sw_angle))
				sw_hand = sw_sh + hand_dir * (6.8 + 1.6 * strike)
	else:
		sw_hand += Vector2(sin(gait + PI) * 2.2 * stride, -absf(cos(gait)) * 0.9 * stride)
	var sw_elbow := _solve_2bone(sw_sh, sw_hand, 4.5, 4.4, 1.0)
	_draw_tapered_limb(ci, sw_sh, sw_elbow, 2.3, 1.9, c_dark, c_base, flash, false)
	_draw_tapered_limb(ci, sw_elbow, sw_hand, 2.0, 1.6, c_plate, c_plate_lit, flash, false)
	if wstyle != "none" and wstyle != "greatsword":
		_draw_warrior_weapon(ci, sw_hand, sw_angle, wmeta, elem, clock, p.act != "" and not is_cast, flash)

	# 4. 前侧腿
	_draw_warrior_leg(ci, hip + Vector2(2.2, 0.4), f_front, false, ameta, flash)

	# 5. 厚重分面胸甲 + 战裙 + 腰带 + 护肩
	var t_dir := Vector2(sin(torso_lean), -cos(torso_lean))
	var t_perp := Vector2(t_dir.y, -t_dir.x)
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 5.2, hip + t_perp * 5.2,
		hip + t_perp * 6.0 + Vector2(0.0, 4.6), hip - t_perp * 5.6 + Vector2(-0.6, 4.8)
	]), c_dark, flash)
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 1.0, hip + t_perp * 4.8,
		hip + t_perp * 5.4 + Vector2(0.0, 4.2), hip - t_perp * 0.4 + Vector2(0.0, 4.5)
	]), c_base, flash)
	if heavy_armor:
		# 重铠/圣袍战裙底边金铜滚边与中央垂幅
		_draw_poly(ci, PackedVector2Array([
			hip - t_perp * 1.2 + Vector2(0.0, 0.8), hip + t_perp * 2.4 + Vector2(0.0, 0.8),
			hip + t_perp * 2.8 + Vector2(0.0, 5.2), hip - t_perp * 0.8 + Vector2(0.0, 5.4)
		]), c_cape, flash)
		_draw_band(ci, PackedVector2Array([
			hip - t_perp * 5.2 + Vector2(-0.4, 4.3), hip + t_perp * 5.4 + Vector2(0.0, 4.0)
		]), 0.5, c_trim_lit, flash)
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 5.4, shoulder_c - t_perp * 7.0 + t_dir * 0.6,
		shoulder_c + t_perp * 6.4 + t_dir * 0.4, hip + t_perp * 5.2
	]), c_plate, flash)
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 5.4 + t_dir * 1.8, shoulder_c - t_perp * 6.8 + t_dir * 0.6,
		shoulder_c + t_perp * 0.8 + t_dir * 0.6, hip + t_perp * 0.8 + t_dir * 2.2
	]), c_plate_lit, flash)
	_draw_poly(ci, PackedVector2Array([
		hip + t_perp * 0.8, shoulder_c + t_perp * 0.8, shoulder_c + t_perp * 6.4, hip + t_perp * 5.2
	]), c_base, flash)
	if heavy_armor:
		# 胸甲鎏金 V 型护心纹章
		var chest_c := hip.lerp(shoulder_c, 0.62) + t_perp * 0.6
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-3.2, -1.6), Vector2(3.4, -1.6), Vector2(1.4, 2.2), Vector2(-1.2, 2.2)
		]), chest_c, torso_lean), c_trim, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-2.2, -1.2), Vector2(1.8, -1.2), Vector2(0.4, 1.3), Vector2(-0.8, 1.3)
		]), chest_c, torso_lean), c_trim_lit, flash)
	# 腰带与铜扣
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 5.4 + t_dir * 1.4, hip + t_perp * 5.3 + t_dir * 1.4,
		hip + t_perp * 5.3 - t_dir * 0.6, hip - t_perp * 5.4 - t_dir * 0.6
	]), C_LEATHER_DARK, flash)
	_draw_poly(ci, PackedVector2Array([
		hip + t_perp * 0.4 + t_dir * 1.5, hip + t_perp * 3.0 + t_dir * 1.5,
		hip + t_perp * 3.0 - t_dir * 0.7, hip + t_perp * 0.4 - t_dir * 0.7
	]), c_trim_lit, flash)
	# 右侧护肩（脱掉护甲时隐藏护肩）
	if has_cape:
		_draw_poly(ci, _xf_pts(PackedVector2Array([Vector2(-2.2, -2.0), Vector2(3.2, -1.6), Vector2(4.0, 1.8), Vector2(-1.6, 2.2)]), shoulder_c + t_perp * 5.2, torso_lean), c_plate, flash)
		if heavy_armor:
			_draw_poly(ci, _xf_pts(PackedVector2Array([Vector2(-1.8, -2.8), Vector2(3.8, -3.2), Vector2(4.6, -0.4), Vector2(-1.2, -0.6)]), shoulder_c + t_perp * 5.2, torso_lean), c_trim_lit, flash)
		# 厚重领巾围脖
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-6.8, -1.4), Vector2(-2.5, -3.2), Vector2(3.6, -2.6),
			Vector2(6.0, -0.2), Vector2(2.2, 2.4), Vector2(-5.4, 1.6)
		]), shoulder_c + t_dir * 0.8, torso_lean * 0.7), c_mid, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-6.5, -1.4), Vector2(-2.5, -3.2), Vector2(2.8, -2.6), Vector2(-2.0, -0.4)
		]), shoulder_c + t_dir * 0.8, torso_lean * 0.7), c_lit, flash)

	# 6. 勇士头部（英雄式削面轮廓：清晰鼻梁、额头、后梳发与浓密几何络腮胡；重铠额外带护额冠饰）
	var head_c := shoulder_c + t_dir * 4.3 + Vector2(0.8, 0.2)
	var head_rot: float = torso_lean * 0.42 + 0.05 * breath
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-4.4, 0.6), Vector2(-3.8, -2.6), Vector2(-1.4, -4.4),
		Vector2(2.2, -4.0), Vector2(3.2, -2.4), Vector2(-0.6, -1.0), Vector2(-2.4, 2.4)
	]), head_c, head_rot), C_NAVY_DARK, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-3.8, -2.6), Vector2(-1.4, -4.4), Vector2(2.0, -4.0), Vector2(0.4, -2.2), Vector2(-2.2, -1.6)
	]), head_c, head_rot), C_NAVY_MID, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-0.6, -2.6), Vector2(2.8, -2.5), Vector2(3.1, -1.2), Vector2(3.9, -0.2),
		Vector2(3.0, 0.7), Vector2(0.2, 0.9), Vector2(-1.2, -0.4)
	]), head_c, head_rot), C_SKIN, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.6, -2.1), Vector2(3.0, -1.9), Vector2(2.7, -1.1), Vector2(0.8, -1.3)
	]), head_c, head_rot), C_SKIN_DARK, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-1.4, -0.2), Vector2(0.6, 0.2), Vector2(3.4, 0.3),
		Vector2(3.3, 2.4), Vector2(1.4, 3.8), Vector2(-0.8, 3.1), Vector2(-2.0, 1.4)
	]), head_c, head_rot), C_INK, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-0.8, 0.3), Vector2(2.2, 0.5), Vector2(1.6, 2.5), Vector2(-0.6, 2.2)
	]), head_c, head_rot), C_NAVY, flash)
	if heavy_armor:
		# 战盔额箍/战冠（让赤陶重铠与鎏金圣袍的头部轮廓也更威武）
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-4.0, -2.4), Vector2(3.1, -2.7), Vector2(3.2, -1.7), Vector2(-3.8, -1.3)
		]), head_c, head_rot), c_trim, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-1.8, -4.6), Vector2(1.2, -4.9), Vector2(2.4, -2.6), Vector2(-2.2, -2.4)
		]), head_c, head_rot), c_trim_lit, flash)

	# 7. 前侧护肩 + 盾牌或双手握剑前臂
	var l_sh := shoulder_c - t_perp * 5.2 + Vector2(0.0, 1.0)
	if has_cape:
		_draw_poly(ci, _xf_pts(PackedVector2Array([Vector2(-4.0, -1.6), Vector2(2.4, -2.4), Vector2(3.2, 2.2), Vector2(-3.4, 2.5)]), l_sh, torso_lean), c_plate_lit, flash)
		if heavy_armor:
			_draw_poly(ci, _xf_pts(PackedVector2Array([Vector2(-5.4, -2.6), Vector2(1.8, -3.5), Vector2(2.8, -0.2), Vector2(-4.2, 0.4)]), l_sh, torso_lean), c_trim_lit, flash)
			_draw_poly(ci, _xf_pts(PackedVector2Array([Vector2(-4.2, -2.2), Vector2(1.0, -2.9), Vector2(1.6, -0.8), Vector2(-3.4, -0.4)]), l_sh, torso_lean), c_plate, flash)

	if wstyle == "greatsword":
		# 双手重剑：无盾，前臂伸出与后手共同紧握巨剑剑柄！
		var grip_dir := Vector2(cos(sw_angle), sin(sw_angle))
		var front_hand := sw_hand - grip_dir * 2.8
		var front_elbow := _solve_2bone(l_sh, front_hand, 4.6, 4.6, 1.0)
		_draw_tapered_limb(ci, l_sh, front_elbow, 2.3, 1.9, c_base, c_lit, flash, false)
		_draw_tapered_limb(ci, front_elbow, front_hand, 2.0, 1.6, c_plate, c_plate_lit, flash, false)
		_draw_warrior_weapon(ci, sw_hand, sw_angle, wmeta, elem, clock, p.act != "" and not is_cast, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-1.4, -1.2), Vector2(1.4, -1.2), Vector2(1.4, 1.2), Vector2(-1.4, 1.2)
		]), front_hand, sw_angle), c_trim_lit, flash)
	elif wstyle == "none":
		# 卸下武器：空手握拳摆臂
		var empty_hand := l_sh + Vector2(-1.0 + sin(gait) * 2.2 * stride, 6.2 - absf(sin(gait)) * 0.8 * stride)
		var empty_elbow := _solve_2bone(l_sh, empty_hand, 4.4, 4.2, 1.0)
		_draw_tapered_limb(ci, l_sh, empty_elbow, 2.2, 1.8, c_base, c_lit, flash, false)
		_draw_tapered_limb(ci, empty_elbow, empty_hand, 1.9, 1.5, c_plate, c_plate_lit, flash, false)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-1.3, -1.2), Vector2(1.3, -1.2), Vector2(1.3, 1.2), Vector2(-1.3, 1.2)
		]), empty_hand, 0.0), C_SKIN, flash)
	else:
		var shield_off := Vector2(-1.0, 4.4)
		if p.act != "":
			if is_cast and (p.act_traits.has("ward") or p.act_traits.has("dash")):
				shield_off = Vector2(5.4 * (wind + strike) + 3.0 * follow, 1.2)
			else:
				shield_off = Vector2(-2.4 * wind + 3.2 * strike, 4.0 - 1.2 * strike)
		else:
			shield_off += Vector2(sin(gait) * 1.6 * stride, cos(gait * 2.0) * 0.5 * stride)
		var sh_pos := l_sh + shield_off
		var sh_scale := 1.0 + minf(0.06, float(wmeta.rank - 1) * 0.015)
		if wstyle == "saber":
			_draw_hex_shield(ci, sh_pos, 7.2 * sh_scale, torso_lean * 0.4, wmeta, elem, clock, p.act != "" and is_cast, flash)
		elif wstyle == "tower_shield":
			_draw_tower_shield(ci, sh_pos + Vector2(1.2, 1.0), 1.05 * sh_scale, torso_lean * 0.35, wmeta, elem, clock, p.act != "" and is_cast, flash)
		else:
			_draw_round_shield(ci, sh_pos, 7.6 * sh_scale, torso_lean * 0.4, wmeta, elem, clock, p.act != "" and is_cast, flash)

	# 8. 锐利月牙几何刀光拖尾（重剑更宽更长、战刀带烈焰金橙边缘）
	if float(rig.smear) > 0.04 and wstyle != "none":
		var sm: float = float(rig.smear)
		var pivot := shoulder_c + Vector2(4.0, 1.5)
		var reach_mul := 1.26 if wstyle == "greatsword" else (1.08 if wstyle == "saber" else (0.85 if wstyle == "tower_shield" else 1.0))
		var r_out := 22.0 * float(wmeta.scale) * reach_mul
		var r_in := 12.0 * float(wmeta.scale) * reach_mul
		var sm_col: Color = Color("#ff883d") if wstyle == "saber" else (Color("#f7be6d") if wstyle == "greatsword" else rig.smear_color)
		var a_start := -1.65 if slash_dir > 0.0 else 1.25
		var a_end := 0.92 if slash_dir > 0.0 else -1.16
		var outer := PackedVector2Array()
		var inner := PackedVector2Array()
		var core_out := PackedVector2Array()
		var core_in := PackedVector2Array()
		for k in 11:
			var f := float(k) / 10.0
			var ang := lerpf(a_start, a_end, f)
			var taper := pow(sin(f * PI), 0.7) * (0.35 + 0.65 * f)
			var d := Vector2(cos(ang), sin(ang))
			outer.append(pivot + d * (r_in + (r_out - r_in) * taper))
			inner.append(pivot + d * (r_in + (r_out - r_in) * taper * 0.15))
			core_out.append(pivot + d * (r_in + (r_out - r_in) * taper))
			core_in.append(pivot + d * (r_in + (r_out - r_in) * taper * 0.72))
		inner.reverse()
		core_in.reverse()
		ci.draw_colored_polygon(outer + inner, Color(sm_col, 0.62 * sm))
		ci.draw_colored_polygon(core_out + core_in, Color(1.0, 0.98, 0.92, 0.9 * sm))

static func _draw_warrior_leg(ci: CanvasItem, hip: Vector2, foot: Vector2, back: bool, ameta: Dictionary, flash: float) -> void:
	var knee := _solve_2bone(hip, foot, 5.8, 5.8, -1.0)
	var c_dark: Color = ameta.dark
	var c_base: Color = ameta.base
	var c_mid: Color = ameta.mid
	var c_plate: Color = ameta.plate
	var c_plate_lit: Color = ameta.plate_lit
	var c_trim_dark: Color = ameta.trim_dark
	var c_trim: Color = ameta.trim
	var c_trim_lit: Color = ameta.trim_lit
	_draw_tapered_limb(ci, hip, knee, 2.5, 2.0, c_dark if back else c_base, c_base if back else c_mid, flash, false)
	_draw_tapered_limb(ci, knee, foot + Vector2(0.0, -1.2), 2.1, 1.8, c_base if back else c_plate, c_plate if back else c_plate_lit, flash, false)
	_draw_poly(ci, PackedVector2Array([
		knee + Vector2(-1.4, -1.2), knee + Vector2(1.8, -1.0), knee + Vector2(1.5, 1.2), knee + Vector2(-1.3, 1.0)
	]), c_trim_dark if back else c_trim, flash)
	_draw_poly(ci, PackedVector2Array([
		foot + Vector2(-2.2, -2.0), foot + Vector2(1.4, -2.0), foot + Vector2(3.6, 0.0), foot + Vector2(-2.2, 0.2)
	]), c_dark if back else c_plate, flash)
	_draw_poly(ci, PackedVector2Array([
		foot + Vector2(1.0, -1.5), foot + Vector2(3.6, 0.0), foot + Vector2(1.2, 0.2)
	]), c_trim if back else c_trim_lit, flash)

## ============================================================================
## 合成升阶精致纹饰与流光特效（随 rank 递增，不放大体型，越合越精致！）
## Rank 2+: 鎏金铆钉 / 铭文菱纹   Rank 3+: 嵌晶宝石与符文细边
## Rank 4+: 周期扫光与微光粒子     Rank 6+: 迷你旋转神铸纹章
## ============================================================================
static func _draw_shield_ornaments(ci: CanvasItem, pos: Vector2, r: float, sx: float, rot: float, wmeta: Dictionary, elem: Color, clock: float, flash: float) -> void:
	var rank: int = int(wmeta.get("rank", 1))
	if rank < 2:
		return
	var accent: Color = wmeta.get("accent", elem)
	var gold := Color("#ffd984")
	# Rank 2+: 外圈精致鎏金铆钉 + 内环细金丝纹
	var stud_n := 8 if rank < 4 else 10
	for i in stud_n:
		var a := float(i) * TAU / float(stud_n)
		var sp := Vector2(cos(a) * r * 0.88, sin(a) * r * 0.88)
		var stud := PackedVector2Array([
			sp + Vector2(0.0, -0.65), sp + Vector2(0.65, 0.0), sp + Vector2(0.0, 0.65), sp + Vector2(-0.65, 0.0)
		])
		_draw_poly(ci, _xf_pts(stud, pos, rot, sx, 1.0), C_BRONZE_GLINT if i % 2 == 0 else gold, flash)
	var fil := PackedVector2Array()
	for i in 12:
		var a := float(i) * TAU / 12.0
		fil.append(Vector2(cos(a) * r * 0.66, sin(a) * r * 0.66))
	var fil_pts := _xf_pts(fil, pos, rot, sx, 1.0)
	fil_pts.append(fil_pts[0])
	_draw_band(ci, fil_pts, 0.24, Color(gold, 0.72), flash)

	# Rank 3+: 四向尖角雕花纹饰 + 盾心镶嵌元素棱晶宝石
	if rank >= 3:
		for k in 4:
			var a := float(k) * PI * 0.5 + PI * 0.25
			var d := Vector2(cos(a), sin(a))
			var p := Vector2(-d.y, d.x)
			var chev := PackedVector2Array([
				d * (r * 0.64), d * (r * 0.42) + p * (r * 0.12), d * (r * 0.50), d * (r * 0.42) - p * (r * 0.12)
			])
			_draw_poly(ci, _xf_pts(chev, pos, rot, sx, 1.0), Color(accent, 0.88), flash)
		var gem_r := r * 0.22
		var gem := PackedVector2Array([
			Vector2(0.0, -gem_r * 1.25), Vector2(gem_r, 0.0), Vector2(0.0, gem_r * 1.25), Vector2(-gem_r, 0.0)
		])
		_draw_poly(ci, _xf_pts(gem, pos, rot, sx, 1.0), accent, flash)
		var gem_hi := PackedVector2Array([
			Vector2(0.0, -gem_r * 0.85), Vector2(gem_r * 0.52, -gem_r * 0.1), Vector2(0.0, 0.0), Vector2(-gem_r * 0.52, -gem_r * 0.1)
		])
		_draw_poly(ci, _xf_pts(gem_hi, pos, rot, sx, 1.0), Color(1.0, 0.98, 0.92, 0.94), flash)

	# Rank 4+: 盾面周期扫光 + 紧贴盾缘的细腻星点流光（绝不遮挡人物）
	if rank >= 4:
		var phase := fmod(clock * 0.85, 2.2)
		if phase < 0.75:
			var t := phase / 0.75
			var u := lerpf(-r * 0.65, r * 0.65, t)
			var sheen := PackedVector2Array([
				Vector2(u - r * 0.28, -r * 0.55), Vector2(u + r * 0.05, -r * 0.55),
				Vector2(u - r * 0.12, r * 0.55), Vector2(u - r * 0.45, r * 0.55)
			])
			ci.draw_colored_polygon(_xf_pts(sheen, pos, rot, sx, 1.0), Color(1.0, 0.97, 0.88, 0.42 * sin(t * PI)))
		var sparks := 2 if rank < 6 else 3
		for s_i in sparks:
			var a := clock * 2.3 + float(s_i) * TAU / float(sparks)
			var sp := _xf_pts(PackedVector2Array([Vector2(cos(a) * (r + 1.3), sin(a) * (r + 1.3))]), pos, rot, sx, 1.0)[0]
			var sr := 0.95 + 0.35 * sin(clock * 7.0 + float(s_i) * 2.1)
			ci.draw_colored_polygon(PackedVector2Array([
				sp + Vector2(0.0, -sr * 1.3), sp + Vector2(sr, 0.0), sp + Vector2(0.0, sr * 1.3), sp + Vector2(-sr, 0.0)
			]), Color(accent, 0.92))
			ci.draw_colored_polygon(PackedVector2Array([
				sp + Vector2(0.0, -sr * 0.55), sp + Vector2(sr * 0.45, 0.0), sp + Vector2(0.0, sr * 0.55), sp + Vector2(-sr * 0.45, 0.0)
			]), Color(1.0, 1.0, 1.0, 0.95))

	# Rank 6+: 盾心迷你旋转神铸星环纹章
	if rank >= 6:
		var sigil := PackedVector2Array()
		for k in 8:
			var a := -clock * 1.9 + float(k) * PI * 0.25
			var rad := r * (0.42 if k % 2 == 0 else 0.24)
			sigil.append(Vector2(cos(a) * rad, sin(a) * rad))
		var sig_pts := _xf_pts(sigil, pos, rot, sx, 1.0)
		sig_pts.append(sig_pts[0])
		_draw_band(ci, sig_pts, 0.25, Color(1.0, 0.94, 0.72, 0.82))

static func _draw_blade_ornaments(ci: CanvasItem, hand: Vector2, angle: float, wmeta: Dictionary, elem: Color, clock: float, blade_len: float, blade_w: float, flash: float) -> void:
	var rank: int = int(wmeta.get("rank", 1))
	if rank < 2:
		return
	var sc: float = float(wmeta.scale)
	var accent: Color = wmeta.get("accent", elem)
	var gold := Color("#ffd984")
	# Rank 2+: 剑脊鎏金菱纹铭文 + 护手金钉
	var runes := 3 if rank < 4 else 4
	for i in runes:
		var rx := lerpf(4.8, blade_len * 0.72, float(i) / float(maxi(1, runes - 1)))
		var rw := minf(1.0, blade_w * 0.45)
		var diamond := PackedVector2Array([
			Vector2(rx - 1.1, 0.0), Vector2(rx, -rw), Vector2(rx + 1.1, 0.0), Vector2(rx, rw)
		])
		_draw_poly(ci, _xf_pts(diamond, hand, angle, sc, sc), gold if i % 2 == 0 else C_BRONZE_GLINT, flash)

	# Rank 3+: 护手镶嵌元素棱晶 + 细锐发光剑脊纹
	if rank >= 3:
		var gem := PackedVector2Array([
			Vector2(1.1, -1.2), Vector2(2.3, 0.0), Vector2(1.1, 1.2), Vector2(-0.1, 0.0)
		])
		_draw_poly(ci, _xf_pts(gem, hand, angle, sc, sc), accent, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(1.1, -0.55), Vector2(1.7, 0.0), Vector2(1.1, 0.55), Vector2(0.5, 0.0)
		]), hand, angle, sc, sc), Color(1.0, 1.0, 1.0, 0.92), flash)
		var spine := _xf_pts(PackedVector2Array([
			Vector2(3.2, 0.0), Vector2(blade_len * 0.82, 0.0)
		]), hand, angle, sc, sc)
		_draw_band(ci, spine, 0.24 * sc, Color(accent, 0.78), flash)

	# Rank 4+: 沿刃扫过的金属流光 + 环绕剑锋微星点
	if rank >= 4:
		var phase := fmod(clock * 1.05, 1.8)
		if phase < 0.7:
			var t := phase / 0.7
			var gx := lerpf(3.5, blade_len * 0.9, t)
			var gw := blade_w * 0.92
			var glint := PackedVector2Array([
				Vector2(gx - 2.0, -gw), Vector2(gx + 0.6, -gw), Vector2(gx - 0.6, gw), Vector2(gx - 3.2, gw)
			])
			ci.draw_colored_polygon(_xf_pts(glint, hand, angle, sc, sc), Color(1.0, 0.98, 0.90, 0.62 * sin(t * PI)))
		var sparks := 2 if rank < 6 else 3
		for s_i in sparks:
			var u := fmod(clock * 0.65 + float(s_i) / float(sparks), 1.0)
			var sx_l := lerpf(4.0, blade_len * 0.94, u)
			var sy_l := sin(clock * 5.2 + float(s_i) * 2.4) * (blade_w + 1.5)
			var sp := _xf_pts(PackedVector2Array([Vector2(sx_l, sy_l)]), hand, angle, sc, sc)[0]
			var sr := (0.75 + 0.35 * sin(u * PI)) * sc
			ci.draw_colored_polygon(PackedVector2Array([
				sp + Vector2(0.0, -sr * 1.3), sp + Vector2(sr, 0.0), sp + Vector2(0.0, sr * 1.3), sp + Vector2(-sr, 0.0)
			]), Color(accent, 0.88 * sin(u * PI)))

	# Rank 6+: 剑尖星芒高光 + 护手迷你旋转秘纹环
	if rank >= 6:
		var tip_p := _xf_pts(PackedVector2Array([Vector2(blade_len * 0.96, 0.0)]), hand, angle, sc, sc)[0]
		var tr := (1.5 + 0.4 * sin(clock * 7.0)) * sc
		ci.draw_colored_polygon(PackedVector2Array([
			tip_p + Vector2(0.0, -tr), tip_p + Vector2(tr * 0.38, 0.0), tip_p + Vector2(0.0, tr), tip_p + Vector2(-tr * 0.38, 0.0)
		]), Color(1.0, 0.98, 0.88, 0.92))
		ci.draw_colored_polygon(PackedVector2Array([
			tip_p + Vector2(-tr, 0.0), tip_p + Vector2(0.0, tr * 0.38), tip_p + Vector2(tr, 0.0), tip_p + Vector2(0.0, -tr * 0.38)
		]), Color(1.0, 0.98, 0.88, 0.92))

static func _draw_round_shield(ci: CanvasItem, pos: Vector2, r: float, rot: float, wmeta: Dictionary, elem: Color, clock: float, casting: bool, flash: float) -> void:
	var sx := 0.78
	var pts_outer := PackedVector2Array()
	var pts_inner := PackedVector2Array()
	var segs := 14
	for i in segs:
		var a := float(i) * TAU / float(segs)
		pts_outer.append(Vector2(cos(a) * r, sin(a) * r))
		pts_inner.append(Vector2(cos(a) * (r * 0.79), sin(a) * (r * 0.79)))
	_draw_poly(ci, _xf_pts(pts_outer, pos, rot, sx, 1.0), C_BRONZE_DARK, flash)
	var lit_rim := PackedVector2Array()
	for i in range(6, 14):
		var a := float(i) * TAU / float(segs)
		lit_rim.append(Vector2(cos(a) * r, sin(a) * r))
	for i in range(13, 5, -1):
		var a := float(i) * TAU / float(segs)
		lit_rim.append(Vector2(cos(a) * (r * 0.78), sin(a) * (r * 0.78)))
	_draw_poly(ci, _xf_pts(lit_rim, pos, rot, sx, 1.0), C_BRONZE_LIT, flash)
	_draw_poly(ci, _xf_pts(pts_inner, pos, rot, sx, 1.0), C_NAVY, flash)
	for wedge in [0, 3, 7, 10]:
		var a0: float = float(wedge) * TAU / float(segs)
		var a1: float = float(wedge + 2) * TAU / float(segs)
		var wpts := PackedVector2Array([
			Vector2.ZERO,
			Vector2(cos(a0) * r * 0.78, sin(a0) * r * 0.78),
			Vector2(cos(a1) * r * 0.78, sin(a1) * r * 0.78)
		])
		_draw_poly(ci, _xf_pts(wpts, pos, rot, sx, 1.0), C_SLATE_LIT if wedge >= 7 else C_SLATE, flash)
	var boss := PackedVector2Array()
	for i in 8:
		var a := float(i) * TAU / 8.0
		boss.append(Vector2(cos(a) * r * 0.25, sin(a) * r * 0.25))
	_draw_poly(ci, _xf_pts(boss, pos, rot, sx, 1.0), C_BRONZE, flash)
	var glint := PackedVector2Array()
	for i in 6:
		var a := float(i) * TAU / 6.0
		glint.append(Vector2(-0.5 + cos(a) * r * 0.11, -0.6 + sin(a) * r * 0.11))
	_draw_poly(ci, _xf_pts(glint, pos, rot, sx, 1.0), C_BRONZE_GLINT, flash)
	_draw_shield_ornaments(ci, pos, r, sx, rot, wmeta, elem, clock, flash)
	var gcol: Color = elem if casting else wmeta.glow
	if gcol.a > 0.05:
		var ring_pts := _xf_pts(pts_outer, pos, rot, sx * 1.05, 1.05)
		ring_pts.append(ring_pts[0])
		_draw_band(ci, ring_pts, 0.48, Color(gcol, 0.72 if casting else 0.42))

## 熔炉战刀副手：菱角黑铁六角盾 + 炽热熔纹
static func _draw_hex_shield(ci: CanvasItem, pos: Vector2, r: float, rot: float, wmeta: Dictionary, elem: Color, clock: float, casting: bool, flash: float) -> void:
	var sx := 0.82
	var outer := PackedVector2Array([
		Vector2(0.0, -r * 1.08), Vector2(r * 0.88, -r * 0.45), Vector2(r * 0.82, r * 0.48),
		Vector2(0.0, r * 1.12), Vector2(-r * 0.82, r * 0.48), Vector2(-r * 0.88, -r * 0.45)
	])
	var inner := PackedVector2Array()
	for v in outer:
		inner.append(v * 0.76)
	_draw_poly(ci, _xf_pts(outer, pos, rot, sx, 1.0), Color("#261b21"), flash)
	_draw_poly(ci, _xf_pts(inner, pos, rot, sx, 1.0), Color("#3d2a30"), flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([inner[0], inner[1], Vector2.ZERO, inner[5]]), pos, rot, sx, 1.0), Color("#69494c"), flash)
	# 熔炉橙红斜裂纹
	var ember := _xf_pts(PackedVector2Array([
		Vector2(-r * 0.35, -r * 0.55), Vector2(r * 0.15, -r * 0.05), Vector2(-r * 0.15, r * 0.55)
	]), pos, rot, sx, 1.0)
	_draw_band(ci, ember, 0.9, Color("#ff7c38"), flash)
	_draw_band(ci, ember, 0.4, Color("#fff2bd"), flash)
	_draw_shield_ornaments(ci, pos, r * 0.92, sx, rot, wmeta, elem, clock, flash)
	var gcol: Color = elem if casting else wmeta.glow
	if gcol.a > 0.05:
		var rim := _xf_pts(outer, pos, rot, sx * 1.05, 1.05)
		rim.append(rim[0])
		_draw_band(ci, rim, 0.45, Color(gcol, 0.72 if casting else 0.4))

## 壁垒重盾：超大型半身鎏金鸢形塔盾
static func _draw_tower_shield(ci: CanvasItem, pos: Vector2, sc: float, rot: float, wmeta: Dictionary, elem: Color, clock: float, casting: bool, flash: float) -> void:
	var outer := PackedVector2Array([
		Vector2(-6.4, -10.5), Vector2(0.0, -12.0), Vector2(6.6, -10.2),
		Vector2(7.0, 2.2), Vector2(3.6, 8.8), Vector2(0.0, 11.8),
		Vector2(-3.8, 8.6), Vector2(-6.8, 2.0)
	])
	var inner := PackedVector2Array()
	for v in outer:
		inner.append(v * 0.80)
	_draw_poly(ci, _xf_pts(outer, pos, rot, sc * 0.86, sc), C_BRONZE_DARK, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		outer[0], outer[1], outer[2], inner[2], inner[1], inner[0]
	]), pos, rot, sc * 0.86, sc), C_BRONZE_LIT, flash)
	_draw_poly(ci, _xf_pts(inner, pos, rot, sc * 0.86, sc), C_NAVY, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		inner[0], inner[1], Vector2(0.0, 0.0), inner[7]
	]), pos, rot, sc * 0.86, sc), C_SLATE_LIT, flash)
	# 中央金铜十字徽章
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-1.1, -8.2), Vector2(1.1, -8.2), Vector2(1.0, 8.2), Vector2(-1.0, 8.2)
	]), pos, rot, sc * 0.86, sc), C_BRONZE_LIT, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-4.8, -2.0), Vector2(4.8, -2.0), Vector2(4.8, 0.2), Vector2(-4.8, 0.2)
	]), pos, rot, sc * 0.86, sc), C_BRONZE, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.0, -3.4), Vector2(2.4, -0.9), Vector2(0.0, 1.6), Vector2(-2.4, -0.9)
	]), pos, rot, sc * 0.86, sc), C_BRONZE_GLINT, flash)
	_draw_shield_ornaments(ci, pos + Vector2(0.0, -0.8), 7.8 * sc, 0.72, rot, wmeta, elem, clock, flash)
	var gcol: Color = elem if casting else wmeta.glow
	if gcol.a > 0.05:
		var rim := _xf_pts(outer, pos, rot, sc * 0.90, sc * 1.04)
		rim.append(rim[0])
		_draw_band(ci, rim, 0.52, Color(gcol, 0.78 if casting else 0.42))

static func _draw_warrior_weapon(ci: CanvasItem, hand: Vector2, angle: float, wmeta: Dictionary, elem: Color, clock: float, active_glow: bool, flash: float) -> void:
	var sc: float = float(wmeta.scale)
	var style: String = str(wmeta.get("style", "sword_shield"))
	var gcol: Color = elem if active_glow else wmeta.glow

	if style == "greatsword":
		# 赤铜重剑：超宽超长双手赤铜裂刃巨剑！
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-6.5, -1.0), Vector2(1.0, -1.0), Vector2(1.0, 1.0), Vector2(-6.5, 1.0)
		]), hand, angle, sc, sc), Color("#6e2420"), flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-8.2, 0.0), Vector2(-6.4, -1.8), Vector2(-4.8, 0.0), Vector2(-6.4, 1.8)
		]), hand, angle, sc, sc), C_BRONZE_GLINT, flash)
		# 展翼鎏金护手
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(0.0, -5.8), Vector2(2.8, -4.6), Vector2(3.6, 0.0), Vector2(2.8, 4.6), Vector2(0.0, 5.8), Vector2(0.8, 0.0)
		]), hand, angle, sc, sc), C_BRONZE_DARK, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(0.2, -5.6), Vector2(2.6, -4.4), Vector2(3.4, 0.0), Vector2(0.8, 0.0)
		]), hand, angle, sc, sc), C_BRONZE_LIT, flash)
		# 巨型赤铜双刃剑身
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(2.6, -3.4), Vector2(12.0, -3.0), Vector2(13.5, -1.8), Vector2(14.8, -2.9),
			Vector2(22.5, -2.2), Vector2(26.8, 0.0), Vector2(2.6, 0.0)
		]), hand, angle, sc, sc), Color("#f5c88c"), flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(2.6, 0.0), Vector2(26.8, 0.0), Vector2(22.5, 2.3), Vector2(14.8, 2.9),
			Vector2(13.5, 1.9), Vector2(12.0, 3.0), Vector2(2.6, 3.4)
		]), hand, angle, sc, sc), Color("#944e2b"), flash)
		# 中央血槽金脊
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(3.4, -0.9), Vector2(20.5, -0.6), Vector2(23.0, 0.0), Vector2(20.5, 0.6), Vector2(3.4, 0.9)
		]), hand, angle, sc, sc), Color("#fff5d4"), flash)
		if gcol.a > 0.05:
			var edge := _xf_pts(PackedVector2Array([
				Vector2(2.8, -3.4), Vector2(22.5, -2.2), Vector2(27.0, 0.0), Vector2(22.5, 2.3), Vector2(2.8, 3.4)
			]), hand, angle, sc, sc)
			_draw_band(ci, edge, 0.52 * sc, Color(gcol, 0.85 if active_glow else 0.45))
		_draw_blade_ornaments(ci, hand, angle, wmeta, elem, clock, 26.8, 2.6, flash)
		return

	if style == "saber":
		# 熔炉战刀：上翘弧形宽背重弯刀 + 炽热火刃！
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-4.4, -0.8), Vector2(1.0, -0.8), Vector2(1.0, 0.8), Vector2(-4.4, 0.8)
		]), hand, angle, sc, sc), Color("#261a1d"), flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(0.0, -3.2), Vector2(2.4, -2.2), Vector2(2.2, 2.6), Vector2(-0.6, 3.2)
		]), hand, angle, sc, sc), Color("#8f4728"), flash)
		# 暗铁弧形刀背
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(2.0, -1.6), Vector2(10.5, -2.6), Vector2(17.8, -4.6), Vector2(22.2, -3.4),
			Vector2(18.0, -1.2), Vector2(9.6, 0.2), Vector2(2.0, 0.4)
		]), hand, angle, sc, sc), Color("#2e262e"), flash)
		# 炽热锯齿弧刃
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(2.0, 0.4), Vector2(9.6, 0.2), Vector2(18.0, -1.2), Vector2(22.2, -3.4),
			Vector2(19.6, 0.8), Vector2(12.2, 2.5), Vector2(2.0, 2.0)
		]), hand, angle, sc, sc), Color("#ff8a3d"), flash)
		_draw_band(ci, _xf_pts(PackedVector2Array([
			Vector2(3.0, 1.4), Vector2(11.8, 1.7), Vector2(18.6, 0.1), Vector2(21.6, -2.8)
		]), hand, angle, sc, sc), 0.42 * sc, Color("#fff2b8"), flash)
		_draw_blade_ornaments(ci, hand, angle, wmeta, elem, clock, 21.0, 1.8, flash)
		return

	if style == "tower_shield":
		# 壁垒重盾配短阔剑（短而厚重，把视觉焦点让给巨塔盾）
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-3.6, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-3.6, 0.8)
		]), hand, angle, sc, sc), C_LEATHER_DARK, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(0.2, -3.0), Vector2(1.8, -2.6), Vector2(1.8, 2.6), Vector2(0.2, 3.0)
		]), hand, angle, sc, sc), C_BRONZE_LIT, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(1.8, -1.9), Vector2(11.8, -1.4), Vector2(14.8, 0.0), Vector2(1.8, 0.0)
		]), hand, angle, sc, sc), C_STEEL_LIT, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(1.8, 0.0), Vector2(14.8, 0.0), Vector2(11.8, 1.4), Vector2(1.8, 1.9)
		]), hand, angle, sc, sc), C_STEEL_DARK, flash)
		_draw_blade_ornaments(ci, hand, angle, wmeta, elem, clock, 14.8, 1.5, flash)
		return

	# 默认剑盾配宽刃大剑
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-4.2, -0.8), Vector2(0.8, -0.8), Vector2(0.8, 0.8), Vector2(-4.2, 0.8)
	]), hand, angle, sc, sc), C_LEATHER_DARK, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-5.4, 0.0), Vector2(-4.2, -1.2), Vector2(-3.2, 0.0), Vector2(-4.2, 1.2)
	]), hand, angle, sc, sc), C_BRONZE_LIT, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.2, -3.6), Vector2(2.0, -3.2), Vector2(2.2, 3.2), Vector2(0.2, 3.6)
	]), hand, angle, sc, sc), C_BRONZE, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.2, -3.6), Vector2(2.0, -3.2), Vector2(2.0, 0.0), Vector2(0.2, 0.0)
	]), hand, angle, sc, sc), C_BRONZE_LIT, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(2.0, -1.9), Vector2(11.2, -1.5), Vector2(12.2, -0.6), Vector2(13.0, -1.4),
		Vector2(17.8, -0.9), Vector2(20.6, 0.0), Vector2(2.0, 0.0)
	]), hand, angle, sc, sc), C_STEEL_LIT, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(2.0, 0.0), Vector2(20.6, 0.0), Vector2(17.8, 1.0), Vector2(2.0, 1.9)
	]), hand, angle, sc, sc), C_STEEL_DARK, flash)
	if gcol.a > 0.05:
		var edge := _xf_pts(PackedVector2Array([
			Vector2(2.2, -1.9), Vector2(17.8, -0.9), Vector2(20.8, 0.0), Vector2(17.8, 1.0), Vector2(2.2, 1.9)
		]), hand, angle, sc, sc)
		_draw_band(ci, edge, 0.45 * sc, Color(gcol, 0.85 if active_glow else 0.45))
	_draw_blade_ornaments(ci, hand, angle, wmeta, elem, clock, 20.6, 1.6, flash)

## ============================================================================
## 射手分件骨骼：支持多弓箭（长弓 / 反曲弓 / 霜羽短弓）与多护甲换装
## ============================================================================
static func _draw_archer_rig(ci: CanvasItem, p: Dictionary, rig: Dictionary, st: Dictionary, clock: float, elem: Color, wmeta: Dictionary, ameta: Dictionary, flash: float) -> void:
	var gait: float = p.walk * 1.02
	var wind: float = float(st.wind)
	var strike: float = float(st.strike)
	var stride: float = float(st.stride)
	var run_mix: float = float(st.run_mix)
	var breath: float = float(st.breath)
	var aim: float = float(rig.aim)
	var cape_lag: Vector2 = rig.cape_lag
	var tail_lag: float = float(rig.tail_lag)
	var wstyle: String = str(wmeta.get("style", "longbow"))
	var has_cape: bool = bool(ameta.has_cape)
	var heavy_armor: bool = bool(ameta.heavy)

	var c_dark: Color = ameta.dark
	var c_base: Color = ameta.base
	var c_mid: Color = ameta.mid
	var c_lit: Color = ameta.lit
	var c_cape_dark: Color = ameta.cape_dark
	var c_cape: Color = ameta.cape
	var c_cape_lit: Color = ameta.cape_lit
	var c_trim_lit: Color = ameta.trim_lit

	var torso_lean: float = 0.22 * stride + 0.16 * run_mix - 0.14 * wind - 0.18 * strike
	var hip_y: float = -11.4 + 0.3 * breath + 0.8 * wind
	var hip := Vector2(0.5 * stride - 1.0 * strike, hip_y)
	var shoulder_c := hip + Vector2(sin(torso_lean) * 9.8, -cos(torso_lean) * 9.8)

	# 1. 飘动游侠短斗篷
	if has_cape:
		var c0 := shoulder_c + Vector2(-3.2, 0.2)
		var c1 := shoulder_c + Vector2(1.4, 0.8)
		var cm := c0 + Vector2(-5.5, 4.8) + cape_lag * 0.72
		var ct1 := c0 + Vector2(-10.2, 10.5) + cape_lag * 1.28
		var ct2 := c0 + Vector2(-5.0, 12.2) + cape_lag * 0.92
		_draw_poly(ci, PackedVector2Array([c0, c1, ct2, ct1, cm]), c_cape_dark, flash)
		_draw_poly(ci, PackedVector2Array([c0, c0 + Vector2(2.2, 0.8), ct2, ct1, cm]), c_cape_lit, flash)
		if heavy_armor:
			_draw_band(ci, PackedVector2Array([ct1 + Vector2(0.6, -0.6), ct2 + Vector2(-0.4, -0.8)]), 0.5, c_trim_lit, flash)

	# 2. 腰间箭袋 + 三支羽箭
	var q_pos := hip + Vector2(-4.4, -0.5)
	var q_rot: float = -0.45 + torso_lean * 0.5 + 0.08 * sin(gait) * stride
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-2.2, -3.0), Vector2(2.0, -3.0), Vector2(1.6, 3.8), Vector2(-2.4, 3.4)
	]), q_pos, q_rot), C_LEATHER_DARK, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-2.2, -3.0), Vector2(0.2, -3.0), Vector2(0.0, 3.6), Vector2(-2.4, 3.4)
	]), q_pos, q_rot), C_LEATHER_LIT, flash)
	var fletch_col := Color("#9fe6f7") if wstyle == "frostbow" else Color("#e5f0f5")
	for k in 3:
		var ax := -1.1 + float(k) * 1.1
		var shaft_pts := _xf_pts(PackedVector2Array([Vector2(ax, -3.0), Vector2(ax - 0.5, -6.2)]), q_pos, q_rot)
		_draw_band(ci, shaft_pts, 0.36, c_trim_lit, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(ax - 0.5, -6.6), Vector2(ax - 1.5, -5.0), Vector2(ax + 0.4, -5.1)
		]), q_pos, q_rot), fletch_col, flash)

	# 3. 远侧腿
	var feet := _leg_targets(gait, stride, run_mix, 3.8, 1.1)
	_draw_archer_leg(ci, hip + Vector2(-1.8, 0.2), feet[0] + Vector2(-1.2 * wind, 0.0), true, ameta, flash)

	# 4. 远侧持弓手
	var bow_sh := shoulder_c + Vector2(2.4, 1.4)
	var bow_aim := aim if p.act != "" else clampf(aim * 0.35 + 0.22 * stride, -0.45, 0.55)
	var aim_vec := Vector2(cos(bow_aim), sin(bow_aim))
	var bow_dist := 9.2 if p.act != "" else 7.2
	var bow_hand := bow_sh + aim_vec * bow_dist
	if p.act == "":
		bow_hand += Vector2(sin(gait + PI) * 2.0 * stride, 1.8)
	var bow_elbow := _solve_2bone(bow_sh, bow_hand, 4.8, 4.8, 1.0)
	_draw_tapered_limb(ci, bow_sh, bow_elbow, 1.7, 1.4, c_dark, c_base, flash, false)
	_draw_tapered_limb(ci, bow_elbow, bow_hand, 1.5, 1.2, c_base, c_mid, flash, false)

	# 5. 前腿
	_draw_archer_leg(ci, hip + Vector2(1.8, 0.3), feet[1] + Vector2(1.0 * wind, 0.0), false, ameta, flash)

	# 6. 修身游侠外套 + 斜背皮带 + 披肩
	var t_dir := Vector2(sin(torso_lean), -cos(torso_lean))
	var t_perp := Vector2(t_dir.y, -t_dir.x)
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 4.4, hip + t_perp * 4.2,
		hip + t_perp * 5.2 + Vector2(0.6, 5.2), hip - t_perp * 5.0 + Vector2(-1.0, 5.4)
	]), c_dark, flash)
	_draw_poly(ci, PackedVector2Array([
		hip + t_perp * 0.2, hip + t_perp * 4.2,
		hip + t_perp * 5.0 + Vector2(0.5, 5.0), hip + t_perp * 0.6 + Vector2(0.0, 5.0)
	]), c_mid, flash)
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 4.2, shoulder_c - t_perp * 4.8, shoulder_c + t_perp * 4.5, hip + t_perp * 4.0
	]), c_base, flash)
	_draw_poly(ci, PackedVector2Array([
		hip - t_perp * 4.2, shoulder_c - t_perp * 4.8, shoulder_c + t_perp * 0.5, hip + t_perp * 0.5
	]), c_mid, flash)
	_draw_band(ci, PackedVector2Array([shoulder_c + t_perp * 3.2, hip - t_perp * 3.8]), 0.6, c_trim_lit if heavy_armor else C_LEATHER_LIT, flash)
	_draw_band(ci, PackedVector2Array([hip - t_perp * 4.3, hip + t_perp * 4.2]), 0.75, C_LEATHER, flash)
	if has_cape:
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-5.8, -0.5), Vector2(-1.0, -2.5), Vector2(4.4, -1.6), Vector2(5.4, 1.4), Vector2(-4.4, 2.2)
		]), shoulder_c + t_dir * 0.4, torso_lean * 0.8), c_cape, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-5.6, -0.5), Vector2(-1.0, -2.5), Vector2(3.8, -1.6), Vector2(-0.5, 0.8)
		]), shoulder_c + t_dir * 0.4, torso_lean * 0.8), c_cape_lit, flash)
		if heavy_armor:
			_draw_band(ci, _xf_pts(PackedVector2Array([Vector2(-4.4, 1.8), Vector2(4.8, 1.0)]), shoulder_c + t_dir * 0.4, torso_lean * 0.8), 0.5, c_trim_lit, flash)

	# 7. 头部 + 尖顶游侠兜帽 + 飘动帽尾 + 锐利眉眼
	var head_c := shoulder_c + t_dir * 4.2 + Vector2(0.6, 0.0)
	var head_rot: float = torso_lean * 0.35 + (aim * 0.25 if p.act != "" else 0.0)
	var tail_a: float = head_rot - 0.15 + tail_lag + 0.18 * stride
	if has_cape:
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-2.6, -1.2), Vector2(-6.8, -2.0), Vector2(-5.4, 0.2), Vector2(-2.4, 0.4)
		]), head_c, tail_a), c_mid, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-3.8, -2.8), Vector2(-1.2, -4.7), Vector2(2.8, -3.4),
		Vector2(3.4, -0.6), Vector2(1.8, 2.8), Vector2(-3.2, 2.2)
	]), head_c, head_rot), c_dark, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-3.8, -2.8), Vector2(-1.2, -4.7), Vector2(2.6, -3.4), Vector2(-0.4, -1.2)
	]), head_c, head_rot), c_lit, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.6, -1.8), Vector2(3.1, -1.5), Vector2(3.7, 0.1), Vector2(2.4, 2.0), Vector2(0.5, 1.8)
	]), head_c, head_rot), C_SKIN, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(1.1, -1.4), Vector2(3.0, -1.1), Vector2(2.8, -0.6), Vector2(1.2, -0.8)
	]), head_c, head_rot), C_INK, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(1.5, -0.8), Vector2(2.6, -0.7), Vector2(2.3, -0.25), Vector2(1.6, -0.35)
	]), head_c, head_rot), Color("#faf2e6"), flash)

	# 8. 弓箭 + 拉弦手
	var draw_amt: float = wind if p.act != "" else 0.0
	var pull_sh := shoulder_c + Vector2(-2.2, 1.4)
	var sc: float = float(wmeta.scale)
	var string_mid := bow_hand + aim_vec * ((-2.2 - draw_amt * 5.6) * sc)
	var pull_hand := string_mid
	if p.act == "":
		pull_hand = pull_sh + Vector2(sin(gait) * 2.6 * stride + 2.4, 4.4 - absf(sin(gait)) * 0.8 * stride)
	elif strike > 0.0:
		pull_hand = pull_sh + Vector2(-2.6 * strike, 1.2)
	var pull_elbow := _solve_2bone(pull_sh, pull_hand, 4.6, 4.6, 1.0)
	if wstyle != "none":
		_draw_recurve_bow(ci, bow_hand, bow_aim, draw_amt, strike, wmeta, elem, clock, p.act != "", flash)
	_draw_tapered_limb(ci, pull_sh, pull_elbow, 1.8, 1.4, c_mid, c_lit, flash, false)
	_draw_tapered_limb(ci, pull_elbow, pull_hand, 1.5, 1.2, C_LEATHER_DARK, C_LEATHER_LIT, flash, false)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-1.1, -1.0), Vector2(1.2, -0.8), Vector2(1.2, 1.0), Vector2(-1.0, 1.1)
	]), pull_hand, 0.0), C_SKIN, flash)

static func _draw_archer_leg(ci: CanvasItem, hip: Vector2, foot: Vector2, back: bool, ameta: Dictionary, flash: float) -> void:
	var knee := _solve_2bone(hip, foot, 6.0, 5.8, -1.0)
	var c_dark: Color = ameta.dark
	var c_base: Color = ameta.base
	var c_mid: Color = ameta.mid
	_draw_tapered_limb(ci, hip, knee, 2.0, 1.6, c_dark if back else c_base, c_base if back else c_mid, flash, false)
	_draw_tapered_limb(ci, knee, foot + Vector2(0.0, -1.0), 1.6, 1.3, C_LEATHER_DARK if back else C_LEATHER, C_LEATHER if back else C_LEATHER_LIT, flash, false)
	_draw_poly(ci, PackedVector2Array([
		foot + Vector2(-1.6, -1.6), foot + Vector2(1.2, -1.6), foot + Vector2(3.4, 0.0), foot + Vector2(-1.6, 0.2)
	]), C_LEATHER_DARK if back else C_LEATHER_LIT, flash)

static func _draw_recurve_bow(ci: CanvasItem, hand: Vector2, angle: float, draw_amt: float, strike: float, wmeta: Dictionary, elem: Color, clock: float, aiming: bool, flash: float) -> void:
	var sc: float = float(wmeta.scale)
	var style: String = str(wmeta.get("style", "longbow"))
	var flex := draw_amt * 1.6
	var half_h := 11.4 if style == "longbow" else (8.6 if style == "frostbow" else 9.8)
	var bend_x := 1.4 if style == "longbow" else (2.7 if style == "recurve" else 2.2)
	var tip_x := -1.8 if style == "longbow" else (-2.6 if style == "recurve" else -2.0)
	var top_tip := Vector2(tip_x - flex, -half_h + flex * 0.35) * sc
	var bot_tip := Vector2(tip_x - flex, half_h - flex * 0.35) * sc
	var string_mid_local := Vector2(tip_x - draw_amt * 5.6 + sin(strike * PI * 3.0) * 1.5 * strike, 0.0) * sc
	# 锐利弓弦
	var s_pts := _xf_pts(PackedVector2Array([top_tip, string_mid_local, bot_tip]), hand, angle)
	_draw_band(ci, s_pts, 0.28, Color("#d4f4ff", 0.95) if style == "frostbow" else Color("#f2e8da", 0.92))
	# 按弓型配色（长弓：暖棕红木；反曲弓：金铜猎弓；霜羽短弓：棱角寒晶蓝弓）
	var col_dark := Color("#2a546e") if style == "frostbow" else (C_BRONZE_DARK if style == "recurve" else C_LEATHER_DARK)
	var col_lit := Color("#8ee6fa") if style == "frostbow" else (C_BRONZE_LIT if style == "recurve" else C_LEATHER_LIT)
	var col_tip := Color("#e8fbff") if style == "frostbow" else (C_BRONZE_GLINT if style == "recurve" else C_BRONZE_LIT)
	var bow_outer := PackedVector2Array([
		top_tip + Vector2(0.6, 0.0) * sc,
		Vector2(bend_x - flex * 0.35, -half_h * 0.54) * sc,
		Vector2(1.6, 0.0) * sc,
		Vector2(bend_x - flex * 0.35, half_h * 0.54) * sc,
		bot_tip + Vector2(0.6, 0.0) * sc,
		bot_tip + Vector2(-0.5, 0.1) * sc,
		Vector2(bend_x - 1.4 - flex * 0.35, half_h * 0.50) * sc,
		Vector2(-0.1, 0.0) * sc,
		Vector2(bend_x - 1.4 - flex * 0.35, -half_h * 0.50) * sc,
		top_tip + Vector2(-0.5, -0.1) * sc
	])
	_draw_poly(ci, _xf_pts(bow_outer, hand, angle), col_dark, flash)
	var bow_lit := PackedVector2Array([
		top_tip + Vector2(0.6, 0.0) * sc,
		Vector2(bend_x - flex * 0.35, -half_h * 0.54) * sc,
		Vector2(1.6, 0.0) * sc,
		Vector2(bend_x - flex * 0.35, half_h * 0.54) * sc,
		bot_tip + Vector2(0.6, 0.0) * sc,
		Vector2(bend_x - 0.7 - flex * 0.35, half_h * 0.51) * sc,
		Vector2(0.9, 0.0) * sc,
		Vector2(bend_x - 0.7 - flex * 0.35, -half_h * 0.51) * sc
	])
	_draw_poly(ci, _xf_pts(bow_lit, hand, angle), col_lit, flash)
	for tip in [top_tip, bot_tip]:
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			tip + Vector2(-0.8, -0.7) * sc, tip + Vector2(1.1, -0.5) * sc,
			tip + Vector2(1.0, 0.7) * sc, tip + Vector2(-0.8, 0.6) * sc
		]), hand, angle), col_tip, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-0.3, -1.8) * sc, Vector2(1.7, -1.8) * sc, Vector2(1.7, 1.8) * sc, Vector2(-0.3, 1.8) * sc
	]), hand, angle), C_NAVY_MID if style == "frostbow" else C_BRONZE_DARK, flash)
	var gcol: Color = elem if aiming else wmeta.glow
	if gcol.a > 0.05:
		var glow_pts := _xf_pts(PackedVector2Array([
			top_tip + Vector2(0.6, 0.0) * sc, Vector2(bend_x + 0.1 - flex * 0.35, -half_h * 0.54) * sc,
			Vector2(1.7, 0.0) * sc, Vector2(bend_x + 0.1 - flex * 0.35, half_h * 0.54) * sc, bot_tip + Vector2(0.6, 0.0) * sc
		]), hand, angle)
		_draw_band(ci, glow_pts, 0.35, Color(gcol, 0.65 if aiming else 0.38))
	# 高阶弓箭精致纹饰（金丝花纹、握把嵌晶、星点流光）
	var rank: int = int(wmeta.get("rank", 1))
	if rank >= 2:
		var acc: Color = wmeta.get("accent", elem)
		for side in [-1.0, 1.0]:
			var m_pt := Vector2(bend_x - 0.1 - flex * 0.35, side * half_h * 0.52) * sc
			_draw_poly(ci, _xf_pts(PackedVector2Array([
				m_pt + Vector2(-0.8, -0.7) * sc, m_pt + Vector2(0.9, 0.0) * sc, m_pt + Vector2(-0.8, 0.7) * sc
			]), hand, angle), C_BRONZE_GLINT, flash)
		if rank >= 3:
			_draw_poly(ci, _xf_pts(PackedVector2Array([
				Vector2(0.7, -1.2) * sc, Vector2(1.8, 0.0) * sc, Vector2(0.7, 1.2) * sc, Vector2(-0.3, 0.0) * sc
			]), hand, angle), acc, flash)
		if rank >= 4:
			for s_i in (2 if rank < 6 else 3):
				var u := fmod(clock * 0.7 + float(s_i) * 0.35, 1.0)
				var sp := _xf_pts(PackedVector2Array([Vector2(bend_x * 0.8 + sin(u * PI) * 1.4, lerpf(-half_h * 0.85, half_h * 0.85, u)) * sc]), hand, angle)[0]
				var sr := 0.8 * sc
				ci.draw_colored_polygon(PackedVector2Array([
					sp + Vector2(0.0, -sr * 1.3), sp + Vector2(sr, 0.0), sp + Vector2(0.0, sr * 1.3), sp + Vector2(-sr, 0.0)
				]), Color(acc, 0.85 * sin(u * PI)))
	if draw_amt > 0.05:
		var a_tail := string_mid_local
		var a_head := Vector2(6.4 + draw_amt * 1.4, 0.0) * sc
		var arrow_pts := _xf_pts(PackedVector2Array([a_tail, a_head]), hand, angle)
		_draw_band(ci, arrow_pts, 0.38 * sc, Color("#f7f1e6"))
		var tip_poly := _xf_pts(PackedVector2Array([
			a_head + Vector2(3.8, 0.0) * sc, a_head + Vector2(-0.6, -1.7) * sc, a_head + Vector2(-0.6, 1.7) * sc
		]), hand, angle)
		ci.draw_colored_polygon(tip_poly, elem)
		var glint_poly := _xf_pts(PackedVector2Array([
			a_head + Vector2(2.6, 0.0) * sc, a_head + Vector2(0.2, -0.7) * sc, a_head + Vector2(0.2, 0.7) * sc
		]), hand, angle)
		ci.draw_colored_polygon(glint_poly, Color(1.0, 1.0, 1.0, 0.9 * draw_amt))

## ============================================================================
## 法师分件骨骼：支持多法杖（环首杖 / 赤焰权杖 / 星月法杖）与多护甲换装
## ============================================================================
static func _draw_mage_rig(ci: CanvasItem, p: Dictionary, rig: Dictionary, st: Dictionary, clock: float, elem: Color, wmeta: Dictionary, ameta: Dictionary, flash: float) -> void:
	var gait: float = p.walk * 0.9
	var wind: float = float(st.wind)
	var strike: float = float(st.strike)
	var follow: float = float(st.follow)
	var stride: float = float(st.stride)
	var run_mix: float = float(st.run_mix)
	var breath: float = float(st.breath)
	var aim: float = float(rig.aim)
	var cape_lag: Vector2 = rig.cape_lag
	var tail_lag: float = float(rig.tail_lag)
	var wstyle: String = str(wmeta.get("style", "ring_staff"))
	var has_cape: bool = bool(ameta.has_cape)
	var heavy_armor: bool = bool(ameta.heavy)

	var c_dark: Color = ameta.dark
	var c_base: Color = ameta.base
	var c_mid: Color = ameta.mid
	var c_lit: Color = ameta.lit
	var c_plate_lit: Color = ameta.plate_lit
	var c_cape: Color = ameta.cape
	var c_trim: Color = ameta.trim
	var c_trim_lit: Color = ameta.trim_lit

	var torso_lean: float = 0.14 * stride + 0.12 * run_mix - 0.12 * wind + 0.22 * strike
	var hip_y: float = -10.8 + 0.35 * breath - 0.8 * wind
	var hip := Vector2(0.4 * stride, hip_y)
	var shoulder_c := hip + Vector2(sin(torso_lean) * 9.8, -cos(torso_lean) * 9.8)

	# 1. 长袍下小短靴
	var feet := _leg_targets(gait, stride, run_mix, 2.8, 0.85)
	for idx in 2:
		var fp: Vector2 = feet[idx]
		var col := c_dark if idx == 0 else c_mid
		_draw_poly(ci, PackedVector2Array([
			fp + Vector2(-1.8, -3.2), fp + Vector2(1.4, -3.2), fp + Vector2(2.8, 0.0), fp + Vector2(-1.8, 0.2)
		]), col, flash)

	# 2. 宽大法袍外摆 + 锐利滚边
	var flare: float = 1.4 * wind + 1.8 * strike + 0.8 * stride
	var hem_l := hip + Vector2(-6.6 - flare, 9.2) + cape_lag * 0.65
	var hem_m := hip + Vector2(-0.2, 9.8) + cape_lag * 0.28
	var hem_r := hip + Vector2(6.0 + flare * 0.7, 9.0) + cape_lag * 0.15
	_draw_poly(ci, PackedVector2Array([
		shoulder_c + Vector2(-5.2, 0.5), shoulder_c + Vector2(4.6, 0.5), hem_r, hem_m, hem_l
	]), c_dark, flash)
	_draw_poly(ci, PackedVector2Array([
		shoulder_c + Vector2(-4.4, 0.8), shoulder_c + Vector2(1.2, 0.8), hem_m + Vector2(1.0, -0.4), hem_l + Vector2(1.0, -0.4)
	]), c_base if not heavy_armor else c_cape, flash)
	_draw_poly(ci, PackedVector2Array([
		shoulder_c + Vector2(-4.4, 0.8), shoulder_c + Vector2(-1.6, 0.8), hem_l + Vector2(2.6, -0.6), hem_l + Vector2(0.8, -0.6)
	]), c_mid, flash)
	_draw_band(ci, PackedVector2Array([hem_l + Vector2(0.4, -1.2), hem_m + Vector2(0.0, -1.1), hem_r + Vector2(-0.4, -1.2)]), 0.6, c_trim_lit if heavy_armor else c_trim, flash)

	# 3. 副手宽袖 + 铜法器
	var off_sh := shoulder_c + Vector2(-3.8, 1.4)
	var off_hand := off_sh + Vector2(-3.8 - 1.6 * wind, 4.8 - 4.2 * wind - 2.0 * strike)
	if p.act == "":
		off_hand += Vector2(sin(gait) * 1.8 * stride, 0.0)
	_draw_tapered_limb(ci, off_sh, off_hand, 2.4, 2.8, c_dark, c_mid, flash, false)
	_draw_poly(ci, _xf_pts(PackedVector2Array([Vector2(-1.1, -1.0), Vector2(1.1, -1.0), Vector2(1.0, 1.0), Vector2(-1.0, 1.0)]), off_hand, 0.0), C_INK, flash)
	_draw_band(ci, PackedVector2Array([off_hand + Vector2(-2.4, 0.5), off_hand + Vector2(1.4, -0.6)]), 0.5, c_trim_lit, flash)

	# 4. 双 V 字暖铜滚边肩披
	var t_dir := Vector2(sin(torso_lean), -cos(torso_lean))
	if has_cape:
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-6.0, -0.5), Vector2(0.0, -2.0), Vector2(5.8, -0.4), Vector2(0.4, 5.2)
		]), shoulder_c, torso_lean * 0.7), c_cape if heavy_armor else c_mid, flash)
		_draw_band(ci, _xf_pts(PackedVector2Array([Vector2(-5.4, -0.2), Vector2(0.3, 4.6), Vector2(5.2, -0.2)]), shoulder_c, torso_lean * 0.7), 0.65, c_trim_lit, flash)
		_draw_band(ci, _xf_pts(PackedVector2Array([Vector2(-3.8, -1.2), Vector2(0.2, 1.8), Vector2(3.8, -1.1)]), shoulder_c, torso_lean * 0.7), 0.45, c_trim, flash)

	# 5. 兜帽阴影面孔 + 锐利奥术光眼 + 宽檐弯尖巫师帽
	var head_c := shoulder_c + t_dir * 3.8
	var hat_rot: float = torso_lean * 0.45 - 0.10 * wind + 0.14 * strike
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-3.2, -2.0), Vector2(3.0, -2.0), Vector2(3.2, 1.4), Vector2(0.0, 3.0), Vector2(-3.2, 1.4)
	]), head_c, hat_rot * 0.5), C_INK, flash)
	var eye_col := elem if p.act != "" else Color("#f7cd82")
	var e_sc := 1.25 if p.act != "" else 1.0
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.1, -0.7), Vector2(1.5, -0.3), Vector2(1.2, 0.2), Vector2(0.2, -0.1)
	]), head_c, hat_rot * 0.5, e_sc, e_sc), eye_col)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(1.8, -0.35), Vector2(3.0, -0.65), Vector2(2.8, -0.1), Vector2(1.9, 0.1)
	]), head_c, hat_rot * 0.5, e_sc, e_sc), eye_col)
	var brim_c := head_c + Vector2(0.0, -2.4)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-9.8, 0.8), Vector2(-4.5, -1.5), Vector2(3.5, -1.7),
		Vector2(9.6, -0.8), Vector2(4.2, 1.5), Vector2(-4.6, 1.8)
	]), brim_c, hat_rot), c_dark, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-9.4, 0.6), Vector2(-4.5, -1.5), Vector2(3.5, -1.7), Vector2(9.3, -0.8), Vector2(0.0, 0.2)
	]), brim_c, hat_rot), c_plate_lit, flash)
	var tip_sway := Vector2(tail_lag * 3.2 - 1.5 * wind, absf(tail_lag) * 1.2)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-4.2, -0.8), Vector2(-2.2, -6.2), Vector2(-6.4, -9.2) + tip_sway,
		Vector2(-0.8, -10.6) + tip_sway * 0.7, Vector2(2.6, -5.6), Vector2(4.0, -0.8)
	]), brim_c, hat_rot), c_base, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-4.2, -0.8), Vector2(-2.2, -6.2), Vector2(-6.4, -9.2) + tip_sway,
		Vector2(-0.8, -10.6) + tip_sway * 0.7, Vector2(0.2, -1.0)
	]), brim_c, hat_rot), c_lit, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-4.0, -2.0), Vector2(3.8, -2.0), Vector2(4.0, -0.7), Vector2(-4.2, -0.7)
	]), brim_c, hat_rot), c_trim_lit, flash)

	# 6. 主手宽袖 + 多款法杖
	var st_sh := shoulder_c + Vector2(3.4, 1.6)
	var staff_angle: float = 0.16 + 0.12 * sin(gait + PI) * stride
	var st_hand := st_sh + Vector2(4.4, 2.2)
	if p.act != "":
		if wind > 0.0:
			staff_angle = lerpf(0.16, -0.26, wind)
			st_hand = st_sh + Vector2(lerpf(4.4, 3.6, wind), lerpf(2.2, -3.6, wind))
		else:
			var thrust := clampf(strike + follow * 0.55, 0.0, 1.0)
			staff_angle = lerpf(0.16, 0.92 + aim * 0.45, thrust)
			st_hand = st_sh + Vector2(4.4 + 3.4 * thrust, 1.5 - 1.2 * thrust + aim * 2.0 * thrust)
	else:
		st_hand += Vector2(sin(gait + PI) * 1.8 * stride, cos(gait) * 0.7 * stride)
	_draw_tapered_limb(ci, st_sh, st_hand, 2.4, 2.9, c_base, c_lit, flash, false)
	_draw_poly(ci, _xf_pts(PackedVector2Array([Vector2(-1.2, -1.1), Vector2(1.2, -1.1), Vector2(1.1, 1.1), Vector2(-1.1, 1.1)]), st_hand, 0.0), C_INK, flash)
	if wstyle != "none":
		_draw_ring_staff(ci, st_hand, staff_angle, wind, strike, clock, wmeta, elem, flash)

static func _draw_ring_staff(ci: CanvasItem, hand: Vector2, angle: float, wind: float, strike: float, clock: float, wmeta: Dictionary, elem: Color, flash: float) -> void:
	var sc: float = float(wmeta.scale)
	var style: String = str(wmeta.get("style", "ring_staff"))
	var shaft_dark := Color("#1c2233") if style == "crescent_staff" else (Color("#331c18") if style == "flame_staff" else C_LEATHER_DARK)
	var shaft_lit := Color("#465578") if style == "crescent_staff" else (Color("#733424") if style == "flame_staff" else C_LEATHER)
	# 杖身
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-0.85, 11.5), Vector2(0.85, 11.5), Vector2(0.75, -10.5), Vector2(-0.75, -10.5)
	]), hand, angle, sc, sc), shaft_dark, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-0.85, 11.5), Vector2(-0.1, 11.5), Vector2(-0.1, -10.5), Vector2(-0.75, -10.5)
	]), hand, angle, sc, sc), shaft_lit, flash)
	var charge := maxf(wind, strike)
	var ring_c := _xf_pts(PackedVector2Array([Vector2(0.0, -15.6)]), hand, angle, sc, sc)[0]
	# 高阶法杖精致纹饰（杖身金环、嵌晶与环绕星点）
	var st_rank: int = int(wmeta.get("rank", 1))
	if st_rank >= 2:
		var acc: Color = wmeta.get("accent", elem)
		for ry in [-7.5, -4.5, 4.5]:
			_draw_poly(ci, _xf_pts(PackedVector2Array([
				Vector2(-1.1, ry - 0.55), Vector2(1.1, ry - 0.55), Vector2(1.1, ry + 0.55), Vector2(-1.1, ry + 0.55)
			]), hand, angle, sc, sc), C_BRONZE_LIT, flash)
		if st_rank >= 3:
			_draw_poly(ci, _xf_pts(PackedVector2Array([
				Vector2(0.0, -11.9), Vector2(1.1, -10.8), Vector2(0.0, -9.7), Vector2(-1.1, -10.8)
			]), hand, angle, sc, sc), acc, flash)
		if st_rank >= 4:
			var sp_n := 2 if st_rank < 6 else 3
			for s_i in sp_n:
				var a := clock * 2.8 + float(s_i) * TAU / float(sp_n)
				var sp := ring_c + Vector2(cos(a) * 5.6 * sc, sin(a) * 4.4 * sc)
				var sr := 0.85 * sc
				ci.draw_colored_polygon(PackedVector2Array([
					sp + Vector2(0.0, -sr * 1.3), sp + Vector2(sr, 0.0), sp + Vector2(0.0, sr * 1.3), sp + Vector2(-sr, 0.0)
				]), Color(acc, 0.9))
		if st_rank >= 6:
			_draw_ring_poly(ci, ring_c, 5.2 * sc, 5.6 * sc, -clock * 2.2, -clock * 2.2 + 1.8, 6, Color(1.0, 0.94, 0.72, 0.78))
			_draw_ring_poly(ci, ring_c, 5.2 * sc, 5.6 * sc, -clock * 2.2 + PI, -clock * 2.2 + PI + 1.8, 6, Color(acc, 0.78))

	if style == "flame_staff":
		# 赤焰权杖：三叉赤铜烈焰冠 + 悬浮棱角火晶核
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-2.0, -9.8), Vector2(2.0, -9.8), Vector2(4.6, -16.8), Vector2(2.4, -15.6),
			Vector2(1.4, -12.4), Vector2(-1.4, -12.4), Vector2(-2.4, -15.6), Vector2(-4.6, -16.8)
		]), hand, angle, sc, sc), C_BRONZE_DARK, flash)
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-2.0, -9.8), Vector2(0.0, -9.8), Vector2(-1.4, -12.4), Vector2(-2.4, -15.6), Vector2(-4.6, -16.8)
		]), hand, angle, sc, sc), C_BRONZE_LIT, flash)
		var flame_c := _xf_pts(PackedVector2Array([Vector2(0.0, -17.2)]), hand, angle, sc, sc)[0]
		var bob := sin(clock * 7.0) * 0.6 * sc
		var fr := (3.2 + 1.4 * charge) * sc
		ci.draw_colored_polygon(PackedVector2Array([
			flame_c + Vector2(0.0, -fr * 1.65 + bob), flame_c + Vector2(fr * 0.85, -fr * 0.1),
			flame_c + Vector2(0.0, fr * 0.95), flame_c + Vector2(-fr * 0.85, -fr * 0.1)
		]), Color("#ff7236", 0.95))
		ci.draw_colored_polygon(PackedVector2Array([
			flame_c + Vector2(0.0, -fr * 1.1 + bob), flame_c + Vector2(fr * 0.45, -fr * 0.05),
			flame_c + Vector2(0.0, fr * 0.5), flame_c + Vector2(-fr * 0.45, -fr * 0.05)
		]), Color("#fff4c4", 0.96))
		return

	if style == "crescent_staff":
		# 星月法杖：银蓝弯月杖首 + 旋转星芒
		_draw_poly(ci, _xf_pts(PackedVector2Array([
			Vector2(-1.8, -9.6), Vector2(1.8, -9.6), Vector2(1.4, -12.2), Vector2(-1.4, -12.2)
		]), hand, angle, sc, sc), C_STEEL, flash)
		_draw_ring_poly(ci, ring_c, 2.5 * sc, 4.7 * sc, PI * 0.25, PI * 1.68, 12, C_STEEL_DARK, flash)
		_draw_ring_poly(ci, ring_c, 2.8 * sc, 4.5 * sc, PI * 0.35, PI * 1.55, 10, C_STEEL_LIT, flash)
		var star_c := ring_c + Vector2(1.2, -0.4) * sc
		var sr := (2.0 + 1.5 * charge) * sc
		var star_pts := PackedVector2Array()
		for k in 8:
			var a := clock * 3.8 + float(k) * PI * 0.25
			var rad := sr if k % 2 == 0 else sr * 0.42
			star_pts.append(star_c + Vector2(cos(a), sin(a)) * rad)
		ci.draw_colored_polygon(star_pts, Color("#ffe994"))
		return

	# 默认环首杖
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-1.7, -9.6), Vector2(1.7, -9.6), Vector2(1.4, -12.3), Vector2(-1.4, -12.3)
	]), hand, angle, sc, sc), C_BRONZE, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-1.7, -9.6), Vector2(0.0, -9.6), Vector2(0.0, -12.3), Vector2(-1.4, -12.3)
	]), hand, angle, sc, sc), C_BRONZE_LIT, flash)
	var r_in := 2.4 * sc
	var r_out := 4.4 * sc
	_draw_ring_poly(ci, ring_c, r_in, r_out, 0.0, TAU, 14, C_BRONZE_DARK, flash)
	_draw_ring_poly(ci, ring_c, r_in + 0.15 * sc, r_out - 0.1 * sc, -PI * 1.15, PI * 0.25, 10, C_BRONZE, flash)
	_draw_ring_poly(ci, ring_c, r_in + 0.3 * sc, r_out - 0.15 * sc, -PI * 0.95, -PI * 0.12, 8, C_BRONZE_LIT, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.0, -23.6), Vector2(0.0, -18.8), Vector2(-1.7, -19.8)
	]), hand, angle, sc, sc), C_BRONZE_GLINT, flash)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(0.0, -23.6), Vector2(1.7, -19.8), Vector2(0.0, -18.8)
	]), hand, angle, sc, sc), C_BRONZE, flash)
	var core_col: Color = elem if charge > 0.02 else (wmeta.glow if wmeta.glow.a > 0.05 else Color("#f7cd82"))
	var core_r := (1.1 + 1.8 * charge) * sc
	var star := PackedVector2Array()
	for k in 4:
		var a := clock * (6.0 if charge > 0.02 else 2.2) + float(k) * PI * 0.5
		star.append(ring_c + Vector2(cos(a), sin(a)) * core_r)
	ci.draw_colored_polygon(star, Color(core_col, 0.55 + 0.45 * charge))
	if charge > 0.02:
		var halo := PackedVector2Array()
		for k in 8:
			var a := float(k) * TAU / 8.0
			halo.append(ring_c + Vector2(cos(a), sin(a)) * (core_r * 1.55))
		ci.draw_colored_polygon(halo, Color(core_col, 0.24 * charge))
		var white_core := PackedVector2Array()
		for k in 4:
			var a := clock * 6.0 + float(k) * PI * 0.5
			white_core.append(ring_c + Vector2(cos(a), sin(a)) * (core_r * 0.52))
		ci.draw_colored_polygon(white_core, Color(1.0, 1.0, 1.0, 0.92 * charge))
		if strike > 0.05:
			var pr := (4.2 + 9.0 * (1.0 - strike)) * sc
			_draw_ring_poly(ci, ring_c, pr - 0.6 * sc, pr + 0.6 * sc, 0.0, TAU, 16, Color(elem, strike))

## 倒地姿态
static func _draw_downed_rig(ci: CanvasItem, role: int, _rig: Dictionary, flash: float) -> void:
	_draw_poly(ci, PackedVector2Array([
		Vector2(-12.5, -2.0), Vector2(-4.0, -7.5), Vector2(6.5, -5.5), Vector2(11.0, -0.5), Vector2(-9.5, 2.0)
	]), C_CAPE_DARK, flash, true)
	_draw_poly(ci, PackedVector2Array([
		Vector2(-8.0, -3.5), Vector2(2.5, -6.5), Vector2(7.5, -2.5), Vector2(-5.5, 0.5)
	]), C_SLATE if role == 0 else C_NAVY, flash, true)
	_draw_poly(ci, _xf_pts(PackedVector2Array([
		Vector2(-2.6, -2.6), Vector2(2.6, -2.6), Vector2(3.0, 2.0), Vector2(-2.6, 2.2)
	]), Vector2(7.0, -3.5), 0.2), C_NAVY_DARK, flash, true)
	if role == 0:
		_draw_round_shield(ci, Vector2(-3.0, -4.5), 6.2, 0.5, {"rank": 1, "glow": Color.TRANSPARENT, "accent": Color("#ffd984"), "scale": 1.0}, Color.TRANSPARENT, 0.0, false, flash)
	elif role == 2:
		_draw_poly(ci, PackedVector2Array([
			Vector2(5.5, -6.0), Vector2(13.5, -7.5), Vector2(9.5, -2.5), Vector2(4.5, -3.0)
		]), C_NAVY_MID, flash, true)

## ============================================================================
## 分件窑甲虫 & 守炉甲虫 Boss（锐利多边形六足 + 咬合大颚 + 熔炉裂纹发光）
## ============================================================================
static func draw_bug(ci: CanvasItem, b: Dictionary, _tex: Texture2D, clock: float) -> void:
	var at: Vector2 = b.pos
	var boss: bool = b.boss
	var sc := 1.78 if boss else 1.0
	var walk: float = b.walk
	var face: float = -float(b.dir)
	var sx := 1.0
	var sy := 1.0 + 0.05 * sin(walk * 2.0)
	var lift := absf(sin(walk)) * 0.7
	var off := Vector2.ZERO
	var alpha := 1.0
	var spawn: float = b.spawn
	if spawn > 0.0:
		var q := 1.0 - spawn / 0.35
		var grow := out_back(q)
		sx *= grow
		sy *= grow
		alpha = clampf(q * 1.6, 0.0, 1.0)
	var hit: float = b.hit
	var flash := 0.0
	if hit > 0.0:
		var h := hit / 0.14
		sx *= 1.0 + 0.22 * h
		sy *= 1.0 - 0.18 * h
		flash = h
		off += Vector2(-b.dir * 2.0 * h, 0.0)
	var lunge: float = b.lunge
	var jaw_open := 0.0
	if lunge > 0.0:
		var l := lunge / 0.2
		off += Vector2(b.dir * 5.0 * sin(l * PI), 0.0)
		jaw_open = sin(l * PI)
	var cold: bool = float(b.slow) > 0.0

	# 1. 斜向暖色投影
	var sh_w := 10.5 * sc * sx
	var sh_h := 4.4 * sc
	ci.draw_set_transform(at + Vector2(2.0 * sc, 1.0), 0.0, Vector2(1.0, 1.0))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-sh_w * 0.75, -sh_h * 0.3), Vector2(sh_w * 0.65, -sh_h * 0.5),
		Vector2(sh_w * 1.1, sh_h * 0.4), Vector2(-sh_w * 0.6, sh_h * 0.7)
	]), Color(C_SHADOW.r, C_SHADOW.g, C_SHADOW.b, C_SHADOW.a * alpha))
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 2. 局部空间
	var rot := 0.06 * sin(walk) + (0.16 * jaw_open)
	var xf := Transform2D()
	xf.x = Vector2(cos(rot) * sx * face * sc, sin(rot) * sx * sc)
	xf.y = Vector2(-sin(rot) * sy * sc, cos(rot) * sy * sc)
	xf.origin = at + off + Vector2(0.0, -lift * sc)
	ci.draw_set_transform_matrix(xf)

	var body_dark := Color("#16141a", alpha)
	var body_mid := Color("#2e2a33", alpha)
	var body_lit := Color("#615966", alpha)
	var rim_lit := Color("#dfc5a4", alpha)
	if boss:
		body_dark = Color("#241617", alpha)
		body_mid = Color("#452926", alpha)
		body_lit = Color("#824b3b", alpha)
	if cold:
		body_dark = body_dark.lerp(Color("#2d5a73", alpha), 0.45)
		body_mid = body_mid.lerp(Color("#69b6d6", alpha), 0.45)
		body_lit = body_lit.lerp(Color("#c4f0ff", alpha), 0.55)
	if flash > 0.0:
		body_dark = body_dark.lerp(Color(1, 1, 1, alpha), 0.78 * flash)
		body_mid = body_mid.lerp(Color(1, 1, 1, alpha), 0.85 * flash)
		body_lit = body_lit.lerp(Color(1, 1, 1, alpha), 0.9 * flash)

	# 3. 远侧 3 条锐利节肢腿
	for i in 3:
		var phase := walk + (0.0 if i == 1 else PI)
		var base_x := -4.5 + float(i) * 4.4
		var stride_x := sin(phase) * 2.2
		var stride_y := -maxf(0.0, cos(phase)) * 1.4
		var root := Vector2(base_x, -4.2)
		var knee := Vector2(base_x + stride_x * 0.6 - 0.5, -6.2 + stride_y * 0.5)
		var tip := Vector2(base_x + stride_x - 1.2, -1.0 + stride_y)
		_draw_tapered_limb(ci, root, knee, 0.72, 0.52, body_dark, body_mid, 0.0, false)
		_draw_tapered_limb(ci, knee, tip, 0.52, 0.25, body_dark, body_dark, 0.0, false)

	# 4. 锋利大颚与触角
	var jaw_a := 0.25 + 0.55 * jaw_open
	_draw_band(ci, PackedVector2Array([Vector2(-8.2, -3.5), Vector2(-11.2, -4.6 - jaw_a * 2.0), Vector2(-12.2, -2.2 - jaw_a)]), 0.65, body_dark)
	_draw_band(ci, PackedVector2Array([Vector2(-8.2, -2.5), Vector2(-11.0, -1.4 + jaw_a * 2.0), Vector2(-12.0, -3.2 + jaw_a)]), 0.58, body_mid)
	var ant_w := sin(clock * 9.0 + walk) * 0.8
	_draw_band(ci, PackedVector2Array([Vector2(-8.0, -5.0), Vector2(-10.6, -7.2 + ant_w), Vector2(-12.4, -6.4 + ant_w)]), 0.35, body_dark)

	# 5. 分节几何甲壳
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-3.2, -8.8), Vector2(2.8, -10.8), Vector2(8.0, -8.8),
		Vector2(9.4, -4.6), Vector2(6.8, -2.0), Vector2(-3.4, -2.2)
	]), body_dark)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-3.0, -8.6), Vector2(2.8, -10.8), Vector2(7.6, -8.6),
		Vector2(4.5, -5.8), Vector2(-2.6, -5.6)
	]), body_mid)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-2.2, -8.5), Vector2(2.6, -10.5), Vector2(5.2, -9.2), Vector2(1.0, -7.4)
	]), body_lit)
	_draw_band(ci, PackedVector2Array([Vector2(-2.2, -8.6), Vector2(2.8, -10.7), Vector2(6.5, -9.2)]), 0.35, rim_lit)
	if boss:
		var pulse := 0.72 + 0.28 * sin(clock * 6.5)
		var crack := PackedVector2Array([
			Vector2(0.0, -6.5), Vector2(3.2, -5.1), Vector2(5.4, -6.2), Vector2(8.3, -4.9)
		])
		_draw_band(ci, crack, 0.9, Color(1.0, 0.54, 0.16, 0.88 * pulse * alpha))
		_draw_band(ci, crack, 0.4, Color(1.0, 0.95, 0.74, pulse * alpha))
		ci.draw_colored_polygon(PackedVector2Array([
			Vector2(-6.0, -8.6), Vector2(-9.8, -11.6), Vector2(-7.8, -7.2)
		]), Color("#d1864d", alpha))
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-7.4, -6.4), Vector2(-4.4, -8.8), Vector2(-1.6, -8.4),
		Vector2(-1.8, -2.4), Vector2(-7.2, -2.6)
	]), body_mid)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-6.8, -6.6), Vector2(-4.4, -8.6), Vector2(-2.4, -8.2), Vector2(-4.6, -5.6)
	]), body_lit)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-9.6, -4.6), Vector2(-7.4, -6.6), Vector2(-6.0, -5.8), Vector2(-6.4, -2.4), Vector2(-9.2, -2.6)
	]), body_dark)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-8.6, -4.9), Vector2(-7.3, -5.3), Vector2(-7.0, -4.2), Vector2(-8.4, -4.0)
	]), Color("#ffae52", alpha) if boss else Color("#e6ddd3", alpha))

	# 6. 近侧 3 条锐利节肢腿
	for i in 3:
		var phase := walk + (PI if i == 1 else 0.0)
		var base_x := -4.8 + float(i) * 4.5
		var stride_x := sin(phase) * 2.5
		var stride_y := -maxf(0.0, cos(phase)) * 1.8
		var root := Vector2(base_x, -3.2)
		var knee := Vector2(base_x + stride_x * 0.5 + 0.6, -5.0 + stride_y * 0.5)
		var tip := Vector2(base_x + stride_x + 1.0, 0.2 + stride_y)
		_draw_tapered_limb(ci, root, knee, 0.85, 0.6, body_mid, body_lit, 0.0, false)
		_draw_tapered_limb(ci, knee, tip, 0.6, 0.3, body_dark, body_mid, 0.0, false)

	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 7. 血条（深色外框 + 高对比度暖红填充，在赤陶地面上清晰易读）
	if boss or b.hp < b.max:
		var w := 36.0 if boss else 18.0
		var h_bar := 2.4 if boss else 1.8
		var y_bar := 23.0 if boss else 13.5
		var left := at - Vector2(w * 0.5, y_bar)
		var fill_w := w * clampf(b.hp / b.max, 0.0, 1.0)
		ci.draw_rect(Rect2(left - Vector2(0.7, 0.7), Vector2(w + 1.4, h_bar + 1.4)), Color("#1a141c", 0.92))
		ci.draw_rect(Rect2(left, Vector2(w, h_bar)), Color("#3b232a"))
		ci.draw_rect(Rect2(left, Vector2(fill_w, h_bar)), Color("#e35942") if boss else Color("#d9654e"))
		if boss and fill_w > 1.0:
			ci.draw_rect(Rect2(left, Vector2(fill_w, 0.7)), Color("#ffbe82", 0.85))

static func draw_corpse(ci: CanvasItem, c: Dictionary, _tex: Texture2D) -> void:
	var q: float = clampf(c.ttl / c.max, 0.0, 1.0)
	var sc := 1.78 if c.boss else 1.0
	var face: float = -float(c.dir)
	var rot: float = (1.0 - q) * 1.8 * face
	var xf := Transform2D()
	xf.x = Vector2(cos(rot), sin(rot)) * (face * sc * (0.65 + 0.35 * q))
	xf.y = Vector2(-sin(rot), cos(rot)) * (sc * (0.65 + 0.35 * q))
	xf.origin = c.pos + Vector2(0.0, -5.0 * q * sc)
	ci.draw_set_transform_matrix(xf)
	var col := Color("#3d2522", q) if c.boss else Color("#242129", q)
	var rim := Color("#e8a86b", q * 0.7) if c.boss else Color("#6e6570", q * 0.6)
	ci.draw_colored_polygon(PackedVector2Array([
		Vector2(-7.0, -5.5), Vector2(2.0, -8.5), Vector2(8.0, -5.0), Vector2(5.5, -1.5), Vector2(-6.5, -2.0)
	]), col)
	_draw_band(ci, PackedVector2Array([Vector2(-6.5, -5.2), Vector2(2.0, -8.2), Vector2(7.4, -4.8)]), 0.45, rim)
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
