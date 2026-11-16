class_name PlayerController
extends CharacterBody3D
## 1인칭 플레이어 이동: 걷기/질주/앉기/슬라이딩/점프/기울이기.
## 몸(CharacterBody3D)은 회전하지 않고, 시점은 look_yaw/look_pitch 로 따로 가진다.
## Head는 top_level + 물리 보간 끔 상태로 매 렌더 프레임 직접 갱신한다 (60Hz 물리와 무관하게 부드러운 시점).

signal jumped
signal landed(fall_speed: float)
signal slide_started
signal slide_ended
## 시점이 돌아간 양(도). 뷰모델 흔들림용.
signal looked(delta_degrees: Vector2)

@export var movement: PlayerMovementData
@export var stats: PlayerStatsData
## 비어 있지 않으면 프로필의 장비 대신 이 무기 id 들을 든다(사격장·테스트). 순서대로 1번, 2번, …
@export var loadout_override: Array[StringName] = []

## 시점 방향(라디안).
var look_yaw: float = 0.0
var look_pitch: float = 0.0
var is_sprinting: bool = false
var is_crouching: bool = false
var is_sliding: bool = false
## 조작 가능 여부: 잠겨 있지 않고 살아 있을 때.
var controls_active: bool:
	get:
		return not input_locked and health != null and health.is_alive()
## 브리핑·결과·일시정지 화면 동안 조작을 잠근다.
var input_locked: bool = false
## 조준 정도(0~1)와 그에 따른 이동 속도 배율. 무기 쪽에서 넣어준다.
var aim_blend: float = 0.0
var aim_move_multiplier: float = 1.0

var _capsule: CapsuleShape3D
var _current_height: float = 0.0
var _visual_height: float = 0.0
var _lean: float = 0.0
var _lean_input: float = 0.0
var _lean_limit: float = 0.0
var _slide_direction: Vector3 = Vector3.ZERO
var _slide_time: float = 0.0
var _slide_cooldown: float = 0.0
var _crouch_was_held: bool = false
var _crouch_latched: bool = false
var _step_distance: float = 0.0
var _jump_was_held: bool = false
var _was_on_floor: bool = true
var _gravity: float = 0.0
var _lean_query: PhysicsRayQueryParameters3D

@onready var health: HealthComponent = $HealthComponent
@onready var vitals: PlayerVitals = $Vitals
@onready var weapon_handler: PlayerWeaponHandler = $Head/CameraRig/Camera3D/WeaponHandler
@onready var thrower: PlayerThrower = $Head/CameraRig/Camera3D/Thrower
@onready var flashlight: PlayerFlashlight = $Head/CameraRig/Camera3D/Flashlight
@onready var camera: Camera3D = $Head/CameraRig/Camera3D
@onready var camera_rig: CameraRig = $Head/CameraRig
@onready var _collision: CollisionShape3D = $CollisionShape3D
@onready var _ceiling_cast: ShapeCast3D = $CeilingCast
@onready var _head: Node3D = $Head


func _ready() -> void:
	# 장착한 특성을 반영한 수치(사본)를 쓴다.
	stats = PlayerProfile.build_player_stats(stats)
	movement = PlayerProfile.build_player_movement(movement)
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity")) * movement.gravity_scale

	_capsule = CapsuleShape3D.new()
	_capsule.radius = movement.capsule_radius
	_collision.shape = _capsule
	_current_height = movement.stand_height
	_visual_height = _current_height
	_apply_height()

	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = movement.capsule_radius * 0.95
	_ceiling_cast.shape = probe
	_ceiling_cast.position = Vector3(0.0, movement.crouch_height - movement.capsule_radius, 0.0)
	_ceiling_cast.target_position = Vector3(0.0, movement.stand_height - movement.crouch_height, 0.0)
	_ceiling_cast.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.GATE
	_ceiling_cast.enabled = false

	_lean_query = PhysicsRayQueryParameters3D.new()
	_lean_query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.GATE
	_lean_query.exclude = [get_rid()]

	look_yaw = rotation.y
	rotation = Vector3.ZERO
	_head.top_level = true
	_head.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	camera_rig.setup(movement)
	landed.connect(camera_rig.add_landing_impact)
	_update_head(0.0)

	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_died)
	health.setup(stats.max_health)
	vitals.setup(stats, health)
	# HUD 등 다른 노드의 _ready 가 끝난 뒤에 한 번 더 알린다.
	_broadcast_state.call_deferred()
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _unhandled_input(event: InputEvent) -> void:
	if controls_active and event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		apply_look(motion.relative * Settings.mouse_sensitivity * _aim_sensitivity())


## 시점을 돌린다. delta_degrees: x = 오른쪽(+), y = 아래쪽(+) — 마우스 이동과 같은 부호.
func apply_look(delta_degrees: Vector2) -> void:
	var limit: float = deg_to_rad(movement.pitch_limit)
	look_yaw = wrapf(look_yaw - deg_to_rad(delta_degrees.x), -PI, PI)
	look_pitch = clampf(look_pitch - deg_to_rad(delta_degrees.y), -limit, limit)
	looked.emit(delta_degrees)


