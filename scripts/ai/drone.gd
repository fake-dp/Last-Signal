class_name Drone
extends Soldier
## 정찰·공격 드론: 길을 따르지 않고 목표 주변 상공을 맴돌며 쏜다. 체력이 낮아 사격으로 격추한다.

var _orbit_angle: float = 0.0


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position + Vector3(0.0, soldier_data().hover_height, 0.0), new_target, idle, facing_yaw)
	_orbit_angle = randf() * TAU


func _physics_process(delta: float) -> void:
	if state == State.DEAD:
		# 격추: 떨어진다.
		velocity.y -= _gravity * delta
		move_and_slide()
		return
	if state != State.CHASE or not is_instance_valid(target):
		if state == State.IDLE:
			_process_idle(delta)
		return
	var soldier: SoldierData = soldier_data()
	_update_flash(delta)
	_tactic_timer -= delta
	_orbit_angle += delta * 0.5
	var hover: Vector3 = target.global_position + Vector3(cos(_orbit_angle) * soldier.orbit_radius, soldier.hover_height, sin(_orbit_angle) * soldier.orbit_radius)
	var wanted: Vector3 = (hover - global_position).limit_length(1.0) * soldier.move_speed
	velocity = velocity.move_toward(wanted, soldier.acceleration * delta)
	_face_target(delta)
	move_and_slide()

	match tactic:
		Tactic.AIM:
			if _tactic_timer <= 0.0:
				tactic = Tactic.FIRE
				_burst_left = soldier.burst_size
				_shot_timer = 0.0
		Tactic.FIRE:
			_shot_timer -= delta
			if _shot_timer <= 0.0 and _burst_left > 0:
				_fire_shot()
				_burst_left -= 1
				_shot_timer = soldier.shot_interval
			if _burst_left <= 0:
				ammo = soldier.magazine
				tactic = Tactic.MOVE
				_tactic_timer = soldier.hide_time
		_:
			if _tactic_timer <= 0.0 and _sees_target() \
					and global_position.distance_to(target.global_position) <= soldier.weapon_range:
				_begin_aim()


func _eye() -> Vector3:
	return global_position


func _on_died(info: DamageInfo) -> void:
	super._on_died(info)
	# 떨어지는 동안 지형과는 부딪힌다.
	collision_mask = PhysicsLayers.WORLD
	set_physics_process(true)
