extends Node2D

## ============================================================
## BloomSeed — 绽放产生的草原核
## 6s 倒计时后自爆（绽放伤害）；被火 AOE 命中→烈绽放（大范围爆炸）
## 被雷 AOE 命中→超绽放（追踪弹草伤）
## 烈绽放/超绽放只造成草元素伤害，不施加草元素附着
## 生成时若与敌人重合，自动推开直到不重合
## ============================================================

@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var area_2d: Area2D = $Area2D
@onready var collision_shape_2d: CollisionShape2D = $Area2D/CollisionShape2D

var _lifetime: float = 6.0
var _exploded: bool = false
var _velocity: Vector2 = Vector2.ZERO


func _ready() -> void:
	area_2d.collision_layer = 2
	area_2d.collision_mask = 1 | 2  # 检测 AOE (layer 1) + 敌人 (layer 2)
	area_2d.area_entered.connect(_on_hit)


func set_scatter() -> void:
	_velocity = Vector2(randf_range(-30, 30), randf_range(-30, 30))


func _process(delta: float) -> void:
	if _exploded:
		return
	_lifetime -= delta

	# 若与敌人重合，推开直到不重合；否则走正常散开速度
	var push_dir = _get_enemy_push_dir()
	if push_dir != Vector2.ZERO:
		position += push_dir * 120.0 * delta
	else:
		position += _velocity * delta
		_velocity = _velocity.lerp(Vector2.ZERO, delta * 2.0)

	if _lifetime <= 0.0:
		_explode()


func _on_hit(hit: Area2D) -> void:
	if _exploded:
		return
	var elem: int = hit.get_meta("element", -1)
	if elem == -1:
		return
	var reaction = ElementData.get_reaction(ElementData.Elem.BLOOM_ELEM, elem)
	if reaction == ElementData.Reaction.NONE:
		return
	var name_text = ElementData.REACTION_NAMES.get(reaction, "???")
	var color = ElementData.REACTION_COLORS.get(reaction, Color.WHITE)
	_log_reaction(name_text, elem, color)
	match reaction:
		ElementData.Reaction.BURGEON:
			_burgeon()
		ElementData.Reaction.HYPERBLOOM:
			_hyperbloom()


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


## 自爆（绽放伤害）
func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	print("[草原核] 自爆 — 绽放")
	_spawn_reaction_dmg(ElementData.Reaction.BLOOM, 100.0)
	_spawn_reaction_name(ElementData.Reaction.BLOOM)
	queue_free()


## 烈绽放（火触发，大范围草伤，不附着草元素）
func _burgeon() -> void:
	_exploded = true
	print("[草原核] 烈绽放！")
	_spawn_reaction_dmg(ElementData.Reaction.BURGEON, 160.0)
	_spawn_reaction_name(ElementData.Reaction.BURGEON)
	_deal_area_damage(160.0)
	queue_free()


## 超绽放（雷触发，追踪弹草伤，不附着草元素）
func _hyperbloom() -> void:
	_exploded = true
	print("[草原核] 超绽放！")
	_spawn_reaction_dmg(ElementData.Reaction.HYPERBLOOM, 120.0)
	_spawn_reaction_name(ElementData.Reaction.HYPERBLOOM)
	_deal_area_damage(120.0)
	queue_free()


func _log_reaction(reaction_name: String, trigger_elem: int, color: Color) -> void:
	var ui = get_tree().get_first_node_in_group("UILog")
	if ui and ui.has_method("log_line"):
		ui.log_line("%s: 绽 + %s" % [reaction_name, GameData.ELEMENT_NAMES[trigger_elem]], color)


func _spawn_reaction_name(reaction: int) -> void:
	var name_text = ElementData.REACTION_NAMES.get(reaction, "???")
	var color = ElementData.REACTION_COLORS.get(reaction, Color.WHITE)
	var world = get_tree().get_first_node_in_group("GameWorld")
	if world and world.has_method("spawn_floating_text"):
		world.spawn_floating_text(global_position + Vector2(0, -70), name_text, color, 1)


func _spawn_reaction_dmg(reaction: int, radius: float) -> void:
	var coeff = GameData.get_reaction_coeff(reaction)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	var dmg = GameData.transformative_base_dmg * coeff * lv_mult
	print("[草原核] 伤害=%.1f (半径=%.0f)" % [dmg, radius])
	var world = get_tree().get_first_node_in_group("GameWorld")
	if world and world.has_method("spawn_floating_text"):
		world.spawn_floating_text(global_position + Vector2(0, -30), "%d" % int(dmg), Color(0.2, 0.8, 0.3))


## 对范围内敌人造成草元素伤害（不施加元素附着）
func _deal_area_damage(radius: float) -> void:
	var world = get_tree().get_first_node_in_group("GameWorld")
	if not world:
		return
	var coeff = GameData.get_reaction_coeff(ElementData.Reaction.BURGEON)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	var dmg = GameData.transformative_base_dmg * coeff * lv_mult
	var space = get_world_2d().direct_space_state
	var query = PhysicsShapeQueryParameters2D.new()
	var circle = CircleShape2D.new()
	circle.radius = radius
	query.shape = circle
	query.collision_mask = 2
	query.transform = Transform2D(0, global_position)
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var results = space.intersect_shape(query)
	for result in results:
		var enemy = result["collider"].get_parent()
		if enemy is BaseEnemy:
			if world.has_method("spawn_floating_text"):
				world.spawn_floating_text(enemy.global_position + Vector2(0, -50), "%d" % int(dmg), Color(0.2, 0.8, 0.3))
			print("[草原核] 范围草伤命中 %s: %d" % [enemy.name, int(dmg)])
