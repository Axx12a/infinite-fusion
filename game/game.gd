extends Node2D

const Build = preload("res://builds.gd")
const Terrain = preload("res://terrain.gd")
const Effect = preload("res://effect.gd")
const Interface = preload("res://interface.gd")
const Puppet = preload("res://puppet.gd")
const BOSS_INTERVAL := 4
const REWARD_ZOOM := 2.0
const MOVE = [[KEY_A,KEY_D,KEY_W,KEY_S],[KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN],[KEY_J,KEY_L,KEY_I,KEY_K],[KEY_F,KEY_H,KEY_T,KEY_G]]
const WALK_MOD = [KEY_SHIFT,KEY_CTRL,KEY_U,KEY_R]
const FORMATION = [Vector2(-21,9),Vector2(18,7),Vector2(-9,-18),Vector2(23,-21)]
const CAST = [[KEY_1,KEY_2,KEY_3,KEY_4],[KEY_KP_1,KEY_KP_2,KEY_KP_3,KEY_KP_4],[KEY_7,KEY_8,KEY_9,KEY_0],[KEY_Z,KEY_X,KEY_C,KEY_V]]
const COLORS = [Color("#efb369"),Color("#8bedf2"),Color("#d3a7ef"),Color("#9bde98")]
const ANIMS = ["idle","walk","run","atk","cast"]
var terrain = Terrain.new()
const FLOOR_SHADER = preload("res://arena.gdshader")
var bug_tex = preload("res://art/beetle.png")
var camera := Camera2D.new()
var ui
var shared_store: Dictionary = {}
var players: Array = []
var bugs: Array = []
var shots: Array = []
var beams: Array = []
var puffs: Array = []
var corpses: Array = []
var sheets: Array = []
var phase := "menu"
var party: Array = [0,1,2]
var wave := 0
var wave_left := 0
var spawned := 0
var timer := 0.0
var first_side := 0
var rewards: Array = []
var menu_actors: Array = []
var paused_from := "play"
var fingers := {}
var sounds := {}
var portraits := []
var hit_cooldown := 0.0
var note := ""
var note_time := 0.0
var hud_clock := 0.0
var clock := 0.0
var sound_enabled := true
var ai_endpoint := ""

func _ready():
	get_tree().auto_accept_quit = false
	for file in Build.ART:
		portraits.append(load("res://art/"+file+".png"))
		load_sheet(file)
	for key in Effect.SHEETS:
		sounds[key] = load("res://fx/"+key+".ogg")
	var floor_surface := Polygon2D.new()
	floor_surface.polygon = PackedVector2Array([Vector2(-1600,-1000),Vector2(2300,-1000),Vector2(2300,1400),Vector2(-1600,1400)])
	var clay := ShaderMaterial.new()
	clay.shader = FLOOR_SHADER
	clay.set_shader_parameter("arena_size", Terrain.BOUNDS.size)
	floor_surface.material = clay
	floor_surface.z_index = -5
	add_child(floor_surface)
	add_child(camera)
	ui = Interface.new()
	add_child(ui)
	ui.setup(self)
	var config := ConfigFile.new()
	for path in options_paths():
		if config.load(path) == OK:
			ai_endpoint = config.get_value("ai","endpoint","")
			sound_enabled = config.get_value("audio","enabled",true)
			break
	ui.menu()
	queue_redraw()

func _notification(what):
	if what != NOTIFICATION_WM_CLOSE_REQUEST or not is_inside_tree() or phase == "closing":
		return
	phase = "closing"
	sound_enabled = false
	for child in get_children():
		if child is AudioStreamPlayer:
			child.stop()
			child.queue_free()
	# Release mixer references before tearing down the audio driver.
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func load_sheet(art: String):
	var sheet := {"meta": {}, "idle": [], "walk": [], "run": [], "atk": [], "cast": []}
	var meta_path := "res://art/anim/%s.json" % art
	if FileAccess.file_exists(meta_path):
		var parsed = JSON.parse_string(FileAccess.get_file_as_string(meta_path))
		if parsed is Dictionary:
			sheet["meta"] = parsed
			for anim in ANIMS:
				var n := 1
				while ResourceLoader.exists("res://art/anim/%s_%s%d.png" % [art, anim, n]):
					sheet[anim].append(load("res://art/anim/%s_%s%d.png" % [art, anim, n]))
					n += 1
	sheets.append(sheet)

func options_paths() -> PackedStringArray:
	if OS.has_feature("web"):
		return PackedStringArray(["user://options.cfg"])
	var folder := OS.get_executable_path().get_base_dir()
	if OS.has_feature("editor"):
		folder = ProjectSettings.globalize_path("res://")
	var portable := folder.path_join("无限合成设置.cfg")
	if FileAccess.file_exists(portable):
		return PackedStringArray([portable,"user://options.cfg"])
	return PackedStringArray(["user://options.cfg",portable])

func set_options(endpoint: String, audio: bool) -> bool:
	ai_endpoint = endpoint.strip_edges()
	sound_enabled = audio
	var cfg := ConfigFile.new()
	cfg.set_value("ai","endpoint",ai_endpoint)
	cfg.set_value("audio","enabled",audio)
	for path in options_paths():
		if cfg.save(path) == OK:
			return true
	return false

