class_name ElementData
extends RefCounted

## ============================================================
## ElementData — 元素类型枚举 + 反应矩阵 + 克制关系 + 反应系数
## ============================================================

# ---- 元素类型（含派生元素） ----
enum Elem {
	WIND = 0,       ## 风
	ROCK = 1,       ## 岩
	ELECTRO = 2,    ## 雷
	DENDRO = 3,     ## 草
	WATER = 4,      ## 水
	FIRE = 5,       ## 火
	ICE = 6,        ## 冰
	PHYSICAL = 7,   ## 物理（钝击，触发碎冰）
	FROZEN_ELEM = 8,## 冻元素（水+冰产生）
	BURNING_ELEM= 9,## 燃元素（草+火产生）
	QUICKEN_ELEM= 10,## 激元素（草+雷产生）
	BLOOM_ELEM = 11,## 绽元素（草原核携带）
}

# ---- 反应类型 ----
enum Reaction {
	NONE = 0,
	VAPORIZE,        ## 蒸发（水×火）
	MELT,            ## 融化（冰×火）
	OVERLOADED,       ## 超载（火×雷）
	SUPERCONDUCT,    ## 超导（冰×雷）
	ELECTRO_CHARGED, ## 感电（水×雷）
	FROZEN,          ## 冻结（水×冰）
	SHATTER,         ## 碎冰（冻+物理/钝击）
	SWIRL,           ## 扩散（风×火水雷冰）
	CRYSTALLIZE,     ## 结晶（岩×火水雷冰）
	BURNING,         ## 燃烧（草×火）
	BLOOM,           ## 绽放（草×水）
	BURGEON,         ## 烈绽放（草原核×火）
	HYPERBLOOM,      ## 超绽放（草原核×雷）
	QUICKEN,         ## 原激化（草×雷）
	AGGRAVATE,       ## 超激化（激+雷）
	SPREAD,          ## 蔓激化（激+草）
}

# ---- 反应中文名 ----
static var REACTION_NAMES: Dictionary = {
	Reaction.VAPORIZE:        "蒸发",
	Reaction.MELT:            "融化",
	Reaction.OVERLOADED:      "超载",
	Reaction.SUPERCONDUCT:    "超导",
	Reaction.ELECTRO_CHARGED: "感电",
	Reaction.FROZEN:          "冻结",
	Reaction.SHATTER:         "碎冰",
	Reaction.SWIRL:           "扩散",
	Reaction.CRYSTALLIZE:     "结晶",
	Reaction.BURNING:         "燃烧",
	Reaction.BLOOM:           "绽放",
	Reaction.BURGEON:         "烈绽放",
	Reaction.HYPERBLOOM:      "超绽放",
	Reaction.QUICKEN:         "原激化",
	Reaction.AGGRAVATE:       "超激化",
	Reaction.SPREAD:          "蔓激化",
}

# ---- 反应对应颜色（飘字用） ----
static var REACTION_COLORS: Dictionary = {
	Reaction.VAPORIZE:        Color(1.0, 0.5, 0.2),
	Reaction.MELT:            Color(1.0, 0.3, 0.1),
	Reaction.OVERLOADED:      Color(1.0, 0.2, 0.0),
	Reaction.SUPERCONDUCT:    Color(0.5, 0.7, 1.0),
	Reaction.ELECTRO_CHARGED: Color(0.7, 0.3, 1.0),
	Reaction.FROZEN:          Color(0.6, 0.9, 1.0),
	Reaction.SHATTER:         Color(0.8, 0.8, 0.8),
	Reaction.SWIRL:           Color(0.4, 0.8, 0.8),
	Reaction.CRYSTALLIZE:     Color(0.9, 0.6, 0.2),
	Reaction.BURNING:         Color(1.0, 0.1, 0.0),
	Reaction.BLOOM:           Color(0.2, 0.8, 0.3),
	Reaction.BURGEON:         Color(1.0, 0.4, 0.0),
	Reaction.HYPERBLOOM:      Color(0.3, 0.9, 0.4),
	Reaction.QUICKEN:         Color(0.5, 1.0, 0.3),
	Reaction.AGGRAVATE:       Color(0.7, 0.4, 1.0),
	Reaction.SPREAD:          Color(0.3, 1.0, 0.1),
}

