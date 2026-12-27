class_name DebugControl extends Control

var _lines: Array[Array] = []

func _draw() -> void:
	for line in _lines:
		draw_line.callv(line)
	_lines.clear()

## TODO
func queue_line(from: Vector2, to: Vector2, color: Color, width: float) -> void:
	_lines.append([from, to, color, width])
	queue_redraw()
