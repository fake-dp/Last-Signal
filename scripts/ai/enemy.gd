class_name Enemy
extends CharacterBody3D
## 감염자 공통 AI: 상태 기계(추적 → 공격 → 휘청 → 사망) + NavigationAgent3D 길 찾기.
## EnemyPool 이 activate/deactivate 로 재사용한다. 수치는 EnemyData.
## 대기(IDLE) 상태에서는 시야·총성·피격으로 목표를 알아채면 추적으로 넘어간다(잠입 국면).

enum State { INACTIVE, IDLE, CHASE, ATTACK, STAGGER, DEAD, ABILITY }

const ACTIVE_GROUP: StringName = &"active_enemies"

signal died(enemy: Enemy, info: DamageInfo)
## 시체가 사라져 풀로 돌아갈 준비가 됐다.
signal finished(enemy: Enemy)

@export var data: EnemyData

var state: State = State.INACTIVE
var target: Node3D = null
## 대기 중 경계 정도(0~1). 1이 되면 발각.
var detection: float = 0.0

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
var _target_radius: float = 0.0
var _sight_query: PhysicsRayQueryParameters3D
var _exploded: bool = false
var _scream_cooldown: float = 0.0
var _growl_timer: float = 0.0
var _animator: BodyAnimator

@onready var health: HealthComponent = $HealthComponent
@onready var _agent: NavigationAgent3D = $NavigationAgent3D
@onready var _visual: Node3D = $Visual


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	_body_layer = collision_layer
	_body_mask = collision_mask
	_material = StandardMaterial3D.new()
	_material.albedo_color = data.color
	var accent: StandardMaterial3D = StandardMaterial3D.new()
	accent.albedo_color = data.accent_color
	for child: Node in _visual.get_children():
		if child is MeshInstance3D:
			var is_accent: bool = child.name.begins_with("Armor") or child.name.begins_with("Tumor")
			(child as MeshInstance3D).material_override = accent if is_accent else _material
	if data.dress_model:
		BodyModel.dress(_visual, data, _material, accent)
	_animator = BodyAnimator.new(_visual, data)
	health.damaged.connect(_on_damaged)
	health.died.connect(_on_died)
	_sight_query = PhysicsRayQueryParameters3D.new()
	_sight_query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.GATE
	EventBus.noise_emitted.connect(_on_noise_emitted)
	deactivate()


## 풀에서 꺼내 지정 위치에 세운다. idle 이면 목표를 알아챌 때까지 제자리에서 대기한다.
func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	target = new_target
	var radius: Variant = target.get(&"target_radius") if target != null else null
	_target_radius = float(radius) if radius != null else 0.0
	detection = 0.0
	global_position = spawn_position
	velocity = Vector3.ZERO
	if idle:
		rotation = Vector3(0.0, facing_yaw, 0.0)
	elif target != null:
		var to_target: Vector3 = target.global_position - spawn_position
		rotation = Vector3(0.0, atan2(-to_target.x, -to_target.z), 0.0)
	reset_physics_interpolation()
	_visual.rotation = Vector3.ZERO
	_visual.scale = Vector3.ONE
	_animator.reset()
	_material.albedo_color = data.color
	health.setup(data.max_health * GameState.rules().enemy_health_multiplier)
	collision_layer = _body_layer
	collision_mask = _body_mask
	_set_hitboxes_enabled(true)
	_repath_timer = 0.0
	_stagger_immunity = 0.0
	_exploded = false
	_scream_cooldown = data.scream_cooldown * 0.3
	_growl_timer = randf_range(0.5, AudioManager.BANK.growl_interval_max)
	visible = true
	state = State.IDLE if idle else State.CHASE
	add_to_group(ACTIVE_GROUP)
	set_physics_process(true)


## 풀로 돌려보낸다(보이지 않고, 충돌·처리 없음).
func deactivate() -> void:
	state = State.INACTIVE
	target = null
	remove_from_group(ACTIVE_GROUP)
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


## 쓰러져 있고 아직 사라지지 않았다(위생병이 되살릴 수 있다).
func can_be_revived() -> bool:
	return state == State.DEAD and visible


## 쓰러진 자리에서 되살아난다.
func revive(health_ratio: float) -> void:
	if not can_be_revived():
		return
	if _death_tween != null:
		_death_tween.kill()
	_visual.rotation = Vector3.ZERO
	_visual.scale = Vector3.ONE
	health.set_health(health.max_health * health_ratio)
	collision_layer = _body_layer
	collision_mask = _body_mask
	_set_hitboxes_enabled(true)
	_exploded = false
	state = State.CHASE
	add_to_group(ACTIVE_GROUP)
	EventBus.enemy_revived.emit(self)