## 순간이동(체크포인트 복귀·테스트용). 보간 잔상을 없앤다.
func teleport(target_position: Vector3, yaw: float = look_yaw) -> void:
	global_position = target_position
	velocity = Vector3.ZERO
	look_yaw = yaw
	reset_physics_interpolation()
	_update_head(0.0)


## 피해를 받는다 (방탄판 → 체력). 적의 공격이 호출한다.
func take_damage(info: DamageInfo) -> bool:
	info.amount *= GameState.rules().enemy_damage_multiplier
	return vitals.apply_damage(info)


## 체크포인트용 상태 스냅샷(체력·방탄판·모든 무기의 탄약·투척물).
func capture_state() -> Dictionary:
	var ammo: Array[Vector2i] = []
	for held: Weapon in weapon_handler.weapons:
		ammo.append(Vector2i(held.ammo_in_magazine, held.reserve_ammo))
	return {
		"health": health.current_health,
		"armor_plates": vitals.armor_plates,
		"top_plate_health": vitals.top_plate_health,
		"ammo": ammo,
		"throwables": thrower.counts.duplicate(),
	}


## 스냅샷 상태로 되돌리고 지정 위치에 세운다(죽었으면 되살아난다).
func restore_state(state: Dictionary, spawn_position: Vector3, yaw: float) -> void:
	health.set_health(float(state["health"]))
	vitals.restore(int(state["armor_plates"]), float(state["top_plate_health"]))
	var ammo: Array[Vector2i] = state["ammo"]
	for i: int in mini(ammo.size(), weapon_handler.weapons.size()):
		weapon_handler.weapons[i].set_ammo(ammo[i].x, ammo[i].y)
	thrower.set_counts(state["throwables"])
	is_sliding = false
	look_pitch = 0.0
	teleport(spawn_position, yaw)


func current_weapon() -> Weapon:
	return weapon_handler.weapon


func horizontal_speed() -> float:
	return Vector2(velocity.x, velocity.z).length()


## 현재 속도 / 질주 속도 (0~1). 탄 퍼짐 계산용.
func move_factor() -> float:
	return clampf(horizontal_speed() / movement.sprint_speed, 0.0, 1.0)


func current_height() -> float:
	return _current_height


func current_lean() -> float:
	return _lean


func _process(delta: float) -> void:
	if controls_active:
		var stick: Vector2 = Input.get_vector(&"look_left", &"look_right", &"look_up", &"look_down")
		if stick != Vector2.ZERO:
			apply_look(stick * Settings.gamepad_look_speed * _aim_sensitivity() * delta)
	_update_head(delta)
	camera_rig.set_motion(horizontal_speed(), is_on_floor() and not is_sliding)


func _physics_process(delta: float) -> void:
	var input_dir: Vector2 = Vector2.ZERO
	var crouch_held: bool = false
	var jump_held: bool = false
	var sprint_held: bool = false
	_lean_input = 0.0
	if controls_active:
		input_dir = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
		crouch_held = Input.is_action_pressed(&"crouch")
		jump_held = Input.is_action_pressed(&"jump")
		sprint_held = Input.is_action_pressed(&"sprint")
		_lean_input = Input.get_axis(&"lean_left", &"lean_right")
	var crouch_pressed: bool = crouch_held and not _crouch_was_held
	var jump_pressed: bool = jump_held and not _jump_was_held
	_crouch_was_held = crouch_held
	_jump_was_held = jump_held
	# 앉기 토글(접근성): 한 번 눌러 앉고 다시 눌러 일어선다. 점프·질주하면 풀린다.
	if Settings.crouch_toggle and controls_active:
		if crouch_pressed and not (sprint_held and input_dir.y < -0.5):
			_crouch_latched = not _crouch_latched
		if jump_pressed or (sprint_held and input_dir.y < -0.5 and not crouch_pressed):
			_crouch_latched = false
		crouch_held = _crouch_latched or (crouch_held and is_sprinting)
	else:
		_crouch_latched = false

	var on_floor: bool = is_on_floor()
	var wish_dir: Vector3 = Basis(Vector3.UP, look_yaw) * Vector3(input_dir.x, 0.0, input_dir.y)
	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z)
	_slide_cooldown = maxf(_slide_cooldown - delta, 0.0)

	# 슬라이딩: 질주 중 앉기.
	if crouch_pressed and is_sprinting and on_floor and not is_sliding \
			and _slide_cooldown <= 0.0 and horizontal.length() >= movement.slide_min_entry_speed:
		horizontal = _start_slide(horizontal)
	if is_sliding:
		_slide_time += delta
		var slide_speed: float = move_toward(horizontal.length(), 0.0, movement.slide_friction * delta)
		horizontal = _slide_direction * slide_speed
		if slide_speed <= movement.slide_end_speed or _slide_time >= movement.slide_max_duration or not on_floor:
			_end_slide()

	# 앉기: 누르는 동안. 머리 위가 막혀 있으면 계속 앉아 있는다.
	if crouch_held or is_sliding:
		is_crouching = true
	elif is_crouching and _can_stand():
		is_crouching = false

	is_sprinting = sprint_held and not is_crouching and not is_sliding \
			and input_dir.y < -0.5 and aim_blend < 0.5

	if not is_sliding:
		var target_speed: float = movement.walk_speed
		if is_sprinting:
			target_speed = movement.sprint_speed
		elif is_crouching:
			target_speed = movement.crouch_speed
		target_speed *= aim_move_multiplier
		var acceleration: float = movement.air_acceleration
		if on_floor:
			acceleration = movement.ground_deceleration if wish_dir.is_zero_approx() else movement.ground_acceleration
		horizontal = horizontal.move_toward(wish_dir * target_speed, acceleration * delta)

	velocity.x = horizontal.x
	velocity.z = horizontal.z

	if jump_pressed and on_floor and (not is_crouching or is_sliding or _can_stand()):
		if is_sliding:
			_end_slide()
		velocity.y = movement.jump_velocity
		jumped.emit()
	elif not on_floor:
		velocity.y -= _gravity * delta

	_update_height(delta)
	_update_lean_limit()

	var fall_speed: float = -velocity.y
	move_and_slide()
	var on_floor_now: bool = is_on_floor()
	if on_floor_now and not _was_on_floor and fall_speed > 0.0:
		landed.emit(fall_speed)
		if fall_speed >= movement.landing_sound_speed:
			AudioManager.play(&"land")
	# 발소리: 바닥에서 일정 거리를 걸을 때마다.
	if on_floor_now and not is_sliding and movement.footstep_distance > 0.0:
		_step_distance += horizontal_speed() * delta
		if _step_distance >= movement.footstep_distance:
			_step_distance = 0.0
			AudioManager.play(&"footstep")
	_was_on_floor = on_floor_now


