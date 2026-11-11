class_name Breacher
extends Enemy
## 실험체 "브리처": 몸을 낮췄다가 일직선으로 돌진한다. 벽에 부딪히면 잠시 멈춘다(반격할 틈).
## 약한 벽(BreachWall) 뒤에서 나타나면 그 벽을 뚫고 나온다.

enum Special { NONE, CHARGE_WINDUP, CHARGING, WALL_STUN }

var special: Special = Special.NONE

var _charge_cooldown: float = 0.0
var _charge_direction: Vector3 = Vector3.ZERO
var _charge_hit: bool = false
## 뚫고 나올 벽. 돌진이 이 벽을 지날 때까지는 부딪혀도 멈추지 않는다.
var _breach_target: BreachWall = null


func creature_data() -> CreatureData:
	return data as CreatureData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	special = Special.NONE
	_breach_target = null
	_charge_cooldown = creature_data().charge_cooldown * 0.5
	if not idle:
		_try_emerge()


func alert() -> void:
	var was_idle: bool = state == State.IDLE
	super.alert()
	if was_idle and state == State.CHASE:
		_try_emerge()


func is_stunned() -> bool:
	return special == Special.WALL_STUN


## 가까이에 멀쩡한 약한 벽이 있으면 그 벽을 향해 돌진을 시작한다.
func _try_emerge() -> void:
	var creature: CreatureData = creature_data()
	var nearest: BreachWall = null
	var nearest_distance: float = creature.breach_search_radius
	for node: Node in get_tree().get_nodes_in_group(BreachWall.GROUP):
		var wall: BreachWall = node
		if wall.is_broken:
			continue
		var distance: float = global_position.distance_to(wall.global_position)
		if distance <= nearest_distance:
			nearest_distance = distance
			nearest = wall
	if nearest == null:
		return
	_breach_target = nearest
	var to_wall: Vector3 = nearest.global_position - global_position
	_charge_direction = Vector3(to_wall.x, 0.0, to_wall.z).normalized()
	rotation.y = atan2(-_charge_direction.x, -_charge_direction.z)
	state = State.ABILITY
	special = Special.CHARGE_WINDUP
	_state_timer = creature.charge_windup


func _try_ability(flat_distance: float, delta: float) -> bool:
	var creature: CreatureData = creature_data()
	_charge_cooldown -= delta
	if _charge_cooldown > 0.0 or creature.charge_speed <= 0.0:
		return false
	if flat_distance < creature.charge_min_distance or not _has_line_of_sight():
		return false
	state = State.ABILITY
	special = Special.CHARGE_WINDUP
	_state_timer = creature.charge_windup
	return true


func _process_ability(delta: float) -> Vector3:
	var creature: CreatureData = creature_data()
	_state_timer -= delta
	match special:
		Special.CHARGE_WINDUP:
			# 위협 신호: 몸을 뒤로 젖혔다가 숙인다.
			var progress: float = 1.0 - clampf(_state_timer / creature.charge_windup, 0.0, 1.0)
			_visual.rotation.x = deg_to_rad(creature.attack_lean_angle) * (1.0 - progress * 2.0)
			if _breach_target == null and is_instance_valid(target):
				var to_target: Vector3 = target.global_position - global_position
				_charge_direction = Vector3(to_target.x, 0.0, to_target.z).normalized()
				_face(_charge_direction, delta)
			if _state_timer <= 0.0:
				special = Special.CHARGING
				_state_timer = creature.charge_max_time
				_charge_hit = false
		Special.CHARGING:
			velocity.x = _charge_direction.x * creature.charge_speed
			velocity.z = _charge_direction.z * creature.charge_speed
			if not _charge_hit and is_instance_valid(target) \
					and global_position.distance_to(target.global_position) <= creature.charge_hit_radius:
				_charge_hit = true
				var info: DamageInfo = DamageInfo.new()
				info.amount = creature.charge_damage
				info.direction = _charge_direction
				info.hit_position = target.global_position
				info.source = self
				target.call(&"take_damage", info)
			if _break_walls_in_path():
				return _charge_direction * creature.charge_speed
			if is_on_wall() and get_wall_normal().dot(-_charge_direction) > 0.5:
				_stop(Special.WALL_STUN, creature.wall_stun_time)
			elif _state_timer <= 0.0:
				_finish()
			else:
				return _charge_direction * creature.charge_speed
		Special.WALL_STUN:
			_visual.rotation.x = -deg_to_rad(creature.attack_lean_angle)
			if _state_timer <= 0.0:
				_finish()
		_:
			_finish()
	return Vector3.ZERO


## 방금 부딪힌 것이 약한 벽이면 부순다. 부쉈으면 true(돌진을 계속한다).
func _break_walls_in_path() -> bool:
	var broke: bool = false
	for i: int in get_slide_collision_count():
		var wall: BreachWall = get_slide_collision(i).get_collider() as BreachWall
		if wall != null and not wall.is_broken:
			wall.break_open()
			broke = true
			if wall == _breach_target:
				_breach_target = null
				# 뚫고 나온 뒤에는 조금만 더 미끄러지고 멈춘다.
				_state_timer = minf(_state_timer, creature_data().charge_max_time * 0.2)
	return broke


func _stop(kind: Special, seconds: float) -> void:
	special = kind
	_state_timer = seconds
	velocity.x = 0.0
	velocity.z = 0.0


func _finish() -> void:
	special = Special.NONE
	_breach_target = null
	_visual.rotation.x = 0.0
	_charge_cooldown = creature_data().charge_cooldown
	state = State.CHASE


func _on_died(info: DamageInfo) -> void:
	special = Special.NONE
	_breach_target = null
	super._on_died(info)