func start_run():
	players.clear()
	shared_store = Build.create_store()
	for i in party.size():
		var role: int = party[i]
		players.append({"role":role,"build":Build.new(role, shared_store, i),"rig":Puppet.init_rig(role),"pos":Terrain.CENTER+FORMATION[i],"dir":Vector2.RIGHT,"hp":100.0,"mp":70.0,"xp":0,"lv":1,"cd":[0.0,0.0,0.0,0.0],"auto":0.25*i,"shield":0.0,"hurt":0.0,"revive":0.0,"walk":0.0,"stride":0.0,"step":0.0,"pace":1.0,"act":"","act_t":0.0,"act_hit":0.0,"act_dur":0.0,"act_fired":true,"act_slot":-1,"act_foe":{},"act_traits":{},"pop":0.0})
	Build.seed_shared_bag(shared_store)
	bugs.clear()
	shots.clear()
	beams.clear()
	puffs.clear()
	corpses.clear()
	fingers.clear()
	for n in get_children():
		if n is Effect:
			n.queue_free()
	rewards.clear()
	phase = "play"
	camera.position = Terrain.CENTER
	camera.zoom = Vector2.ONE * 2.45
	camera.force_update_scroll()
	begin_wave(1)
	ui.battle()
	queue_redraw()

func announce(message: String):
	note = message
	note_time = 3.0

func sound(key: String):
	if not sound_enabled or not sounds.has(key):
		return
	var voice := AudioStreamPlayer.new()
	voice.stream = sounds[key]
	voice.volume_db = -13
	add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()

func effect(key: String, at: Vector2, factor: float = 0.44, audible: bool = true, target: Dictionary = {}):
	var node = Effect.new()
	node.setup(key,at,factor,target)
	add_child(node)
	if audible:
		sound(key)

func puff(at: Vector2, count: int = 1, spread: float = 3.0, color: Color = Color("#d9c3a5")):
	if puffs.size() > 140:
		return
	for n in count:
		puffs.append({"pos":at+Vector2(randf_range(-spread,spread),randf_range(-spread,spread)*0.5),"ttl":0.36,"max":0.36,"r":randf_range(1.2,2.4),"color":color})

func _input(event):
	if ui == null:
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_F11:
			var full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if full else DisplayServer.WINDOW_MODE_FULLSCREEN)
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE and phase in ["play","reward"]:
			ui.pause_menu()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE and phase == "pause":
			ui.resume()
			get_viewport().set_input_as_handled()
			return
		if event.keycode == KEY_ESCAPE or event.keycode == KEY_TAB or event.keycode == KEY_B or event.keycode == KEY_I:
			if phase == "build":
				ui.close_build()
				get_viewport().set_input_as_handled()
			elif phase == "play":
				ui.open_build(0)
				get_viewport().set_input_as_handled()
			return
		if phase in ["play","reward"]:
			for p in players.size():
				var slot: int = CAST[p].find(event.keycode)
				if slot >= 0:
					if phase == "reward":
						choose_talent(p,slot)
					else:
						cast(p,slot)
					get_viewport().set_input_as_handled()
					return
	elif event is InputEventJoypadButton and event.pressed:
		var i := Input.get_connected_joypads().find(event.device)
		if i >= 0 and i < players.size():
			if phase == "reward" and event.button_index in [0,1,2,3]:
				choose_talent(i,event.button_index)
				get_viewport().set_input_as_handled()
			elif phase == "play" and event.button_index == JOY_BUTTON_START:
				ui.open_build(i)
			elif phase == "play" and event.button_index in [0,1,2,3]:
				cast(i,event.button_index)
			elif phase == "build" and event.button_index == JOY_BUTTON_START:
				ui.close_build()

func move_input(i: int) -> Vector2:
	var k: Array = MOVE[i]
	var dir := Vector2(int(Input.is_physical_key_pressed(k[1]))-int(Input.is_physical_key_pressed(k[0])),int(Input.is_physical_key_pressed(k[3]))-int(Input.is_physical_key_pressed(k[2])))
	var devices := Input.get_connected_joypads()
	if i < devices.size():
		var stick := Vector2(Input.get_joy_axis(devices[i],JOY_AXIS_LEFT_X),Input.get_joy_axis(devices[i],JOY_AXIS_LEFT_Y))
		if stick.length() > 0.18:
			dir += stick
	for touch in fingers.values():
		if touch.p == i:
			dir += touch.dir
	return dir.limit_length(1.0)

func nearby(list: Array, pos: Vector2, max_dist: float) -> Dictionary:
	var nearest: Dictionary = {}
	for unit in list:
		var dist: float = pos.distance_to(unit.pos)
		if unit.hp > 0 and dist <= max_dist:
			max_dist = dist
			nearest = unit
	return nearest

## 推进所有玩家的动作时间轴，到达出手时刻时结算伤害或弹道
func advance(dt: float):
	for i in players.size():
		var p: Dictionary = players[i]
		p.pop = maxf(0.0, p.pop - dt)
		if p.hp <= 0.0 or p.act == "":
			p.act = ""
			continue
		p.act_t += dt
		if not p.act_fired and p.act_t >= p.act_hit:
			p.act_fired = true
			release(i)
		if p.act_t >= p.act_dur:
			p.act = ""