## ---- 克制关系：key=攻击元素, value=被克制元素 ----
## 水克火、火克冰、草克水、风岩被一切克
static var COUNTER_MAP: Dictionary = {
	Elem.WATER: [Elem.FIRE],
	Elem.FIRE:  [Elem.ICE],
	Elem.DENDRO:[Elem.WATER],
	Elem.WIND:  [],                           # 风不克制任何人，被一切克
	Elem.ROCK:  [],                           # 岩不克制任何人，被一切克
	Elem.ELECTRO:[],                          # 雷无克制关系
	Elem.ICE:   [],                           # 冰无克制关系
}
## 被一切克制的元素列表
static var COUNTERED_BY_ALL: Array[int] = [Elem.WIND, Elem.ROCK]

## 注意：剧变系数、增幅倍率、CD、精通公式常数等已迁移至 GameData 统一管理。
## ElementData 只保留结构性数据（矩阵、枚举、名称、颜色、克制关系）。

# ---- 反应矩阵 [先手][后手] → Reaction ----
static var MATRIX: Dictionary = {}

## 注意：CD 配置已迁移至 GameData（cd_electro, cd_burning, cd_window 等）

static func _static_init() -> void:
	_build_matrix()

static func _build_matrix() -> void:
	# 水×火
	MATRIX[_key(Elem.WATER, Elem.FIRE)] = Reaction.VAPORIZE
	MATRIX[_key(Elem.FIRE, Elem.WATER)] = Reaction.VAPORIZE
	# 冰×火
	MATRIX[_key(Elem.ICE, Elem.FIRE)]   = Reaction.MELT
	MATRIX[_key(Elem.FIRE, Elem.ICE)]   = Reaction.MELT
	# 火×雷
	MATRIX[_key(Elem.FIRE, Elem.ELECTRO)]    = Reaction.OVERLOADED
	MATRIX[_key(Elem.ELECTRO, Elem.FIRE)]    = Reaction.OVERLOADED
	# 冰×雷
	MATRIX[_key(Elem.ICE, Elem.ELECTRO)]     = Reaction.SUPERCONDUCT
	MATRIX[_key(Elem.ELECTRO, Elem.ICE)]     = Reaction.SUPERCONDUCT
	# 水×雷
	MATRIX[_key(Elem.WATER, Elem.ELECTRO)]   = Reaction.ELECTRO_CHARGED
	MATRIX[_key(Elem.ELECTRO, Elem.WATER)]   = Reaction.ELECTRO_CHARGED
	# 水×冰
	MATRIX[_key(Elem.WATER, Elem.ICE)]       = Reaction.FROZEN
	MATRIX[_key(Elem.ICE, Elem.WATER)]       = Reaction.FROZEN
	# 草×火
	MATRIX[_key(Elem.DENDRO, Elem.FIRE)]     = Reaction.BURNING
	MATRIX[_key(Elem.FIRE, Elem.DENDRO)]     = Reaction.BURNING
	# 草×水
	MATRIX[_key(Elem.DENDRO, Elem.WATER)]    = Reaction.BLOOM
	MATRIX[_key(Elem.WATER, Elem.DENDRO)]    = Reaction.BLOOM
	# 草×雷
	MATRIX[_key(Elem.DENDRO, Elem.ELECTRO)]  = Reaction.QUICKEN
	MATRIX[_key(Elem.ELECTRO, Elem.DENDRO)]  = Reaction.QUICKEN
	# 风×火水雷冰（双向）
	for e in [Elem.FIRE, Elem.WATER, Elem.ELECTRO, Elem.ICE]:
		MATRIX[_key(Elem.WIND, e)] = Reaction.SWIRL
		MATRIX[_key(e, Elem.WIND)] = Reaction.SWIRL
	# 岩×火水雷冰（双向）
	for e in [Elem.FIRE, Elem.WATER, Elem.ELECTRO, Elem.ICE]:
		MATRIX[_key(Elem.ROCK, e)] = Reaction.CRYSTALLIZE
		MATRIX[_key(e, Elem.ROCK)] = Reaction.CRYSTALLIZE
	# 冻元素×火/雷/风/岩（与冰类似）
	for e in [Elem.FIRE, Elem.ELECTRO, Elem.WIND, Elem.ROCK]:
		MATRIX[_key(Elem.FROZEN_ELEM, e)] = MATRIX[_key(Elem.ICE, e)]
		MATRIX[_key(e, Elem.FROZEN_ELEM)] = MATRIX[_key(e, Elem.ICE)]
	# 物理×冻元素 = 碎冰
	MATRIX[_key(Elem.PHYSICAL, Elem.FROZEN_ELEM)] = Reaction.SHATTER
	MATRIX[_key(Elem.FROZEN_ELEM, Elem.PHYSICAL)] = Reaction.SHATTER
	# 燃元素×水/雷/冰/风（优先于火反应）
	for e in [Elem.WATER, Elem.ELECTRO, Elem.ICE, Elem.WIND]:
		MATRIX[_key(Elem.BURNING_ELEM, e)] = MATRIX[_key(Elem.FIRE, e)]
		MATRIX[_key(e, Elem.BURNING_ELEM)] = MATRIX[_key(e, Elem.FIRE)]
	# 激元素×雷=超激化，×草=蔓激化，×水=绽放，×火=燃烧
	MATRIX[_key(Elem.QUICKEN_ELEM, Elem.ELECTRO)] = Reaction.AGGRAVATE
	MATRIX[_key(Elem.ELECTRO, Elem.QUICKEN_ELEM)] = Reaction.AGGRAVATE
	MATRIX[_key(Elem.QUICKEN_ELEM, Elem.DENDRO)]  = Reaction.SPREAD
	MATRIX[_key(Elem.DENDRO, Elem.QUICKEN_ELEM)]  = Reaction.SPREAD
	MATRIX[_key(Elem.QUICKEN_ELEM, Elem.WATER)]   = Reaction.BLOOM
	MATRIX[_key(Elem.WATER, Elem.QUICKEN_ELEM)]   = Reaction.BLOOM
	MATRIX[_key(Elem.QUICKEN_ELEM, Elem.FIRE)]    = Reaction.BURNING
	MATRIX[_key(Elem.FIRE, Elem.QUICKEN_ELEM)]    = Reaction.BURNING
	# 绽元素 × 火/雷（草原核的烈绽放/超绽放）
	MATRIX[_key(Elem.BLOOM_ELEM, Elem.FIRE)]      = Reaction.BURGEON
	MATRIX[_key(Elem.FIRE, Elem.BLOOM_ELEM)]      = Reaction.BURGEON
	MATRIX[_key(Elem.BLOOM_ELEM, Elem.ELECTRO)]   = Reaction.HYPERBLOOM
	MATRIX[_key(Elem.ELECTRO, Elem.BLOOM_ELEM)]   = Reaction.HYPERBLOOM


