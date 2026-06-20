class_name ElementAura
extends Resource

## ============================================================
## ElementAura — 附着在敌人身上的单个元素状态
## 磨损系数 0.8：附着量 = 原始量 × 0.8
## 衰减公式按元素类型分化（火水雷冰激/冻/其他）
## ============================================================

	## 注意：磨损系数、衰减常数已迁移至 GameData 统一管理

## 元素类型
@export var element_type: int = 0

## 是否为衍生元素
@export var is_derived: bool = false
@export var derived_from: int = 0

## 当前剩余元素量（Gauge Units）
@export var remaining_gauge: float = 0.0

## 初始元素量
@export var initial_gauge: float = 0.0

## 每秒衰减量
var decay_rate: float = 0.0

## 状态标记
var is_frozen: bool = false
var is_quickened: bool = false
var quicken_remaining: float = 0.0
var is_burning: bool = false
var is_permanent: bool = false


## 永久附着（史莱姆等自带元素），不衰减、不消耗
func apply_permanent(element: int) -> void:
	element_type = element
	remaining_gauge = 999.0
	initial_gauge = 999.0
	decay_rate = 0.0
	is_permanent = true


## 设置元素附着（带磨损 0.8，刷新不叠加）
func apply(element: int, gauge: float, refresh_only: bool = false) -> void:
	var worn_gauge = gauge * GameData.attach_decay
	if refresh_only:
		if worn_gauge > remaining_gauge:
			remaining_gauge = worn_gauge
			initial_gauge = worn_gauge
			decay_rate = _calc_decay_rate(worn_gauge)
		return
	element_type = element
	remaining_gauge = worn_gauge
	initial_gauge = worn_gauge
	decay_rate = _calc_decay_rate(worn_gauge)
	is_frozen = false
	is_burning = false


## 设置燃元素（从燃烧反应产出）
func apply_burning(gauge: float) -> void:
	element_type = ElementData.Elem.BURNING_ELEM
	remaining_gauge = gauge
	initial_gauge = gauge
	decay_rate = _calc_decay_rate(gauge)
	is_burning = true
	is_derived = true
	derived_from = ElementData.Reaction.BURNING


## 设置冻元素（从冻结反应产出）
func apply_frozen_elem(gauge: float) -> void:
	element_type = ElementData.Elem.FROZEN_ELEM
	remaining_gauge = gauge
	initial_gauge = gauge
	decay_rate = _calc_decay_frozen(gauge)
	is_frozen = true
	is_derived = true
	derived_from = ElementData.Reaction.FROZEN


## 设置激元素（从原激化产出）
func apply_quicken_elem(gauge: float) -> void:
	element_type = ElementData.Elem.QUICKEN_ELEM
	remaining_gauge = gauge
	initial_gauge = gauge
	decay_rate = _calc_decay_rate(gauge)
	is_quickened = true
	is_derived = true
	derived_from = ElementData.Reaction.QUICKEN


## 每帧更新 — 元素量随时间衰减，越接近耗尽消耗越快
func update(delta: float) -> void:
	var decay_mult = 1.0
	if is_permanent:
		return  # 永久附着不衰减
	elif initial_gauge > 0.0:
		var elapsed_ratio = 1.0 - (remaining_gauge / initial_gauge)
		decay_mult = 1.0 + elapsed_ratio * GameData.decay_accel
	remaining_gauge = max(0.0, remaining_gauge - decay_rate * delta * decay_mult)
	if is_quickened and not is_derived:
		quicken_remaining = max(0.0, quicken_remaining - delta)
		if quicken_remaining <= 0.0:
			is_quickened = false


func is_active() -> bool:
	return remaining_gauge > 0.0


## 反应消耗时使用的有效元素量（永久附着封顶 2.0U）
func get_effective_gauge() -> float:
	if is_permanent:
		return min(remaining_gauge, 2.0)
	return remaining_gauge


func consume(amount: float) -> void:
	if is_permanent:
		return  # 永久附着不被消耗
	remaining_gauge = max(0.0, remaining_gauge - amount)


func get_ratio() -> float:
	if initial_gauge <= 0.0:
		return 0.0
	return remaining_gauge / initial_gauge


## ---- 衰减公式（按元素类型分化） ----
func _calc_decay_rate(gauge: float) -> float:
	var duration = GameData.decay_a * gauge + GameData.decay_b
	return gauge / max(duration, 0.01)


func _calc_decay_frozen(gauge: float) -> float:
	var duration = sqrt(GameData.decay_a * gauge + GameData.decay_b) - GameData.decay_c
	return gauge / max(duration, 0.01)
