extends Node

## 元素类型枚举（ID 与 MenuButton 中的 popup/item_X/id 一致）
enum Element {
	WIND = 0,    ## 风
	ROCK = 1,    ## 岩
	ELECTRO = 2, ## 雷
	DENDRO = 3,  ## 草
	WATER = 4,   ## 水
	FIRE = 5,    ## 火
	ICE = 6,     ## 冰
	PHYSICAL = 7 ## 物理
}

## 元素名称（下标=元素 ID）
const ELEMENT_NAMES: PackedStringArray = [
	"风", "岩", "雷", "草", "水", "火", "冰", "物理",
		"冻", "燃", "激", "绽"
]

## 元素对应颜色（UI 显示用）
const ELEMENT_COLORS: Array[Color] = [
	Color(0.40, 0.80, 0.80),  ## 风 - 青绿
	Color(0.90, 0.60, 0.20),  ## 岩 - 橙
	Color(0.70, 0.30, 0.90),  ## 雷 - 紫
	Color(0.20, 0.80, 0.30),  ## 草 - 绿
	Color(0.20, 0.40, 0.90),  ## 水 - 蓝
	Color(0.90, 0.30, 0.10),  ## 火 - 红
	Color(0.60, 0.80, 1.00),  ## 冰 - 浅蓝
	Color(0.80, 0.80, 0.80),  ## 物理 - 灰白
		Color(0.60, 0.90, 1.00),  ## 冻 - 冰蓝
		Color(1.00, 0.20, 0.00),  ## 燃 - 亮红
		Color(0.50, 1.00, 0.30),  ## 激 - 黄绿
		Color(0.20, 0.80, 0.30),  ## 绽 - 草绿（与草共用图标）
]

## 操作模式枚举
enum OP_State {
	SELECT,   ## 选择/查看
	MOVE,     ## 移动
	SET,      ## 放置
	DELETE,   ## 删除
	RELEASE   ## 释放元素
}

## ===== 全局状态 =====

## 当前操作模式
var current_OP = OP_State.SELECT

## 时间缩放系数
var time_scale = 1.0

## 角色等级（影响防御乘区计算）
var player_level: int = 80

## ---- UI 选中的释放参数 ----
var selected_element: int = Element.WIND
var element_intensity: float = 100.0
var release_range: float = 100.0

## ---- 放置相关 ----
var selected_enemy_type: String = "普通木桩"

## ---- 元素精通（影响增幅/激化反应） ----
var elemental_mastery: float = 0.0

## ===== 可调参数（More 面板指令系统） =====

## -- 等级与抗性 --
var default_enemy_level: int = 80
var default_base_phys_res: float = 0.1
var default_base_elem_res: float = 0.1

## -- 附着与消耗 --
var attach_decay: float = 0.8        ## 磨损系数
var counter_mult: float = 2.0        ## 克制消耗倍率
var max_auras: int = 7               ## 最大附着槽位

## -- 衰减公式常数 (T=aX+b; 冻: sqrt(aX+b)-c) --
var decay_a: float = 10.0
var decay_b: float = 2.0
var decay_c: float = 1.0
var decay_accel: float = 3.0         ## 衰减加速系数（越接近耗尽越快）

## -- 剧变反应基础伤害 --
var transformative_base_dmg: float = 250.0

## -- 反应伤害系数 --
var coeff_overloaded: float = 4.0
var coeff_superconduct: float = 1.0
var coeff_electro_charged: float = 2.4
var coeff_shatter: float = 3.0
var coeff_swirl: float = 1.2
var coeff_burning: float = 4.0
var coeff_bloom: float = 4.0
var coeff_burgeon: float = 6.0
var coeff_hyperbloom: float = 6.0

## -- 增幅反应倍率 --
var amp_strong: float = 2.0          ## 强增幅（水→火, 冰→火）
var amp_weak: float = 1.5            ## 弱增幅（火→水, 火→冰）

