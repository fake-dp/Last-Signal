class_name Soldier
extends Enemy
## 아이언베일 병사: 총을 쏘는 적. 역할(SoldierData.role)에 따라 엄폐·돌격·저격·방패·유탄·위생·드론으로 행동한다.
## - 엄폐: CoverPoint 중 목표에게서 가려지는 자리를 골라 숨었다 내밀며 연사한다. 일부는 측면 자리를 고른다.
## - 분대: 한 명이 목표를 발견하면 주변 병사도 함께 경계한다.
## - 수류탄: 목표가 한자리에 오래 있으면 던진다.

enum Tactic { MOVE, HIDE, AIM, FIRE, RELOAD, REVIVE }

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/weapons/throwable_projectile.tscn")
const EYE_HEIGHT: float = 1.55

var tactic: Tactic = Tactic.MOVE
var cover: CoverPoint = null
var is_flanker: bool = false
var ammo: int = 0

var _tactic_timer: float = 0.0
var _burst_left: int = 0
var _shot_timer: float = 0.0
var _flash_timer: float = 0.0
var _cover_check_timer: float = 0.0
var _grenade_cooldown: float = 0.0
var _target_anchor: Vector3 = Vector3.ZERO
var _target_still_time: float = 0.0
var _aim_lock: Vector3 = Vector3.ZERO
var _revive_target: Enemy = null
var _shot_query: PhysicsRayQueryParameters3D
var _projectile: ThrowableProjectile = null
var _muzzle: MeshInstance3D = null
var _laser: MeshInstance3D = null

static var _flank_counter: int = 0


func _ready() -> void:
	super._ready()
	_muzzle = _visual.get_node_or_null("Muzzle") as MeshInstance3D
	_laser = get_node_or_null("Laser") as MeshInstance3D
	if _laser != null:
		_laser.top_level = true
		_laser.visible = false
	if _muzzle != null:
		_muzzle.visible = false
	_shot_query = PhysicsRayQueryParameters3D.new()
	_shot_query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.GATE | PhysicsLayers.PLAYER
	EventBus.enemy_alerted.connect(_on_enemy_alerted)


func soldier_data() -> SoldierData:
	return data as SoldierData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	var soldier: SoldierData = soldier_data()
	ammo = soldier.magazine
	tactic = Tactic.MOVE
	_release_cover()
	_burst_left = 0
	_grenade_cooldown = soldier.grenade_cooldown * 0.5
	_target_still_time = 0.0
	_revive_target = null
	_visual.position = Vector3.ZERO
	_flank_counter += 1
	is_flanker = soldier.flank_ratio > 0.0 and fmod(_flank_counter * soldier.flank_ratio, 1.0) < soldier.flank_ratio \
			and soldier.role == SoldierData.Role.RIFLE


func deactivate() -> void:
	super.deactivate()
	_release_cover()
	if _laser != null:
		_laser.visible = false


## 지금 몸을 숨기고 있는가(낮춘 상태).
func is_hidden() -> bool:
	return tactic == Tactic.HIDE or tactic == Tactic.RELOAD


func _process_chase(delta: float) -> Vector3:
	if not is_instance_valid(target):
		return Vector3.ZERO
	var soldier: SoldierData = soldier_data()
	_update_flash(delta)
	_track_target_stillness(delta)
	_grenade_cooldown -= delta
	_tactic_timer -= delta

	var desired: Vector3 = Vector3.ZERO
	match tactic:
		Tactic.MOVE:
			if not _try_revive():
				desired = _process_move(delta)
		Tactic.HIDE:
			_set_crouched(true)
			if _try_grenade() or _try_revive():
				pass
			elif _tactic_timer <= 0.0:
				if cover != null and not _cover_still_good():
					_release_cover()
					tactic = Tactic.MOVE
				else:
					_begin_aim()
		Tactic.AIM:
			_set_crouched(false)
			_face_target(delta)
			_update_laser(true)
			if _tactic_timer <= 0.0:
				tactic = Tactic.FIRE
				_burst_left = soldier.burst_size
				_shot_timer = 0.0
		Tactic.FIRE:
			_face_target(delta)
			_shot_timer -= delta
			if _shot_timer <= 0.0 and _burst_left > 0:
				_fire_shot()
				_burst_left -= 1
				_shot_timer = soldier.shot_interval
			if _burst_left <= 0 and _shot_timer <= 0.0:
				_update_laser(false)
				if ammo <= 0:
					tactic = Tactic.RELOAD
					_tactic_timer = soldier.reload_time
				else:
					_after_burst()
		Tactic.RELOAD:
			_set_crouched(true)
			if _tactic_timer <= 0.0:
				ammo = soldier.magazine
				_after_burst()
		Tactic.REVIVE:
			desired = _process_revive(delta)
	return desired