func sync_menu_party():
	menu_actors.clear()
	var formation := [Vector2(889,368),Vector2(664,432),Vector2(806,498),Vector2(982,420)]
	for i in party.size():
		var role: int = party[i]
		var world_pos: Vector2 = Terrain.CENTER + (formation[i] - Vector2(640,360)) / 2.15
		var facing := Vector2.LEFT if i == 3 else Vector2.RIGHT
		menu_actors.append({
			"role":role,"build":null,"rig":Puppet.init_rig(role),"pos":world_pos,"dir":facing,
			"hp":100.0,"mp":70.0,"xp":0,"lv":1,"cd":[0.0,0.0,0.0,0.0],"auto":0.0,"shield":0.0,
			"hurt":0.0,"revive":0.0,"walk":0.0,"stride":0.0,"step":0.0,"pace":1.0,
			"act":"","act_t":0.0,"act_hit":0.0,"act_dur":0.0,"act_fired":true,"act_slot":-1,"act_foe":{},"act_traits":{},"pop":0.0
		})

func _physics_process(dt: float):
	clock += dt
	if phase == "menu":
		if menu_actors.size() != party.size():
			sync_menu_party()
		for actor in menu_actors:
			Puppet.step_rig(actor, Vector2.ZERO, dt, clock)
		queue_redraw()
		return
	if phase == "reward":
		for p in players:
			Puppet.step_rig(p, Vector2.ZERO, dt, clock)
		queue_redraw()
		return
	if phase != "play":
		return
	note_time -= dt
	hit_cooldown -= dt
	advance(dt)
	for i in players.size():
		var p: Dictionary = players[i]
		if p.hp <= 0:
			Puppet.step_rig(p, Vector2.ZERO, dt, clock)
			var friend := nearby(players,p.pos,35)
			if not friend.is_empty():
				p.revive += dt
				if p.revive >= 1.4:
					p.hp = 40.0
					p.shield = 2.0
					p.revive = 0.0
					p.pop = 0.42
					effect("ward",p.pos,0.44,true,p)
			continue
		var dir := move_input(i)
		var build = p.build
		var acting: bool = p.act != "" and p.act_t < p.act_hit
		var speed: float = (58.0+minf(40.0,build.bonus("haste")*2.0)) * (0.4 if acting else 1.0)
		var vel := Vector2.ZERO
		if dir.length_squared() > 0.01:
			if p.act == "":
				p.dir = dir.normalized()
			# 步幅：按住 Shift 或摇杆轻推时慢走，否则跑
			var pace: float = clampf(dir.length(),0.0,1.0)
			if Input.is_physical_key_pressed(WALK_MOD[i]):
				dir *= 0.45
				pace = 0.45
			p.pace = pace
			var before: Vector2 = p.pos
			p.pos = terrain.move(p.pos,dir * speed * dt)
			vel = (p.pos - before) / maxf(dt, 0.001)
			var moved: float = p.pos.distance_to(before)
			p.stride = move_toward(p.stride,pace,dt * 9.0)
			p.walk += moved / 4.2
			p.step += moved
			if p.step >= 13.0:
				p.step = 0.0
				puff(p.pos,1,2.0)
		else:
			p.stride = maxf(0.0,p.stride - dt * 9.0)
		Puppet.step_rig(p, vel, dt, clock)
		p.mp = minf(100,p.mp+dt*(5+build.bonus("mana")))
		p.shield = maxf(0,p.shield-dt)
		p.hurt = maxf(0,p.hurt-dt)
		for j in 4:
			p.cd[j] = maxf(0,p.cd[j]-dt)
		p.auto -= dt
		if p.auto <= 0 and p.act == "":
			var reach := 33.0 if p.role == 0 else 134.0
			var foe := nearby(bugs,p.pos,reach)
			if not foe.is_empty():
				begin_attack(i,foe)
	update_wave(dt)
	if phase != "play":
		return
	update_foes(dt)
	if phase != "play":
		return
	update_shots(dt)
	for list in [beams,puffs,corpses]:
		for j in range(list.size()-1,-1,-1):
			list[j].ttl -= dt
			if list[j].ttl <= 0:
				list.remove_at(j)
	update_camera(dt)
	hud_clock += dt
	if hud_clock >= 0.09 and phase == "play":
		hud_clock = 0
		ui.refresh_hud()
	queue_redraw()

func update_camera(dt: float):
	var bounds := Rect2(players[0].pos,Vector2.ZERO)
	for p in players:
		bounds = bounds.expand(p.pos)
	var viewport := get_viewport_rect().size
	var z := minf(2.65,minf(viewport.x/(bounds.size.x+150.0),viewport.y/(bounds.size.y+145.0)))
	var center := bounds.get_center() - Vector2(0,10)
	# Keep room for both the HUD and avatars even at opposite edges.
	var low := Terrain.BOUNDS.position - Vector2(18,54)
	var high := Terrain.BOUNDS.end + Vector2(18,32)
	var half := viewport / (2*z)
	center = center.clamp((low+half).min(Terrain.CENTER),(high-half).max(Terrain.CENTER))
	var weight := 1.0-exp(-6*dt)
	camera.position = camera.position.lerp(center,weight)
	camera.zoom = camera.zoom.lerp(Vector2.ONE*z, weight)

func is_boss_wave() -> bool:
	return wave > 0 and wave % BOSS_INTERVAL == 0

