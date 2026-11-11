class_name DamageIndicator
extends Control
## 피격 방향 표시: 공격이 온 쪽에 화면 중앙을 둘러싼 호를 잠깐 그린다.

@export var color: Color = Color(1.0, 0.45, 0.1, 0.9)
@export var radius: float = 130.0
@export var arc_degrees: float = 50.0
@export var thickness: float = 5.0
@export var duration: float = 1.2
@export var max_marks: int = 4

## 공격자가 있는 월드 방향(수평)과 남은 시간.
var _directions: Array[Vector3] = []
var _times: PackedFloat32Array = PackedFloat32Array()


func _ready() -> void:
	color = Settings.accent_color(color.a)
	Settings.changed.connect(_on_accent_setting_changed)
	set_process(false)
	EventBus.player_damaged.connect(_on_player_damaged)


func active_count() -> int:
	return _directions.size()


func _process(delta: float) -> void:
	for i: int in range(_times.size() - 1, -1, -1):
		_times[i] -= delta
		if _times[i] <= 0.0:
			_times.remove_at(i)
			_directions.remove_at(i)
	if _directions.is_empty():
		set_process(false)
	queue_redraw()


func _draw() -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return
	var forward: Vector3 = -camera.global_transform.basis.z
	var forward_flat: Vector2 = Vector2(forward.x, forward.z).normalized()
	for i: int in _directions.size():
		var source: Vector2 = Vector2(_directions[i].x, _directions[i].z)
		# 화면 기준 각도: 0 = 정면(위쪽), 시계 방향이 오른쪽.
		var angle: float = forward_flat.angle_to(source) - PI * 0.5
		var half: float = deg_to_rad(arc_degrees) * 0.5
		var mark_color: Color = color
		mark_color.a *= clampf(_times[i] / duration, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius, angle - half, angle + half, 12, mark_color, thickness, true)


func _on_player_damaged(info: DamageInfo) -> void:
	var source: Vector3 = -info.direction
	source.y = 0.0
	if source.length_squared() < 0.0001:
		return
	if _directions.size() >= max_marks:
		_directions.remove_at(0)
		_times.remove_at(0)
	_directions.append(source.normalized())
	_times.append(duration)
	set_process(true)
	queue_redraw()


func _on_accent_setting_changed(key: StringName) -> void:
	if key == &"hud_accent":
		color = Settings.accent_color(color.a)
		queue_redraw()