## 이동 중: 역할에 따라 엄폐 지점으로 가거나 목표에게 다가간다.
func _process_move(delta: float) -> Vector3:
	var soldier: SoldierData = soldier_data()
	_set_crouched(false)
	var distance: float = global_position.distance_to(target.global_position)
	var uses_cover: bool = soldier.role in [SoldierData.Role.RIFLE, SoldierData.Role.GRENADIER, SoldierData.Role.MEDIC]

	if soldier.role == SoldierData.Role.SNIPER:
		# 자리를 지킨다. 보이면 조준.
		_face_target(delta)
		# 한 발 쏜 뒤에는 hide_time 만큼 쉬었다가 다시 겨눈다.
		if _tactic_timer <= 0.0 and _sees_target() and distance <= soldier.weapon_range:
			_begin_aim()
		return Vector3.ZERO

	if uses_cover:
		_cover_check_timer -= delta
		if cover == null and _cover_check_timer <= 0.0:
			_cover_check_timer = 1.0
			cover = _pick_cover()
			if cover != null:
				cover.claimed_by = self
		if cover != null:
			if global_position.distance_to(cover.global_position) <= 0.9:
				tactic = Tactic.HIDE
				_tactic_timer = soldier.hide_time * 0.5
				return Vector3.ZERO
			return _navigate_to(cover.global_position, delta)

	# 엄폐 지점이 없거나 돌격형: 교전 거리까지 다가가서 쏜다.
	if distance <= soldier.engage_max and _sees_target():
		if distance <= soldier.engage_min or uses_cover or soldier.role == SoldierData.Role.HEAVY:
			_begin_aim()
			return Vector3.ZERO
		# 돌격형은 쏘면서도 붙는다: 연사 → 이동 → 연사.
		if _tactic_timer <= 0.0:
			_begin_aim()
			return Vector3.ZERO
	return _navigate_to(target.global_position, delta)


func _after_burst() -> void:
	var soldier: SoldierData = soldier_data()
	if cover != null:
		tactic = Tactic.HIDE
		_tactic_timer = soldier.hide_time
	else:
		tactic = Tactic.MOVE
		_tactic_timer = soldier.hide_time


func _begin_aim() -> void:
	tactic = Tactic.AIM
	_tactic_timer = soldier_data().aim_time
	_aim_lock = target.global_position


func _navigate_to(destination: Vector3, delta: float) -> Vector3:
	_repath_timer -= delta
	if _repath_timer <= 0.0:
		_repath_timer = data.repath_interval
		_agent.target_position = destination
	if NavigationServer3D.map_get_iteration_id(_agent.get_navigation_map()) == 0:
		return Vector3.ZERO
	var direction: Vector3 = _agent.get_next_path_position() - global_position
	direction.y = 0.0
	if direction.length_squared() < 0.0001:
		direction = destination - global_position
		direction.y = 0.0
	direction = direction.normalized()
	_face(direction, delta)
	return direction * _move_speed()


func _face_target(delta: float) -> void:
	var to_target: Vector3 = target.global_position - global_position
	_face(Vector3(to_target.x, 0.0, to_target.z).normalized(), delta)


# ---------- 엄폐 ----------

