class_name BloodPools
extends Node3D
## 적이 쓰러진 자리에 번지는 핏자국(풀링). EventBus.enemy_died 를 듣는다. 수치는 ImpactEffectData.

const STAIN_SHADER: Shader = preload("res://shaders/stain.gdshader")

@export var data: ImpactEffectData

var _pools: Array[MeshInstance3D] = []
var _next: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	var mesh: PlaneMesh = PlaneMesh.new()
	mesh.size = Vector2.ONE
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = STAIN_SHADER
	material.set_shader_parameter(&"tint", data.blood_color)
	material.set_shader_parameter(&"roughness", data.blood_roughness)
	material.set_shader_parameter(&"noise_scale", data.blood_noise_scale)
	mesh.material = material
	for i: int in data.blood_pool_size:
		var pool: MeshInstance3D = MeshInstance3D.new()
		pool.mesh = mesh
		pool.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pool.visible = false
		add_child(pool)
		_pools.append(pool)
	EventBus.enemy_died.connect(_on_enemy_died)


func active_count() -> int:
	var count: int = 0
	for pool: MeshInstance3D in _pools:
		if pool.visible:
			count += 1
	return count


func _on_enemy_died(enemy: Node, _info: DamageInfo) -> void:
	var body: Node3D = enemy as Node3D
	if body == null or _pools.is_empty():
		return
	var pool: MeshInstance3D = _pools[_next]
	_next = (_next + 1) % _pools.size()
	var size: float = _rng.randf_range(data.blood_size_min, data.blood_size_max)
	pool.global_transform = Transform3D(Basis(Vector3.UP, _rng.randf() * TAU), body.global_position + Vector3.UP * data.blood_height)
	pool.scale = Vector3(size, 1.0, size) * data.blood_start_scale
	pool.visible = true
	# 처음에는 작다가 천천히 번진다.
	var tween: Tween = pool.create_tween()
	tween.tween_property(pool, ^"scale", Vector3(size, 1.0, size), data.blood_spread_time).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
