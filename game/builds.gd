extends RefCounted

const ROLES = ["勇士", "射手", "法师"]
const ROLE_TAGS = ["勇", "射", "法"]
const ART = ["warrior", "archer", "mage"]
const TYPES = ["装备", "天赋", "技能"]
const PARTS = ["武器", "项链", "戒指", "护甲", "护腕", "护符"]
# name, category, equipment slot, icon, behavior, strength, role_only (-1 = 通用), visual_style
const ITEMS = [
	["长弓",0,0,"bow","power",3,1,"longbow"],
	["猎手项链",0,1,"charm","power",2,-1,""],
	["赤铜戒指",0,2,"ring","mana",2,-1,""],
	["轻甲",0,3,"armor","armor",3,-1,"default"],
	["护腕",0,4,"bracer","armor",2,-1,""],
	["铜环护符",0,5,"amulet","mana",3,-1,""],
	["疾行",1,-1,"haste","haste",3,-1,""],
	["稳手",1,-1,"fan","power",2,-1,""],
	["蓄势",1,-1,"bow","power",4,-1,""],
	["坚韧",1,-1,"ward","armor",3,-1,""],
	["盾击",2,-1,"ward","slash",8,-1,""],
	["横扫",2,-1,"slash","sweep",10,-1,""],
	["冲锋",2,-1,"dash","dash",8,-1,""],
	["护身",2,-1,"barrier","ward",8,-1,""],
	["冰箭",2,-1,"ice","ice",8,-1,""],
	["散射",2,-1,"fan","fan",8,-1,""],
	["闪电",2,-1,"bolt","bolt",9,-1,""],
	["疾步",2,-1,"boot","dash",6,-1,""],
	["火球",2,-1,"fire","fire",10,-1,""],
	["冰锥",2,-1,"frost","ice",9,-1,""],
	["霜环",2,-1,"nova","nova",9,-1,""],
	["护壁",2,-1,"barrier","ward",10,-1,""],
	["守卫盾",0,0,"ward","armor",4,0,"sword_shield"],
	["环首杖",0,0,"nova","power",3,2,"ring_staff"],
	["回流",1,-1,"nova","mana",3,-1,""],
	["反曲弓",0,0,"recurve","power",5,1,"recurve"],
	# 新增多职业专属武器与可换外观护甲
	["赤铜重剑",0,0,"slash","power",6,0,"greatsword"],
	["熔炉战刀",0,0,"fire","power",5,0,"saber"],
	["壁垒重盾",0,0,"barrier","armor",7,0,"tower_shield"],
	["霜羽短弓",0,0,"ice","power",4,1,"frostbow"],
	["赤焰权杖",0,0,"fire","power",5,2,"flame_staff"],
	["星月法杖",0,0,"bolt","mana",4,2,"crescent_staff"],
	["赤陶重铠",0,3,"ward","armor",5,-1,"terracotta_plate"],
	["苍青游侠服",0,3,"haste","haste",3,-1,"jade_garb"],
	["鎏金圣袍",0,3,"barrier","armor",4,-1,"gilded_robe"]
]
const INFO = {
	"power":"提升攻击伤害",
	"mana":"加快法力恢复",
	"armor":"减免受到的伤害",
	"haste":"提高移动速度",
	"slash":"向前盾击",
	"sweep":"横扫近身敌人",
	"dash":"向前突进",
	"ward":"获得短暂护盾",
	"ice":"冰弹命中后减速",
	"fan":"同时射出三枚箭矢",
	"bolt":"电击附近多个目标",
	"fire":"火弹命中时爆裂",
	"nova":"以自身为中心爆发霜环"
}

var store: Dictionary = {}
var bag: Dictionary = {}
var slots: Array = [[0,0,0,0,0,0], [0,0,0,0], [0,0,0,0]]
var role: int = 0
var player_index: int = 0

static func create_store() -> Dictionary:
	return {"serial": 0, "bag": {}, "builds": []}

static func grant_into(shared: Dictionary, index: int) -> int:
	var d: Array = ITEMS[index]
	shared.serial = int(shared.serial) + 1
	var sid: int = int(shared.serial)
	var item := {
		"name": d[0],
		"kind": d[1],
		"part": d[2],
		"icon": d[3],
		"traits": {d[4]: float(d[5])},
		"rank": 1,
		"role_only": d[6],
		"style": d[7]
	}
	# 给特色武器附带契合元素词条，方便外观与玩法联动
	if d[7] == "saber" or d[7] == "flame_staff":
		item.traits["fire"] = 3.0
	elif d[7] == "frostbow":
		item.traits["ice"] = 3.0
	elif d[7] == "crescent_staff":
		item.traits["bolt"] = 3.0
	shared.bag[sid] = item
	return sid

static func seed_shared_bag(shared: Dictionary) -> void:
	# 开局在公用背包放好各类武器、护甲、饰品、天赋与技能，方便全队自由分配与试穿
	for index in [26, 27, 28, 25, 29, 30, 31, 32, 33, 34, 1, 2, 4, 5, 6, 8, 9, 24, 14, 16]:
		grant_into(shared, index)

