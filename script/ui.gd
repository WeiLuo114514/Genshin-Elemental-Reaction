extends Control

## ============================================================
## 常量
## ============================================================

## 时间缩放倍率数组 — 下标对应「时间缩放」MenuButton 的弹出菜单 index
##   ★ 为什么用 index 而不用 id：场景预置的 popup/item_5 与 popup/item_6 的 ID
##      都是 6（编辑器里手工录入易出错），用 id_pressed 无法区分二者。
##      换成 index_pressed + 本数组统一索引，从根本上避免 ID 冲突。
const TIME_SCALE_VALUES: Array[float] = [3.0, 2.0, 1.5, 1.0, 0.5, 0.25, 0.1, 0.01]

## ============================================================
## onready 节点引用
## ============================================================

# ---- 模式按钮 ----
@onready var select_button: Button = $LButtonContainer/Select
@onready var move_button: Button   = $LButtonContainer/Move
@onready var set_button: Button    = $LButtonContainer/Set
@onready var delete_button: Button = $LButtonContainer/Delete
@onready var release_button: Button = $LButtonContainer/Release
@onready var mode_buttons: Array[Button]

# ---- 右上 ----
@onready var settings_button: Button   = $RButtonContainer/Settings
@onready var statistical_button: Button = $RButtonContainer/Statistical
@onready var log: RichTextLabel = $Log


# ---- 底部 ----
@onready var 元素选择栏位: MenuButton  = $Panel/MarginContainer/HBoxContainer/元素/MenuButton
@onready var 元素显示标签: RichTextLabel = $Panel/MarginContainer/HBoxContainer/元素/RichTextLabel
@onready var 元素强度滑杆: HSlider      = $Panel/MarginContainer/HBoxContainer/MarginContainer/VBoxContainer/ProgressBar
@onready var 元素强度标签: RichTextLabel = $Panel/MarginContainer/HBoxContainer/MarginContainer/VBoxContainer/RichTextLabel2
@onready var 释放范围滑杆: HSlider      = $Panel/MarginContainer/HBoxContainer/MarginContainer2/VBoxContainer/ProgressBar
@onready var 释放范围标签: RichTextLabel = $Panel/MarginContainer/HBoxContainer/MarginContainer2/VBoxContainer/RichTextLabel2
@onready var 时间缩放选择栏位: MenuButton  = $Panel/MarginContainer/HBoxContainer/时间/MenuButton
@onready var 时间缩放显示标签: RichTextLabel = $Panel/MarginContainer/HBoxContainer/时间/RichTextLabel
@onready var 放置敌人选择栏位: MenuButton  = $Panel/MarginContainer/HBoxContainer/敌人/MenuButton
@onready var 放置敌人显示标签: RichTextLabel = $Panel/MarginContainer/HBoxContainer/敌人/RichTextLabel
@onready var 时间暂停按钮: TextureButton   = $Panel/MarginContainer/HBoxContainer/TextureButton
@onready var 元素精通标签: RichTextLabel = $Panel/MarginContainer/HBoxContainer/MarginContainer3/VBoxContainer/RichTextLabel2
@onready var 元素精通滑杆: HSlider = $Panel/MarginContainer/HBoxContainer/MarginContainer3/VBoxContainer/ProgressBar


# ---- 顶部标签 + TopPanel + 选项提示 ----
@onready var 模式标签: Label             = $Label
@onready var 模式描述: RichTextLabel      = $Label/RichTextLabel
@onready var top_panel = $TopPanel
@onready var 选项提示: RichTextLabel = $选项提示
@onready var _log: RichTextLabel = $Log

## ---- 内部状态 ----
var _is_paused: bool = false
var _texture_play: Texture2D
var _texture_pause: Texture2D


@onready var more: Panel = $More