## -- 精通公式常数 --
var amp_formula_k: float = 2.78      ## 增幅板长系数
var amp_formula_d: float = 1400.0    ## 增幅板长分母
var agg_base: float = 1664.0         ## 超激化基数
var agg_scale: float = 8320.0        ## 超激化板长
var cata_denom: float = 1200.0       ## 激化板长分母
var spread_base: float = 1809.0      ## 蔓激化基数
var spread_scale: float = 9045.0     ## 蔓激化板长

## -- CD 参数 --
var cd_electro: float = 1.0          ## 感电 CD (s)
var cd_burning: float = 0.25         ## 燃烧 CD (s)
var cd_window: float = 0.5           ## 剧变窗口 (s)
var cd_window_limit: int = 2         ## 窗口内次数上限
var cd_overload_limit: int = 1       ## 超载窗口内次数上限

## -- Debuff / 衍生元素 --
var sc_res_reduce: float = 0.4       ## 超导减物抗值
var sc_duration: float = 12.0        ## 超导持续时间 (s)
var burn_output_ratio: float = 0.5   ## 燃元素产出比例
var ec_coexist_ratio: float = 0.4    ## 感电共存消耗/附加比例


## ★ 根据反应类型获取伤害系数
func get_reaction_coeff(reaction: int) -> float:
	match reaction:
		ElementData.Reaction.OVERLOADED:      return coeff_overloaded
		ElementData.Reaction.SUPERCONDUCT:    return coeff_superconduct
		ElementData.Reaction.ELECTRO_CHARGED: return coeff_electro_charged
		ElementData.Reaction.SHATTER:         return coeff_shatter
		ElementData.Reaction.SWIRL:           return coeff_swirl
		ElementData.Reaction.BURNING:         return coeff_burning
		ElementData.Reaction.BLOOM:           return coeff_bloom
		ElementData.Reaction.BURGEON:         return coeff_burgeon
		ElementData.Reaction.HYPERBLOOM:      return coeff_hyperbloom
	return 2.0


## ★ 获取增幅反应倍率
func get_amp_mult(first: int, second: int) -> float:
	if (first == Element.WATER and second == Element.FIRE) or \
	   (first == Element.ICE and second == Element.FIRE):
		return amp_strong
	if (first == Element.FIRE and second == Element.WATER) or \
	   (first == Element.FIRE and second == Element.ICE):
		return amp_weak
	return 1.0


## ★ 获取反应 CD
func get_reaction_cd(reaction: int) -> float:
	match reaction:
		ElementData.Reaction.ELECTRO_CHARGED: return cd_electro
		ElementData.Reaction.BURNING:         return cd_burning
	return -1.0


## ★ 获取剧变窗口内次数上限
func get_window_limit(reaction: int) -> int:
	if reaction == ElementData.Reaction.OVERLOADED:
		return cd_overload_limit
	return cd_window_limit


## ★ 增幅反应精通加成
func calc_amp_bonus(em: float) -> float:
	if em <= 0.0: return 0.0
	return amp_formula_k * (em / (em + amp_formula_d))


## ★ 超激化精通加成
func calc_aggravate_bonus(em: float) -> float:
	if em <= 0.0: return agg_base
	return agg_base + agg_scale * (em / (em + cata_denom))


## ★ 蔓激化精通加成
func calc_spread_bonus(em: float) -> float:
	if em <= 0.0: return spread_base
	return spread_base + spread_scale * (em / (em + cata_denom))


## ★ 克制消耗倍率
func get_consume_ratio(aura_elem: int, trigger_elem: int) -> float:
	return counter_mult if ElementData.is_countered(aura_elem, trigger_elem) else 1.0


## ---- TopPanel 共享数据（由 game_world 写入，top_panel 读取） ----
var has_selected_entity: bool = false
var selected_entity_info: Dictionary = {}
var selected_enemy: BaseEnemy = null
var enemy_count_on_field: int = 0
var camera_world_pos: Vector2 = Vector2.ZERO
