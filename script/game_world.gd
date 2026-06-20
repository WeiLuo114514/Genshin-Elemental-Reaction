extends Node2D

## ============================================================
## game_world.gd — 世界级输入处理器
## 根据 GameData.current_OP 分发点击/拖拽到对应模式逻辑
## ★ 使用 _unhandled_input：UI 的 Control 节点（mouse_filter=STOP）会先消费
##    GUI 事件，未被 UI 消费的事件才到达这里，自然避免点击穿透。
## ============================================================

@onready var _camera: Camera2D = $Camera2D

## 移动模式的拖拽状态
var _is_dragging: bool = false
var _is_rdrag: bool = false

## 敌人场景缓存
var _enemy_scene: PackedScene = preload("res://scene/enemy/BaseEnemy.tscn")
# 史莱姆场景预加载
const SLIME_SCENES: Dictionary = {
	"火史莱姆": preload("res://scene/enemy/火史莱姆.tscn"),
	"水史莱姆": preload("res://scene/enemy/水史莱姆.tscn"),
	"冰史莱姆": preload("res://scene/enemy/冰史莱姆.tscn"),
	"雷史莱姆": preload("res://scene/enemy/雷史莱姆.tscn"),
	"草史莱姆": preload("res://scene/enemy/草史莱姆.tscn"),
	"风史莱姆": preload("res://scene/enemy/风史莱姆.tscn"),
	"岩史莱姆": preload("res://scene/enemy/岩史莱姆.tscn"),
}
## 攻击场景缓存
var _attack_scene: PackedScene = preload("res://scene/enemy/BaseAttack.tscn")
var _float_text_scene: PackedScene = preload("res://scene/文字提示.tscn")
var _bloom_seed_scene: PackedScene = preload("res://scene/bloom_seed.tscn")
var _crystal_scene: PackedScene = preload("res://scene/crystal.tscn")


func _ready() -> void:
	add_to_group("GameWorld")
	# 给 BackGround 节点挂上网格地图脚本
	$BackGround.set_script(load("res://script/background.gd"))


func _process(_delta: float) -> void:
	GameData.camera_world_pos = _camera.global_position
	GameData.enemy_count_on_field = $Ground.get_child_count()


func _unhandled_input(event: InputEvent) -> void:
	# --- 滚轮缩放视角（无修饰键，所有模式通用） ---
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			if not Input.is_key_pressed(KEY_CTRL) and not Input.is_key_pressed(KEY_ALT):
				var zf = 1.1 if event.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0 / 1.1
				_camera.zoom = (_camera.zoom * zf).clamp(Vector2(0.1, 0.1), Vector2(5.0, 5.0))
			return  # 滚轮事件不进模式处理

		# 右键拖拽 → 平移视角（全模式通用）
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT:
		_is_rdrag = event.pressed
		return
	if event is InputEventMouseMotion and _is_rdrag:
		_camera.position -= event.relative / _camera.zoom
		return

	match GameData.current_OP:
		GameData.OP_State.SELECT:
			_handle_select(event)
		GameData.OP_State.MOVE:
			_handle_move(event)
		GameData.OP_State.SET:
			_handle_set(event)
		GameData.OP_State.DELETE:
			_handle_delete(event)
		GameData.OP_State.RELEASE:
			_handle_release(event)


## ============================================================
## 选择模式 — 点击对象查看详情
## ============================================================
func _handle_select(event: InputEvent) -> void:
	if not _is_left_click(event):
		return
	var enemy = _find_enemy_at(get_global_mouse_position())
	if enemy:
		print("[世界] 选中 %s" % enemy.name)
		# 写入 TopPanel 数据
		GameData.has_selected_entity = true
		GameData.selected_enemy = enemy
		GameData.selected_entity_info["name"] = enemy.name
		GameData.selected_entity_info["hp"] = "%d / %d" % [int(enemy.current_hp), int(enemy.max_hp)]
		# 收集所有活跃元素附着
		var elem_text = ""
		for aura in enemy.auras:
			if aura.is_active():
				var tag = GameData.ELEMENT_NAMES[aura.element_type]
				var perm = "[永]" if aura.is_permanent else ""
				elem_text += "%s%s %.1fU  " % [perm, tag, aura.remaining_gauge]
		if elem_text == "":
			elem_text = "无"
		GameData.selected_entity_info["elements"] = elem_text.strip_edges()
		if enemy.innate_element >= 0:
			GameData.selected_entity_info["innate"] = GameData.ELEMENT_NAMES[enemy.innate_element]
		else:
			GameData.selected_entity_info["innate"] = "无"
		var tp = get_node_or_null("CanvasLayer/UI/TopPanel")
		if tp and tp.has_method("update_select_info"):
			tp.update_select_info(GameData.selected_entity_info["name"], GameData.selected_entity_info["hp"], GameData.selected_entity_info["elements"], GameData.selected_entity_info["innate"])


