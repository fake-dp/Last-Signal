class_name Hive
extends Enemy
## 실험체 "하이브": 움직이지 않는 생성체. 부풀었다가 하운드를 낳기를 되풀이한다.
## 껍질이 총알을 대부분 막는다(Hitbox 배율) — 폭발은 그대로 들어간다.

## WaveDirector 가 이 값을 보고 증원을 생성 지점이 아니라 하이브 옆에 내놓는다.
var reinforce_at_self: bool = true
var is_swelling: bool = false

var _brood_timer: float = 0.0


func creature_data() -> CreatureData:
	return data as CreatureData


func activate(spawn_position: Vector3, new_target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> void:
	super.activate(spawn_position, new_target, idle, facing_yaw)
	is_swelling = false
	_brood_timer = creature_data().brood_interval * 0.5


## 하이브는 몸을 움직이지 않는다(다른 적이 부딪혀도 밀리지 않게 이동 처리를 하지 않는다).
func _physics_process(delta: float) -> void:
	match state:
		State.IDLE:
			_process_idle(delta)
		State.CHASE:
			_process_chase(delta)


func _process_chase(delta: float) -> Vector3:
	var creature: CreatureData = creature_data()
	if creature.brood_scene == null:
		return Vector3.ZERO
	_brood_timer -= delta
	if not is_swelling:
		if _brood_timer <= 0.0 and _nearby_count() < creature.brood_max_alive:
			is_swelling = true
			_brood_timer = creature.brood_windup
		return Vector3.ZERO
	# 위협 신호: 부풀어 오른다.
	var progress: float = 1.0 - clampf(_brood_timer / creature.brood_windup, 0.0, 1.0) if creature.brood_windup > 0.0 else 1.0
	_visual.scale = Vector3.ONE * lerpf(1.0, creature.swell_scale, progress)
	if _brood_timer <= 0.0:
		is_swelling = false
		_visual.scale = Vector3.ONE
		_brood_timer = creature.brood_interval
		EventBus.reinforcements_requested.emit(self, creature.brood_scene, creature.brood_count)
	return Vector3.ZERO


## 주변에 살아 있는 다른 적의 수.
func _nearby_count() -> int:
	var creature: CreatureData = creature_data()
	var count: int = 0
	for node: Node in get_tree().get_nodes_in_group(ACTIVE_GROUP):
		if node != self and global_position.distance_to((node as Node3D).global_position) <= creature.brood_radius:
			count += 1
	return count
