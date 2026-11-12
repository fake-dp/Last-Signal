class_name EffectsPool
extends Node3D
## 전투 이펙트를 풀링한다: 탄피(총에서 튀어나와 떨어진다), 예광(총구에서 착탄점까지의 짧은 빛줄기), 착탄 파편.
## EventBus 의 casing_ejected / tracer_fired / bullet_impact 를 듣는다. StageKit 에 하나 들어 있다.

@export var data: EffectsData

var _casings: Array[MeshInstance3D] = []
var _casing_velocity: Array[Vector3] = []
var _casing_spin: Array[Vector3] = []
var _casing_life: PackedFloat32Array = PackedFloat32Array()
var _next_casing: int = 0
var _tracers: Array[MeshInstance3D] = []
var _tracer_life: PackedFloat32Array = PackedFloat32Array()
var _next_tracer: int = 0
## 표면 태그 → 그 효과의 풀.
var _bursts: Dictionary[StringName, Array] = {}
var _next_burst: Dictionary[StringName, int] = {}
var _gravity: float = 0.0


func _ready() -> void:
	_gravity = float(ProjectSettings.get_setting("physics/3d/default_gravity"))
	var casing_mesh: CylinderMesh = CylinderMesh.new()
	casing_mesh.top_radius = data.casing_radius
	casing_mesh.bottom_radius = data.casing_radius
	casing_mesh.height = data.casing_length
	casing_mesh.radial_segments = 6
	casing_mesh.rings = 1
	var brass: StandardMaterial3D = StandardMaterial3D.new()
	brass.albedo_color = data.casing_color
	brass.metallic = 0.8
	brass.roughness = 0.35
	for i: int in data.casing_pool:
		_casings.append(_make(casing_mesh, brass))
		_casing_velocity.append(Vector3.ZERO)
		_casing_spin.append(Vector3.ZERO)
	_casing_life.resize(data.casing_pool)

	var tracer_mesh: BoxMesh = BoxMesh.new()
	tracer_mesh.size = Vector3(data.tracer_width, data.tracer_width, 1.0)
	var glow: StandardMaterial3D = StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = data.tracer_color
	glow.emission_enabled = true
	glow.emission = data.tracer_color
	glow.emission_energy_multiplier = 3.0
	for i: int in data.tracer_pool:
		_tracers.append(_make(tracer_mesh, glow))
	_tracer_life.resize(data.tracer_pool)

	_build_bursts(&"default", data.default_burst)
	for surface: StringName in data.surface_bursts:
		_build_bursts(surface, data.surface_bursts[surface])

	EventBus.casing_ejected.connect(eject_casing)
	EventBus.tracer_fired.connect(show_tracer)
	EventBus.bullet_impact.connect(_on_bullet_impact)
	EventBus.checkpoint_restored.connect(_on_checkpoint_restored)


func active_casings() -> int:
	var count: int = 0
	for casing: MeshInstance3D in _casings:
		if casing.visible:
			count += 1
	return count


func active_tracers() -> int:
	var count: int = 0
	for tracer: MeshInstance3D in _tracers:
		if tracer.visible:
			count += 1
	return count


## 탄피 하나를 내보낸다. at 은 배출구의 위치·방향, direction 은 튀어나가는 방향(월드).
func eject_casing(at: Transform3D, direction: Vector3) -> void:
	if _casings.is_empty():
		return
	var index: int = _next_casing
	_next_casing = (_next_casing + 1) % _casings.size()
	var casing: MeshInstance3D = _casings[index]
	casing.global_transform = at
	casing.visible = true
	var speed: float = data.casing_speed * (1.0 + randf_range(-data.casing_speed_jitter, data.casing_speed_jitter))
	_casing_velocity[index] = direction.normalized() * speed
	_casing_spin[index] = Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), randf_range(-1.0, 1.0)) * data.casing_spin
	_casing_life[index] = data.casing_lifetime


## 총구에서 착탄점까지 빛줄기를 잠깐 그린다.
func show_tracer(from: Vector3, to: Vector3) -> void:
	if _tracers.is_empty():
		return
	var offset: Vector3 = to - from
	var length: float = offset.length()
	if length < data.tracer_min_length:
		return
	var direction: Vector3 = offset / length
	var start: Vector3 = from + direction * data.tracer_start_offset
	length -= data.tracer_start_offset
	var index: int = _next_tracer
	_next_tracer = (_next_tracer + 1) % _tracers.size()
	var tracer: MeshInstance3D = _tracers[index]
	var up: Vector3 = Vector3.UP if absf(direction.dot(Vector3.UP)) < 0.99 else Vector3.RIGHT
	tracer.global_transform = Transform3D(Basis.looking_at(direction, up).scaled(Vector3(1.0, 1.0, length)), start + direction * length * 0.5)
	tracer.visible = true
	_tracer_life[index] = data.tracer_time


func _process(delta: float) -> void:
	for i: int in _casings.size():
		if _casing_life[i] <= 0.0:
			continue
		_casing_life[i] -= delta
		var casing: MeshInstance3D = _casings[i]
		if _casing_life[i] <= 0.0:
			casing.visible = false
			continue
		_casing_velocity[i].y -= _gravity * delta
		casing.global_position += _casing_velocity[i] * delta
		casing.rotation += _casing_spin[i] * delta
	for i: int in _tracers.size():
		if _tracer_life[i] <= 0.0:
			continue
		_tracer_life[i] -= delta
		if _tracer_life[i] <= 0.0:
			_tracers[i].visible = false


func _make(mesh: Mesh, material: Material) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.mesh = mesh
	node.material_override = material
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.visible = false
	node.top_level = true
	add_child(node)
	return node


func _build_bursts(surface: StringName, scene: PackedScene) -> void:
	if scene == null:
		return
	var list: Array = []
	for i: int in data.burst_pool:
		var burst: FxBurst = scene.instantiate()
		burst.top_level = true
		add_child(burst)
		list.append(burst)
	_bursts[surface] = list
	_next_burst[surface] = 0


func _on_bullet_impact(hit_position: Vector3, _normal: Vector3, surface: StringName) -> void:
	var key: StringName = surface if _bursts.has(surface) else &"default"
	if not _bursts.has(key):
		return
	var list: Array = _bursts[key]
	var index: int = _next_burst[key]
	_next_burst[key] = (index + 1) % list.size()
	(list[index] as FxBurst).play(hit_position)


func _on_checkpoint_restored(_phase_index: int) -> void:
	for i: int in _casings.size():
		_casing_life[i] = 0.0
		_casings[i].visible = false
