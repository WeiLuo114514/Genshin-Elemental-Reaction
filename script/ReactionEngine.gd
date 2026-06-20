class_name ReactionEngine
extends RefCounted

## ============================================================
## ReactionEngine — 元素反应计算核心（v3：DEF/RES/精通完整管道）
## ============================================================

## CD 追踪：{target_instance_id: {reaction_type: last_trigger_time}}
## 注意：CD_WINDOW 已迁移至 GameData.cd_window
static var _cd_tracker: Dictionary = {}


## 执行一次元素反应
static func execute_reaction(
	target: BaseEnemy,
	first_aura: ElementAura,
	second_element: int,
	second_gauge: float,
	reaction: int
) -> void:
	# CD 检查
	if _is_on_cd(target, reaction):
		return

	var name_text = ElementData.REACTION_NAMES.get(reaction, "???")
	var raw_dmg: float = 0.0
	var dmg_element: int = -1  # 伤害元素类型，-1=无伤害

	match reaction:
		ElementData.Reaction.VAPORIZE, ElementData.Reaction.MELT:
			raw_dmg = _exec_amplifying(target, first_aura, second_element, second_gauge, reaction)
			dmg_element = second_element
		ElementData.Reaction.OVERLOADED:
			raw_dmg = _exec_transformative(target, first_aura, reaction)
			dmg_element = ElementData.Elem.FIRE
		ElementData.Reaction.SUPERCONDUCT:
			raw_dmg = _exec_transformative(target, first_aura, reaction)
			dmg_element = ElementData.Elem.ICE
			# 超导减物抗 debuff
			DamageCalculator.apply_superconduct(target)
		ElementData.Reaction.SWIRL:
			raw_dmg = _exec_swirl(target, first_aura, second_element)
			# 扩散伤害类型 = 被扩散的元素
			dmg_element = first_aura.element_type if first_aura.element_type != ElementData.Elem.WIND else second_element
		ElementData.Reaction.ELECTRO_CHARGED:
			raw_dmg = _exec_electro_charged(target, first_aura, second_element, second_gauge, reaction)
			dmg_element = ElementData.Elem.ELECTRO
		ElementData.Reaction.FROZEN:
			_exec_frozen(target, first_aura, second_gauge)
		ElementData.Reaction.CRYSTALLIZE:
			_exec_crystallize(target, first_aura, second_element)
		ElementData.Reaction.BLOOM:
			raw_dmg = _exec_bloom(target, first_aura)
			dmg_element = ElementData.Elem.DENDRO
		ElementData.Reaction.BURNING:
			raw_dmg = _exec_burning(target, first_aura)
			dmg_element = ElementData.Elem.FIRE
		ElementData.Reaction.QUICKEN:
			_exec_quicken(target, first_aura, second_gauge)
		ElementData.Reaction.AGGRAVATE:
			raw_dmg = _exec_aggravate(target, first_aura)
			dmg_element = ElementData.Elem.ELECTRO
		ElementData.Reaction.SPREAD:
			raw_dmg = _exec_spread(target, first_aura)
			dmg_element = ElementData.Elem.DENDRO
		ElementData.Reaction.SHATTER:
			raw_dmg = _exec_shatter(target, first_aura)
			dmg_element = GameData.Element.PHYSICAL
		_:
			return

	# ★ 防御乘区 + 抗性乘区
	var final_dmg: float = 0.0
	if raw_dmg > 0.0 and dmg_element >= 0:
		final_dmg = _apply_def_res(raw_dmg, target, dmg_element)

	# 记录 CD
	_record_cd(target, reaction)
	print("[反应] %s → %s (raw=%.1f final=%.1f)" % [target.name, name_text, raw_dmg, final_dmg])
	# 写入日志（含伤害）
	var log_color = ElementData.REACTION_COLORS.get(reaction, Color.WHITE)
	var elem1 = GameData.ELEMENT_NAMES[first_aura.element_type]
	var elem2 = GameData.ELEMENT_NAMES[second_element]
	if final_dmg > 0.0:
		_log_line("%s: %s + %s 造成 %d 伤害" % [name_text, elem1, elem2, int(final_dmg)], log_color)
		target.take_damage(final_dmg)
	else:
		_log_line("%s: %s + %s" % [name_text, elem1, elem2], log_color)


