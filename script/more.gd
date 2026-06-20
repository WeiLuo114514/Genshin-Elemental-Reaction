extends Panel

## ============================================================
## More 面板 — 指令驱动参数调校系统
## 左侧 MoreInfo: 中文参数名(英文指令) + 公式
## 右侧 cmd: 指令反馈日志
## 底部 LineEdit: 英文指令 值 → 回车修改
## ============================================================

@onready var more_info: RichTextLabel = $VBoxContainer/HBoxContainer/MoreInfo
@onready var cmd: RichTextLabel = $VBoxContainer/HBoxContainer/cmd
@onready var line_edit: LineEdit = $VBoxContainer/LineEdit

var _commands: Dictionary = {}
var _feedback_lines: int = 0
const MAX_FEEDBACK: int = 20


func _ready() -> void:
	_build_commands()
	cmd.clear()
	_feedback("输入 [英文指令 数值] 回车修改参数，如: player_level 90", Color(0.5, 0.5, 0.5))
	_feedback("只输指令名不加数值可查看当前值", Color(0.5, 0.5, 0.5))
	_refresh_info()


func _build_commands() -> void:
	# === 等级与抗性 ===
	_add("player_level",       "player_level",          "int",   "角色等级")
	_add("enemy_level",        "default_enemy_level",   "int",   "敌人默认等级")
	_add("base_phys_res",      "default_base_phys_res", "float", "基础物理抗性")
	_add("base_elem_res",      "default_base_elem_res", "float", "基础元素抗性")
	# === 附着与消耗 ===
	_add("attach_decay",       "attach_decay",          "float", "磨损系数")
	_add("counter_mult",       "counter_mult",          "float", "克制消耗倍率")
	_add("max_auras",          "max_auras",             "int",   "最大附着槽位")
	# === 衰减公式 ===
	_add("decay_a",            "decay_a",               "float", "衰减常数A")
	_add("decay_b",            "decay_b",               "float", "衰减常数B")
	_add("decay_c",            "decay_c",               "float", "衰减常数C(冻元素)")
	_add("decay_accel",        "decay_accel",           "float", "衰减加速系数")
	# === 反应伤害 ===
	_add("base_dmg",           "transformative_base_dmg", "float", "剧变基础伤害")
	_add("coeff_overloaded",   "coeff_overloaded",      "float", "超载系数")
	_add("coeff_superconduct", "coeff_superconduct",    "float", "超导系数")
	_add("coeff_electro",      "coeff_electro_charged", "float", "感电系数")
	_add("coeff_shatter",      "coeff_shatter",         "float", "碎冰系数")
	_add("coeff_swirl",        "coeff_swirl",           "float", "扩散系数")
	_add("coeff_burning",      "coeff_burning",         "float", "燃烧系数")
	_add("coeff_bloom",        "coeff_bloom",           "float", "绽放系数")
	_add("coeff_burgeon",      "coeff_burgeon",         "float", "烈绽放系数")
	_add("coeff_hyperbloom",   "coeff_hyperbloom",      "float", "超绽放系数")
	_add("amp_strong",         "amp_strong",            "float", "增幅强倍率")
	_add("amp_weak",           "amp_weak",              "float", "增幅弱倍率")
	# === 精通公式 ===
	_add("amp_k",              "amp_formula_k",         "float", "增幅板长系数")
	_add("amp_d",              "amp_formula_d",         "float", "增幅板长分母")
	_add("agg_base",           "agg_base",              "float", "超激化基数")
	_add("agg_scale",          "agg_scale",             "float", "超激化板长")
	_add("cata_denom",         "cata_denom",            "float", "激化板长分母")
	_add("spread_base",        "spread_base",           "float", "蔓激化基数")
	_add("spread_scale",       "spread_scale",          "float", "蔓激化板长")
	# === CD ===
	_add("cd_electro",         "cd_electro",            "float", "感电CD")
	_add("cd_burning",         "cd_burning",            "float", "燃烧CD")
	_add("cd_window",          "cd_window",             "float", "剧变窗口")
	_add("cd_window_limit",    "cd_window_limit",       "int",   "窗口次数上限")
	_add("cd_overload_limit",  "cd_overload_limit",     "int",   "超载窗口上限")
	# === Debuff / 衍生 ===
	_add("sc_res_reduce",      "sc_res_reduce",         "float", "超导减物抗值")
	_add("sc_duration",        "sc_duration",           "float", "超导持续时间")
	_add("burn_output",        "burn_output_ratio",     "float", "燃元素产出比例")
	_add("ec_ratio",           "ec_coexist_ratio",      "float", "感电共存消耗比例")


