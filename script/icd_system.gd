# ICD 系统 —— 元素附着冷却管理器
# 使用：每个角色/技能实例持有一个 ICDTracker
extends RefCounted
class_name ICDTracker

# 标准 ICD 规则：每 2.5 秒 或 每 3 次命中，重置附着窗口
const ICD_INTERVAL: float = 2.5
const ICD_HIT_COUNT: int = 3

var _timer: float = 0.0
var _hit_count: int = 0
var _can_apply: bool = true

# 允许自定义 ICD 参数（不同技能可能有不同规则）
var interval: float
var hit_limit: int

func _init(custom_interval: float = ICD_INTERVAL, custom_hit_limit: int = ICD_HIT_COUNT):
	interval = custom_interval
	hit_limit = custom_hit_limit


func try_apply(delta: float) -> bool:
	"""每帧调用，返回本次命中是否可以附着元素"""
	_timer += delta

	# 计时器到 → 重置窗口
	if _timer >= interval:
		_timer -= interval
		_hit_count = 0
		_can_apply = true

	# 检查是否可以附着
	if _can_apply:
		_hit_count += 1
		if _hit_count >= hit_limit:
			_can_apply = false
		return true

	return false


func reset():
	_timer = 0.0
	_hit_count = 0
	_can_apply = true


# 不同技能类型的 ICD 参考
static func standard() -> ICDTracker:
	return ICDTracker.new(2.5, 3)

static func fast_attack() -> ICDTracker:
	return ICDTracker.new(1.5, 4)  # 高频攻击，更快的刷新

static func heavy_attack() -> ICDTracker:
	return ICDTracker.new(3.0, 1)  # 重击，每次都可附着但间隔长

static func no_icd() -> ICDTracker:
	return ICDTracker.new(0.01, 9999)  # 无 CD，永远可附着
