extends Node2D
class_name BaseEnemy

@export var sprite_2d: Sprite2D
@export var area_2d: Area2D
@export var collision_shape_2d: CollisionShape2D
@export var item_container: HBoxContainer
@onready var effect_node: Node2D = $EffectNode

## 史莱姆 / 自带元素敌人 —— 设为 >=0 则出生自带永久元素附着
@export var innate_element: int = -1
@export var max_hp: float = 9999999.0
var current_hp: float = 1000.0

## 敌人等级（影响防御乘区计算）
@export var enemy_level: int = 80
## 基础物理抗性
@export var base_phys_res: float = 0.1
## 基础元素抗性
@export var base_elem_res: float = 0.1
## 活跃 debuff 池 {debuff_id: {type, value, duration, remaining}}
var debuffs: Dictionary = {}

## 简单巡逻
@export var enable_patrol: bool = true
@export var patrol_speed: float = 40.0
@export var patrol_range: float = 150.0
var _patrol_dir: int = 1
var _spawn_pos: Vector2

@onready var 风图标: TextureRect = $ItemContainer/风图标
@onready var 风元素量标签: Label = $ItemContainer/风图标/风元素量标签
@onready var 岩图标: TextureRect = $ItemContainer/岩图标
@onready var 岩元素量标签: Label = $ItemContainer/岩图标/岩元素量标签
@onready var 雷图标: TextureRect = $ItemContainer/雷图标
@onready var 雷元素量标签: Label = $ItemContainer/雷图标/雷元素量标签
@onready var 草图标: TextureRect = $ItemContainer/草图标
@onready var 草元素量标签: Label = $ItemContainer/草图标/草元素量标签
@onready var 水图标: TextureRect = $ItemContainer/水图标
@onready var 水元素量标签: Label = $ItemContainer/水图标/水元素量标签
@onready var 火图标: TextureRect = $ItemContainer/火图标
@onready var 火元素量标签: Label = $ItemContainer/火图标/火元素量标签
@onready var 冰图标: TextureRect = $ItemContainer/冰图标
@onready var 冰元素量标签: Label = $ItemContainer/冰图标/冰元素量标签
@onready var HP_bar: ProgressBar = $HPbar

## 粒子场景预加载
const FX_EXPLOSION = preload("res://scene/粒子/爆炸粒子.tscn")
const FX_STEAM = preload("res://scene/粒子/蒸腾粒子.tscn")
const FX_ARC = preload("res://scene/粒子/电弧粒子.tscn")
const FX_VORTEX = preload("res://scene/粒子/旋涡粒子.tscn")

## 反应 → 粒子场景映射
const REACTION_FX: Dictionary = {
	ElementData.Reaction.VAPORIZE: FX_STEAM,
	ElementData.Reaction.MELT: FX_STEAM,
	ElementData.Reaction.OVERLOADED: FX_EXPLOSION,
	ElementData.Reaction.SUPERCONDUCT: FX_ARC,
	ElementData.Reaction.ELECTRO_CHARGED: FX_ARC,
	ElementData.Reaction.SWIRL: FX_VORTEX,
	ElementData.Reaction.FROZEN: FX_EXPLOSION,
	ElementData.Reaction.SHATTER: FX_EXPLOSION,
	ElementData.Reaction.BLOOM: FX_EXPLOSION,
	ElementData.Reaction.BURGEON: FX_EXPLOSION,
	ElementData.Reaction.HYPERBLOOM: FX_EXPLOSION,
	ElementData.Reaction.BURNING: FX_EXPLOSION,
	ElementData.Reaction.QUICKEN: FX_ARC,
	ElementData.Reaction.AGGRAVATE: FX_ARC,
	ElementData.Reaction.SPREAD: FX_ARC,
}

var auras: Array = []
## 注意：MAX_AURAS 已迁移至 GameData.max_auras
var _elem_icons: Array[TextureRect] = []
var _elem_labels: Array[Label] = []
var _burning_timer: float = 0.0
var _electro_charged_timer: float = 0.0
var _icd_trackers: Dictionary = {}


func _ready() -> void:
	_spawn_pos = global_position
	current_hp = max_hp
	HP_bar.max_value = max_hp
	HP_bar.value = current_hp

	area_2d.collision_layer = 2
	area_2d.collision_mask = 0

	_elem_icons = [风图标, 岩图标, 雷图标, 草图标, 水图标, 火图标, 冰图标]
	_elem_labels = [风元素量标签, 岩元素量标签, 雷元素量标签, 草元素量标签, 水元素量标签, 火元素量标签, 冰元素量标签]

	for i in range(_elem_icons.size()):
		_elem_icons[i].visible = false
		_elem_labels[i].text = ""

	if innate_element >= 0 and innate_element <= 6:
		var perm_aura = ElementAura.new()
		perm_aura.apply_permanent(innate_element)
		auras.append(perm_aura)
		_update_element_icons()
		print("[%s] 永久附着 %s" % [name, GameData.ELEMENT_NAMES[innate_element]])