## ============================================================
## 移动模式 — 拖拽平移视口
## ============================================================
func _handle_move(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_is_dragging = event.pressed
	elif event is InputEventMouseMotion and _is_dragging:
		_camera.position -= event.relative / _camera.zoom


## ============================================================
## 放置模式 — 点击空地放置敌人
## ============================================================
func _handle_set(event: InputEvent) -> void:
	if not _is_left_click(event):
		return
	_spawn_enemy(get_global_mouse_position())


func _spawn_enemy(pos: Vector2) -> void:
	var scene = _enemy_scene
	if SLIME_SCENES.has(GameData.selected_enemy_type):
		scene = SLIME_SCENES[GameData.selected_enemy_type]
	var enemy = scene.instantiate()
	enemy.position = pos
	$Ground.add_child(enemy)
	print("[世界] 放置 %s @ (%.0f, %.0f)" % [GameData.selected_enemy_type, pos.x, pos.y])


## ============================================================
## 删除模式 — 点击敌人进行删除
## ============================================================
func _handle_delete(event: InputEvent) -> void:
	if not _is_left_click(event):
		return
	var enemy = _find_enemy_at(get_global_mouse_position())
	if enemy:
		print("[世界] 删除 %s" % enemy.name)
		enemy.queue_free()


## ============================================================
## 释放模式 — 点击生成圆形扩散判定区域
## ============================================================
func _handle_release(event: InputEvent) -> void:
	if not _is_left_click(event):
		return
	var pos = get_global_mouse_position()
	var max_radius = GameData.release_range / 100.0 * 300.0
	print("[世界] 释放 %s 元素攻击 @ (%.0f, %.0f) 半径=%.0f" % [
		GameData.ELEMENT_NAMES[GameData.selected_element], pos.x, pos.y, max_radius
	])
	# 新一次操作 → 日志分段
	var ui = get_tree().get_first_node_in_group("UILog")
	if ui and ui.has_method("start_log_section"):
		ui.start_log_section()
	_create_aoe(pos, GameData.selected_element, GameData.element_intensity / 100.0 * 2.0, max_radius)


## 创建圆形扩散 AOE 判定区域 — 实例化 BaseAttack.tscn
func _create_aoe(pos: Vector2, element: int, gauge: float, max_radius: float) -> void:
	var attack = _attack_scene.instantiate()
	attack.global_position = pos
	add_child(attack)
	attack.launch(element, gauge, max_radius)


## ============================================================
## 浮字生成 — 伤害数字 / 反应名称飘动
## 由其他脚本通过 get_tree().get_first_node_in_group("GameWorld") 调用
## ============================================================

func spawn_floating_text(world_pos: Vector2, text: String, color: Color = Color.WHITE, z_idx: int = 0) -> void:
	var ft = _float_text_scene.instantiate()
	$CanvasLayer.add_child(ft)
	ft.global_position = get_viewport().get_canvas_transform() * world_pos
	ft.show_text(text, color, z_idx)


## 扩散 AOE — 在目标位置生成携带被扩散元素的子攻击（延迟生成，避免物冲回调内改碰撞状态）
func spawn_swirl_aoe(world_pos: Vector2, element: int, gauge: float, exclude_id: int = 0) -> void:
	call_deferred("_add_swirl_aoe", world_pos, element, gauge, exclude_id)

func _add_swirl_aoe(world_pos: Vector2, element: int, gauge: float, exclude_id: int = 0) -> void:
	var aoe = _attack_scene.instantiate()
	aoe.global_position = world_pos
	add_child(aoe)
	aoe.launch(element, gauge, 120.0, exclude_id)

## 通用 AOE 生成（草原核烈绽放/超绽放等调用，延迟生成避免物冲报错）
func spawn_aoe_at(world_pos: Vector2, element: int, gauge: float, radius: float) -> void:
	call_deferred("_add_aoe_at", world_pos, element, gauge, radius)

func _add_aoe_at(world_pos: Vector2, element: int, gauge: float, radius: float) -> void:
	var aoe = _attack_scene.instantiate()
	aoe.global_position = world_pos
	add_child(aoe)
	aoe.launch(element, gauge, radius)

## 草原核 — 绽放反应在目标附近生成
func spawn_bloom_seed(world_pos: Vector2) -> void:
	call_deferred("_add_bloom_seed", world_pos)

func _add_bloom_seed(world_pos: Vector2) -> void:
	var _seed = _bloom_seed_scene.instantiate()
	_seed.global_position = world_pos
	add_child(_seed)
	# 随机散开速度
	if _seed.has_method("set_scatter"):
		_seed.set_scatter()


## 结晶晶片 — 掉落元素晶片
func spawn_crystal(world_pos: Vector2, element: int) -> void:
	call_deferred("_add_crystal", world_pos, element)

func _add_crystal(world_pos: Vector2, element: int) -> void:
	var crystal = _crystal_scene.instantiate()
	crystal.global_position = world_pos
	add_child(crystal)
	crystal.set_element(element)


## ============================================================
## 工具方法
## ============================================================

func _is_left_click(event: InputEvent) -> bool:
	return event is InputEventMouseButton \
		and event.pressed \
		and event.button_index == MOUSE_BUTTON_LEFT

func _find_enemy_at(pos: Vector2) -> BaseEnemy:
	var space = get_world_2d().direct_space_state
	var query = PhysicsPointQueryParameters2D.new()
	query.position = pos
	query.collide_with_areas = true
	query.collision_mask = 2  # 只检测 layer 2（敌人）
	for result in space.intersect_point(query):
		var parent = result.collider.get_parent()
		if parent is BaseEnemy:
			return parent
	return null
