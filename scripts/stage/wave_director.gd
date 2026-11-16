class_name WaveDirector
extends Node
## WaveSetData 를 읽어 적을 생성하고 웨이브 진행을 관리한다.
## - 플레이어 시야 밖(시야각 밖이거나 벽에 가린) 생성 지점만 쓴다. 없으면 가장 먼 지점.
## - 동시 활성 적 상한을 지킨다.
## - 진행 상황은 EventBus(wave_started / wave_cleared / waves_completed / enemies_remaining_changed).

enum State { IDLE, WAITING, ACTIVE, DONE, STOPPED }

## 웨이브 묶음 없이 증원만 올 때의 동시 활성 상한.
const DEFAULT_MAX_ACTIVE: int = 30

@export var pool: EnemyPool

var wave_set: WaveSetData
## 웨이브가 끝나면 처음부터 반복한다 (배경 적). 반복 중에는 waves_completed 를 내지 않는다.
var loop: bool = false
## 일부 적이 플레이어 대신 노리는 대상(호위 대상)과 그 비율.
var alt_target: Node3D = null
var alt_target_ratio: float = 0.0

var state: State = State.IDLE
## 현재(또는 다음) 웨이브 번호, 0부터.
var wave_index: int = 0
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

var _wait_timer: float = 0.0
var _entry_left: PackedInt32Array = PackedInt32Array()
var _entry_timer: PackedFloat32Array = PackedFloat32Array()
var _alive: Dictionary[Enemy, bool] = {}
var _spawn_points: Array[SpawnPoint] = []
var _candidates: Array[SpawnPoint] = []
var _sight_query: PhysicsRayQueryParameters3D
var _player: PlayerController = null


func _ready() -> void:
	rng.randomize()
	_sight_query = PhysicsRayQueryParameters3D.new()
	_sight_query.collision_mask = PhysicsLayers.WORLD | PhysicsLayers.GATE
	EventBus.enemy_died.connect(_on_enemy_died)
	EventBus.reinforcements_requested.connect(_on_reinforcements_requested)
	EventBus.enemy_revived.connect(_on_enemy_revived)


## 웨이브 묶음과 생성 지점을 받아 시작한다.
func start(new_wave_set: WaveSetData, spawn_points: Array[SpawnPoint], repeat: bool = false) -> void:
	_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	wave_set = new_wave_set
	loop = repeat
	_spawn_points = spawn_points
	_alive.clear()
	_entry_left.clear()
	_entry_timer.clear()
	wave_index = 0
	_begin_wait(wave_set.first_wave_delay)


## 진행을 멈춘다(국면 종료·플레이어 사망). 이미 나온 적은 그대로 둔다.
func stop() -> void:
	state = State.STOPPED
	alt_target = null
	alt_target_ratio = 0.0
	_entry_left.clear()
	_entry_timer.clear()


func is_running() -> bool:
	return state == State.WAITING or state == State.ACTIVE


func alive_count() -> int:
	return _alive.size()


## 이번 웨이브에서 아직 처치하지 못한 수 (아직 나오지 않은 적 포함).
func remaining_count() -> int:
	var remaining: int = _alive.size()
	for left: int in _entry_left:
		remaining += left
	return remaining


func _physics_process(delta: float) -> void:
	match state:
		State.WAITING:
			_wait_timer -= delta
			if _wait_timer <= 0.0:
				_begin_wave()
		State.ACTIVE:
			_process_spawning(delta)


func _begin_wait(seconds: float) -> void:
	state = State.WAITING
	_wait_timer = seconds


func _begin_wave() -> void:
	var wave: WaveData = wave_set.waves[wave_index]
	_entry_left.resize(wave.entries.size())
	_entry_timer.resize(wave.entries.size())
	for i: int in wave.entries.size():
		_entry_left[i] = ceili(wave.entries[i].count * GameState.rules().wave_count_multiplier)
		_entry_timer[i] = wave.entries[i].start_delay
	state = State.ACTIVE
	EventBus.wave_started.emit(wave_index + 1, wave_set.waves.size())
	EventBus.enemies_remaining_changed.emit(remaining_count())


func _process_spawning(delta: float) -> void:
	var wave: WaveData = wave_set.waves[wave_index]
	for i: int in wave.entries.size():
		if _entry_left[i] <= 0:
			continue
		_entry_timer[i] -= delta
		if _entry_timer[i] > 0.0:
			continue
		var entry: WaveEntry = wave.entries[i]
		if _alive.size() >= wave_set.max_active_enemies:
			_entry_timer[i] = wave_set.spawn_retry_interval
			continue
		var point: SpawnPoint = pick_spawn_point(entry.spawn_group)
		if point == null:
			_entry_timer[i] = wave_set.spawn_retry_interval
			continue
		var target: Node3D = _player
		if is_instance_valid(alt_target) and rng.randf() < alt_target_ratio:
			target = alt_target
		var enemy: Enemy = pool.spawn(entry.enemy_scene, point.global_position, target)
		_alive[enemy] = true
		_entry_left[i] -= 1
		_entry_timer[i] = entry.spawn_interval