## 대기 상태에서 목표를 알아챈다.
func alert() -> void:
	if state != State.IDLE:
		return
	state = State.CHASE
	detection = 1.0
	EventBus.enemy_alerted.emit(self)


func _physics_process(delta: float) -> void:
	_stagger_immunity = maxf(_stagger_immunity - delta, 0.0)
	var desired: Vector3 = Vector3.ZERO
	match state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			desired = _process_chase(delta)
			_update_growl(delta)
		State.ATTACK:
			_process_attack(delta)
		State.STAGGER:
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.CHASE
		State.ABILITY:
			desired = _process_ability(delta)
		State.DEAD:
			_animator.update(delta, 0.0, false, false)
			return

	var horizontal: Vector3 = Vector3(velocity.x, 0.0, velocity.z).move_toward(desired, data.acceleration * delta)
	velocity.x = horizontal.x
	velocity.z = horizontal.z
	if not is_on_floor():
		velocity.y -= _gravity * delta
	move_and_slide()
	_animator.update(delta, Vector2(velocity.x, velocity.z).length(), state == State.ATTACK and not _attack_landed, true)


## 쫓아오는 동안 가끔 울음소리를 낸다(가까이 있을 때만) — 소리로 방향을 알 수 있게.
func _update_growl(delta: float) -> void:
	_growl_timer -= delta
	if _growl_timer > 0.0:
		return
	var bank: SoundBank = AudioManager.BANK
	_growl_timer = randf_range(bank.growl_interval_min, bank.growl_interval_max)
	if is_instance_valid(target) and global_position.distance_to(target.global_position) <= bank.growl_max_distance:
		AudioManager.play_at(StringName("%s_growl" % data.sound_set), global_position)


func _process_idle(delta: float) -> void:
	if _can_see_target():
		var distance: float = global_position.distance_to(target.global_position)
		var closeness: float = 1.0 - clampf(distance / data.sight_range, 0.0, 1.0)
		detection += delta / data.detect_time * lerpf(1.0, data.detect_close_multiplier, closeness)
		if detection >= 1.0:
			alert()
	else:
		detection = maxf(detection - data.detect_decay * delta, 0.0)


func _can_see_target() -> bool:
	if not is_instance_valid(target) or data.detect_time <= 0.0:
		return false
	var eye: Vector3 = global_position + Vector3(0.0, 1.5, 0.0)
	var target_point: Vector3 = target.global_position + Vector3(0.0, 1.0, 0.0)
	var to_target: Vector3 = target_point - eye
	var sight: float = data.sight_range * GameState.enemy_sight_multiplier
	if target.get(&"is_crouching") == true:
		sight *= data.sight_crouch_multiplier
	if to_target.length() > sight:
		return false
	var forward: Vector3 = -global_transform.basis.z
	var flat: Vector3 = Vector3(to_target.x, 0.0, to_target.z).normalized()
	if forward.angle_to(flat) > deg_to_rad(data.sight_angle) * 0.5:
		return false
	_sight_query.from = eye
	_sight_query.to = target_point
	return get_world_3d().direct_space_state.intersect_ray(_sight_query).is_empty()


func _on_noise_emitted(noise_position: Vector3, loudness: float) -> void:
	if state == State.IDLE and global_position.distance_to(noise_position) <= loudness:
		alert()


func _process_chase(delta: float) -> Vector3:
	if not is_instance_valid(target):
		return Vector3.ZERO
	var to_target: Vector3 = target.global_position - global_position
	var flat_distance: float = Vector2(to_target.x, to_target.z).length() - _target_radius
	if flat_distance <= data.attack_range and absf(to_target.y) <= data.attack_reach:
		state = State.ATTACK
		_state_timer = data.attack_windup
		_attack_landed = false
		return Vector3.ZERO
	if _try_ability(flat_distance, delta):
		return Vector3.ZERO
	if data.keep_distance > 0.0 and flat_distance <= data.keep_distance and _has_line_of_sight():
		_face(Vector3(to_target.x, 0.0, to_target.z).normalized(), delta)
		return Vector3.ZERO

	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = data.repath_interval
		if flat_distance > data.far_distance:
			_repath_timer *= data.far_repath_multiplier
		_agent.target_position = _chase_destination()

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
	return direction * _move_speed()