## 목표에게서 가려지고, 교전 거리 안이고, 비어 있는 엄폐 지점 중 가장 좋은 것을 고른다.
func _pick_cover() -> CoverPoint:
	var soldier: SoldierData = soldier_data()
	var best: CoverPoint = null
	var best_score: float = INF
	var to_me: Vector3 = (global_position - target.global_position).normalized()
	for node: Node in get_tree().get_nodes_in_group(CoverPoint.GROUP):
		var point: CoverPoint = node
		if not point.is_free_for(self):
			continue
		var travel: float = global_position.distance_to(point.global_position)
		if travel > soldier.cover_search_radius:
			continue
		var range_to_target: float = point.global_position.distance_to(target.global_position)
		if range_to_target < soldier.engage_min or range_to_target > soldier.engage_max:
			continue
		if not _is_protected(point.global_position):
			continue
		var score: float = travel
		if is_flanker:
			# 측면: 목표에서 본 방향이 지금의 나와 많이 다른 자리를 선호한다.
			var to_point: Vector3 = (point.global_position - target.global_position).normalized()
			score -= (1.0 - to_me.dot(to_point)) * soldier.cover_search_radius
		if score < best_score:
			best_score = score
			best = point
	return best


func _cover_still_good() -> bool:
	var soldier: SoldierData = soldier_data()
	var range_to_target: float = cover.global_position.distance_to(target.global_position)
	return _is_protected(cover.global_position) and range_to_target >= soldier.engage_min * 0.6 \
			and range_to_target <= soldier.engage_max * 1.2


## 그 자리에서 몸을 낮추면 목표에게 보이지 않는가.
func _is_protected(at: Vector3) -> bool:
	_sight_query.from = at + Vector3(0.0, EYE_HEIGHT - soldier_data().crouch_drop, 0.0)
	_sight_query.to = target.global_position + Vector3(0.0, 1.5, 0.0)
	return not get_world_3d().direct_space_state.intersect_ray(_sight_query).is_empty()


func _release_cover() -> void:
	if cover != null and cover.claimed_by == self:
		cover.claimed_by = null
	cover = null


func _set_crouched(crouched: bool) -> void:
	_visual.position.y = -soldier_data().crouch_drop if crouched and cover != null else 0.0


# ---------- 사격 ----------

func _eye() -> Vector3:
	return global_position + Vector3(0.0, EYE_HEIGHT + _visual.position.y, 0.0)


func _sees_target() -> bool:
	_sight_query.from = _eye()
	_sight_query.to = target.global_position + Vector3(0.0, 1.0, 0.0)
	return get_world_3d().direct_space_state.intersect_ray(_sight_query).is_empty()


func _fire_shot() -> void:
	var soldier: SoldierData = soldier_data()
	ammo -= 1
	_flash_timer = soldier.muzzle_flash_time
	if _muzzle != null:
		_muzzle.visible = true
	var origin: Vector3 = _eye()
	EventBus.noise_emitted.emit(origin, soldier.weapon_range)
	AudioManager.play_at(&"enemy_shot", origin)
	var aim_point: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
	if soldier.role == SoldierData.Role.SNIPER:
		# 조준을 시작한 자리에서 충분히 벗어났으면 빗나간다.
		if target.global_position.distance_to(_aim_lock) > soldier.dodge_distance:
			aim_point = _aim_lock + Vector3(0.0, 1.1, 0.0)
	var speed_factor: float = 0.0
	if target.has_method(&"move_factor"):
		speed_factor = float(target.call(&"move_factor"))
	var spread: float = deg_to_rad(soldier.spread + soldier.spread_moving * speed_factor)
	var direction: Vector3 = (aim_point - origin).normalized()
	var basis: Basis = Basis.looking_at(direction, Vector3.UP)
	var angle: float = spread * sqrt(randf())
	var roll: float = randf() * TAU
	direction = (basis * Vector3(sin(angle) * cos(roll), sin(angle) * sin(roll), -cos(angle))).normalized()

	_shot_query.from = origin
	_shot_query.to = origin + direction * soldier.weapon_range
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_shot_query)
	EventBus.tracer_fired.emit(origin, _shot_query.to if hit.is_empty() else (hit["position"] as Vector3))
	if hit.is_empty():
		return
	if hit["collider"] == target:
		var info: DamageInfo = DamageInfo.new()
		info.amount = soldier.shot_damage
		info.direction = direction
		info.hit_position = hit["position"]
		info.distance = origin.distance_to(hit["position"] as Vector3)
		info.source = self
		target.call(&"take_damage", info)
	else:
		EventBus.bullet_impact.emit(hit["position"], hit["normal"], &"default")


func _update_flash(delta: float) -> void:
	if _flash_timer > 0.0:
		_flash_timer -= delta
		if _flash_timer <= 0.0 and _muzzle != null:
			_muzzle.visible = false