func begin_wave(number: int):
	wave = number
	spawned = 0
	first_side = (wave-1) % 4
	wave_left = 4 + players.size()*2 + mini(20,wave-1)
	if is_boss_wave():
		wave_left = 4 + players.size() + mini(10,floori(wave/4.0))
	timer = 0.4 if wave == 1 else 2.0
	announce("第 %d 波 · 守炉甲虫来袭" % wave if is_boss_wave() else "第 %d 波 · 四面来敌" % wave)

func update_wave(dt: float):
	if wave_left == 0:
		if bugs.is_empty():
			if is_boss_wave():
				begin_rewards()
			else:
				begin_wave(wave+1)
		return
	timer -= dt
	if timer > 0.0 or bugs.size() >= 10+players.size()*2:
		return
	var side := (first_side + spawned) % 4
	var at: Vector2 = terrain.entry(side,randf_range(0.12,0.88))
	for retry in 4:
		if nearby(players,at,54).is_empty():
			break
		at = terrain.entry(side,randf_range(0.06,0.94))
	var boss := is_boss_wave() and spawned == 0
	var hp := 100.0 + players.size()*34 + wave*7 if boss else 13.0 + players.size()*2 + wave*2.0
	bugs.append({"pos":at,"hp":hp,"max":hp,"boss":boss,"slow":0.0,"attack":0.75,"dir":1.0,"walk":randf()*TAU,"spawn":0.35,"hit":0.0,"lunge":0.0})
	puff(at,4,5.0)
	spawned += 1
	wave_left -= 1
	timer = maxf(0.42,1.15-0.06*players.size()-0.02*wave)

func begin_rewards():
	phase = "reward"
	shots.clear()
	beams.clear()
	corpses.clear()
	puffs.clear()
	rewards.clear()
	for node in get_children():
		if node is Effect:
			node.queue_free()
	camera.position = Terrain.CENTER + Vector2(0,17)
	camera.zoom = Vector2.ONE * REWARD_ZOOM
	camera.force_update_scroll()
	for i in players.size():
		var row := floori(i/2.0)
		var in_row := mini(2,players.size()-2*row)
		var offset := Vector2((i%2-(in_row-1)*0.5)*209, (row-(ceili(players.size()/2.0)-1)*0.5)*118)
		var center := Terrain.CENTER + offset
		var p: Dictionary = players[i]
		p.pos = center + Vector2(0,63)
		p.hp = maxf(p.hp,55.0)
		p.shield = maxf(p.shield,2.0)
		p.hurt = 0.0
		p.revive = 0.0
		p.act = ""
		p.stride = 0.0
		p.pop = 0.0
		rewards.append({"center":center,"choices":Build.talent_offers(),"picked":0})
	ui.reward_view()
	queue_redraw()

func choose_talent(owner_index: int, choice: int):
	if phase != "reward" or owner_index < 0 or owner_index >= rewards.size():
		return
	var pad: Dictionary = rewards[owner_index]
	if pad.picked != 0 or choice < 0 or choice >= pad.choices.size():
		return
	var build = players[owner_index].build
	var id: int = build.grant(pad.choices[choice])
	pad.picked = id
	var empty_slot: int = build.slots[1].find(0)
	if empty_slot >= 0:
		build.equip(id,1,empty_slot)
	for reward in rewards:
		if reward.picked == 0:
			ui.reward_view()
			return
	rewards.clear()
	phase = "play"
	begin_wave(wave+1)
	ui.battle()
	queue_redraw()

func update_foes(dt: float):
	for b in bugs:
		var p := nearby(players,b.pos,9999)
		if p.is_empty():
			finish()
			return
		b.slow = maxf(0,b.slow-dt)
		b.attack -= dt
		b.spawn = maxf(0.0,b.spawn-dt)
		b.hit = maxf(0.0,b.hit-dt)
		b.lunge = maxf(0.0,b.lunge-dt)
		if b.spawn > 0.0:
			continue
		if b.pos.distance_to(p.pos) < (20 if b.boss else 12):
			if b.attack <= 0 and p.shield <= 0:
				b.lunge = 0.2
				p.hp = maxf(0,p.hp-maxf(1,(16 if b.boss else 8)-p.build.bonus("armor")*0.45))
				p.hurt = 0.2
				b.attack = 1.1
				if nearby(players,b.pos,9999).is_empty():
					finish()
					return
			continue
		var dir: Vector2 = b.pos.direction_to(p.pos)
		var speed := (29.0 if b.boss else 35.0) + minf(wave,18)
		b.pos = terrain.move(b.pos,dir*speed*(0.55 if b.slow>0 else 1.0)*dt)
		b.walk += dt * 15.0
		if absf(dir.x) > 0.1:
			b.dir = signf(dir.x)

func begin_attack(index: int, foe: Dictionary):
	var p: Dictionary = players[index]
	p.dir = p.pos.direction_to(foe.pos)
	var row: Array = Puppet.TIMING[p.role]
	p.act = "attack"
	p.act_t = 0.0
	p.act_hit = row[0]
	p.act_dur = row[1]
	p.act_fired = false
	p.act_slot = -1
	p.act_foe = foe
	p.act_traits = {}
	p.auto = 0.85
	Puppet.trigger_action(p)

