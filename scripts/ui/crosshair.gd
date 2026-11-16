class_name Crosshair
extends Control
## 얇은 십자 조준선. 조준(ADS)하면 사라지고 중앙 점만 남는다.

@export var color: Color = Color(1.0, 1.0, 1.0, 0.85)
@export var gap: float = 7.0
@export var length: float = 9.0
@export var thickness: float = 2.0
@export var dot_radius: float = 1.5

var _aim_blend: float = 0.0


func _ready() -> void:
	EventBus.weapon_aim_changed.connect(_on_aim_changed)


func _draw() -> void:
	var line_color: Color = color
	line_color.a *= 1.0 - _aim_blend
	if line_color.a > 0.01:
		for direction: Vector2 in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
			draw_line(direction * gap, direction * (gap + length), line_color, thickness)
	var dot_color: Color = color
	dot_color.a *= _aim_blend
	if dot_color.a > 0.01:
		draw_circle(Vector2.ZERO, dot_radius, dot_color)


func _on_aim_changed(blend: float) -> void:
	_aim_blend = blend
	queue_redraw()