## ============================================================
## _ready() — 初始化所有信号连接与默认状态
## ============================================================
func _ready() -> void:
	# 1. 收集模式按钮
	mode_buttons = [select_button, move_button, set_button, delete_button, release_button]

	# 1b. 更多面板 — 初始隐藏，按钮/Esc 切换
	more.visible = false
	settings_button.pressed.connect(_on_more_toggle)

	# 2. ★ 核心：连接三个 MenuButton 的 PopupMenu 信号
	# get_popup() → PopupMenu 节点，信号要挂在这个节点上
	元素选择栏位.get_popup().id_pressed.connect(_on_element_selected)
	时间缩放选择栏位.get_popup().index_pressed.connect(_on_time_scale_selected)
	放置敌人选择栏位.get_popup().index_pressed.connect(_on_enemy_selected)

	# 3. 初始化「放置敌人」菜单（编辑器内未曾预设子项）
	_setup_enemy_menu()

	# 4. 滑杆初始显示 + 同步 GameData（显示为实际运算值）
	var i_val =元素强度滑杆.value
	var r_val =释放范围滑杆.value
	元素强度标签.clear()
	元素强度标签.append_text("%.1fU" % (i_val / 100.0 * 2.0))
	释放范围标签.clear()
	释放范围标签.append_text("%dpx" % int(r_val / 100.0 * 300))
	GameData.element_intensity = i_val
	GameData.release_range = r_val

	# 5. 暂停按钮
	_texture_play = 时间暂停按钮.texture_normal
	_texture_pause = 时间暂停按钮.texture_pressed
	时间暂停按钮.pressed.connect(_on_pause_toggle)

	# 6. 默认进入「选择」模式 + 初始化元素标签颜色
	_set_mode("选择")
	_on_element_selected(GameData.selected_element)
	# 7. 注册 Log 供外部写入
	add_to_group("UILog")


## ============================================================
## 快捷操作 — 键盘 + 滚轮
## Q/W/E/R/T 模式 | 1-7 元素 | 空格 暂停 | Ctrl+滚轮 强度 | Alt+滚轮 范围
## ============================================================

func _input(event: InputEvent) -> void:
	# 焦点在输入框时不拦截键盘（让 LineEdit 正常输入）
	var focus_owner = get_viewport().gui_get_focus_owner()
	if focus_owner is LineEdit or focus_owner is TextEdit:
		return

	# --- 键盘快捷键 ---
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_Q: _set_mode("选择")
			KEY_W: _set_mode("移动")
			KEY_E: _set_mode("放置")
			KEY_R: _set_mode("删除")
			KEY_T: _set_mode("释放")
			KEY_SPACE: _on_pause_toggle()
			KEY_ESCAPE: _on_more_toggle()
			KEY_1: _on_element_selected(0)
			KEY_2: _on_element_selected(1)
			KEY_3: _on_element_selected(2)
			KEY_4: _on_element_selected(3)
			KEY_5: _on_element_selected(4)
			KEY_6: _on_element_selected(5)
			KEY_7: _on_element_selected(6)
			KEY_8: _on_element_selected(7)
			_: return
		get_viewport().set_input_as_handled()

	# --- 滚轮 + 修饰键 ---
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP or event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			var factor = event.factor if event.factor > 0.0 else 1.0
			var delta = factor if event.button_index == MOUSE_BUTTON_WHEEL_UP else -factor

			if Input.is_key_pressed(KEY_CTRL):
				元素强度滑杆.value = clampf(元素强度滑杆.value + delta * 5.0, 0.0, 100.0)
				get_viewport().set_input_as_handled()
			elif Input.is_key_pressed(KEY_ALT):
				释放范围滑杆.value = clampf(释放范围滑杆.value + delta * 5.0, 0.0, 100.0)
				get_viewport().set_input_as_handled()


## ============================================================
## 选项提示 — 显示后渐隐（模式切换 / 元素切换时调用）
## ============================================================