## 查询两种元素会发生什么反应
static func get_reaction(first: int, second: int) -> int:
	return MATRIX.get(_key(first, second), Reaction.NONE)


## 判断攻击元素是否克制先手元素 → 先手双倍消耗
static func is_countered(aura_elem: int, trigger_elem: int) -> bool:
	if aura_elem in COUNTERED_BY_ALL:
		return true
	var countered = COUNTER_MAP.get(trigger_elem, [])
	return aura_elem in countered


## 获取消耗倍率：被克制方 ×2
static func get_consume_ratio(aura_elem: int, trigger_elem: int) -> float:
	return GameData.get_consume_ratio(aura_elem, trigger_elem)


## 增幅反应精通加成公式
static func calc_amp_bonus(em: float) -> float:
	return GameData.calc_amp_bonus(em)


## 超激化精通加成
static func calc_aggravate_bonus(em: float) -> float:
	return GameData.calc_aggravate_bonus(em)


## 蔓激化精通加成
static func calc_spread_bonus(em: float) -> float:
	return GameData.calc_spread_bonus(em)


static func is_amplifying(reaction: int) -> bool:
	return reaction == Reaction.VAPORIZE or reaction == Reaction.MELT


static func _key(a: int, b: int) -> String:
	return "%d_%d" % [a, b]