## ★ 防御乘区 + 抗性乘区（DamageCalculator 管道）
static func _apply_def_res(base_dmg: float, target: BaseEnemy, damage_element: int) -> float:
	var def_mult = DamageCalculator.def_multiplier(GameData.player_level, target.enemy_level)
	var res = target.get_resistance(damage_element)
	var res_mult = DamageCalculator.res_multiplier(res)
	var dmg = base_dmg * def_mult * res_mult
	print("  DEF×%.3f  RES(elem=%d)=%.0f%% → ×%.3f  最终=%.1f" % [def_mult, damage_element, res * 100, res_mult, dmg])
	return dmg


## ===================== 增幅反应 =====================
static func _exec_amplifying(target: BaseEnemy, first: ElementAura, second: int, second_gauge: float, _reaction: int) -> float:
	var key = ElementData._key(first.element_type, second)
	var mult = GameData.get_amp_mult(first.element_type, second)
	var em = GameData.elemental_mastery
	var em_bonus = GameData.calc_amp_bonus(em)
	var dmg = second_gauge * (mult + em_bonus) * 100.0

	# 克制双倍消耗
	var ratio = ElementData.get_consume_ratio(first.element_type, second)
	first.consume(first.get_effective_gauge() * ratio)
	print("  增幅反应 倍率×%.1f  精通加成×%.2f  基础伤害=%.1f" % [mult, em_bonus, dmg])
	_spawn_text(target, "%d" % int(dmg), Color(1.0, 0.3, 0.3))
	return dmg


## ===================== 剧变反应 =====================
static func _exec_transformative(target: BaseEnemy, first: ElementAura, reaction: int) -> float:
	var coeff = GameData.get_reaction_coeff(reaction)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	var em = GameData.elemental_mastery
	var em_bonus = 2.78 * (em / (em + 1400.0))
	var base_dmg = GameData.transformative_base_dmg * coeff * lv_mult * (1.0 + em_bonus)
	first.consume(first.get_effective_gauge())
	print("  剧变反应 系数=%.1f EM加成=%.2f  基础伤害=%.1f" % [coeff, em_bonus, base_dmg])
	_spawn_text(target, "%d" % int(base_dmg), Color(1.0, 0.3, 0.3))
	return base_dmg


## ===================== 扩散 =====================
static func _exec_swirl(target: BaseEnemy, first: ElementAura, second_element: int) -> float:
	var spread_elem = first.element_type if first.element_type != ElementData.Elem.WIND else second_element
	var coeff = GameData.get_reaction_coeff(ElementData.Reaction.SWIRL)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	var base_dmg = GameData.transformative_base_dmg * coeff * lv_mult

	# 风被一切克 → 先手元素（非风）双倍消耗风
	var ratio = ElementData.get_consume_ratio(first.element_type, second_element)
	var consumed = first.get_effective_gauge() * ratio
	first.consume(consumed)
	print("  扩散：散布 %s, 伤害=%.1f, 扩散量=%.1fU" % [GameData.ELEMENT_NAMES[spread_elem], base_dmg, consumed])
	_spawn_text(target, "%d" % int(base_dmg), Color(0.4, 0.8, 0.8))
	_spawn_swirl_aoe(target, spread_elem, consumed, target.get_instance_id())
	return base_dmg


## ===================== 绽放 =====================
static func _exec_bloom(target: BaseEnemy, first: ElementAura) -> float:
	var coeff = GameData.get_reaction_coeff(ElementData.Reaction.BLOOM)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	var ratio = ElementData.get_consume_ratio(first.element_type, ElementData.Elem.WATER)
	first.consume(first.get_effective_gauge() * ratio)
	var base_dmg = GameData.transformative_base_dmg * coeff * lv_mult
	print("  绽放：生成草原核, 伤害=%.1f" % base_dmg)
	_spawn_text(target, "%d" % int(base_dmg), Color(0.2, 0.8, 0.3))
	_spawn_bloom_seed(target)
	return base_dmg


