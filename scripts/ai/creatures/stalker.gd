class_name Stalker
extends Enemy
## 실험체 "스토커": 거의 보이지 않는 채로 다가와 멀리서 뛰어든다.
## 가까이 오거나, 맞거나, 손전등 빛에 들어오면 모습이 드러난다.

enum Leap { NONE, WINDUP, AIRBORNE }

var leap: Leap = Leap.NONE
## 현재 불투명도(1 = 완전히 보임).
var alpha: float = 1.0

var _reveal_timer: float = 0.0
var _leap_cooldown: float = 0.0
var _leap_velocity: Vector3 = Vector3.ZERO


func _ready() -> void:
	super._ready()
	_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA


func creature_data() -> CreatureData:
	return data as CreatureData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	leap = Leap.NONE
	_reveal_timer = 0.0
	_leap_cooldown = creature_data().leap_cooldown * 0.5
	alpha = creature_data().cloak_alpha
	_apply_alpha()


func is_cloaked() -> bool:
	return alpha < 0.5


func _physics_process(delta: float) -> void:
	super._physics_process(delta)
	_reveal_timer = maxf(_reveal_timer - delta, 0.0)
	var creature: CreatureData = creature_data()
	var wanted: float = 1.0 if _should_be_visible() else creature.cloak_alpha
	alpha = move_toward(alpha, wanted, creature.cloak_fade_speed * delta)
	_apply_alpha()


func _apply_alpha() -> void:
	var color: Color = _material.albedo_color
	color.a = alpha
	_material.albedo_color = color


func _should_be_visible() -> bool:
	if state == State.DEAD or state == State.ATTACK or state == State.STAGGER or leap != Leap.NONE or _reveal_timer > 0.0:
		return true
	if not is_instance_valid(target):
		return false
	var creature: CreatureData = creature_data()
	var distance: float = global_position.distance_to(target.global_position)
	return distance <= creature.reveal_distance or _lit_by_flashlight(distance)


## 플레이어의 손전등이 켜져 있고 그 빛 원뿔 안에 있는가.
func _lit_by_flashlight(distance: float) -> bool:
	var creature: CreatureData = creature_data()
	if distance > creature.flashlight_reveal_range:
		return false
	# 플레이어 스크립트를 직접 참조하지 않는다(카탈로그 → 적 씬 → 플레이어의 순환 참조를 피한다).
	var light: Node3D = target.get(&"flashlight") as Node3D
	if light == null or light.get(&"is_on") != true:
		return false
	var to_self: Vector3 = (global_position + Vector3(0.0, 0.8, 0.0) - light.global_position).normalized()
	if (-light.global_transform.basis.z).angle_to(to_self) > deg_to_rad(creature.flashlight_reveal_angle) * 0.5:
		return false
	return _has_line_of_sight()


func _try_ability(flat_distance: float, delta: float) -> bool:
	var creature: CreatureData = creature_data()
	_leap_cooldown -= delta
	if _leap_cooldown > 0.0 or creature.leap_time <= 0.0:
		return false
	if flat_distance < creature.leap_min_distance or flat_distance > creature.leap_max_distance or not _has_line_of_sight():
		return false
	state = State.ABILITY
	leap = Leap.WINDUP
	_state_timer = creature.leap_windup
	return true


func _process_ability(delta: float) -> Vector3:
	var creature: CreatureData = creature_data()
	_state_timer -= delta
	match leap:
		Leap.WINDUP:
			# 위협 신호: 웅크린다(이때 모습이 드러난다).
			var progress: float = 1.0 - clampf(_state_timer / creature.leap_windup, 0.0, 1.0)
			_visual.scale = Vector3(1.0, 1.0 - 0.4 * progress, 1.0)
			if not is_instance_valid(target):
				_end_leap()
				return Vector3.ZERO
			var to_target: Vector3 = target.global_position - global_position
			_face(Vector3(to_target.x, 0.0, to_target.z).normalized(), delta)
			if _state_timer <= 0.0:
				_visual.scale = Vector3.ONE
				leap = Leap.AIRBORNE
				_state_timer = creature.leap_time
				_leap_velocity = Vector3(to_target.x, 0.0, to_target.z) / creature.leap_time
				velocity = _leap_velocity
				velocity.y = to_target.y / creature.leap_time + 0.5 * _gravity * creature.leap_time
		Leap.AIRBORNE:
			# 공중에서는 뛴 방향 그대로 날아간다.
			velocity.x = _leap_velocity.x
			velocity.z = _leap_velocity.z
			var landed: bool = is_on_floor() and _state_timer < creature.leap_time * 0.5
			if _state_timer <= 0.0 or landed:
				if is_instance_valid(target) and global_position.distance_to(target.global_position) <= creature.leap_hit_radius:
					var info: DamageInfo = DamageInfo.new()
					info.amount = creature.leap_damage
					info.direction = _leap_velocity.normalized()
					info.hit_position = target.global_position
					info.source = self
					target.call(&"take_damage", info)
				_end_leap()
				return Vector3.ZERO
			return _leap_velocity
		_:
			_end_leap()
	return Vector3.ZERO


func _end_leap() -> void:
	leap = Leap.NONE
	_visual.scale = Vector3.ONE
	_leap_cooldown = creature_data().leap_cooldown
	_reveal_timer = creature_data().reveal_time
	velocity.x = 0.0
	velocity.z = 0.0
	state = State.CHASE


func _on_damaged(info: DamageInfo) -> void:
	_reveal_timer = creature_data().reveal_time
	# 도약 중에는 휘청여도 도약 상태를 끝까지 정리한다.
	var was_leaping: bool = leap != Leap.NONE
	super._on_damaged(info)
	if was_leaping and state == State.STAGGER:
		leap = Leap.NONE
		_visual.scale = Vector3.ONE
		_leap_cooldown = creature_data().leap_cooldown


func _on_died(info: DamageInfo) -> void:
	leap = Leap.NONE
	alpha = 1.0
	_apply_alpha()
	super._on_died(info)
