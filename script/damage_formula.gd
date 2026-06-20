# 完整伤害公式模块 —— 防御乘区 + 抗性乘区
# 使用：在反应结算时调用 DamageCalculator.calculate()
extends RefCounted
class_name DamageCalculator


# ============================================================
# 防御乘区
# ============================================================
static func def_multiplier(attacker_level: int, target_level: int, def_reduce: float = 0.0) -> float:
	"""
	防御乘区公式（Genshin 标准）：
	DEF_mult = (Lv_attacker + 100) / [(Lv_attacker + 100) + (Lv_target + 100) * (1 - def_reduce)]
	"""
	var numerator = float(attacker_level + 100)
	var effective_def = float(target_level + 100) * (1.0 - def_reduce)
	return numerator / (numerator + effective_def)


# ============================================================
# 抗性乘区
# ============================================================
static func res_multiplier(resistance: float) -> float:
	"""
	抗性乘区（分段公式）：
	- RES < 0:            multiplier = 1 - RES/2
	- 0 <= RES < 0.75:    multiplier = 1 - RES
	- RES >= 0.75:        multiplier = 1 / (1 + 4*RES)
	"""
	if resistance < 0.0:
		return 1.0 - resistance / 2.0
	elif resistance < 0.75:
		return 1.0 - resistance
	else:
		return 1.0 / (1.0 + 4.0 * resistance)


# ============================================================
# 组合计算
# ============================================================
static func calculate(
	base_damage: float,
	attacker_level: int,
	target_level: int,
	target_resistance: float,
	damage_bonus: float = 0.0,
	crit_damage: float = 0.0,
	crit_rate: float = 0.05,
	def_reduce: float = 0.0
) -> Dictionary:
	"""
	完整伤害计算，返回分解结果字典。

	参数：
	- base_damage: 攻击力 × 技能倍率（含激化固定加成）
	- target_resistance: 敌人对应元素抗性（基础10%，超导减抗40%等）
	- def_reduce: 减防百分比（如雷神2命的60%）
	"""
	var def_mult = def_multiplier(attacker_level, target_level, def_reduce)
	var res_mult = res_multiplier(target_resistance)
	var bonus_mult = 1.0 + damage_bonus

	# 暴击期望
	var crit_mult = 1.0 + crit_rate * crit_damage

	var final_damage = base_damage * def_mult * res_mult * bonus_mult * crit_mult

	return {
		"base": base_damage,
		"def_multiplier": def_mult,
		"res_multiplier": res_mult,
		"bonus_multiplier": bonus_mult,
		"crit_multiplier": crit_mult,
		"final": final_damage,
	}


# ============================================================
# 超导减抗
# ============================================================

static func apply_superconduct(target) -> void:
	"""给目标施加超导减物抗 debuff"""
	if target.has_method("add_debuff"):
		target.add_debuff("superconduct", {
			"type": "phys_res_down",
			"value": GameData.sc_res_reduce,
			"duration": GameData.sc_duration
		})
