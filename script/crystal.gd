extends Node2D

## ============================================================
## Crystal — 结晶反应掉落的元素晶片
## 颜色跟随触发结晶的元素，20s 后自动消失，拾取获得护盾（TODO）
## 生成时若与敌人重合，自动推开直到不重合
## ============================================================

@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var area_2d: Area2D = $Area2D
@onready var collision_shape_2d: CollisionShape2D = $Area2D/CollisionShape2D

var _element: int = 0
var _lifetime: float = 20.0
var _velocity: Vector2 = Vector2.ZERO


func _ready() -> void:
	area_2d.collision_layer = 2
	area_2d.collision_mask = 2  # 检测敌人/草原核/其他晶片 (layer 2)


func _process(delta: float) -> void:
	_lifetime -= delta

	# 若与敌人重合，推开直到不重合；否则走正常散开速度
	var push_dir = _get_enemy_push_dir()
	if push_dir != Vector2.ZERO:
		position += push_dir * 120.0 * delta
	else:
		position += _velocity * delta
		_velocity = _velocity.lerp(Vector2.ZERO, delta * 2.0)

	if _lifetime <= 0.0:
		var tw = create_tween()
		tw.tween_property(sprite_2d, "modulate:a", 0.0, 0.5)
		tw.tween_callback(queue_free)
		set_process(false)


## 计算远离所有重叠敌人的推开方向
func _get_enemy_push_dir() -> Vector2:
	var push := Vector2.ZERO
	for area in area_2d.get_overlapping_areas():
		var parent = area.get_parent()
		if parent is BaseEnemy:
			var dir = global_position - parent.global_position
			if dir.length() < 1.0:
				dir = Vector2(randf_range(-1, 1), randf_range(-1, 1))
			push += dir.normalized()
	return push.normalized()


func set_element(element: int) -> void:
	_element = element
	sprite_2d.modulate = GameData.ELEMENT_COLORS[element]
	# 放置时随机散开速度
	_velocity = Vector2(randf_range(-30, 30), randf_range(-30, 30))
	print("[结晶] 掉落 %s 元素晶片" % GameData.ELEMENT_NAMES[element])


func pick_up() -> void:
	print("[结晶] 拾取 %s 护盾" % GameData.ELEMENT_NAMES[_element])
	queue_free()