func _process_attack(delta: float) -> void:
	if not is_instance_valid(target):
		state = State.CHASE
		return
	var to_target: Vector3 = target.global_position - global_position
	_face(Vector3(to_target.x, 0.0, to_target.z).normalized(), delta)
	_state_timer -= delta
	if not _attack_landed:
		var progress: float = 1.0 - clampf(_state_timer / data.attack_windup, 0.0, 1.0)
		if data.explodes:
			# 위협 신호: 부풀어 오른다.
			_visual.scale = Vector3.ONE * lerpf(1.0, data.swell_scale, progress)
			if _state_timer <= 0.0:
				_explode()
			return
		# 예비 동작: 몸을 앞으로 숙인다(그레이박스 위협 신호).
		_visual.rotation.x = -deg_to_rad(data.attack_lean_angle) * progress
		if _state_timer <= 0.0:
			_attack_landed = true
			_state_timer = data.attack_recovery
			_visual.rotation.x = 0.0
			if data.attack_lunge_speed > 0.0:
				var lunge: Vector3 = Vector3(to_target.x, 0.0, to_target.z).normalized() * data.attack_lunge_speed
				velocity.x = lunge.x
				velocity.z = lunge.z
			if to_target.length() - _target_radius <= data.attack_reach:
				_strike(to_target)
	elif _state_timer <= 0.0:
		_after_attack()


## 추적할 때 향하는 지점. 무리 사냥(하운드)처럼 돌아 들어가는 적이 덮어쓴다.
func _chase_destination() -> Vector3:
	return target.global_position


## 공격 동작이 끝났을 때. 보스는 여기서 빈틈(약점 노출)으로 들어간다.
func _after_attack() -> void:
	state = State.CHASE


## 현재 이동 속도. 보스의 광폭화 등 파생 스크립트가 덮어쓴다.
func _move_speed() -> float:
	return data.move_speed


## 특수 행동(비명 등)을 시작할지 판단한다. 시작했으면 true. 보스 등 파생 스크립트가 덮어쓴다.
func _try_ability(flat_distance: float, delta: float) -> bool:
	if data.scream_scene == null:
		return false
	_scream_cooldown -= delta
	if _scream_cooldown > 0.0 or flat_distance > data.scream_range or not _has_line_of_sight():
		return false
	state = State.ABILITY
	_state_timer = data.scream_windup
	return true


## 특수 행동 진행. 이동하려는 속도를 돌려준다.
func _process_ability(delta: float) -> Vector3:
	_state_timer -= delta
	# 위협 신호: 몸을 뒤로 젖히며 늘어난다.
	var progress: float = 1.0 - clampf(_state_timer / data.scream_windup, 0.0, 1.0)
	_visual.scale = Vector3(1.0, 1.0 + 0.25 * progress, 1.0)
	if _state_timer <= 0.0:
		_visual.scale = Vector3.ONE
		_scream_cooldown = data.scream_cooldown
		EventBus.noise_emitted.emit(global_position, data.scream_range * 2.0)
		EventBus.reinforcements_requested.emit(self, data.scream_scene, data.scream_count)
		state = State.CHASE
	return Vector3.ZERO


func _has_line_of_sight() -> bool:
	if not is_instance_valid(target):
		return false
	_sight_query.from = global_position + Vector3(0.0, 1.5, 0.0)
	_sight_query.to = target.global_position + Vector3(0.0, 1.0, 0.0)
	return get_world_3d().direct_space_state.intersect_ray(_sight_query).is_empty()


## 자폭: 주변에 피해를 주고(다른 적 포함) 위험 구역을 남긴 뒤 죽는다.
func _explode() -> void:
	if _exploded:
		return
	_exploded = true
	var center: Vector3 = global_position
	EventBus.noise_emitted.emit(center, data.explosion_radius * 4.0)
	AudioManager.play_at(&"explosion", center)
	AreaDamage.explode(self, center, data.explosion_radius, data.explosion_damage, data.explosion_edge_damage, self, true, self)
	if data.hazard != null:
		EventBus.hazard_requested.emit(data.hazard, center)
	if health.is_alive():
		var info: DamageInfo = DamageInfo.new()
		info.amount = health.current_health + 1.0
		info.source = self
		health.apply_damage(info)


func _strike(to_target: Vector3) -> void:
	AudioManager.play_at(StringName("%s_attack" % data.sound_set), global_position)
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
	alert()
	_material.albedo_color = data.hit_color
	if _flash_tween != null:
		_flash_tween.kill()
	_flash_tween = create_tween()
	_flash_tween.tween_property(_material, ^"albedo_color", data.color, data.flash_time)

	var heavy: bool = info.amount >= data.stagger_damage or info.zone == Hitbox.Zone.HEAD
	# stagger_time 이 0인 적(보스)은 휘청이지 않는다.
	if heavy and data.stagger_time > 0.0 and is_alive() and _stagger_immunity <= 0.0:
		state = State.STAGGER
		_state_timer = data.stagger_time
		_stagger_immunity = data.stagger_time + data.stagger_immunity
		_visual.rotation.x = 0.0


func _on_died(info: DamageInfo) -> void:
	state = State.DEAD
	remove_from_group(ACTIVE_GROUP)
	_visual.scale = Vector3.ONE
	if data.explodes_on_death:
		_explode.call_deferred()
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