func _add(cn_name: String, var_name: String, val_type: String, desc_text: String) -> void:
	_commands[cn_name] = {"var": var_name, "type": val_type, "desc": desc_text}


## ★ 右侧反馈日志
func _feedback(text: String, color: Color = Color(0.8, 0.8, 0.8)) -> void:
	var hex = "#%02x%02x%02x" % [int(color.r * 255), int(color.g * 255), int(color.b * 255)]
	cmd.append_text("[color=%s]%s[/color]\n" % [hex, text])
	_feedback_lines += 1
	if _feedback_lines > MAX_FEEDBACK:
		cmd.remove_paragraph(0)
		_feedback_lines -= 1


## ★ 辅助：中文名(英文指令) = 值
func _tag(cmd_name: String, value, suffix: String = "") -> void:
	var info = _commands[cmd_name]
	more_info.append_text("  %s(%s) = %s%s\n" % [info["desc"], cmd_name, str(value), suffix])


func _tag_pct(cmd_name: String, value: float) -> void:
	var info = _commands[cmd_name]
	more_info.append_text("  %s(%s) = %.0f%%\n" % [info["desc"], cmd_name, value * 100.0])


## ★ 刷新左侧面板
func _refresh_info() -> void:
	var gd = GameData
	more_info.clear()

	more_info.append_text("[color=#ffcc44]=== 全部可调参数 ===[/color]\n")
	more_info.append_text("[color=gray]格式: 英文指令 数值 → 回车修改  如: player_level 90[/color]\n\n")

	# ========== 等级与抗性 ==========
	more_info.append_text("[color=#ff8888]—— 等级与抗性 ——[/color]\n")
	_tag("player_level", gd.player_level)
	_tag("enemy_level", gd.default_enemy_level)
	_tag_pct("base_phys_res", gd.default_base_phys_res)
	_tag_pct("base_elem_res", gd.default_base_elem_res)
	more_info.append_text("  [color=gray]防御乘区 = (角色等级+100) / [(角色等级+100) + (敌人等级+100)]  当前: %.3f[/color]\n" %
		DamageCalculator.def_multiplier(gd.player_level, gd.default_enemy_level))
	more_info.append_text("  [color=gray]抗性乘区: RES<0 → 1-RES/2;  0≤RES<0.75 → 1-RES;  RES≥0.75 → 1/(1+4RES)[/color]\n\n")

	# ========== 附着与消耗 ==========
	more_info.append_text("[color=#88ff88]—— 附着与消耗 ——[/color]\n")
	_tag("attach_decay", gd.attach_decay)
	_tag("counter_mult", gd.counter_mult)
	_tag("max_auras", gd.max_auras)
	more_info.append_text("  [color=gray]附着量 = 原始元素量 × 磨损系数[/color]\n")
	more_info.append_text("  [color=gray]被克制方消耗量 = 克制消耗倍率 × 正常消耗量[/color]\n\n")

	# ========== 衰减公式 ==========
	more_info.append_text("[color=#88ccff]—— 衰减公式 ——[/color]\n")
	more_info.append_text("  标准衰减:  持续时间 T = %.1f × 元素量 + %.1f\n" % [gd.decay_a, gd.decay_b])
	_tag("decay_a", gd.decay_a); _tag("decay_b", gd.decay_b)
	more_info.append_text("  冻结衰减:  持续时间 T = sqrt(%.1f × 元素量 + %.1f) - %.1f\n" % [gd.decay_a, gd.decay_b, gd.decay_c])
	_tag("decay_c", gd.decay_c); _tag("decay_accel", gd.decay_accel)
	more_info.append_text("  [color=gray]加速系数越大，元素越接近耗尽时衰减越快[/color]\n\n")

	# ========== 反应伤害系数 ==========
	more_info.append_text("[color=#ffaa44]—— 反应伤害系数 ——[/color]\n")
	more_info.append_text("  剧变伤害公式: 基础伤害 = 剧变基伤 × 反应系数 × 等级系数 × (1 + 精通加成)\n")
	_tag("base_dmg", gd.transformative_base_dmg)
	_tag("coeff_overloaded", gd.coeff_overloaded)
	_tag("coeff_superconduct", gd.coeff_superconduct)
	_tag("coeff_electro", gd.coeff_electro_charged)
	_tag("coeff_shatter", gd.coeff_shatter)
	_tag("coeff_swirl", gd.coeff_swirl)
	_tag("coeff_burning", gd.coeff_burning)
	_tag("coeff_bloom", gd.coeff_bloom)
	_tag("coeff_burgeon", gd.coeff_burgeon)
	_tag("coeff_hyperbloom", gd.coeff_hyperbloom)
	more_info.append_text("  增幅伤害公式: 伤害 = 元素量 × (反应倍率 + 精通加成) × 100\n")
	_tag("amp_strong", gd.amp_strong)
	_tag("amp_weak", gd.amp_weak)
	more_info.append_text("\n")

	# ========== 精通公式常数 ==========
	more_info.append_text("[color=#ff88ff]—— 精通公式常数 ——[/color]\n")
	more_info.append_text("  增幅精通加成 = %.2f × EM / (EM + %.0f)\n" % [gd.amp_formula_k, gd.amp_formula_d])
	_tag("amp_k", gd.amp_formula_k); _tag("amp_d", gd.amp_formula_d)
	more_info.append_text("  超激化基础伤害 = %.0f + %.0f × EM / (EM + %.0f)\n" % [gd.agg_base, gd.agg_scale, gd.cata_denom])
	_tag("agg_base", gd.agg_base); _tag("agg_scale", gd.agg_scale)
	more_info.append_text("  蔓激化基础伤害 = %.0f + %.0f × EM / (EM + %.0f)\n" % [gd.spread_base, gd.spread_scale, gd.cata_denom])
	_tag("spread_base", gd.spread_base); _tag("spread_scale", gd.spread_scale)
	_tag("cata_denom", gd.cata_denom)
	more_info.append_text("  [color=gray]当前元素精通 EM = %.0f → 增幅+%.1f%%  超激化+%.0f  蔓激化+%.0f[/color]\n\n" %
		[gd.elemental_mastery, gd.calc_amp_bonus(gd.elemental_mastery) * 100,
		 gd.calc_aggravate_bonus(gd.elemental_mastery), gd.calc_spread_bonus(gd.elemental_mastery)])

	# ========== CD 参数 ==========
	more_info.append_text("[color=#88ffff]—— CD 参数 ——[/color]\n")
	more_info.append_text("  感电/燃烧有独立的触发冷却; 所有剧变反应共享一个伤害窗口\n")
	_tag("cd_electro", gd.cd_electro, "s")
	_tag("cd_burning", gd.cd_burning, "s")
	_tag("cd_window", gd.cd_window, "s")
	_tag("cd_window_limit", gd.cd_window_limit, "次")
	_tag("cd_overload_limit", gd.cd_overload_limit, "次")
	more_info.append_text("\n\n")

	# ========== Debuff / 衍生元素 ==========
	more_info.append_text("[color=#aaaaaa]—— Debuff / 衍生元素 ——[/color]\n")
	_tag_pct("sc_res_reduce", gd.sc_res_reduce)
	_tag("sc_duration", gd.sc_duration, "s")
	_tag("burn_output", gd.burn_output_ratio)
	_tag("ec_ratio", gd.ec_coexist_ratio)
	more_info.append_text("  [color=gray]超导触发后减少敌人物理抗性，持续一定时间[/color]\n")
	more_info.append_text("  [color=gray]燃烧附加燃元素量 = 消耗量 × 产出比例[/color]\n")
	more_info.append_text("  [color=gray]感电每次tick: 水雷双方各消耗 剩余量 × 共存比例[/color]\n\n")

	# ========== 实时预览 ==========
	more_info.append_text("[color=gray]—— 实时预览 ——[/color]\n")
	more_info.append_text("[color=gray]  DEF乘区 (Lv%d → Lv%d): %.3f[/color]\n" %
		[gd.player_level, gd.default_enemy_level,
		 DamageCalculator.def_multiplier(gd.player_level, gd.default_enemy_level)])
	more_info.append_text("[color=gray]  RES乘区: 10%%抗 → %.2f  -20%%抗 → %.2f  80%%抗 → %.2f[/color]\n" %
		[DamageCalculator.res_multiplier(0.1), DamageCalculator.res_multiplier(-0.2),
		 DamageCalculator.res_multiplier(0.8)])