## 슬라이딩을 시작하고, 끌어올린 수평 속도를 돌려준다.
func _start_slide(horizontal: Vector3) -> Vector3:
	is_sliding = true
	is_sprinting = false
	_slide_time = 0.0
	_slide_direction = horizontal.normalized()
	slide_started.emit()
	return _slide_direction * maxf(horizontal.length(), movement.slide_boost_speed)


func _end_slide() -> void:
	is_sliding = false
	_slide_cooldown = movement.slide_cooldown
	slide_ended.emit()


func _can_stand() -> bool:
	_ceiling_cast.force_shapecast_update()
	return not _ceiling_cast.is_colliding()


func _update_height(delta: float) -> void:
	var target: float = movement.crouch_height if is_crouching else movement.stand_height
	if is_equal_approx(_current_height, target):
		return
	_current_height = move_toward(_current_height, target, movement.crouch_transition_speed * delta)
	_apply_height()


func _apply_height() -> void:
	_capsule.height = _current_height
	_collision.position.y = _current_height * 0.5


## 기울일 방향에 벽이 있으면 기울이는 거리를 줄인다.
func _update_lean_limit() -> void:
	var blocked: bool = is_sprinting or is_sliding or not is_on_floor()
	if blocked:
		_lean_input = 0.0
	if is_zero_approx(_lean_input):
		return
	var side: Vector3 = Basis(Vector3.UP, look_yaw) * Vector3(signf(_lean_input), 0.0, 0.0)
	var origin: Vector3 = global_position + Vector3(0.0, _current_height - movement.eye_offset, 0.0)
	var reach: float = movement.lean_offset + movement.lean_wall_margin
	_lean_query.from = origin
	_lean_query.to = origin + side * reach
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_lean_query)
	_lean_limit = movement.lean_offset
	if not hit.is_empty():
		var distance: float = origin.distance_to(hit["position"] as Vector3)
		_lean_limit = clampf(distance - movement.lean_wall_margin, 0.0, movement.lean_offset)


func _update_head(delta: float) -> void:
	_visual_height = move_toward(_visual_height, _current_height, movement.crouch_transition_speed * delta)
	_lean = move_toward(_lean, _lean_input, movement.lean_speed * delta)
	var yaw_basis: Basis = Basis(Vector3.UP, look_yaw)
	var base: Vector3 = get_global_transform_interpolated().origin if is_inside_tree() else global_position
	var lean_shift: float = clampf(_lean * movement.lean_offset, -_lean_limit, _lean_limit) if not is_zero_approx(_lean) else 0.0
	_head.global_position = base + Vector3(0.0, _visual_height - movement.eye_offset, 0.0) + yaw_basis.x * lean_shift
	_head.global_rotation = Vector3(look_pitch, look_yaw, -deg_to_rad(movement.lean_angle) * _lean)


func _aim_sensitivity() -> float:
	return lerpf(1.0, Settings.ads_sensitivity_multiplier, aim_blend)


func _on_health_changed(current: float, maximum: float) -> void:
	EventBus.player_health_changed.emit(current, maximum)


func _broadcast_state() -> void:
	health.health_changed.emit(health.current_health, health.max_health)
	vitals.broadcast()


func _on_died(_info: DamageInfo) -> void:
	# 죽으면 조작이 멈춘다(controls_active). 재시작은 스테이지가 처리.
	velocity = Vector3.ZERO
	EventBus.player_died.emit()
