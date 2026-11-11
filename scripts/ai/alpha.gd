class_name Alpha
extends Brute
## 최종 실험체 "알파": 크로우가 풀어놓는 완성형. 브루트처럼 돌진·광폭화하고, 걸어오면서 산성을 뱉는다.
## 쓰러지면 보스전이 끝나는 대신 크로우의 방호 캡슐이 풀린다(Crow.expose).

var is_spitting: bool = false

var _spit_cooldown: float = 0.0
var _spit_timer: float = 0.0
var _launcher: ProjectileLauncher
var _sacs: Array[Node3D] = []


func _ready() -> void:
	super._ready()
	_launcher = ProjectileLauncher.new()
	_launcher.name = "ProjectileLauncher"
	add_child(_launcher)
	for child: Node in _visual.get_children():
		if child is MeshInstance3D and child.name.begins_with("Tumor"):
			_sacs.append(child)


func alpha_data() -> AlphaData:
	return data as AlphaData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	is_spitting = false
	_spit_cooldown = alpha_data().spit_cooldown * 0.5
	_set_sacs(1.0)


func _try_ability(flat_distance: float, delta: float) -> bool:
	_update_spit(flat_distance, delta)
	if is_spitting:
		return false
	return super._try_ability(flat_distance, delta)


## 산성은 걸음을 멈추지 않고 뱉는다: 종양이 부풀었다가 터지듯 쏜다.
func _update_spit(flat_distance: float, delta: float) -> void:
	var boss: AlphaData = alpha_data()
	if boss.spit == null or phase < boss.spit_from_phase:
		return
	if is_spitting:
		_spit_timer -= delta
		_set_sacs(lerpf(1.0, boss.spit_swell_scale, 1.0 - clampf(_spit_timer / boss.spit_windup, 0.0, 1.0)))
		if _spit_timer <= 0.0:
			is_spitting = false
			_spit_cooldown = boss.spit_cooldown
			_set_sacs(1.0)
			_launcher.launch_at(boss.spit, global_position + Vector3(0.0, 2.6, 0.0), target.global_position, self)
		return
	_spit_cooldown -= delta
	if _spit_cooldown <= 0.0 and flat_distance >= boss.spit_min_range and flat_distance <= boss.spit_max_range \
			and _has_line_of_sight():
		is_spitting = true
		_spit_timer = boss.spit_windup


func _set_sacs(amount: float) -> void:
	for sac: Node3D in _sacs:
		sac.scale = Vector3.ONE * amount


func _on_boss_died(_info: DamageInfo) -> void:
	special = Special.NONE
	is_spitting = false
	_set_sacs(1.0)
	EventBus.boss_phase_changed.emit(phase + 1)
	get_tree().call_group(Crow.GROUP, &"expose")
