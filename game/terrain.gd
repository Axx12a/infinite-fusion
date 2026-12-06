extends RefCounted

const BOUNDS := Rect2(0, 0, 640, 376)
const CENTER := Vector2(320, 188)
const MARGIN := Vector2(5, 5)

func walkable(point: Vector2) -> bool:
	return BOUNDS.has_point(point)

func move(point: Vector2, offset: Vector2) -> Vector2:
	return (point + offset).clamp(BOUNDS.position + MARGIN, BOUNDS.end - MARGIN)

func entry(side: int, fraction: float) -> Vector2:
	var min_point := BOUNDS.position + MARGIN
	var max_point := BOUNDS.end - MARGIN
	var along := min_point.lerp(max_point, clampf(fraction, 0.04, 0.96))
	match side:
		0: return Vector2(along.x, min_point.y)
		1: return Vector2(max_point.x, along.y)
		2: return Vector2(along.x, max_point.y)
		_: return Vector2(min_point.x, along.y)
