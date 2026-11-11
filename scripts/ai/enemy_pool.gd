class_name EnemyPool
extends Node3D
## 적 인스턴스를 씬별로 풀링한다. 죽은 적은 시체가 사라진 뒤 자동으로 돌아온다.

var _free: Dictionary[PackedScene, Array] = {}
var _scene_of: Dictionary[Enemy, PackedScene] = {}


## 적을 꺼내(없으면 새로 만들어) 지정 위치에 활성화한다.
func spawn(scene: PackedScene, spawn_position: Vector3, target: Node3D, idle: bool = false, facing_yaw: float = 0.0) -> Enemy:
	var enemy: Enemy = null
	var free_list: Array = _free.get_or_add(scene, [])
	if free_list.is_empty():
		enemy = scene.instantiate() as Enemy
		add_child(enemy)
		enemy.finished.connect(release)
		_scene_of[enemy] = scene
	else:
		enemy = free_list.pop_back()
	enemy.activate(spawn_position, target, idle, facing_yaw)
	return enemy


func release(enemy: Enemy) -> void:
	if enemy.state == Enemy.State.INACTIVE:
		return
	enemy.deactivate()
	_free[_scene_of[enemy]].append(enemy)


## 살아 있거나 시체로 남아 있는 모든 적을 즉시 회수한다.
func release_all() -> void:
	for enemy: Enemy in _scene_of:
		release(enemy)


## 지금까지 만든 인스턴스 수(재사용 확인용).
func total_created() -> int:
	return _scene_of.size()
