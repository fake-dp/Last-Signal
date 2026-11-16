class_name BodyAnimator
extends RefCounted
## 적의 팔다리를 코드로 움직인다(걷기·달리기의 엇갈린 흔들림, 총을 든 자세, 공격할 때 팔 들기).
## Visual 아래의 Arm* / Leg* 조각을 관절(몸 쪽 끝)을 축으로 돌린다.
## 판정(Hitbox)은 자세(총을 든 팔, 공격할 때 든 팔)만 따라가고 걸음의 흔들림은 따라가지 않는다 —
## 물리 판정을 매 틱 옮기면 적 40마리에서 물리 비용이 두 배가 된다.
## 수치는 EnemyData 의 "모형 · 움직임". 실제 애니메이션이 들어오면 이 클래스를 쓰지 않는다.

class Limb:
	var mesh: Node3D
	var hitbox: Node3D
	var rest: Transform3D
	var hitbox_rest: Transform3D
	## 관절 위치(Visual 좌표).
	var joint: Vector3
	var is_arm: bool
	## 걸음 위상에서의 부호(왼다리 +1, 오른다리 -1, 팔은 같은 쪽 다리와 반대).
	var side: float
	## 세로로 늘어뜨린 팔다리인가(가로로 뻗은 팔은 자세 각도를 더하지 않는다).
	var hangs: bool

## 현재 걸음 위상(라디안)과 움직임 세기(0~1).
var phase: float = 0.0
var amount: float = 0.0
var attack_blend: float = 0.0

var _limbs: Array[Limb] = []
var _data: EnemyData
var _posed: bool = false
## 판정에 마지막으로 적용한 공격 자세 값.
var _hitbox_attack: float = -1.0


func _init(visual: Node3D, data: EnemyData) -> void:
	_data = data
	for child: Node in visual.get_children():
		var part: MeshInstance3D = child as MeshInstance3D
		if part == null:
			continue
		var name: String = part.name
		var is_arm: bool = name.begins_with("Arm") and not name.begins_with("Armor")
		if not is_arm and not name.begins_with("Leg"):
			continue
		var limb: Limb = Limb.new()
		limb.mesh = part
		limb.hitbox = visual.get_node_or_null(name + "Hitbox") as Node3D
		limb.rest = part.transform
		limb.hitbox_rest = limb.hitbox.transform if limb.hitbox != null else Transform3D.IDENTITY
		limb.is_arm = is_arm
		var size: Vector3 = _part_size(limb)
		var axis: int = size.max_axis_index()
		limb.hangs = axis == 1
		var origin: Vector3 = part.transform.origin
		if axis == 1:
			limb.joint = origin + Vector3(0.0, size.y * 0.5, 0.0)
		elif axis == 2:
			limb.joint = origin + Vector3(0.0, 0.0, (-1.0 if origin.z > 0.0 else 1.0) * size.z * 0.5)
		else:
			limb.joint = origin + Vector3((-1.0 if origin.x > 0.0 else 1.0) * size.x * 0.5, 0.0, 0.0)
		var left: bool = name.contains("Left")
		limb.side = 1.0 if left else -1.0
		if name.contains("Back"):
			# 네발짐승: 대각선 다리가 함께 나간다.
			limb.side = -limb.side
		if is_arm:
			limb.side = -limb.side
		_limbs.append(limb)


func has_limbs() -> bool:
	return not _limbs.is_empty()


## 쉬는 자세로 되돌린다(풀에서 꺼낼 때).
func reset() -> void:
	phase = 0.0
	amount = 0.0
	attack_blend = 0.0
	_hitbox_attack = -1.0
	_apply()


## speed: 지금 수평 속도(m/s), attacking: 공격 동작 중, alive: 살아 있는가.
func update(delta: float, speed: float, attacking: bool, alive: bool) -> void:
	if _limbs.is_empty():
		return
	var wanted: float = 0.0
	if alive and _data.move_speed > 0.0 and _data.stride_length > 0.0:
		wanted = clampf(speed / _data.move_speed, 0.0, 1.3)
		phase = fmod(phase + speed / _data.stride_length * TAU * delta, TAU)
	amount = move_toward(amount, wanted, _data.pose_blend_speed * delta)
	attack_blend = move_toward(attack_blend, 1.0 if attacking and alive else 0.0, _data.pose_blend_speed * delta)
	if amount <= 0.001 and attack_blend <= 0.001 and _posed:
		return
	_apply()


func limb_angle(limb: Limb) -> float:
	var swing: float = deg_to_rad(_data.arm_swing if limb.is_arm else _data.leg_swing) * sin(phase) * limb.side * amount
	return pose_angle(limb) + swing


## 걸음의 흔들림을 뺀 자세 각도(판정이 따라가는 값).
func pose_angle(limb: Limb) -> float:
	if not limb.is_arm:
		return 0.0
	var pose: float = deg_to_rad(_data.arm_raise) if limb.hangs else 0.0
	return pose + deg_to_rad(_data.attack_arm_raise) * attack_blend


func _apply() -> void:
	_posed = true
	var move_hitboxes: bool = not is_equal_approx(_hitbox_attack, attack_blend)
	_hitbox_attack = attack_blend
	for limb: Limb in _limbs:
		limb.mesh.transform = _rotated(limb.rest, limb.joint, Basis(Vector3.RIGHT, limb_angle(limb)))
		if move_hitboxes and limb.hitbox != null and limb.is_arm:
			limb.hitbox.transform = _rotated(limb.hitbox_rest, limb.joint, Basis(Vector3.RIGHT, pose_angle(limb)))


static func _rotated(rest: Transform3D, joint: Vector3, rotation: Basis) -> Transform3D:
	return Transform3D(rotation * rest.basis, joint + rotation * (rest.origin - joint))


## 조각의 원래 상자 크기: 판정 모양에서 읽는다(메시는 BodyModel 이 바꿨을 수 있다).
static func _part_size(limb: Limb) -> Vector3:
	if limb.hitbox != null:
		for child: Node in limb.hitbox.get_children():
			var shape: CollisionShape3D = child as CollisionShape3D
			if shape != null and shape.shape is BoxShape3D:
				return (shape.shape as BoxShape3D).size
	var mesh: MeshInstance3D = limb.mesh as MeshInstance3D
	if mesh != null and mesh.mesh is BoxMesh:
		return (mesh.mesh as BoxMesh).size
	return Vector3(0.1, 1.0, 0.1)