func cast(index: int, slot: int):
	if phase != "play" or index < 0 or index >= players.size():
		return
	var p: Dictionary = players[index]
	var id: int = p.build.slots[2][slot]
	if p.hp <= 0 or id == 0 or p.cd[slot] > 0 or p.mp < 12:
		return
	var t: Dictionary = p.build.bag[id].traits
	var target := nearby(bugs,p.pos,180)
	if not target.is_empty():
		p.dir = p.pos.direction_to(target.pos)
	var row: Array = Puppet.TIMING[p.role]
	p.act = "cast"
	p.act_t = 0.0
	p.act_hit = row[2]
	p.act_dur = row[3]
	p.act_fired = false
	p.act_slot = slot
	p.act_foe = target
	p.act_traits = t
	p.mp = maxf(0.0,p.mp-12.0+minf(9.0,float(t.get("mana",0.0))))
	p.cd[slot] = maxf(0.6,3.0-float(t.get("haste",0.0))*0.08)
	p.shield += float(t.get("armor",0.0))*0.12
	Puppet.trigger_action(p)

func release(index: int):
	var p: Dictionary = players[index]
	Puppet.trigger_release(p)
	if p.act == "attack":
		var key: String = ["slash","ice","fire"][p.role]
		var damage: float = 7.0 + p.lv*1.3 + p.build.bonus("power")
		var foe: Dictionary = p.act_foe
		if p.role == 0:
			if foe.has("hp") and foe.hp > 0 and p.pos.distance_to(foe.pos) < 46.0:
				strike(index,foe,damage,{"slash":1})
			else:
				effect("slash",p.pos+p.dir*16.0,0.32,false)
				puff(p.pos+p.dir*10.0,3,3.0)
		else:
			projectile(index,p.dir,damage,{key:1})
	elif p.act == "cast":
		release_cast(index)

func release_cast(index: int):
	var p: Dictionary = players[index]
	var t: Dictionary = p.act_traits
	var target := nearby(bugs,p.pos,180)
	if not target.is_empty():
		p.dir = p.pos.direction_to(target.pos)
	var damage: float = 10.0 + p.lv + p.build.bonus("power") + float(t.get("power",0.0))
	for key in t:
		if key not in ["power","mana","armor","haste"]:
			damage += float(t[key])*0.75
	if t.has("ward"):
		p.shield = maxf(1.5+float(t.ward)*0.14,p.shield)
		effect("ward",p.pos,0.44,true,p)
	if t.has("dash"):
		var dash_col: Color = Puppet.element_color(p)
		for step in 9:
			if step % 3 == 0:
				Puppet.add_afterimage(p, p.pos, dash_col)
			p.pos = terrain.move(p.pos,p.dir*4.0)
		p.shield = maxf(0.45,p.shield)
		effect("dash",p.pos)
		puff(p.pos,5,4.0)
	if t.has("nova") or t.has("sweep") or t.has("slash") or t.has("dash"):
		var radius := 64.0 if t.has("nova") else 40.0
		effect("nova" if t.has("nova") else "slash",p.pos)
		for enemy in bugs.duplicate():
			if p.pos.distance_to(enemy.pos) < radius:
				strike(index,enemy,damage,t,false)
	if t.has("fire") or t.has("ice") or t.has("fan"):
		for angle in ([-0.17,0.0,0.17] if t.has("fan") else [0.0]):
			projectile(index,p.dir.rotated(angle),damage,t)
	elif t.has("bolt"):
		if target.is_empty():
			effect("bolt",p.pos+p.dir*30.0)
		else:
			draw_chain(p.pos,target.pos)
			strike(index,target,damage,t)

func projectile(owner_index: int, dir: Vector2, damage: float, traits: Dictionary):
	var p: Dictionary = players[owner_index]
	shots.append({"pos":p.pos,"dir":dir,"dmg":damage,"ttl":0.95,"owner":owner_index,"traits":traits,"trail":[p.pos]})

func update_shots(dt: float):
	for i in range(shots.size()-1,-1,-1):
		var shot: Dictionary = shots[i]
		var trail: Array = shot.trail
		trail.append(shot.pos)
		if trail.size() > 6:
			trail.remove_at(0)
		shot.pos += shot.dir*225.0*dt
		shot.ttl -= dt
		var b := nearby(bugs,shot.pos,10)
		if not b.is_empty():
			strike(shot.owner,b,shot.dmg,shot.traits)
		if not b.is_empty() or shot.ttl < 0 or not terrain.walkable(shot.pos):
			shots.remove_at(i)

func draw_chain(a: Vector2,b: Vector2):
	beams.append({"a":a,"b":b,"ttl":0.2,"max":0.2,"seed":randi()})