var fade_tween :Tween = null
func _show_hint(text: String, color: Color = Color.WHITE) -> void:
	var hex ="#%02x%02x%02x" % [int(color.r * 255), int(color.g * 255), int(color.b * 255)]
	选项提示.clear()
	选项提示.append_text("[color=%s]%s[/color]" % [hex, text])
	选项提示.modulate = Color(1, 1, 1, 1)
	if fade_tween:
		fade_tween.kill()
	fade_tween = create_tween()
	fade_tween.set_ignore_time_scale(true)
	fade_tween.tween_property(选项提示, "modulate:a", 0.0, 0.3).set_delay(0.2)
		


## ============================================================
## 模式切换
## ============================================================

func _set_mode(mode_name: String) -> void:
	模式标签.text = mode_name

	# 重置所有按钮为非按下状态
	for btn in mode_buttons:
		btn.button_pressed = false

	match mode_name:
		"选择":
			select_button.button_pressed = true
			模式描述.text = "点击对象可查看其详细信息"
			GameData.current_OP = GameData.OP_State.SELECT
			_show_hint("选择模式")
			top_panel.switch_panel("选择")
		"移动":
			move_button.button_pressed = true
			模式描述.text = "拖拽鼠标可移动视口"
			GameData.current_OP = GameData.OP_State.MOVE
			_show_hint("移动模式")
			top_panel.switch_panel("移动")
		"放置":
			set_button.button_pressed = true
			模式描述.text = "点击空地放置%s" % GameData.selected_enemy_type
			GameData.current_OP = GameData.OP_State.SET
			_show_hint("放置模式")
			top_panel.switch_panel("放置")
		"删除":
			delete_button.button_pressed = true
			模式描述.text = "点击实体可将其删除"
			GameData.current_OP = GameData.OP_State.DELETE
			_show_hint("删除模式")
			top_panel.switch_panel("删除")
		"释放":
			release_button.button_pressed = true
			模式描述.text = "点击释放圆形元素攻击，半径=%dpx  强度=%.1fU" % [int(GameData.release_range / 100.0 * 300), GameData.element_intensity / 100.0 * 2.0]
			GameData.current_OP = GameData.OP_State.RELEASE
			_show_hint("释放模式")
			top_panel.switch_panel("释放")


## 左栏按钮的 pressed 信号已在场景中连接到此方法
func _on_mode_button_pressed(mode_name: String) -> void:
	_set_mode(mode_name)


## ============================================================
## 元素选择 MenuButton ── 使用 id_pressed（场景中每个 item 的 ID 唯一）
## ============================================================

func _on_element_selected(id: int) -> void:
	# 校验 ID 范围
	if id < 0 or id >= GameData.ELEMENT_NAMES.size():
		return

	GameData.selected_element = id
	var c = GameData.ELEMENT_COLORS[id]
	元素显示标签.clear()
	元素显示标签.append_text("[color=#%02x%02x%02x]%s[/color]" % [int(c.r*255), int(c.g*255), int(c.b*255), GameData.ELEMENT_NAMES[id]])
	# 元素切换提示（带对应颜色）
	_show_hint(GameData.ELEMENT_NAMES[id] + "元素", GameData.ELEMENT_COLORS[id])
	top_panel.highlight_element(id)
	print("[UI] 选择元素 → ", GameData.ELEMENT_NAMES[id])


## ============================================================
## 时间缩放 MenuButton ── 使用 index_pressed（绕过场景中 ID 重复的 bug）
## ============================================================

func _on_time_scale_selected(index: int) -> void:
	if index < 0 or index >= TIME_SCALE_VALUES.size():
		return

	var _scale = TIME_SCALE_VALUES[index]
	GameData.time_scale = _scale
	时间缩放显示标签.text = "×%s" % str(_scale)

	if not _is_paused:
		Engine.time_scale = _scale

	print("[UI] 时间缩放 → ×", _scale)


## ============================================================
## 放置敌人 MenuButton ── 动态填充 + index_pressed
## ============================================================

func _setup_enemy_menu() -> void:
	var popup =放置敌人选择栏位.get_popup()
	popup.clear()
	var enemy_types =["普通木桩", "火史莱姆", "水史莱姆", "冰史莱姆", "雷史莱姆", "草史莱姆", "风史莱姆", "岩史莱姆"]
	for e in enemy_types:
		popup.add_item(e)