func _process(delta: float) -> void:
	var frozen = is_currently_frozen()

	if enable_patrol and not frozen:
		global_position.x += _patrol_dir * patrol_speed * delta
		if abs(global_position.x - _spawn_pos.x) > patrol_range:
			_patrol_dir *= -1
			if sprite_2d:
				sprite_2d.flip_h = (_patrol_dir < 0)

	for aura in auras:
		if aura.is_active() and not aura.is_permanent:
			aura.update(delta)

	auras = auras.filter(func(a):
		if not a.is_active():
			print("[%s] 元素 %s 已耗尽" % [name, GameData.ELEMENT_NAMES[a.element_type]])
			return false
		return true
	)

	# Debuff 倒计时与过期清理
	var expired: Array[String] = []
	for debuff_id in debuffs:
		var d = debuffs[debuff_id]
		d["remaining"] = max(0.0, d.get("remaining", 0.0) - delta)
		if d["remaining"] <= 0.0:
			expired.append(debuff_id)
	for eid in expired:
		debuffs.erase(eid)

	_process_dot(delta)
	_update_element_icons()

func _process_dot(delta: float) -> void:
	var scaled_dt = delta * GameData.time_scale
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0

	if _has_burning_aura():
		_burning_timer += scaled_dt
		while _burning_timer >= 0.25:
			_burning_timer -= 0.25
			var dmg = GameData.transformative_base_dmg * GameData.get_reaction_coeff(ElementData.Reaction.BURNING) * lv_mult
			_show_damage_text(dmg, Color(1.0, 0.2, 0.0))
			_log_dot("燃烧", dmg, Color(1.0, 0.1, 0.0))
	else:
		_burning_timer = 0.0

	if _has_electro_hydro_coexistence():
		_electro_charged_timer += scaled_dt
		while _electro_charged_timer >= 1.0:
			_electro_charged_timer -= 1.0
			var dmg = GameData.transformative_base_dmg * GameData.get_reaction_coeff(ElementData.Reaction.ELECTRO_CHARGED) * lv_mult
			_consume_electro_charged_tick()
			_show_damage_text(dmg, Color(0.6, 0.3, 1.0))
			_log_dot("感电", dmg, Color(0.7, 0.3, 1.0))
	else:
		_electro_charged_timer = 0.0


func _has_burning_aura() -> bool:
	for a in auras:
		if a.is_active() and a.is_burning:
			return true
	return false


func _has_electro_hydro_coexistence() -> bool:
	var has_electro = false
	var has_hydro = false
	for a in auras:
		if not a.is_active():
			continue
		if a.element_type == ElementData.Elem.ELECTRO:
			has_electro = true
		elif a.element_type == ElementData.Elem.WATER:
			has_hydro = true
	if has_electro and has_hydro:
		return true
	return false


func _consume_electro_charged_tick() -> void:
	for a in auras:
		if a.is_active() and (a.element_type == ElementData.Elem.ELECTRO or a.element_type == ElementData.Elem.WATER):
			a.consume(a.remaining_gauge * 0.4)


func _log_dot(reaction_name: String, dmg: float, color: Color) -> void:
	var ui = get_tree().get_first_node_in_group("UILog")
	if ui and ui.has_method("log_line"):
		ui.log_line("%s DoT: %d" % [reaction_name, int(dmg)], color)


func apply_element(element_type: int, gauge: float) -> void:
	if element_type == GameData.Element.WIND:
		var swirl_auras: Array[ElementAura] = []
		for aura in auras:
			if aura.is_active() and ElementData.get_reaction(aura.element_type, element_type) != ElementData.Reaction.NONE:
				swirl_auras.append(aura)
		swirl_auras.sort_custom(func(a, b): return _swirl_priority(a.element_type) < _swirl_priority(b.element_type))
		for aura in swirl_auras:
			ReactionEngine.execute_reaction(self, aura, element_type, gauge, ElementData.Reaction.SWIRL)
			_play_reaction_effect(ElementData.Reaction.SWIRL)
		return

	var reacting_auras: Array[ElementAura] = []
	for aura in auras:
		if aura.is_active() and ElementData.get_reaction(aura.element_type, element_type) != ElementData.Reaction.NONE:
			reacting_auras.append(aura)
	reacting_auras.sort_custom(func(a, b): return _elem_priority(a.element_type) < _elem_priority(b.element_type))

	if not reacting_auras.is_empty():
		for aura in reacting_auras:
			var reaction = ElementData.get_reaction(aura.element_type, element_type)
			if reaction != ElementData.Reaction.NONE:
				ReactionEngine.execute_reaction(self, aura, element_type, gauge, reaction)
				_play_reaction_effect(reaction)
		return

	# 物理伤害：不触发反应，直接扣血
	if element_type == GameData.Element.PHYSICAL:
		_show_damage_text(gauge * 80.0, GameData.ELEMENT_COLORS[element_type])
		return

	# 同元素刷新
	for aura in auras:
		if aura.is_active() and aura.element_type == element_type:
			aura.apply(element_type, gauge, true)
			_show_damage_text(gauge * 50.0, GameData.ELEMENT_COLORS[element_type])
			print("[%s] 刷新 %s %.1fU" % [name, GameData.ELEMENT_NAMES[element_type], gauge * GameData.attach_decay])
			return

	# 新附着
	_show_damage_text(gauge * 50.0, GameData.ELEMENT_COLORS[element_type])
	_attach_aura(element_type, gauge)


