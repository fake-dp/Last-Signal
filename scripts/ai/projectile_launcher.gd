class_name ProjectileLauncher
extends Node3D
## 적이 쓰는 투사체(수류탄·산성) 발사기. 던져진 물체를 몇 개만 만들어 돌려쓴다.

const PROJECTILE_SCENE: PackedScene = preload("res://scenes/weapons/throwable_projectile.tscn")

var _pool: Array[ThrowableProjectile] = []


## origin 에서 destination 에 떨어지도록 포물선으로 던진다(벽은 고려하지 않는다). 던졌으면 true.
func launch_at(throwable: ThrowableData, origin: Vector3, destination: Vector3, thrower: Node3D) -> bool:
	if throwable == null:
		return false
	var offset: Vector3 = destination - origin
	var flat: Vector3 = Vector3(offset.x, 0.0, offset.z)
	var flight: float = clampf(flat.length() / throwable.throw_speed, 0.5, 2.2)
	var gravity: float = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	# 물리 엔진의 기본 감쇠(공기 저항)만큼 느려지는 것을 미리 더해 준다.
	var damp: float = float(ProjectSettings.get_setting("physics/3d/default_linear_damp"))
	var velocity: Vector3 = flat / flight
	velocity.y = (offset.y + 0.5 * gravity * flight * flight) / flight
	if damp > 0.001:
		var decay: float = damp / (1.0 - exp(-damp * flight))
		velocity = flat * decay
		velocity.y = (offset.y + gravity * flight / damp) * decay - gravity / damp
	_acquire().launch(throwable, origin, velocity, thrower)
	return true


func active_count() -> int:
	var count: int = 0
	for projectile: ThrowableProjectile in _pool:
		if projectile.is_active:
			count += 1
	return count


func _acquire() -> ThrowableProjectile:
	for projectile: ThrowableProjectile in _pool:
		if not projectile.is_active:
			return projectile
	var created: ThrowableProjectile = PROJECTILE_SCENE.instantiate()
	created.top_level = true
	add_child(created)
	_pool.append(created)
	return created
