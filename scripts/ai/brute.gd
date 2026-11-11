class_name Brute
extends Enemy
## 1장 보스 "브루트": 거대 변이체. 앞은 거의 피해를 받지 않고 등의 종양이 약점이다.
## 휘두른 뒤·돌진 뒤에 멈춰 등을 드러낸다. 돌진을 기둥이나 벽으로 유도하면 오래 기절한다.

enum Special { NONE, EXPOSED, CHARGE_WINDUP, CHARGING, WALL_STUN }

var phase: int = 0
var special: Special = Special.NONE

var _charge_cooldown: float = 0.0
var _summon_cooldown: float = 0.0
var _charge_direction: Vector3 = Vector3.ZERO
var _charge_hit: bool = false


func _ready() -> void:
	super._ready()
	health.health_changed.connect(_on_health_changed)
	health.died.connect(_on_boss_died)


func boss_data() -> BruteData:
	return data as BruteData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	phase = 0
	special = Special.NONE
	super.activate(spawn_position, new_target, idle, facing_yaw)
	_charge_cooldown = boss_data().charge_cooldown
	_summon_cooldown = boss_data().summon_cooldown * 0.5


func is_exposed() -> bool:
	return special == Special.EXPOSED or special == Special.WALL_STUN


func _move_speed() -> float:
	var boss: BruteData = boss_data()
	return boss.move_speed * (boss.enrage_speed_multiplier if phase >= boss.enrage_from_phase else 1.0)


func _try_ability(flat_distance: float, delta: float) -> bool:
	var boss: BruteData = boss_data()
	_charge_cooldown -= delta
	_summon_cooldown -= delta
	if phase >= boss.enrage_from_phase and _summon_cooldown <= 0.0 and boss.summon_scene != null:
		_summon_cooldown = boss.summon_cooldown
		EventBus.reinforcements_requested.emit(self, boss.summon_scene, boss.summon_count)
	if phase >= boss.charge_from_phase and _charge_cooldown <= 0.0 \
			and flat_distance >= boss.charge_min_distance and _has_line_of_sight():
		state = State.ABILITY
		special = Special.CHARGE_WINDUP
		_state_timer = boss.charge_windup
		return true
	return false


func _process_ability(delta: float) -> Vector3:
	var boss: BruteData = boss_data()
	_state_timer -= delta
	match special:
		Special.CHARGE_WINDUP:
			# 위협 신호: 몸을 뒤로 젖혔다가 숙인다.
			var progress: float = 1.0 - clampf(_state_timer / boss.charge_windup, 0.0, 1.0)
			_visual.rotation.x = deg_to_rad(boss.attack_lean_angle) * (1.0 - progress * 2.0)
			if is_instance_valid(target):
				var to_target: Vector3 = target.global_position - global_position
				_face(Vector3(to_target.x, 0.0, to_target.z).normalized(), delta)
				if _state_timer <= 0.0:
					_charge_direction = Vector3(to_target.x, 0.0, to_target.z).normalized()
					special = Special.CHARGING
					_state_timer = boss.charge_max_time
					_charge_hit = false
		Special.CHARGING:
			velocity.x = _charge_direction.x * boss.charge_speed
			velocity.z = _charge_direction.z * boss.charge_speed
			if not _charge_hit and is_instance_valid(target) \
					and global_position.distance_to(target.global_position) <= boss.charge_hit_radius:
				_charge_hit = true
				_hit_target(boss.charge_damage, _charge_direction)
			if is_on_wall() and get_wall_normal().dot(-_charge_direction) > 0.5:
				_enter_exposed(Special.WALL_STUN, boss.wall_stun_time)
			elif _state_timer <= 0.0:
				_enter_exposed(Special.EXPOSED, _exposed_time())
			else:
				return _charge_direction * boss.charge_speed
		Special.EXPOSED, Special.WALL_STUN:
			# 앞으로 숙여 등의 종양을 드러낸다.
			_visual.rotation.x = -deg_to_rad(boss.attack_lean_angle)
			if _state_timer <= 0.0:
				_visual.rotation.x = 0.0
				special = Special.NONE
				_charge_cooldown = boss.charge_cooldown
				state = State.CHASE
	return Vector3.ZERO


func _after_attack() -> void:
	_enter_exposed(Special.EXPOSED, _exposed_time())


func _enter_exposed(kind: Special, seconds: float) -> void:
	state = State.ABILITY
	special = kind
	_state_timer = seconds
	velocity.x = 0.0
	velocity.z = 0.0


func _exposed_time() -> float:
	var times: PackedFloat32Array = boss_data().exposed_time
	return times[mini(phase, times.size() - 1)] if not times.is_empty() else 0.0


func _hit_target(amount: float, direction: Vector3) -> void:
	var info: DamageInfo = DamageInfo.new()
	info.amount = amount
	info.direction = direction
	info.hit_position = target.global_position
	info.source = self
	if target.has_method(&"take_damage"):
		target.call(&"take_damage", info)


func _on_health_changed(current: float, maximum: float) -> void:
	if state == State.INACTIVE:
		return
	EventBus.boss_health_changed.emit(data.display_name, current, maximum)
	var ratio: float = current / maximum if maximum > 0.0 else 0.0
	var new_phase: int = 0
	for threshold: float in boss_data().phase_thresholds:
		if ratio <= threshold:
			new_phase += 1
	if new_phase > phase:
		phase = new_phase
		EventBus.boss_phase_changed.emit(phase)


func _on_boss_died(_info: DamageInfo) -> void:
	special = Special.NONE
	EventBus.boss_defeated.emit()
