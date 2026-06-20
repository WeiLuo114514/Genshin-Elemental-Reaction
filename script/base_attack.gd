extends Node2D

## ============================================================
## BaseAttack — 元素释放 AOE 判定区域
## 由 game_world.gd 在「释放」模式下实例化，调用 launch() 启动
##
## ★ 扩散原理：Sprite2D 下挂了 Area2D（含 CollisionShape2D），
##   缩放 Sprite2D 即可同时缩放视觉 + 碰撞区域，物理引擎自动同步。
##   不需要 tween CircleShape2D.radius（那反而不可靠）。
## ============================================================

@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var area_2d: Area2D = $Sprite2D/Area2D
@onready var collision_shape_2d: CollisionShape2D = $Sprite2D/Area2D/CollisionShape2D

## 攻击参数
var _element: int = 0
var _gauge: float = 1.0
var _exclude_id: int = 0

## 已命中的敌人 ID 集合（防止扩张过程中重复触发）
var _hit_ids: Array[int] = []


func _ready() -> void:
	# 碰撞层：自身在 layer 1（供草原核等检测），检测 layer 2（敌人/草原核）
	area_2d.collision_layer = 1
	area_2d.collision_mask = 2


## 启动扩散动画并开始判定
func launch(element: int, gauge: float, target_radius: float, exclude_id: int = 0) -> void:
	_element = element
	_gauge = gauge
	_exclude_id = exclude_id

	# 元素信息写入 Area2D metadata（供草原核读取触发烈/超绽放）
	area_2d.set_meta("element", element)
	area_2d.set_meta("gauge", gauge)

	# ★ 只通过缩放 Sprite2D 来扩张判定区域，
	#   内部的 Area2D/CollisionShape2D 跟着缩放 → 物理引擎正确同步
	var collision_radius = (collision_shape_2d.shape as CircleShape2D).radius
	sprite_2d.modulate = GameData.ELEMENT_COLORS[element]

	# 从几乎零开始扩散
	sprite_2d.scale = Vector2(0.01, 0.01)

	# 连接碰撞检测（在缩放 Tween 启动之前连接，确保扩张过程中能触发）
	area_2d.area_entered.connect(_on_area_hit)

	# 扩散动画：scale 从 0.01 → target_radius / collision_radius
	var target_scale = target_radius / collision_radius
	var tw = create_tween().set_parallel(true)
	tw.tween_property(sprite_2d, "scale", Vector2(target_scale, target_scale), 0.35) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(sprite_2d, "modulate:a", 0.0, 0.5).set_delay(0.15)

	# 动画结束后自动回收
	get_tree().create_timer(0.8).timeout.connect(queue_free)


func _on_area_hit(hit: Area2D) -> void:
	var enemy = hit.get_parent() as BaseEnemy
	if not enemy:
		return

	var eid = enemy.get_instance_id()
	if eid == _exclude_id or eid in _hit_ids:
		return
	_hit_ids.append(eid)

	print("[AOE] 命中 %s | %s %.1fU" % [enemy.name, GameData.ELEMENT_NAMES[_element], _gauge])
	enemy.apply_element(_element, _gauge)
