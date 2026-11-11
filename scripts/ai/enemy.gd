class_name Enemy
extends CharacterBody3D
## 감염자 공통 AI: 상태 기계(추적 → 공격 → 휘청 → 사망) + NavigationAgent3D 길 찾기.
## EnemyPool 이 activate/deactivate 로 재사용한다. 수치는 EnemyData.
## 잠입용 Idle/Alert(시야·소리 감지)는 M7에서 추가한다 — 지금은 생성 즉시 목표를 쫓는다.

enum State { INACTIVE, CHASE, ATTACK, STAGGER, DEAD }

signal died(enemy: Enemy, info: DamageInfo)
## 시체가 사라져 풀로 돌아갈 준비가 됐다.
signal finished(enemy: Enemy)

@export var data: EnemyData

var state: State = State.INACTIVE
var target: Node3D = null

var _material: StandardMaterial3D
var _gravity: float = 0.0
var _repath_timer: float = 0.0
var _state_timer: float = 0.0
var _attack_landed: bool = false
var _stagger_immunity: float = 0.0
var _body_layer: int = 0
var _body_mask: int = 0
var _flash_tween: Tween
var _death_tween: Tween

@onready var health: HealthComponent = $HealthComponent
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _visual: Node3D = $Visual


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	_body_layer = collision_layer
	_body_mask = collision_mask
	_material = StandardMaterial3D.new()
	_material.albedo_color = data.color
	for child: Node in _visual.get_children():
		if child is MeshInstance3D:
			(child as MeshInstance3D).material_override = _material
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	deactivate()


## 풀에서 꺼내 지정 위치에 세운다.
func activate(spawn_position: Vector3, new_target: Node3D) -> void:
	target = new_target
	global_position = spawn_position
	velocity = Vector3.ZERO
	if target != null:
		var to_target: Vector3 = target.global_position - spawn_position
		rotation = Vector3(0.0, atan2(-to_target.x, -to_target.z), 0.0)
	reset_physics_interpolation()
	_visual.rotation = Vector3.ZERO
	_visual.scale = Vector3.ONE
	_material.albedo_color = data.color
	health.setup(data.max_health)
	collision_layer = _body_layer
	collision_mask = _body_mask
	_set_hitboxes_enabled(true)
	_repath_timer = 0.0
	_stagger_immunity = 0.0
	visible = true
	state = State.CHASE
	set_physics_process(true)


## 풀로 돌려보낸다(보이지 않고, 충돌·처리 없음).
func deactivate() -> void:
	state = State.INACTIVE
	target = null
	visible = false
	collision_layer = 0
	collision_mask = 0
	_set_hitboxes_enabled(false)
	set_physics_process(false)
	if _death_tween != null:
		_death_tween.kill()
	if _flash_tween != null:
		_flash_tween.kill()


func is_alive() -> bool:
	return state != State.INACTIVE and state != State.DEAD


func _physics_process(delta: float) -> void:
	_stagger_immunity = maxf(_stagger_immunity - delta, 0.0)
	var desired: Vector3 = Vector3.ZERO
	match state:
		State.CHASE:
			desired = _process_chase(delta)
		State.ATTACK:
			_process_attack(delta)
		State.STAGGER:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.CHASE
		State.DEAD:
			return

	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(desired, data.acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()


func _process_chase(delta: float) -> Vector3:
	if not is_instance_valid(target):
		return Vector3.ZERO
	var to_target: Vector3 = target.global_position - global_position
	var flat_distance: float = Vector2(to_target.x, to_target.z).length()
	if flat_distance <= data.attack_range and absf(to_target.y) <= data.attack_reach:
		state = State.ATTACK
		_state_timer = data.attack_windup
		_attack_landed = false
		return Vector3.ZERO

	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = data.repath_interval
		if flat_distance > data.far_distance:
			_repath_timer *= data.far_repath_multiplier
		_agent.target_position = target.global_position

	# 내비게이션 맵이 아직 동기화되지 않았으면 기다린다.
	if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO
	var next: Vector3 = _agent.get_next_path_position()
	var direction: Vector3 = next - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		# 경로 끝에 왔는데 아직 닿지 않았다면 직접 다가간다.
		direction = Vector3(to_target.x, 0.0, to_target.z)
	direction = direction.normalized()
	_face(direction, delta)
	return direction * data.move_speed


func _process_attack(delta: float) -> void:
	if not is_instance_valid(target):
		state = State.CHASE
		return
	var to_target: Vector3 = target.global_position - global_position
	_face(Vector3(to_target.x, 0.0, to_target.z).normalized(), delta)
	_state_timer -= delta
	if not _attack_landed:
		# 예비 동작: 몸을 앞으로 숙인다(그레이박스 위협 신호).
		_visual.rotation.x = -deg_to_rad(data.attack_lean_angle) * (1.0 - clampf(_state_timer / data.attack_windup, 0.0, 1.0))
		if _state_timer <= 0.0:
			_attack_landed = true
			_state_timer = data.attack_recovery
			_visual.rotation.x = 0.0
			if to_target.length() <= data.attack_reach:
				_strike(to_target)
	elif _state_timer <= 0.0:
		state = State.CHASE


func _strike(to_target: Vector3) -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = data.attack_damage
	info.direction = to_target.normalized()
	info.hit_position = target.global_position
	info.source = self
	if target.has_method(&"take_damage"):
		target.call(&"take_damage", info)


func _face(direction: Vector3, delta: float) -> void:
	if direction.length_squared() < 0.0001:
		return
	var wanted: float = atan2(-direction.x, -direction.z)
	rotation.y = rotate_toward(rotation.y, wanted, data.turn_speed * delta)


func _on_damaged(info: DamageInfo) -> void:
	_material.albedo_color = data.hit_color
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_material, ^"albedo_color", data.color, data.flash_time)

	var heavy: bool = info.amount >= data.stagger_damage or info.zone == Hitbox.Zone.HEAD
	if heavy and is_alive() and _stagger_immunity <= 0.0:
		state = State.STAGGER
		_state_timer = data.stagger_time
		_stagger_immunity = data.stagger_time + data.stagger_immunity
		_visual.rotation.x = 0.0


func _on_died(info: DamageInfo) -> void:
	state = State.DEAD
	velocity = Vector3.ZERO
	collision_layer = 0
	collision_mask = 0
	_set_hitboxes_enabled(false)
	died.emit(self, info)
	EventBus.enemy_died.emit(self, info)

	if _death_tween != null:
		_death_tween.kill()
	_death_tween = create_tween()
	_death_tween.tween_property(_visual, ^"rotation:x", PI * 0.5, data.fall_time).set_ease(Tween.EASE_IN)
	_death_tween.tween_interval(data.corpse_time)
	_death_tween.tween_property(_visual, ^"scale", Vector3.ONE * 0.01, data.fade_time)
	_death_tween.tween_callback(_on_corpse_finished)


func _on_corpse_finished() -> void:
	finished.emit(self)


func _set_hitboxes_enabled(enabled: bool) -> void:
	for child: Node in _visual.get_children():
		if child is Hitbox:
			(child as Hitbox).set_enabled(enabled)
