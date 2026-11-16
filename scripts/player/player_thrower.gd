class_name PlayerThrower
extends Node3D
## 투척물 2종(수류탄 키 / 보조 투척 키)의 개수를 들고 던진다. 던져진 물체는 풀링한다.
## 종류와 수치는 PlayerProfile.CATALOG.throwables.

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/weapons/throwable_projectile.tscn")
const ACTIONS: Array[StringName] = [&"grenade", &"throw_secondary"]

@export var player: PlayerController

var counts: PackedInt32Array = PackedInt32Array()

var _types: Array[ThrowableData] = []
var _cooldown: float = 0.0
var _held: Array[bool] = [false, false]
var _pool: Array[ThrowableProjectile] = []


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	_types = PlayerProfile.CATALOG.throwables
	refill()
	_broadcast.call_deferred()


func type_at(slot: int) -> ThrowableData:
	return _types[slot] if slot < _types.size() else null


func max_count(slot: int) -> int:
	return _types[slot].max_count + PlayerProfile.extra_throwables()


## 스테이지 시작·보급 때: 시작 개수(특성 보너스 포함)까지 채운다. 채워졌으면 true.
func refill() -> bool:
	var changed: bool = false
	counts.resize(_types.size())
	for slot: int in _types.size():
		var target: int = mini(_types[slot].start_count + PlayerProfile.extra_throwables(), max_count(slot))
		if counts[slot] < target:
			counts[slot] = target
			changed = true
	_broadcast()
	return changed


func set_counts(values: PackedInt32Array) -> void:
	for slot: int in mini(values.size(), counts.size()):
		counts[slot] = values[slot]
	_broadcast()


## 지정한 칸의 투척물을 던진다. 던졌으면 true.
func throw(slot: int) -> bool:
	if slot >= _types.size() or counts[slot] <= 0 or _cooldown > 0.0:
		return false
	var data: ThrowableData = _types[slot]
	counts[slot] -= 1
	_cooldown = data.cooldown
	var camera: Camera3D = player.camera
	var forward: Vector3 = -camera.global_transform.basis.z
	var origin: Vector3 = camera.global_position + forward * 0.6
	var launch_velocity: Vector3 = forward * data.throw_speed + Vector3.UP * data.throw_lift + player.velocity
	_acquire().launch(data, origin, launch_velocity, player)
	_broadcast()
	return true


func _physics_process(delta: float) -> void:
	_cooldown = maxf(_cooldown - delta, 0.0)
	for slot: int in ACTIONS.size():
		var held: bool = player.controls_active and Input.is_action_pressed(ACTIONS[slot])
		if held and not _held[slot]:
			throw(slot)
		_held[slot] = held


func _acquire() -> ThrowableProjectile:
	for projectile: ThrowableProjectile in _pool:
		if not projectile.is_active:
			return projectile
	var created: ThrowableProjectile = PROJECTILE_SCENE.instantiate()
	created.top_level = true
	add_child(created)
	_pool.append(created)
	return created


func _broadcast() -> void:
	if counts.size() >= 2:
		EventBus.throwables_changed.emit(_types[0].display_name, counts[0], _types[1].display_name, counts[1])
