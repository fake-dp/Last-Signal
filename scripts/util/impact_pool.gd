class_name ImpactPool
extends Node3D
## 착탄 자국을 풀링해서 보여준다. EventBus.bullet_impact 를 듣는다.
## 가장자리가 들쭉날쭉한 어두운 자국(stain 셰이더). 크기와 방향을 조금씩 달리한다.

const STAIN_SHADER: Shader = preload("res://shaders/stain.gdshader")

@export var data: ImpactEffectData

var _marks: Array[MeshInstance3D] = []
var _materials: Dictionary[StringName, ShaderMaterial] = {}
var _next: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _ready() -> void:
	var mesh: QuadMesh = QuadMesh.new()
	mesh.size = Vector2(data.mark_size, data.mark_size)
	_materials[&"default"] = _make_material(data.default_color)
	for surface: StringName in data.surface_colors:
		_materials[surface] = _make_material(data.surface_colors[surface])
	for i: int in data.pool_size:
		var mark: MeshInstance3D = MeshInstance3D.new()
		mark.mesh = mesh
		mark.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mark.visible = false
		add_child(mark)
		_marks.append(mark)
	EventBus.bullet_impact.connect(_on_bullet_impact)


func active_count() -> int:
	var count: int = 0
	for mark: MeshInstance3D in _marks:
		if mark.visible:
			count += 1
	return count


func _on_bullet_impact(hit_position: Vector3, normal: Vector3, surface: StringName) -> void:
	if _marks.is_empty() or data.skip_surfaces.has(surface):
		return
	var mark: MeshInstance3D = _marks[_next]
	_next = (_next + 1) % _marks.size()
	mark.material_override = _materials.get(surface, _materials[&"default"])
	var up: Vector3 = Vector3.UP if absf(normal.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	# QuadMesh 는 +Z 를 향한다 → +Z 가 법선을 보게 한다.
	var facing: Basis = Basis.looking_at(-normal, up).rotated(normal, _rng.randf() * TAU)
	mark.global_transform = Transform3D(facing.scaled_local(Vector3.ONE * (1.0 + _rng.randf_range(-1.0, 1.0) * data.mark_size_jitter)),
			hit_position + normal * data.surface_offset)
	mark.visible = true


func _make_material(color: Color) -> ShaderMaterial:
	var material: ShaderMaterial = ShaderMaterial.new()
	material.shader = STAIN_SHADER
	material.set_shader_parameter(&"tint", color)
	material.set_shader_parameter(&"noise_scale", data.mark_noise_scale)
	material.set_shader_parameter(&"ragged", data.mark_ragged)
	return material
