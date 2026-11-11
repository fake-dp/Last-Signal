class_name EscortUnit
extends AnimatableBody3D
## 호위 대상(그레이박스: 생존자). Path3D 를 따라 목적지까지 걷는다.
## 플레이어가 가까이 있고 주변에 적이 없을 때만 움직인다. 적의 공격 대상이 될 수 있다.

@export var data: EscortData
@export var path: Path3D
## 적이 공격 거리를 잴 때 쓰는 몸 반지름(m).
@export var target_radius: float = 0.4

var escorting: bool = false
var progress: float = 0.0

var _player: Node3D = null
var _length: float = 0.0

@onready var health: HealthComponent = $HealthComponent


func _ready() -> void:
	_length = path.curve.get_baked_length()
	health.setup(data.max_health)
	reset_phase_state()


func begin(player: Node3D) -> void:
	_player = player
	escorting = true


func stop() -> void:
	escorting = false


func is_alive() -> bool:
	return health.is_alive()


func has_arrived() -> bool:
	return progress >= _length


## 0~1.
func progress_ratio() -> float:
	return progress / _length if _length > 0.0 else 1.0


func take_damage(info: DamageInfo) -> bool:
	return health.apply_damage(info)


func reset_phase_state() -> void:
	escorting = false
	progress = 0.0
	health.reset()
	global_position = path.to_global(path.curve.sample_baked(0.0))
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if not escorting or not is_alive() or has_arrived() or _player == null:
		return
	if global_position.distance_to(_player.global_position) > data.follow_radius:
		return
	if _enemy_nearby():
		return
	progress = minf(progress + data.move_speed * delta, _length)
	var next: Vector3 = path.to_global(path.curve.sample_baked(progress))
	var heading: Vector3 = next - global_position
	heading.y = 0.0
	if heading.length_squared() > 0.000001:
		rotation.y = atan2(-heading.x, -heading.z)
	global_position = next


func _enemy_nearby() -> bool:
	var limit: float = data.threat_radius * data.threat_radius
	for node: Node in get_tree().get_nodes_in_group(&"active_enemies"):
		if global_position.distance_squared_to((node as Node3D).global_position) <= limit:
			return true
	return false
