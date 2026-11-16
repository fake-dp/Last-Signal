class_name BodyModel
extends RefCounted
## 적의 상자 모형을 사람·짐승처럼 보이게 다듬는다(코드로 만드는 임시 모델).
## 씬의 Visual 아래 상자 조각(Head · Torso · Arm* · Leg* · Tumor*)의 크기를 읽어 둥근 메시로 바꾸고,
## 손·발·눈·헬멧 같은 작은 조각을 덧붙인다. 판정(Hitbox)과 조각 이름은 그대로라 게임 규칙은 바뀌지 않는다.
## 실제 모델이 들어오면 Visual 아래를 통째로 바꾸고 이 단계를 건너뛰면 된다(EnemyData.dress_model = false).

## 같은 크기의 메시는 모든 적이 함께 쓴다.
static var _cache: Dictionary[String, Mesh] = {}
static var _eye_materials: Dictionary[Color, StandardMaterial3D] = {}


## body: 몸 색 재질(피격 때 번쩍이고 스토커는 투명해진다), gear: 장비·강조색 재질.
static func dress(visual: Node3D, data: EnemyData, body: Material, gear: Material) -> void:
	for child: Node in visual.get_children():
		var part: MeshInstance3D = child as MeshInstance3D
		if part == null or not (part.mesh is BoxMesh):
			continue
		var size: Vector3 = (part.mesh as BoxMesh).size
		var name: String = part.name
		if name.begins_with("Head"):
			_head(part, size, data, body, gear)
		elif name.begins_with("Torso"):
			_torso(part, size, data, gear)
		elif name.begins_with("Arm") and not name.begins_with("Armor"):
			_limb(part, size, body, true)
		elif name.begins_with("Leg"):
			_limb(part, size, gear if data is SoldierData else body, false)
		elif name.begins_with("Tumor"):
			part.mesh = _sphere(maxf(size.x, size.z) * 0.5, size.y)


## 가장 긴 축(0 = X, 1 = Y, 2 = Z).
static func long_axis(size: Vector3) -> int:
	return size.max_axis_index()


static func _head(part: MeshInstance3D, size: Vector3, data: EnemyData, body: Material, gear: Material) -> void:
	var radius: float = maxf(size.x, size.z) * 0.5
	part.mesh = _sphere(radius, maxf(size.y, size.z))
	if data.eye_color.a > 0.0:
		var eye_mesh: Mesh = _sphere(radius * 0.16, radius * 0.32)
		for side: float in [-1.0, 1.0]:
			var eye: MeshInstance3D = _add(part, "Eye", eye_mesh, Vector3(side * radius * 0.38, size.y * 0.08, -radius * 0.86))
			eye.material_override = _eye_material(data.eye_color)
			eye.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if data is SoldierData:
		# 헬멧: 머리 위쪽을 덮는 반구.
		var helmet: MeshInstance3D = _add(part, "Helmet", _dome(radius * 1.24), Vector3(0.0, -size.y * 0.04, 0.0))
		helmet.material_override = gear
	else:
		# 턱: 머리 아래 앞쪽으로 조금 내민다.
		var jaw: MeshInstance3D = _add(part, "Jaw", _sphere(radius * 0.62, radius * 0.9), Vector3(0.0, -size.y * 0.3, -radius * 0.3))
		jaw.material_override = body


static func _torso(part: MeshInstance3D, size: Vector3, data: EnemyData, gear: Material) -> void:
	# 반지름 0.5 · 높이 1.5 짜리 캡슐을 상자 크기에 맞게 늘인다(단면이 타원인 몸통).
	var axis: int = long_axis(size)
	part.mesh = _capsule(0.5, 1.5)
	if axis == 2:
		# 네발짐승: 몸통이 앞뒤로 길다 → 캡슐을 눕힌다.
		part.transform.basis = part.transform.basis * Basis(Vector3.RIGHT, PI * 0.5) * Basis.from_scale(Vector3(size.x, size.z / 1.5, size.y))
	else:
		part.transform.basis = part.transform.basis * Basis.from_scale(Vector3(size.x, size.y / 1.5, size.z))
		if data is SoldierData:
			# 조끼: 가슴·등을 덮는 판(몸통의 늘어난 좌표 안에 있으므로 비율로 놓는다).
			var vest: MeshInstance3D = _add(part, "Vest", _box(Vector3(0.86, 0.62, 1.12)), Vector3(0.0, 0.12, 0.0))
			vest.material_override = gear