## 저격수의 조준선: 총구에서 목표까지 붉은 선.
func _update_laser(on: bool) -> void:
	if _laser == null:
		return
	_laser.visible = on
	if not on:
		return
	var from: Vector3 = _eye()
	var to: Vector3 = target.global_position + Vector3(0.0, 1.1, 0.0)
	var length: float = from.distance_to(to)
	if length < 0.1:
		return
	_laser.global_transform = Transform3D(Basis.looking_at((to - from).normalized(), Vector3.UP).scaled(Vector3(1.0, 1.0, length)), (from + to) * 0.5)


# ---------- 수류탄 ----------

func _track_target_stillness(delta: float) -> void:
	if target.global_position.distance_to(_target_anchor) > 2.0:
		_target_anchor = target.global_position
		_target_still_time = 0.0
	else:
		_target_still_time += delta


func _try_grenade() -> bool:
	var soldier: SoldierData = soldier_data()
	if soldier.grenade == null or _grenade_cooldown > 0.0:
		return false
	var distance: float = global_position.distance_to(target.global_position)
	if distance < soldier.grenade_min_range or distance > soldier.grenade_max_range:
		return false
	if _target_still_time < soldier.grenade_stationary_time:
		return false
	_grenade_cooldown = soldier.grenade_cooldown
	throw_grenade_at(target.global_position)
	_tactic_timer = maxf(_tactic_timer, 0.6)
	return true


## 포물선으로 던진다(벽은 고려하지 않는다).
func throw_grenade_at(destination: Vector3) -> void:
	var soldier: SoldierData = soldier_data()
	if _projectile == null:
		_projectile = PROJECTILE_SCENE.instantiate()
		_projectile.top_level = true
		add_child(_projectile)
	elif _projectile.is_active:
		return
	var origin: Vector3 = global_position + Vector3(0.0, EYE_HEIGHT + 0.3, 0.0)
	var offset: Vector3 = destination - origin
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var flight: float = clampf(flat.length() / soldier.grenade.throw_speed, 0.7, 2.2)
	var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var launch: Vector3 = flat / flight
	launch.y = (offset.y + 0.5 * gravity * flight * flight) / flight
	_projectile.launch(soldier.grenade, origin, launch, self)


# ---------- 위생병 ----------

func _try_revive() -> bool:
	var soldier: SoldierData = soldier_data()
	if soldier.role != SoldierData.Role.MEDIC or soldier.revive_radius <= 0.0:
		return false
	for node: Node in get_parent().get_children():
		var fallen: Enemy = node as Enemy
		if fallen == null or fallen == self or not fallen.can_be_revived() or not (fallen is Soldier):
			continue
		if global_position.distance_to(fallen.global_position) <= soldier.revive_radius:
			_revive_target = fallen
			tactic = Tactic.REVIVE
			_tactic_timer = -1.0
			return true
	return false


func _process_revive(delta: float) -> Vector3:
	if not is_instance_valid(_revive_target) or not _revive_target.can_be_revived():
		_revive_target = null
		tactic = Tactic.MOVE
		return Vector3.ZERO
	_set_crouched(false)
	if global_position.distance_to(_revive_target.global_position) > 1.6:
		_tactic_timer = -1.0
		return _navigate_to(_revive_target.global_position, delta)
	# 곁에 도착: 일정 시간 붙어 있으면 되살린다.
	if _tactic_timer < -0.5:
		_tactic_timer = soldier_data().revive_time
	elif _tactic_timer <= 0.0:
		_revive_target.revive(soldier_data().revive_health_ratio)
		_revive_target = null
		tactic = Tactic.MOVE
	return Vector3.ZERO


# ---------- 분대 ----------

func _on_enemy_alerted(enemy: Node) -> void:
	if state != State.IDLE or enemy == self or not (enemy is Node3D):
		return
	if global_position.distance_to((enemy as Node3D).global_position) <= soldier_data().alert_radius:
		alert()


func _on_died(info: DamageInfo) -> void:
	_release_cover()
	_update_laser(false)
	if _muzzle != null:
		_muzzle.visible = false
	_visual.position = Vector3.ZERO
	super._on_died(info)