## ★ 指令解析入口
func _on_line_edit_text_submitted(new_text: String) -> void:
	var input = new_text.strip_edges()
	if input.is_empty():
		return

	line_edit.clear()

	var parts = input.split(" ", false)
	var cmd_name = parts[0].to_lower()

	# 特殊指令
	if cmd_name == "reset":
		_reset_all()
		_refresh_info()
		_feedback("★ 所有参数已重置为默认值", Color(0.8, 0.8, 0.3))
		return

	if cmd_name == "close" or cmd_name == "exit":
		visible = false
		return

	if cmd_name == "help":
		_show_help()
		return

	# 未知指令
	if not _commands.has(cmd_name):
		_feedback("未知指令: '%s'  输入 help 查看全部指令" % cmd_name, Color(1.0, 0.4, 0.4))
		return

	var info = _commands[cmd_name]

	# 没给数值 → 查看当前值
	if parts.size() < 2:
		var current = GameData.get(info["var"])
		_feedback("%s(%s) = %s" % [info["desc"], cmd_name, str(current)], Color(0.6, 0.6, 0.6))
		return

	var val_str = parts[1]
	var old_val = GameData.get(info["var"])

	# 类型校验与赋值
	if info["type"] == "int":
		if not val_str.is_valid_int():
			_feedback("'%s' 需要整数参数" % cmd_name, Color(1.0, 0.4, 0.4))
			return
		GameData.set(info["var"], int(val_str))
	else:
		if not val_str.is_valid_float():
			_feedback("'%s' 需要数字参数" % cmd_name, Color(1.0, 0.4, 0.4))
			return
		GameData.set(info["var"], float(val_str))

	var new_val = GameData.get(info["var"])
	_refresh_info()
	_feedback("%s(%s): %s → %s" % [info["desc"], cmd_name, str(old_val), str(new_val)], Color(0.4, 1.0, 0.4))


