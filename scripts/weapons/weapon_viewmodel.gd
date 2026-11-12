class_name WeaponViewmodel
extends Node3D
## 1인칭 총기 모형의 절차 애니메이션: 조준 위치 전환, 사격 킥, 시점 흔들림, 재장전·질주 자세, 총구 화염.
## 그레이박스 모형이며, 실제 모델이 들어오면 자식 메시만 교체한다.

@export var weapon: Weapon
@export var muzzle_flash: Node3D
## 탄피가 나오는 자리(없으면 탄피를 내보내지 않는다). +X 가 튀어나가는 방향.
@export var eject_point: Node3D

var _kick: float = 0.0
var _sway: Vector2 = Vector2.ZERO
var _reload_blend: float = 0.0
var _sprint_blend: float = 0.0
var _flash_timer: float = 0.0


func _ready() -> void:
	weapon.fired.connect(_on_fired)
	weapon.shot_traced.connect(_on_shot_traced)
	if muzzle_flash != null:
		muzzle_flash.visible = false
	if weapon.data != null:
		position = weapon.data.viewmodel_hip_position


## 시점 회전량(도)을 받아 총이 살짝 늦게 따라오게 한다.
func add_look_sway(delta_degrees: Vector2) -> void:
	var data: WeaponData = weapon.data
	_sway -= delta_degrees * data.viewmodel_sway_amount
	_sway = _sway.limit_length(data.viewmodel_sway_limit)


func _process(delta: float) -> void:
	var data: WeaponData = weapon.data
	if data == null:
		return
	var pose_step: float = data.viewmodel_pose_speed * delta
	_reload_blend = move_toward(_reload_blend, 1.0 if weapon.is_reloading else 0.0, pose_step)
	_sprint_blend = move_toward(_sprint_blend, 1.0 if weapon.blocked and not weapon.is_reloading else 0.0, pose_step)
	_kick = lerpf(_kick, 0.0, 1.0 - exp(-data.viewmodel_kick_return * delta))
	_sway = _sway.lerp(Vector2.ZERO, 1.0 - exp(-data.viewmodel_sway_return * delta))

	var aim: float = smoothstep(0.0, 1.0, weapon.ads_blend)
	var hip_weight: float = 1.0 - aim
	var pose: Vector3 = data.viewmodel_hip_position.lerp(data.viewmodel_ads_position, aim)
	pose += data.viewmodel_sprint_offset * _sprint_blend
	pose.y -= data.viewmodel_reload_drop * _reload_blend
	# 꺼내는/집어넣는 중에는 화면 아래로 내려간다.
	pose.y -= data.viewmodel_reload_drop * 2.5 * (1.0 - weapon.equip_blend)
	pose.z += data.viewmodel_kick_back * _kick
	pose.x += _sway.x * hip_weight
	pose.y -= _sway.y * hip_weight
	position = pose

	var tilt: Vector3 = data.viewmodel_sprint_tilt * _sprint_blend
	tilt.x += data.viewmodel_kick_pitch * _kick
	tilt.z += data.viewmodel_reload_tilt * _reload_blend
	tilt.x -= data.viewmodel_reload_tilt * (1.0 - weapon.equip_blend)
	rotation_degrees = tilt

	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and muzzle_flash != null:
			muzzle_flash.visible = false


func _on_fired() -> void:
	_kick = minf(_kick + 1.0, 2.0)
	if muzzle_flash != null and not Settings.reduce_flashes:
		muzzle_flash.visible = true
		muzzle_flash.rotation.z = weapon.rng.randf() * TAU
		muzzle_flash.scale = Vector3.ONE * weapon.rng.randf_range(0.8, 1.25)
		_flash_timer = weapon.data.muzzle_flash_time
	if eject_point != null and weapon.data.ejects_casing and is_visible_in_tree():
		var out: Vector3 = eject_point.global_transform.basis.x + eject_point.global_transform.basis.y * 0.6
		EventBus.casing_ejected.emit(eject_point.global_transform, out)


func _on_shot_traced(to: Vector3) -> void:
	if muzzle_flash != null and is_visible_in_tree():
		EventBus.tracer_fired.emit(muzzle_flash.global_position, to)