func _on_enemy_selected(index: int) -> void:
	var popup =放置敌人选择栏位.get_popup()
	var text = popup.get_item_text(index)
	GameData.selected_enemy_type = text
	放置敌人显示标签.text = text
	print("[UI] 选择敌人 → ", text)


## ============================================================
## 元素强度滑杆
## ============================================================

func 元素强度变动(value: float) -> void:
	元素强度标签.clear()
	元素强度标签.append_text("%.1fU" % (value / 100.0 * 2.0))
	GameData.element_intensity = value
	_refresh_release_desc()


func _refresh_release_desc() -> void:
	if GameData.current_OP == GameData.OP_State.RELEASE:
		模式描述.text = "点击释放圆形元素攻击，半径=%dpx  强度=%.1fU" % [int(GameData.release_range / 100.0 * 300), GameData.element_intensity / 100.0 * 2.0]


## ============================================================
## 释放范围滑杆
## ============================================================

func 释放范围变动(value: float) -> void:
	释放范围标签.clear()
	释放范围标签.append_text("%dpx" % int(value / 100.0 * 300))
	GameData.release_range = value
	_refresh_release_desc()


## ============================================================
## 时间暂停 / 恢复
## ============================================================

func _on_pause_toggle() -> void:
	_is_paused = not _is_paused
	if _is_paused:
		Engine.time_scale = 0.0
		时间暂停按钮.texture_normal = _texture_pause
		print("[UI] ▶ 时间暂停")
	else:
		Engine.time_scale = GameData.time_scale
		时间暂停按钮.texture_normal = _texture_play
		print("[UI] ▶ 时间恢复")


## ============================================================
## 右上按钮
## ============================================================

func _on_more_toggle() -> void:
	more.visible = not more.visible
	if more.visible:
		if more.has_method("_on_visibility_changed"):
			more._on_visibility_changed()
		print("[UI] ▶ 打开更多面板")
	else:
		print("[UI] ▶ 关闭更多面板")

func _on_statistical_pressed() -> void:
	print("[UI] 打开统计面板")
	var count = GameData.enemy_count_on_field
	var mode_names = ["选择", "移动", "放置", "删除", "释放"]
	var mode_name = mode_names[GameData.current_OP]
	var lines = [
		"[color=gray]* * * 当前状态 * * *[/color]",
		"[color=gray]场上敌人: %d[/color]" % count,
		"[color=gray]当前模式: %s[/color]" % mode_name,
		"[color=gray]时间缩放: ×%s[/color]" % str(GameData.time_scale),
		"[color=gray]角色等级: %d[/color]" % GameData.player_level,
		"[color=gray]元素精通: %.0f[/color]" % GameData.elemental_mastery,
		"[color=gray]选定元素: %s[/color]" % GameData.ELEMENT_NAMES[GameData.selected_element],
	]
	for line in lines:
		_log.append_text(line + "\n")


## ============================================================
## 反应日志（由 ReactionEngine / game_world 调用）
## ============================================================

## 新一次点击操作开始 — 加分隔标记
func start_log_section() -> void:
	_log.append_text("[color=gray]* * *[/color]\n")


## 追加一行反应记录（带颜色）
func log_line(text: String, color: Color = Color.WHITE) -> void:
	var hex = "#%02x%02x%02x" % [int(color.r * 255), int(color.g * 255), int(color.b * 255)]
	_log.append_text("[color=%s]%s[/color]\n" % [hex, text])


func 元素精通变动(value: float) -> void:
	GameData.elemental_mastery = value
	元素精通标签.clear()
	var amp_pct = GameData.calc_amp_bonus(value) * 100.0
	var agg = GameData.calc_aggravate_bonus(value)
	var spread = GameData.calc_spread_bonus(value)
	元素精通标签.append_text("精通: %.0f
增幅+%.1f%%
超激化+%.0f
蔓激化+%.0f" % [value, amp_pct, agg, spread])