static func _limb(part: MeshInstance3D, size: Vector3, material: Material, is_arm: bool) -> void:
	var axis: int = long_axis(size)
	var length: float = size[axis]
	var radius: float = minf(maxf(size[(axis + 1) % 3], size[(axis + 2) % 3]) * 0.5, length * 0.5)
	part.mesh = _capsule(radius, length)
	if axis == 2:
		part.transform.basis = part.transform.basis * Basis(Vector3.RIGHT, PI * 0.5)
	elif axis == 0:
		part.transform.basis = part.transform.basis * Basis(Vector3.BACK, PI * 0.5)
	# 손·발: 캡슐 끝(몸에서 먼 쪽)에 붙인다. 캡슐의 자체 좌표에서는 항상 Y 축 끝이다.
	var far_end: float = -1.0
	if axis == 2:
		far_end = -1.0 if part.transform.origin.z < 0.0 else 1.0
	if is_arm:
		_add(part, "Hand", _sphere(radius * 1.25, radius * 2.5), Vector3(0.0, far_end * length * 0.5, 0.0)).material_override = material
	elif axis == 1:
		_add(part, "Foot", _box(Vector3(radius * 2.1, radius * 1.1, radius * 3.4)), Vector3(0.0, -length * 0.5 + radius * 0.5, -radius * 0.7)).material_override = material


static func _add(parent: Node3D, name: String, mesh: Mesh, offset: Vector3) -> MeshInstance3D:
	var node: MeshInstance3D = MeshInstance3D.new()
	node.name = name
	node.mesh = mesh
	node.position = offset
	parent.add_child(node)
	return node


static func _sphere(radius: float, height: float) -> Mesh:
	var key: String = "s|%.3f|%.3f" % [radius, height]
	if not _cache.has(key):
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = height
		mesh.radial_segments = 12
		mesh.rings = 6
		_cache[key] = mesh
	return _cache[key]


## 반구(헬멧).
static func _dome(radius: float) -> Mesh:
	var key: String = "d|%.3f" % radius
	if not _cache.has(key):
		var mesh: SphereMesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius
		mesh.is_hemisphere = true
		mesh.radial_segments = 12
		mesh.rings = 5
		_cache[key] = mesh
	return _cache[key]


static func _capsule(radius: float, height: float) -> Mesh:
	var key: String = "c|%.3f|%.3f" % [radius, height]
	if not _cache.has(key):
		var mesh: CapsuleMesh = CapsuleMesh.new()
		mesh.radius = radius
		mesh.height = maxf(height, radius * 2.0)
		mesh.radial_segments = 10
		mesh.rings = 4
		_cache[key] = mesh
	return _cache[key]


static func _box(size: Vector3) -> Mesh:
	var key: String = "b|%.3f|%.3f|%.3f" % [size.x, size.y, size.z]
	if not _cache.has(key):
		var mesh: BoxMesh = BoxMesh.new()
		mesh.size = size
		_cache[key] = mesh
	return _cache[key]


static func _eye_material(color: Color) -> StandardMaterial3D:
	if not _eye_materials.has(color):
		var material: StandardMaterial3D = StandardMaterial3D.new()
		material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		material.albedo_color = color
		material.emission_enabled = true
		material.emission = color
		material.emission_energy_multiplier = 2.0
		_eye_materials[color] = material
	return _eye_materials[color]
