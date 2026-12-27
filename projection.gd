extends RefCounted
## 正向斜俯视。center 是视口中心对应的地面坐标，viewport 使用逻辑像素。
## 可将 world_transform() 直接用于 CanvasItem.draw_set_transform_matrix()。
var center := Vector2.ZERO
var viewport := Vector2(1280.0, 720.0)
var zoom := 1.0:
	set(value):
		if is_finite(value) and value > 0.0:
			zoom = value
var isometric := false
var ratio := 0.70:
	set(value):
		if is_finite(value) and value > 0.0:
			ratio = value


func _scale() -> Vector2:
	return Vector2(zoom, zoom * (0.5 if isometric else ratio))


func world_to_screen(p: Vector2) -> Vector2:
	return world_transform() * p


func screen_to_world(p: Vector2) -> Vector2:
	return world_transform().affine_inverse() * p


func world_transform() -> Transform2D:
	var s := _scale()
	var angle := PI / 4.0 if isometric else 0.0
	var basis := Transform2D(angle, Vector2.ZERO).scaled(s)
	basis.origin = viewport * 0.5 - basis * center
	return basis


## margin 按世界单位向四周扩展，用于预留可能伸入视口的物体边缘。
func visible_rect(margin: float = 0.0) -> Rect2:
	var bounds := Rect2(center, Vector2.ZERO)
	for corner in [Vector2.ZERO, viewport, Vector2(viewport.x, 0), Vector2(0, viewport.y)]:
		bounds = bounds.expand(screen_to_world(corner))
	return bounds.grow(margin)


## 以世界原点为格点，吸附到最近的网格交点。非正格距关闭吸附。
func snap_world(p: Vector2, cell: float) -> Vector2:
	if not is_finite(cell) or cell <= 0.0:
		return p
	return p.snapped(Vector2(cell, cell))


## 在独立实例上验证，避免影响运行中镜头。
static func self_test() -> bool:
	var camera = new()
	camera.center = Vector2(123.25, -57.5)
	camera.viewport = Vector2(1537.0, 865.0)
	for z in [0.5, 1.0, 2.75]:
		camera.zoom = z
		for r in [0.5, 0.7, 1.0]:
			camera.ratio = r
			var matrix: Transform2D = camera.world_transform()
			var rect: Rect2 = camera.visible_rect()
			for p in [Vector2.ZERO, Vector2(-271.0, 42.75), camera.center, rect.position, rect.end]:
				var screen: Vector2 = camera.world_to_screen(p)
				if screen.distance_to(matrix * p) > 0.001:
					return false
				if p.distance_to(camera.screen_to_world(screen)) > 0.001:
					return false
			if rect.position.distance_to(camera.screen_to_world(Vector2.ZERO)) > 0.001:
				return false
			if rect.end.distance_to(camera.screen_to_world(camera.viewport)) > 0.001:
				return false
			if camera.visible_rect(16.0) != rect.grow(16.0):
				return false
	return camera.snap_world(Vector2(-19, 55), 16.0) == Vector2(-16, 48)