func _elem_priority(elem: int) -> int:
	match elem:
		9: return 0
		5: return 1
		4: return 2
		2: return 3
		8: return 4
		6: return 5
		10: return 6
		3: return 7
		1: return 8
		_: return 9

func _swirl_priority(elem: int) -> int:
	match elem:
		8: return 0
		6: return 1
		9: return 2
		5: return 3
		4: return 4
		2: return 5
		_: return 9


func check_icd(skill_id: int) -> bool:
	if not _icd_trackers.has(skill_id):
		_icd_trackers[skill_id] = ICDTracker.standard()
	return _icd_trackers[skill_id].try_apply(get_process_delta_time())


func is_currently_frozen() -> bool:
	for a in auras:
		if a.is_active() and a.is_frozen:
			return true
	return false


func _get_priority_aura():
	var derived: ElementAura = null
	var normal: ElementAura = null
	for a in auras:
		if not a.is_active():
			continue
		if a.is_derived:
			if derived == null:
				derived = a
		elif normal == null:
			normal = a
		if derived and normal:
			break
	return derived if derived else normal


func _get_first_active_aura():
	for a in auras:
		if a.is_active():
			return a
	return null


func take_damage(amount: float) -> void:
	current_hp = max(0.0, current_hp - amount)
	HP_bar.value = current_hp
	if current_hp <= 0.0:
		queue_free()


func _attach_aura(element: int, gauge: float) -> void:
	if auras.size() >= GameData.max_auras:
		auras.pop_front()
	var aura = ElementAura.new()
	aura.apply(element, gauge)
	auras.append(aura)
	print("[%s] 附着 %s %.1fU" % [name, GameData.ELEMENT_NAMES[element], gauge])


func add_debuff(debuff_id: String, data: Dictionary) -> void:
	data["remaining"] = data.get("duration", 0.0)
	debuffs[debuff_id] = data
	print("[%s] 施加 debuff: %s (持续 %.1fs)" % [name, debuff_id, data["remaining"]])


func get_resistance(element: int) -> float:
	var res = base_elem_res
	if element == GameData.Element.PHYSICAL:
		res = base_phys_res
	for debuff in debuffs.values():
		if debuff.get("remaining", 0.0) <= 0.0:
			continue
		if debuff.get("type") == "phys_res_down":
			res -= debuff.get("value", 0.0)
		elif debuff.get("type") == "elem_res_down" and debuff.get("element", -1) == element:
			res -= debuff.get("value", 0.0)
	return res


func _update_element_icons() -> void:
	var active_map: Dictionary = {}
	for aura in auras:
		if aura.is_active():
			active_map[aura.element_type] = aura.remaining_gauge

	var derived_map = {8: 6, 9: 5, 10: 3}
	for d in derived_map:
		if active_map.has(d):
			var base = derived_map[d]
			if active_map.has(base):
				active_map[base] = max(active_map[base], active_map[d])
			else:
				active_map[base] = active_map[d]

	for i in range(_elem_icons.size()):
		if active_map.has(i):
			_elem_icons[i].visible = true
			_elem_labels[i].text = "%.1f" % active_map[i]
		else:
			_elem_icons[i].visible = false
			_elem_labels[i].text = ""


func _show_damage_text(dmg: float, color: Color) -> void:
	var world = get_tree().get_first_node_in_group("GameWorld")
	if world and world.has_method("spawn_floating_text"):
		world.spawn_floating_text(global_position + Vector2(0, -50), "%d" % int(dmg), color)
	take_damage(dmg)


func _play_reaction_effect(reaction: int) -> void:
	var text = ElementData.REACTION_NAMES.get(reaction, "???")
	print("[%s] * 触发反应: %s" % [name, text])
	var color = ElementData.REACTION_COLORS.get(reaction, Color.WHITE)
	var world = get_tree().get_first_node_in_group("GameWorld")
	if world and world.has_method("spawn_floating_text"):
		world.spawn_floating_text(global_position + Vector2(0, -40), text, color, 1)

	if effect_node:
		_spawn_reaction_fx(reaction, color)


func _spawn_reaction_fx(reaction: int, fx_color: Color = Color.WHITE) -> void:
	var scene = REACTION_FX.get(reaction)
	if not scene:
		scene = FX_EXPLOSION
	var fx = scene.instantiate()
	fx.modulate = fx_color
	effect_node.add_child(fx)
	for child in fx.get_children():
		if child is GPUParticles2D:
			child.emitting = true
			child.finished.connect(fx.queue_free)
			return
	fx.queue_free()