## ===================== 燃烧 =====================
static func _exec_burning(target: BaseEnemy, first: ElementAura) -> float:
	var coeff = GameData.get_reaction_coeff(ElementData.Reaction.BURNING)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	var base_dmg = GameData.transformative_base_dmg * coeff * lv_mult
	var pre_gauge = first.get_effective_gauge()
	first.consume(pre_gauge)
	# 生成燃元素附着（用消耗前的量 × 0.5）
	var burning_aura = ElementAura.new()
	burning_aura.apply_burning(pre_gauge * GameData.burn_output_ratio)
	target.auras.append(burning_aura)
	print("  燃烧：持续伤害=%.1f, 附加燃元素 %.1fU" % [base_dmg, pre_gauge * 0.5])
	_spawn_text(target, "%d" % int(base_dmg), Color(1.0, 0.2, 0.0))
	return base_dmg


## ===================== 感电 =====================
static func _exec_electro_charged(target: BaseEnemy, first: ElementAura, second: int, second_gauge: float, reaction: int) -> float:
	var coeff = GameData.get_reaction_coeff(reaction)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	first.consume(first.get_effective_gauge() * 0.4)
	var aura = ElementAura.new()
	aura.apply(second, second_gauge * GameData.ec_coexist_ratio)
	target.auras.append(aura)
	var base_dmg = GameData.transformative_base_dmg * coeff * lv_mult
	print("  感电：水雷共存 0.4×, 伤害=%.1f" % base_dmg)
	_spawn_text(target, "%d" % int(base_dmg), Color(0.6, 0.3, 1.0))
	return base_dmg


## ===================== 冻结 =====================
static func _exec_frozen(target: BaseEnemy, first: ElementAura, second_gauge: float) -> void:
	var frozen_eff = first.get_effective_gauge()
	first.consume(frozen_eff)
	# 0.8水 + 0.8冰 = 1.6冻
	var frozen_gauge = (frozen_eff + second_gauge) * GameData.attach_decay
	var frozen_aura = ElementAura.new()
	frozen_aura.apply_frozen_elem(frozen_gauge)
	target.auras.append(frozen_aura)
	print("  冻结：目标无法行动，生成冻元素 %.1fU" % frozen_gauge)


## ===================== 碎冰 =====================
static func _exec_shatter(target: BaseEnemy, first: ElementAura) -> float:
	var coeff = GameData.get_reaction_coeff(ElementData.Reaction.SHATTER)
	var lv_mult = 1.0 + GameData.element_intensity / 100.0 * 2.0
	var base_dmg = GameData.transformative_base_dmg * coeff * lv_mult
	first.consume(first.get_effective_gauge())
	print("  碎冰：物理伤害=%.1f" % base_dmg)
	_spawn_text(target, "%d" % int(base_dmg), Color(0.8, 0.8, 0.8))
	return base_dmg


## ===================== 结晶 =====================
static func _exec_crystallize(target: BaseEnemy, first: ElementAura, second: int) -> void:
	var elem = first.element_type if first.element_type != ElementData.Elem.ROCK else second
	first.consume(first.get_effective_gauge())
	print("  结晶：掉落 %s 元素晶片" % GameData.ELEMENT_NAMES[elem])
	_spawn_crystal(target, elem)


## ===================== 原激化 =====================
static func _exec_quicken(target: BaseEnemy, _first: ElementAura, second_gauge: float) -> void:
	# 0.8草 + 0.8雷 = 0.8激
	var quicken_gauge = second_gauge * GameData.attach_decay
	var quicken_aura = ElementAura.new()
	quicken_aura.apply_quicken_elem(quicken_gauge)
	target.auras.append(quicken_aura)
	print("  原激化：附加激元素 %.1fU，持续 8s" % quicken_gauge)