func _show_help() -> void:
	_feedback("=== 可用指令 ===", Color(0.8, 0.8, 0.3))
	var cats = [
		["等级抗性",     "player_level enemy_level base_phys_res base_elem_res"],
		["附着消耗",     "attach_decay counter_mult max_auras"],
		["衰减公式",     "decay_a decay_b decay_c decay_accel"],
		["反应伤害",     "base_dmg coeff_overloaded coeff_superconduct coeff_electro coeff_shatter coeff_swirl coeff_burning coeff_bloom coeff_burgeon coeff_hyperbloom amp_strong amp_weak"],
		["精通公式",     "amp_k amp_d agg_base agg_scale cata_denom spread_base spread_scale"],
		["CD参数",       "cd_electro cd_burning cd_window cd_window_limit cd_overload_limit"],
		["Debuff/衍生",  "sc_res_reduce sc_duration burn_output ec_ratio"],
	]
	for cat in cats:
		_feedback("  [%s] %s" % [cat[0], cat[1]], Color(0.5, 0.5, 0.5))
	_feedback("reset=重置  close=关闭面板  help=帮助", Color(0.5, 0.5, 0.5))


## ★ 重置所有参数为默认值
func _reset_all() -> void:
	var defaults = {
		"player_level": 80, "default_enemy_level": 80,
		"default_base_phys_res": 0.1, "default_base_elem_res": 0.1,
		"attach_decay": 0.8, "counter_mult": 2.0, "max_auras": 7,
		"decay_a": 10.0, "decay_b": 2.0, "decay_c": 1.0, "decay_accel": 3.0,
		"transformative_base_dmg": 250.0,
		"coeff_overloaded": 4.0, "coeff_superconduct": 1.0,
		"coeff_electro_charged": 2.4, "coeff_shatter": 3.0,
		"coeff_swirl": 1.2, "coeff_burning": 4.0, "coeff_bloom": 4.0,
		"coeff_burgeon": 6.0, "coeff_hyperbloom": 6.0,
		"amp_strong": 2.0, "amp_weak": 1.5,
		"amp_formula_k": 2.78, "amp_formula_d": 1400.0,
		"agg_base": 1664.0, "agg_scale": 8320.0, "cata_denom": 1200.0,
		"spread_base": 1809.0, "spread_scale": 9045.0,
		"cd_electro": 1.0, "cd_burning": 0.25,
		"cd_window": 0.5, "cd_window_limit": 2, "cd_overload_limit": 1,
		"sc_res_reduce": 0.4, "sc_duration": 12.0,
		"burn_output_ratio": 0.5, "ec_coexist_ratio": 0.4,
	}
	for var_name in defaults:
		GameData.set(var_name, defaults[var_name])


func _on_visibility_changed() -> void:
	if visible:
		_refresh_info()
		line_edit.grab_focus()
