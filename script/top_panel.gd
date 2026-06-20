extends Panel

## ============================================================
## TopPanel — 顶部信息面板，根据当前模式显示不同内容
## 由 ui.gd 切换面板，_process 中刷新动态数据
## ============================================================

@onready var 选择: Control = $选择
@onready var 释放: Control = $释放
@onready var 移动: Control = $移动
@onready var 放置: Control = $放置
@onready var 删除: Control = $删除

@onready var 选择_信息面板: RichTextLabel = $选择/RichTextLabel
@onready var 移动_信息面板: RichTextLabel = $移动/RichTextLabel
@onready var 放置_信息面板: RichTextLabel = $放置/RichTextLabel

@onready var max_hp_line_edit: LineEdit = $选择/maxHPLineEdit
@onready var cur_hp_line_edit: LineEdit = $选择/curHPLineEdit
@onready var level_line_edit: LineEdit = $选择/LevelLineEdit


## 释放面板中的元素图标容器（HBoxContainer）
@onready var _release_box: HBoxContainer = $释放/MarginContainer/HBoxContainer

var _panels: Dictionary = {}
var _current_mode: String = "选择"


func _ready() -> void:
	_panels = {
		"选择": 选择, "移动": 移动, "放置": 放置,
		"删除": 删除, "释放": 释放,
	}
	switch_panel("选择")


func _process(_delta: float) -> void:
	match _current_mode:
		"移动":
			var pos = GameData.camera_world_pos
			移动_信息面板.text = "镜头坐标：(%.0f, %.0f)" % [pos.x, pos.y]
		"放置":
			var etype = GameData.selected_enemy_type
			var count = GameData.enemy_count_on_field
			放置_信息面板.text = "正在放置：%s\n场上敌人数：%d" % [etype, count]


## ---- 元素精通滑杆（全局，由编辑器信号连接） ----
func _on_em_slider_changed(value: float) -> void:
	GameData.elemental_mastery = value
	var label = find_child("EMLabel", true, false)
	if label and label is Label:
		var amp = ElementData.calc_amp_bonus(value)
		var agg = ElementData.calc_aggravate_bonus(value)
		label.text = "元素精通: %.0f\n增幅加成: %.1f%%\n超激化: %.0f\n蔓激化: %.0f" % [value, amp * 100, agg, ElementData.calc_spread_bonus(value)]


func _on_em_slider_drag_ended(_value_changed: bool) -> void:
	pass


## 切换到指定模式的子面板
func switch_panel(mode_name: String) -> void:
	for key in _panels:
		_panels[key].visible = (key == mode_name)
	_current_mode = mode_name
	if mode_name == "释放":
		highlight_element()


## 选择模式 — 更新选中实体信息（由 game_world 调用）
func update_select_info(entity_name: String, hp: String, elements: String, innate: String = "无") -> void:
	选择_信息面板.text = "名称：%s\n生命值：%s\n先天元素：%s\n附着元素：%s" % [entity_name, hp, innate, elements]
	# 同步 LineEdit
	if GameData.selected_enemy:
		max_hp_line_edit.text = str(int(GameData.selected_enemy.max_hp))
		cur_hp_line_edit.text = str(int(GameData.selected_enemy.current_hp))


## 最大生命值 LineEdit 变更（信号连接）
func _on_max_hp_changed(new_text: String) -> void:
	if GameData.selected_enemy and new_text.is_valid_int():
		var val = int(new_text)
		if val > 0:
			GameData.selected_enemy.max_hp = val
			GameData.selected_enemy.HP_bar.max_value = val
			GameData.selected_enemy.current_hp = min(GameData.selected_enemy.current_hp, val)
			GameData.selected_enemy.HP_bar.value = GameData.selected_enemy.current_hp


## 当前生命值 LineEdit 变更（信号连接）
func _on_cur_hp_changed(new_text: String) -> void:
	if GameData.selected_enemy and new_text.is_valid_int():
		var val = int(new_text)
		GameData.selected_enemy.current_hp = max(0, val)
		GameData.selected_enemy.HP_bar.value = GameData.selected_enemy.current_hp


## 高亮释放面板中当前选中的元素图标（其他变暗）
func highlight_element(_id: int = -1) -> void:
	var target = GameData.selected_element + 1
	var children = _release_box.get_children()
	for i in range(children.size()):
		var child = children[i]
		if child is TextureRect:
			child.modulate = Color.WHITE if i == target else Color(0.35, 0.35, 0.35)


func _on_level_line_edit_text_submitted(new_text: String) -> void:
	pass # Replace with function body.
