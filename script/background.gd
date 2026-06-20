extends Node2D

## ============================================================
## BackGround — 程序化网格地图背景
## 用 _draw() 绘制大地色底色 + 主/次网格线
## ============================================================

@export var bg_color: Color = Color(0.22, 0.30, 0.18, 1.0)        ## 底色（深草绿）
@export var minor_grid_size: float = 100.0                           ## 小网格间距
@export var minor_grid_color: Color = Color(1.0, 1.0, 1.0, 0.06)   ## 小网格线颜色
@export var major_grid_size: float = 500.0                           ## 大网格间距
@export var major_grid_color: Color = Color(1.0, 1.0, 1.0, 0.12)   ## 大网格线颜色
@export var axis_color: Color = Color(1.0, 1.0, 1.0, 0.2)           ## 坐标轴线颜色

const DRAW_SIZE: float = 60000.0  ## 绘制范围


func _ready() -> void:
	queue_redraw()

#func _process(_delta: float) -> void:
	## 跟随摄像机，保证始终覆盖可见区域
	#var camera = get_viewport().get_camera_2d()
	#if camera:
		#global_position = camera.global_position


func _draw() -> void:
	var half = DRAW_SIZE / 2.0

	# 1. 底色填充
	draw_rect(Rect2(-half, -half, DRAW_SIZE, DRAW_SIZE), bg_color)

	# 2. 小网格线
	var minor_steps = ceil(half / minor_grid_size)
	for i in range(-minor_steps, minor_steps + 1):
		var pos = i * minor_grid_size
		draw_line(Vector2(pos, -half), Vector2(pos, half), minor_grid_color)
		draw_line(Vector2(-half, pos), Vector2(half, pos), minor_grid_color)

	# 3. 大网格线（叠加在小网格之上）
	var major_steps = ceil(half / major_grid_size)
	for i in range(-major_steps, major_steps + 1):
		var pos = i * major_grid_size
		draw_line(Vector2(pos, -half), Vector2(pos, half), major_grid_color)
		draw_line(Vector2(-half, pos), Vector2(half, pos), major_grid_color)

	# 4. 坐标轴（原点十字线）
	draw_line(Vector2(-half, 0), Vector2(half, 0), axis_color)
	draw_line(Vector2(0, -half), Vector2(0, half), axis_color)