func strike(i: int, b: Dictionary, dmg: float, traits: Dictionary, visual := true):
	if b.hp <= 0:
		return
	var t := traits.duplicate()
	var build = players[i].build
	for key in ["ice","fire","bolt","nova","slash","sweep","fan","dash","ward"]:
		if build.bonus(key) > 0:
			t[key] = maxf(t.get(key,0),build.bonus(key))
			dmg += build.bonus(key)*0.4
	var key := "slash"
	for k in ["fire","ice","bolt","nova"]:
		if t.has(k):
			key = k
			break
	if visual:
		effect(key,b.pos,0.38,hit_cooldown<=0)
		if hit_cooldown <= 0:
			hit_cooldown = 0.12
	if t.has("ice"):
		b.slow = 1.0+minf(3.0,float(t.ice)*0.12)
	var at: Vector2 = b.pos
	harm(b,dmg)
	var jumps := 2
	if t.has("fire") or t.has("bolt"):
		for other in bugs.duplicate():
			if is_same(other,b) or at.distance_to(other.pos) > (73 if t.has("bolt") else 29):
				continue
			if t.has("bolt"):
				draw_chain(at,other.pos)
				jumps -= 1
			harm(other,dmg*0.55)
			if jumps <= 0:
				break

func harm(b: Dictionary, amount: float):
	if b.hp <= 0.0:
		return
	b.hp -= amount
	b.hit = 0.14
	if b.hp > 0:
		return
	bugs.erase(b)
	corpses.append({"pos":b.pos,"dir":b.dir,"boss":b.boss,"ttl":0.32,"max":0.32})
	puff(b.pos,5,5.0,Color("#e8d2b4"))
	if b.boss:
		effect("nova",b.pos,0.6)
	for p in players:
		p.xp += 1
		if p.xp >= p.lv+2:
			p.xp = 0
			p.lv += 1
			p.hp = minf(100,p.hp+28)
			p.mp = minf(100,p.mp+28)
			p.pop = 0.42
			if is_same(p,players[0]):
				var id: int = p.build.grant(randi()%Build.ITEMS.size())
				announce("队伍升级 · 公用背包获得 "+str(p.build.bag[id].name))
				effect("level",p.pos,0.44,true,p)

func finish():
	if phase != "play":
		return
	phase = "end"
	fingers.clear()
	ui.result()