func _init(which: int = 0, shared: Dictionary = {}, p_idx: int = 0):
	role = which
	player_index = p_idx
	store = shared if not shared.is_empty() else create_store()
	bag = store.bag
	var builds_list: Array = store.builds
	builds_list.append(self)
	var weapon: int = [22, 0, 23][role]
	slots[0][0] = grant(weapon)
	slots[0][3] = grant(3)
	slots[1][0] = grant(7)
	for i in 4:
		slots[2][i] = grant(10 + 4 * role + i)

static func talent_offers() -> Array:
	var talents: Array = []
	for i in ITEMS.size():
		if ITEMS[i][1] == 1:
			talents.append(i)
	talents.shuffle()
	var chosen: Array = []
	var traits: Array = []
	for index in talents:
		var trait_name: String = ITEMS[index][4]
		if trait_name not in traits:
			traits.append(trait_name)
			chosen.append(index)
			if chosen.size() == 3:
				break
	return chosen

func grant(index: int) -> int:
	return grant_into(store, index)

func equipped_self(id: int) -> bool:
	return id != 0 and (id in slots[0] or id in slots[1] or id in slots[2])

## 返回当前装备该物品的玩家序号（0..N-1），未被任何人装备时返回 -1
func owner_of(id: int) -> int:
	if id == 0:
		return -1
	for b in store.builds:
		if b.equipped_self(id):
			return b.player_index
	return -1

func equipped(id: int) -> bool:
	return owner_of(id) >= 0

func role_matches(item: Dictionary) -> bool:
	var req: int = int(item.get("role_only", -1))
	return req < 0 or req == role

func fits(id: int, kind: int, slot: int) -> bool:
	if not bag.has(id) or kind < 0 or kind > 2 or slot < 0 or slot >= slots[kind].size():
		return false
	var item: Dictionary = bag[id]
	if item.kind != kind:
		return false
	if kind == 0 and item.part != slot:
		return false
	if kind == 0 and item.part == 0 and not role_matches(item):
		return false
	return true

func equip(id: int, kind: int, slot: int) -> bool:
	if not fits(id, kind, slot):
		return false
	# 若被其他队友穿着，从队友对应槽位卸下再转交给当前玩家
	for other in store.builds:
		if is_same(other, self):
			continue
		for k in 3:
			var idx: int = other.slots[k].find(id)
			if idx >= 0:
				other.slots[k][idx] = 0
	var old: int = slots[kind].find(id)
	if old >= 0:
		slots[kind][old] = slots[kind][slot]
	slots[kind][slot] = id
	return true

func equipped_item(kind: int, slot: int) -> Dictionary:
	if kind < 0 or kind > 2 or slot < 0 or slot >= slots[kind].size():
		return {}
	var id: int = slots[kind][slot]
	return bag.get(id, {})

func bonus(key: String) -> float:
	var result := 0.0
	for kind in [0, 1]:
		for id in slots[kind]:
			if bag.has(id):
				result += float(bag[id].traits.get(key, 0.0))
	return result

func preview(a: int, b: int, focus: String = "") -> Dictionary:
	if a == b or not bag.has(a) or not bag.has(b) or equipped(a) or equipped(b):
		return {}
	var x: Dictionary = bag[a]
	var y: Dictionary = bag[b]
	# Weapons retain their slot. A skill combined with a talent retains its active form.
	var base: Dictionary = x
	if y.kind == 0 or (x.kind == 1 and y.kind == 2):
		base = y
	if x.kind == y.kind:
		base = x if a < b else y
	var traits: Dictionary = x.traits.duplicate()
	for key in y.traits:
		traits[key] = float(traits.get(key, 0.0)) + float(y.traits[key])
	if traits.has(focus):
		traits[focus] = ceilf(traits[focus] * 1.2)
	var rank := maxi(x.rank, y.rank) + 1
	var stem: String = base.name.split("·")[-1]
	var prefix := "复铸"
	for pair in [["bolt","鸣雷"],["ice","凝霜"],["fire","流火"],["haste","逐风"],["armor","铁壁"],["mana","回响"]]:
		if traits.has(pair[0]):
			prefix = pair[1]
			break
	return {
		"name": "%s%d·%s" % [prefix, rank, stem],
		"rank": rank,
		"kind": base.kind,
		"part": base.part,
		"icon": base.icon,
		"traits": traits,
		"role_only": int(base.get("role_only", -1)),
		"style": str(base.get("style", ""))
	}

func fuse(a: int, b: int, title: String = "", focus: String = "") -> int:
	var result := preview(a, b, focus)
	if result.is_empty():
		return 0
	if not title.is_empty():
		result.name = title
	bag.erase(a)
	bag.erase(b)
	store.serial = int(store.serial) + 1
	var sid: int = int(store.serial)
	bag[sid] = result
	return sid

func describe(item: Dictionary) -> String:
	var lines := PackedStringArray()
	var req: int = int(item.get("role_only", -1))
	if req >= 0 and req < ROLES.size():
		lines.append("仅限%s" % ROLES[req])
	for key in item.traits:
		lines.append("%s +%d" % [INFO.get(key, key), roundi(item.traits[key])])
	return "  /  ".join(lines)
