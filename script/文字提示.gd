extends Control

## ============================================================
## 文字提示 — 飘动伤害数字 / 反应名称
## 用法：实例化挂到 CanvasLayer 下 → 调用 show_text(text, color, z_idx)
##       z_idx=0 伤害数字  z_idx=1 反应名称（比伤害高一层）
##       动画结束自动 queue_free
## ============================================================

@onready var rich_text_label: RichTextLabel = $RichTextLabel


func show_text(text: String, color: Color = Color.WHITE, z_idx: int = 0) -> void:
	rich_text_label.clear()
	var hex = "#%02x%02x%02x" % [int(color.r * 255), int(color.g * 255), int(color.b * 255)]
	rich_text_label.append_text("[color=%s]%s[/color]" % [hex, text])

	z_index = z_idx

	# 随机水平偏移（±20px），避免同位置重叠
	var offset_x = randf_range(-20.0, 20.0)
	position.x += offset_x

	# 飘动 + 渐隐（无视时间缩放，暂停时照常播放）
	var tw = create_tween().set_parallel(true)
	tw.set_ignore_time_scale(true)
	tw.tween_property(self, "position:y", position.y - 50.0, 0.8) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "modulate:a", 0.0, 0.6).set_delay(0.3)

	tw.tween_callback(queue_free).set_delay(0.8)