func _draw_courtyard_floor():
	# 1. 中央铸庭几何菱纹细节点缀（纯平地雕，不挡路）
	var c := Terrain.CENTER
	for k in 4:
		var a := float(k) * PI * 0.5
		var d := Vector2(cos(a), sin(a))
		var p := Vector2(-d.y, d.x)
		var base := c + d * 44.0
		draw_colored_polygon(PackedVector2Array([
			base + d * 8.0, base + p * 4.0, base - d * 4.0, base - p * 4.0
		]), Color("#e6b375", 0.52))
	# 四象限内场平铺古铜菱形地徽（让镜头停在场地中央时也能看到层次丰富的地砖构图）
	for qpos in [Vector2(152, 102), Vector2(488, 102), Vector2(152, 274), Vector2(488, 274)]:
		var outer := PackedVector2Array([
			qpos + Vector2(0, -18), qpos + Vector2(18, 0), qpos + Vector2(0, 18), qpos + Vector2(-18, 0)
		])
		var inner := PackedVector2Array([
			qpos + Vector2(0, -11), qpos + Vector2(11, 0), qpos + Vector2(0, 11), qpos + Vector2(-11, 0)
		])
		draw_colored_polygon(outer, Color("#ba784f", 0.34))
		draw_colored_polygon(inner, Color("#dfaa7a", 0.36))
		var rim := outer.duplicate()
		rim.append(outer[0])
		Puppet._draw_band(self, rim, 0.75, Color("#c98952", 0.52))
		draw_colored_polygon(PackedVector2Array([
			qpos + Vector2(0, -4.5), qpos + Vector2(4.5, 0), qpos + Vector2(0, 4.5), qpos + Vector2(-4.5, 0)
		]), Color("#5c918c", 0.55))

	# 2. 场地外围赤陶铸庭围墙、四面入场阶梯口与标志性地标（全部在可行走区域之外）
	var wall_top := Color("#c76c48")
	var wall_lit := Color("#e09064")
	var wall_face := Color("#8c3f30")
	var wall_dark := Color("#542523")
	var wall_sh := Color(0.28, 0.13, 0.14, 0.34)
	# 上墙左右段（中间留出北门入场口 x=272..368）
	for seg in [[Vector2(-24, -28), Vector2(270, 0)], [Vector2(370, -28), Vector2(664, 0)]]:
		var r := Rect2(seg[0], seg[1] - seg[0])
		draw_rect(Rect2(r.position + Vector2(4, 6), r.size), wall_sh)
		draw_rect(r, wall_face)
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y - 7)), wall_top)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), wall_lit)
	# 下墙左右段（中间留出南门入场口）
	for seg in [[Vector2(-24, 376), Vector2(270, 404)], [Vector2(370, 376), Vector2(664, 404)]]:
		var r := Rect2(seg[0], seg[1] - seg[0])
		draw_rect(r, wall_face)
		draw_rect(Rect2(r.position, Vector2(r.size.x, r.size.y - 6)), wall_top)
		draw_rect(Rect2(r.position, Vector2(r.size.x, 3)), wall_lit)
	# 左墙上下段（中间留出西门入场口 y=144..232）
	for seg in [[Vector2(-26, 0), Vector2(0, 142)], [Vector2(-26, 234), Vector2(0, 376)]]:
		var r := Rect2(seg[0], seg[1] - seg[0])
		draw_rect(Rect2(r.position + Vector2(6, 4), r.size), wall_sh)
		draw_rect(r, wall_face)
		draw_rect(Rect2(r.position, Vector2(r.size.x - 5, r.size.y)), wall_top)
		draw_rect(Rect2(r.position, Vector2(3, r.size.y)), wall_lit)
	# 右墙上下段（中间留出东门入场口）
	for seg in [[Vector2(640, 0), Vector2(666, 142)], [Vector2(640, 234), Vector2(666, 376)]]:
		var r := Rect2(seg[0], seg[1] - seg[0])
		draw_rect(r, wall_face)
		draw_rect(Rect2(r.position, Vector2(r.size.x - 5, r.size.y)), wall_top)
		draw_rect(Rect2(r.position, Vector2(3, r.size.y)), wall_lit)

	# 3. 四个城门入场口石阶与两侧小火盆（明确指示刷怪方向）
	var pulse := 0.78 + 0.22 * sin(clock * 6.5)
	for gpos in [Vector2(268, 2), Vector2(372, 2), Vector2(268, 374), Vector2(372, 374), Vector2(2, 140), Vector2(2, 236), Vector2(638, 140), Vector2(638, 236)]:
		draw_colored_polygon(PackedVector2Array([
			gpos + Vector2(-5, -5), gpos + Vector2(5, -5), gpos + Vector2(6, 5), gpos + Vector2(-6, 5)
		]), wall_dark)
		draw_colored_polygon(PackedVector2Array([
			gpos + Vector2(-3.5, -3.5), gpos + Vector2(3.5, -3.5), gpos + Vector2(3.5, 3.5), gpos + Vector2(-3.5, 3.5)
		]), Color("#9c5833"))
		draw_colored_polygon(PackedVector2Array([
			gpos + Vector2(0, -3.5 * pulse), gpos + Vector2(2.6, 0), gpos + Vector2(0, 2.6), gpos + Vector2(-2.6, 0)
		]), Color("#ff9842", 0.92))
		draw_colored_polygon(PackedVector2Array([
			gpos + Vector2(0, -1.8 * pulse), gpos + Vector2(1.2, 0), gpos + Vector2(0, 1.2), gpos + Vector2(-1.2, 0)
		]), Color("#fff3bd", 0.95))

	# 4. 西北角标志地标：概念图同款古铜青锈裂环铸炉基座
	var ring_pos := Vector2(64, -18)
	draw_colored_polygon(PackedVector2Array([
		ring_pos + Vector2(-26, -12), ring_pos + Vector2(26, -12), ring_pos + Vector2(28, 14), ring_pos + Vector2(-24, 14)
	]), wall_sh)
	draw_colored_polygon(PackedVector2Array([
		ring_pos + Vector2(-24, -14), ring_pos + Vector2(24, -14), ring_pos + Vector2(24, 10), ring_pos + Vector2(-24, 10)
	]), Color("#bd7853"))
	draw_set_transform(ring_pos + Vector2(0, -2), 0.0, Vector2(1.0, 0.65))
	Puppet._draw_ring_poly(self, Vector2.ZERO, 9.0, 17.5, 0.35, TAU - 0.35, 16, Color("#9c522d"))
	Puppet._draw_ring_poly(self, Vector2.ZERO, 10.5, 16.5, PI * 0.75, TAU - 0.45, 12, Color("#e89f5c"))
	Puppet._draw_ring_poly(self, Vector2.ZERO, 9.5, 17.0, 0.35, 1.35, 6, Color("#498e8c"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 5. 东北角标志地标：赤陶烧窑炉塔 + 暖橙炉火口
	var kiln_pos := Vector2(582, -16)
	draw_colored_polygon(PackedVector2Array([
		kiln_pos + Vector2(-16, -16), kiln_pos + Vector2(16, -16), kiln_pos + Vector2(18, 12), kiln_pos + Vector2(-18, 12)
	]), wall_dark)
	draw_colored_polygon(PackedVector2Array([
		kiln_pos + Vector2(-14, -18), kiln_pos + Vector2(14, -18), kiln_pos + Vector2(15, 8), kiln_pos + Vector2(-15, 8)
	]), Color("#a8593c"))
	draw_colored_polygon(PackedVector2Array([
		kiln_pos + Vector2(-11, -18), kiln_pos + Vector2(11, -18), kiln_pos + Vector2(11, -12), kiln_pos + Vector2(-11, -12)
	]), Color("#402124"))
	draw_colored_polygon(PackedVector2Array([
		kiln_pos + Vector2(-5, 8), kiln_pos + Vector2(-5, -1), kiln_pos + Vector2(0, -5), kiln_pos + Vector2(5, -1), kiln_pos + Vector2(5, 8)
	]), Color("#ff8a38", 0.85 * pulse))
	draw_colored_polygon(PackedVector2Array([
		kiln_pos + Vector2(-2.5, 8), kiln_pos + Vector2(-2.5, 1), kiln_pos + Vector2(0, -1.5), kiln_pos + Vector2(2.5, 1), kiln_pos + Vector2(2.5, 8)
	]), Color("#fff2b8", 0.92 * pulse))

	# 6. 西南角石阶 + 东南角赤陶巨岩块
	for step_i in 4:
		var sy := 378.0 + float(step_i) * 5.0
		draw_rect(Rect2(Vector2(28, sy), Vector2(52, 4.2)), wall_lit if step_i % 2 == 0 else wall_top)
		draw_rect(Rect2(Vector2(28, sy + 3.5), Vector2(52, 1.5)), wall_dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(552, 378), Vector2(586, 370), Vector2(616, 382), Vector2(604, 404), Vector2(546, 402)
	]), wall_dark)
	draw_colored_polygon(PackedVector2Array([
		Vector2(554, 378), Vector2(584, 371), Vector2(602, 384), Vector2(572, 392)
	]), wall_face)

