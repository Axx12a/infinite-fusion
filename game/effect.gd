extends Node2D

# Baked pixelfx sheets. Each entry gives frame size, count, atlas columns and pivot.
const SHEETS = {
	"slash":[136,104,24,5,44,92], "ice":[224,112,85,7,68,90],
	"bolt":[144,112,28,5,76,56], "fire":[136,56,36,4,112,28],
	"nova":[288,192,103,9,144,150], "ward":[88,84,72,9,44,68],
	"dash":[136,80,16,4,44,64], "level":[176,138,97,9,88,114],
	"fusion":[220,72,73,5,110,36]
}
var age := 0.0
var frame := 0
var spec: Array
var atlas: Texture2D
var fx_key := ""
var follow_target: Dictionary = {}

func setup(key: String, point: Vector2, factor: float, target: Dictionary = {}):
	fx_key = key
	spec = SHEETS[key]
	atlas = load("res://fx/%s.png" % key)
	follow_target = target
	position = target.pos if (not target.is_empty() and target.has("pos")) else point
	scale = Vector2.ONE * factor
	z_index = 4

func _process(delta):
	if not follow_target.is_empty() and follow_target.has("pos"):
		if fx_key == "ward" and follow_target.has("hp") and float(follow_target.hp) <= 0.0:
			queue_free()
			return
		position = follow_target.pos
	age += delta
	frame = int(age * 30)
	if frame >= spec[2]:
		queue_free()
	else:
		queue_redraw()

func _draw():
	if atlas == null:
		return
	var size_px := Vector2(spec[0], spec[1])
	var index := Vector2(frame % int(spec[3]), floori(float(frame) / spec[3]))
	draw_texture_rect_region(atlas, Rect2(-Vector2(spec[4], spec[5]), size_px), Rect2(index * size_px, size_px))