## ===================== 超激化 =====================
static func _exec_aggravate(target: BaseEnemy, _first: ElementAura) -> float:
	var em = GameData.elemental_mastery
	var bonus = GameData.calc_aggravate_bonus(em)
	print("  超激化：附加伤害 %.1f" % bonus)
	_spawn_text(target, "%d" % int(bonus), Color(0.7, 0.4, 1.0))
	return bonus


## ===================== 蔓激化 =====================
static func _exec_spread(target: BaseEnemy, _first: ElementAura) -> float:
	var em = GameData.elemental_mastery
	var bonus = GameData.calc_spread_bonus(em)
	print("  蔓激化：附加伤害 %.1f" % bonus)
	_spawn_text(target, "%d" % int(bonus), Color(0.3, 1.0, 0.1))
	return bonus


## ===================== CD 系统 =====================
static func _is_on_cd(target: BaseEnemy, reaction: int) -> bool:
	var tid = target.get_instance_id()
	if not _cd_tracker.has(tid):
		_cd_tracker[tid] = {}

	# 感电/燃烧：绝对 CD
	var fixed_cd = GameData.get_reaction_cd(reaction)
	if fixed_cd > 0.0:
		var last = _cd_tracker[tid].get(reaction, -999.0)
		if Time.get_ticks_msec() / 1000.0 - last < fixed_cd:
			return true

	# 剧变反应通用：GameData.cd_window 内次数限制
	var default_limit = GameData.get_window_limit(reaction)
	if reaction in [ElementData.Reaction.OVERLOADED, ElementData.Reaction.SUPERCONDUCT, ElementData.Reaction.ELECTRO_CHARGED, ElementData.Reaction.SHATTER, ElementData.Reaction.SWIRL, ElementData.Reaction.BURNING, ElementData.Reaction.BLOOM, ElementData.Reaction.BURGEON, ElementData.Reaction.HYPERBLOOM]:
		var key = "%d_window" % reaction
		var window_data: Array = _cd_tracker[tid].get(key, [])
		var now = Time.get_ticks_msec() / 1000.0
		# 清理窗口外的旧记录
		window_data = window_data.filter(func(t): return now - t < GameData.cd_window)
		if window_data.size() >= default_limit:
			_cd_tracker[tid][key] = window_data  # don't add, already at limit
			return true
		window_data.append(now)
		_cd_tracker[tid][key] = window_data

	return false


static func _record_cd(target: BaseEnemy, reaction: int) -> void:
	var tid = target.get_instance_id()
	if not _cd_tracker.has(tid):
		_cd_tracker[tid] = {}
	_cd_tracker[tid][reaction] = Time.get_ticks_msec() / 1000.0


## ===================== 世界交互 =====================
static func _get_world():
	return Engine.get_main_loop().current_scene


static func _log_line(text: String, color: Color) -> void:
	var ui = Engine.get_main_loop().current_scene.get_tree().get_first_node_in_group("UILog")
	if ui and ui.has_method("log_line"):
		ui.log_line(text, color)


static func _spawn_text(target: BaseEnemy, text: String, color: Color) -> void:
	var world = _get_world()
	if world and world.has_method("spawn_floating_text"):
		world.spawn_floating_text(target.global_position + Vector2(0, -50), text, color)


static func _spawn_swirl_aoe(target: BaseEnemy, element: int, gauge: float, exclude_id: int = 0) -> void:
	var world = _get_world()
	if world and world.has_method("spawn_swirl_aoe"):
		world.spawn_swirl_aoe(target.global_position, element, gauge, exclude_id)


static func _spawn_bloom_seed(target: BaseEnemy) -> void:
	var world = _get_world()
	if world and world.has_method("spawn_bloom_seed"):
		world.spawn_bloom_seed(target.global_position + Vector2(randf_range(-20, 20), randf_range(-20, 20)))


static func _spawn_crystal(target: BaseEnemy, element: int) -> void:
	var world = _get_world()
	if world and world.has_method("spawn_crystal"):
		world.spawn_crystal(target.global_position + Vector2(randf_range(-30, 30), 30), element)