func _draw():
	_draw_courtyard_floor()
	if phase == "menu":
		var showcase := menu_actors.duplicate()
		showcase.sort_custom(func(a,b):return a.pos.y < b.pos.y)
		for actor in showcase:
			var idx := menu_actors.find(actor)
			Puppet.draw_player(self,actor,null,COLORS[idx],idx,clock,{},1.45,false)
		return
	for pad in rewards:
		var center: Vector2 = pad.center
		var top := PackedVector2Array([Vector2(-91,-35),Vector2(85,-35),Vector2(91,-29),Vector2(91,28),Vector2(84,35),Vector2(-85,35),Vector2(-91,29)])
		draw_set_transform(center+Vector2(2,5))
		draw_colored_polygon(top,Color("#a36750"))
		draw_set_transform(center+Vector2(0,2.5))
		draw_colored_polygon(top,Color("#884b39"))
		draw_set_transform(center)
		draw_colored_polygon(top,Color("#cc8868"))
		top.append(top[0])
		draw_polyline(top,Color("#efbc8b"),0.8,true)
	draw_set_transform(Vector2.ZERO)
	var sorted := players+bugs
	sorted.sort_custom(func(a,b):return a.pos.y < b.pos.y)
	for actor in sorted:
		if actor.has("role"):
			var i := players.find(actor)
			Puppet.draw_player(self,actor,portraits[actor.role],COLORS[i],i,clock,sheets[actor.role])
		else:
			Puppet.draw_bug(self,actor,bug_tex,clock)
	for c in corpses:
		Puppet.draw_corpse(self,c,bug_tex)
	for item in puffs:
		var q: float = clampf(item.ttl / item.max, 0.0, 1.0)
		var col: Color = item.color
		var c_pos: Vector2 = item.pos + Vector2(0, -(1.0 - q) * 5.0)
		var r: float = item.r * (1.35 - 0.35 * q)
		draw_colored_polygon(PackedVector2Array([
			c_pos + Vector2(0, -r), c_pos + Vector2(r * 0.9, -r * 0.2),
			c_pos + Vector2(r * 0.5, r * 0.85), c_pos + Vector2(-r * 0.5, r * 0.85),
			c_pos + Vector2(-r * 0.9, -r * 0.2)
		]), Color(col, 0.52 * q))
	for s in shots:
		var is_fire: bool = s.traits.has("fire")
		var c2 := Color("#ff9a4d") if is_fire else Color("#9fe6f7")
		var c_core := Color("#fff6de") if is_fire else Color("#eefcff")
		var up := Vector2(0, -13)
		var head: Vector2 = s.pos + up
		var dir: Vector2 = s.dir.normalized() if s.dir.length_squared() > 0.001 else Vector2.RIGHT
		var perp := Vector2(-dir.y, dir.x)
		var trail: Array = s.trail
		if trail.size() > 0:
			var tail_start: Vector2 = trail[0] + up
			var tail_mid: Vector2 = trail[trail.size() / 2] + up
			var w_head := 2.4 if is_fire else 1.7
			draw_colored_polygon(PackedVector2Array([
				tail_start,
				tail_mid + perp * (w_head * 0.55),
				head + perp * w_head,
				head - perp * w_head,
				tail_mid - perp * (w_head * 0.55)
			]), Color(c2, 0.42))
		if is_fire:
			draw_colored_polygon(PackedVector2Array([
				head + dir * 5.2, head + perp * 2.8, head - dir * 3.8, head - perp * 2.8
			]), c2)
			draw_colored_polygon(PackedVector2Array([
				head + dir * 3.2, head + perp * 1.4, head - dir * 1.8, head - perp * 1.4
			]), c_core)
		else:
			draw_colored_polygon(PackedVector2Array([
				head + dir * 5.8, head - dir * 1.0 + perp * 2.1, head - dir * 4.5, head - dir * 1.0 - perp * 2.1
			]), c2)
			draw_colored_polygon(PackedVector2Array([
				head + dir * 4.2, head - dir * 0.6 + perp * 0.9, head - dir * 2.4, head - dir * 0.6 - perp * 0.9
			]), c_core)
	for line in beams:
		var q2: float = clampf(line.ttl / line.max, 0.0, 1.0)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(line.seed) + int(clock * 60.0)
		var pts := PackedVector2Array()
		var from: Vector2 = line.a + Vector2(0, -13)
		var to: Vector2 = line.b + Vector2(0, -9)
		var perp := (to - from).orthogonal().normalized()
		pts.append(from)
		for k in range(1, 6):
			pts.append(from.lerp(to, float(k) / 6.0) + perp * rng.randf_range(-4.8, 4.8))
		pts.append(to)
		Puppet._draw_band(self, pts, 2.2, Color(1.0, 0.84, 0.42, 0.34 * q2))
		Puppet._draw_band(self, pts, 0.85, Color(1.0, 0.97, 0.84, q2))
