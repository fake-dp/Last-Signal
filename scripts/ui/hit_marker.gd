class_name HitMarker
extends Control
## 명중 표시(X자). 머리·처치는 강조색으로.

@export var normal_color: Color = Color(1.0, 1.0, 1.0, 0.9)
@export var accent_color: Color = Color(1.0, 0.45, 0.1, 1.0)
@export var inner: float = 8.0
@export var outer: float = 16.0
@export var thickness: float = 2.0
@export var duration: float = 0.18

var _color: Color = Color.WHITE
var _time_left: float = 0.0


func _ready() -> void:
	accent_color = Settings.accent_color(accent_color.a)
	Settings.changed.connect(_on_accent_setting_changed)
	modulate.a = 0.0
	set_process(false)
	EventBus.hit_confirmed.connect(_on_hit_confirmed)


func _draw() -> void:
	for direction: Vector2 in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var unit: Vector2 = direction.normalized()
		draw_line(unit * inner, unit * outer, _color, thickness)


func _process(delta: float) -> void:
	_time_left -= delta
	modulate.a = clampf(_time_left / duration, 0.0, 1.0)
	if _time_left <= 0.0:
		set_process(false)


func _on_hit_confirmed(zone: int, killed: bool) -> void:
	_color = accent_color if killed or zone == Hitbox.Zone.HEAD else normal_color
	_time_left = duration
	modulate.a = 1.0
	queue_redraw()
	set_process(true)


func _on_accent_setting_changed(key: StringName) -> void:
	if key == &"hud_accent":
		accent_color = Settings.accent_color(accent_color.a)
		queue_redraw()
