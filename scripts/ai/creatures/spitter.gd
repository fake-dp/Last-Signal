class_name Spitter
extends Enemy
## 실험체 "스피터": 거리를 두고 서서 산성 덩어리를 포물선으로 뱉는다. 떨어진 자리에 산성 웅덩이가 남는다.
## 뱉기 전에 목(Tumor 로 시작하는 조각)이 부풀어 오른다.

var is_spitting: bool = false

var _spit_cooldown: float = 0.0
var _launcher: ProjectileLauncher
var _throat: Node3D = null


func _ready() -> void:
	super._ready()
	_launcher = ProjectileLauncher.new()
	_launcher.name = "ProjectileLauncher"
	add_child(_launcher)
	for child: Node in _visual.get_children():
		if child is MeshInstance3D and child.name.begins_with("Tumor"):
			_throat = child


func creature_data() -> CreatureData:
	return data as CreatureData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	is_spitting = false
	_spit_cooldown = creature_data().spit_cooldown * 0.4
	_set_throat(1.0)


func _try_ability(flat_distance: float, delta: float) -> bool:
	var creature: CreatureData = creature_data()
	_spit_cooldown -= delta
	if _spit_cooldown > 0.0 or creature.spit == null:
		return false
	if flat_distance < creature.spit_min_range or flat_distance > creature.spit_max_range or not _has_line_of_sight():
		return false
	state = State.ABILITY
	is_spitting = true
	_state_timer = creature.spit_windup
	return true


func _process_ability(delta: float) -> Vector3:
	var creature: CreatureData = creature_data()
	_state_timer -= delta
	var progress: float = 1.0 - clampf(_state_timer / creature.spit_windup, 0.0, 1.0)
	_set_throat(lerpf(1.0, creature.spit_swell_scale, progress))
	if is_instance_valid(target):
		var to_target: Vector3 = target.global_position - global_position
		_face(Vector3(to_target.x, 0.0, to_target.z).normalized(), delta)
		if _state_timer <= 0.0:
			_launcher.launch_at(creature.spit, global_position + Vector3(0.0, 1.5, 0.0), target.global_position, self)
	if _state_timer <= 0.0:
		_finish_spit()
	return Vector3.ZERO


func _finish_spit() -> void:
	is_spitting = false
	_spit_cooldown = creature_data().spit_cooldown
	_set_throat(1.0)
	state = State.CHASE


func _set_throat(amount: float) -> void:
	if _throat != null:
		_throat.scale = Vector3.ONE * amount


func _on_damaged(info: DamageInfo) -> void:
	super._on_damaged(info)
	if state == State.STAGGER and is_spitting:
		# 휘청이면 뱉기가 끊긴다.
		is_spitting = false
		_spit_cooldown = creature_data().spit_cooldown * 0.5
		_set_throat(1.0)


func _on_died(info: DamageInfo) -> void:
	is_spitting = false
	_set_throat(1.0)
	super._on_died(info)
