class_name ArmorPips
extends Control
## 방탄판 칸 표시. 가진 판은 채우고, 맨 바깥 판은 남은 내구도만큼 채운다.

@export var slots: int = 3
@export var pip_size: Vector2 = Vector2(22.0, 8.0)
@export var gap: float = 6.0
@export var color: Color = Color(0.92, 0.94, 0.94, 0.9)
@export var empty_color: Color = Color(0.92, 0.94, 0.94, 0.25)

var _plates: int = 0
var _top_ratio: float = 0.0


func _ready() -> void:
	custom_minimum_size = Vector2(slots * pip_size.x + (slots - 1) * gap, pip_size.y)
	EventBus.player_armor_changed.connect(_on_armor_changed)


func _draw() -> void:
	for i: int in slots:
		var rect: Rect2 = Rect2(Vector2(i * (pip_size.x + gap), 0.0), pip_size)
		draw_rect(rect, empty_color, false, 1.0)
		if i < _plates - 1:
			draw_rect(rect, color)
		elif i == _plates - 1:
			draw_rect(Rect2(rect.position, Vector2(pip_size.x * _top_ratio, pip_size.y)), color)


func _on_armor_changed(plates: int, top_plate_ratio: float) -> void:
	_plates = plates
	_top_ratio = top_plate_ratio
	queue_redraw()