## 조건에 맞는 생성 지점을 고른다. 시야 밖 + 최소 거리 → 없으면 가장 먼 지점.
func pick_spawn_point(group: StringName) -> SpawnPoint:
	_candidates.clear()
	var farthest: SpawnPoint = null
	var farthest_distance: float = -1.0
	var origin: Vector3 = _player.global_position if _player != null else Vector3.ZERO
	for point: SpawnPoint in _spawn_points:
		if point.group != group and (group != &"" or point.exclusive):
			continue
		var distance: float = origin.distance_to(point.global_position)
		if distance > farthest_distance:
			farthest_distance = distance
			farthest = point
		if distance >= wave_set.min_spawn_distance and not is_visible_to_player(point.global_position):
			_candidates.append(point)
	if _candidates.is_empty():
		return farthest
	return _candidates[rng.randi_range(0, _candidates.size() - 1)]


## 플레이어 카메라에 지점(서 있는 적의 발~머리)이 보이는가.
func is_visible_to_player(point: Vector3) -> bool:
	if _player == null:
		return false
	var camera: Camera3D = _player.camera
	var space: PhysicsDirectSpaceState3D = camera.get_world_3d().direct_space_state
	for height: float in [0.2, 1.0, 1.8]:
		var probe: Vector3 = point + Vector3(0.0, height, 0.0)
		if not camera.is_position_in_frustum(probe):
			continue
		_sight_query.from = camera.global_position
		_sight_query.to = probe
		if space.intersect_ray(_sight_query).is_empty():
			return true
	return false


## 스크리머·보스가 부른 증원. 웨이브가 진행 중이면 그 웨이브의 적으로 센다(다 잡아야 끝난다).
func _on_reinforcements_requested(source: Node3D, enemy_scene: PackedScene, count: int) -> void:
	if _player == null:
		_player = get_tree().get_first_node_in_group(&"player") as PlayerController
	var limit: int = wave_set.max_active_enemies if wave_set != null else DEFAULT_MAX_ACTIVE
	for i: int in count:
		if get_tree().get_nodes_in_group(Enemy.ACTIVE_GROUP).size() >= limit:
			break
		var at: Vector3 = source.global_position
		# 하이브처럼 제 몸에서 낳는 적은 생성 지점을 쓰지 않는다.
		var at_source: bool = source.get(&"reinforce_at_self") == true
		var point: SpawnPoint = pick_spawn_point(&"") if wave_set != null and not _spawn_points.is_empty() and not at_source else null
		if point != null:
			at = point.global_position
		elif at_source:
			# 몸에 겹치지 않게 둘레에 내놓는다.
			at += Vector3.RIGHT.rotated(Vector3.UP, rng.randf() * TAU) * rng.randf_range(2.2, 3.0) + Vector3(0.0, 0.1, 0.0)
		else:
			# 생성 지점이 없으면 부른 적 주변에 내놓는다.
			at += Vector3(rng.randf_range(-2.5, 2.5), 0.1, rng.randf_range(-2.5, 2.5))
		var enemy: Enemy = pool.spawn(enemy_scene, at, _player)
		if state == State.ACTIVE:
			_alive[enemy] = true
	if state == State.ACTIVE:
		EventBus.enemies_remaining_changed.emit(remaining_count())


## 되살아난 적은 다시 이번 웨이브의 적으로 센다.
func _on_enemy_revived(enemy: Node) -> void:
	if state != State.ACTIVE:
		return
	_alive[enemy as Enemy] = true
	EventBus.enemies_remaining_changed.emit(remaining_count())


func _on_enemy_died(enemy: Node, _info: DamageInfo) -> void:
	if not _alive.erase(enemy as Enemy):
		return
	EventBus.enemies_remaining_changed.emit(remaining_count())
	if state != State.ACTIVE or remaining_count() > 0:
		return
	EventBus.wave_cleared.emit(wave_index + 1, wave_set.waves.size())
	wave_index += 1
	if wave_index < wave_set.waves.size():
		_begin_wait(wave_set.intermission)
	elif loop:
		wave_index = 0
		_begin_wait(wave_set.intermission)
	else:
		state = State.DONE
		EventBus.waves_completed.emit()
