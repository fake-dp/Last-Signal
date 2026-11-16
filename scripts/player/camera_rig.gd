class_name CameraRig
extends Node3D
## 카메라에 얹는 연출: 머리 흔들림, 착지 충격, 무기 반동. 시점(조준 방향) 자체는 PlayerController가 가진다.

## 무기 반동 오프셋(도). x = 오른쪽, y = 위쪽. 무기 쪽에서 매 프레임 넣어준다.
var recoil_offset: Vector2 = Vector2.ZERO

var _movement: PlayerMovementData
var _horizontal_speed: float = 0.0
var _on_floor: bool = true
var _bob_phase: float = 0.0
var _bob_weight: float = 0.0
var _land_position: float = 0.0
var _land_velocity: float = 0.0


func setup(movement: PlayerMovementData) -> void:
	_movement = movement


func set_motion(horizontal_speed: float, on_floor: bool) -> void:
	_horizontal_speed = horizontal_speed
	_on_floor = on_floor


func add_landing_impact(fall_speed: float) -> void:
	if _movement == null or fall_speed < _movement.landing_min_fall_speed:
		return
	_land_velocity -= fall_speed * _movement.landing_impulse


func _process(delta: float) -> void:
	if _movement == null:
		return
	var offset: Vector3 = Vector3.ZERO

	var bobbing: bool = Settings.head_bob_enabled and _on_floor and _horizontal_speed >= _movement.bob_min_speed
	_bob_weight = move_toward(_bob_weight, 1.0 if bobbing else 0.0, _movement.bob_blend_speed * delta)
	if bobbing:
		_bob_phase = fmod(_bob_phase + _horizontal_speed * _movement.bob_frequency * delta, TAU)
	if _bob_weight > 0.0:
		offset.y += sin(_bob_phase * 2.0) * _movement.bob_amplitude_vertical * _bob_weight
		offset.x += cos(_bob_phase) * _movement.bob_amplitude_horizontal * _bob_weight

	# 착지 충격: 감쇠 스프링.
	_land_velocity += (-_movement.landing_stiffness * _land_position - _movement.landing_damping * _land_velocity) * delta
	_land_position = maxf(_land_position + _land_velocity * delta, -_movement.landing_max_dip)
	if Settings.camera_shake_enabled:
		offset.y += _land_position

	position = offset
	rotation_degrees = Vector3(recoil_offset.y, -recoil_offset.x, 0.0)
