extends GutTest
## 코드로 만드는 적 모형(BodyModel)과 팔다리 움직임(BodyAnimator).

const WALKER: String = "res://scenes/enemies/infected/walker.tscn"
const RIFLEMAN: String = "res://scenes/enemies/soldiers/rifleman.tscn"
const DRONE: String = "res://scenes/enemies/soldiers/drone.tscn"
const STALKER: String = "res://scenes/enemies/creatures/stalker.tscn"
const HOUND: String = "res://scenes/enemies/creatures/hound.tscn"
const HIVE: String = "res://scenes/enemies/creatures/hive.tscn"


func _make(path: String) -> Enemy:
	var enemy: Enemy = (load(path) as PackedScene).instantiate()
	add_child_autofree(enemy)
	enemy.activate(Vector3.ZERO, null, true)
	enemy.set_physics_process(false)
	return enemy


func _mesh(enemy: Enemy, part: String) -> MeshInstance3D:
	return enemy.get_node("Visual/" + part) as MeshInstance3D


func test_boxes_become_rounded_body_parts() -> void:
	var walker: Enemy = _make(WALKER)
	assert_true(_mesh(walker, "Head").mesh is SphereMesh)
	assert_true(_mesh(walker, "Torso").mesh is CapsuleMesh)
	for limb: String in ["ArmLeft", "ArmRight", "LegLeft", "LegRight"]:
		assert_true(_mesh(walker, limb).mesh is CapsuleMesh, limb)
		assert_not_null(walker.get_node_or_null("Visual/%sHitbox" % limb), "판정은 그대로 있다")
	assert_not_null(walker.get_node_or_null("Visual/Head/Eye"), "눈")
	assert_not_null(walker.get_node_or_null("Visual/ArmLeft/Hand"), "손")
	assert_not_null(walker.get_node_or_null("Visual/LegLeft/Foot"), "발")
	assert_gt(walker.data.eye_color.a, 0.0)


func test_soldiers_get_gear_and_drones_stay_as_they_are() -> void:
	var rifleman: Enemy = _make(RIFLEMAN)
	assert_not_null(rifleman.get_node_or_null("Visual/Head/Helmet"), "헬멧")
	assert_not_null(rifleman.get_node_or_null("Visual/Torso/Vest"), "조끼")
	assert_null(rifleman.get_node_or_null("Visual/Head/Eye"), "병사는 눈이 빛나지 않는다")
	assert_true(_mesh(rifleman, "ArmorGun").mesh is BoxMesh, "총은 그대로")
	var drone: Enemy = _make(DRONE)
	assert_false(drone.data.dress_model)
	assert_true(_mesh(drone, "Torso").mesh is BoxMesh)


func test_limbs_swing_when_walking_but_hitboxes_keep_the_pose() -> void:
	var walker: Enemy = _make(WALKER)
	var animator: BodyAnimator = walker._animator
	assert_true(animator.has_limbs())
	var left: Node3D = _mesh(walker, "LegLeft")
	var right: Node3D = _mesh(walker, "LegRight")
	var hitbox: Node3D = walker.get_node("Visual/LegLeftHitbox")
	var rest: Transform3D = left.transform
	var top: float = rest.origin.y + 0.4
	for i: int in 12:
		animator.update(0.05, walker.data.move_speed, false, true)
	assert_gt(animator.amount, 0.5)
	assert_false(left.transform.is_equal_approx(rest), "걸으면 다리가 움직인다")
	assert_true(hitbox.transform.origin.is_equal_approx(rest.origin), "판정은 걸음에 흔들리지 않는다(물리 비용)")
	# 관절(다리 위쪽 끝)은 제자리에 있고, 두 다리는 반대로 흔들린다.
	var hip: Vector3 = left.transform * Vector3(0.0, 0.4, 0.0)
	assert_almost_eq(hip.y, top, 0.01)
	assert_lt(signf(left.transform.origin.z) * signf(right.transform.origin.z), 0.0, "한쪽이 앞이면 다른 쪽은 뒤")
	animator.reset()
	assert_true(left.transform.is_equal_approx(rest), "풀에서 다시 꺼내면 쉬는 자세")


func test_standing_still_keeps_the_rest_pose_and_soldiers_hold_their_arms_up() -> void:
	var walker: Enemy = _make(WALKER)
	var leg: Node3D = _mesh(walker, "LegLeft")
	var rest: Transform3D = leg.transform
	for i: int in 10:
		walker._animator.update(0.05, 0.0, false, true)
	assert_true(leg.transform.is_equal_approx(rest), "서 있으면 움직이지 않는다")
	var rifleman: Enemy = _make(RIFLEMAN)
	var arm: Node3D = _mesh(rifleman, "ArmLeft")
	assert_gt(rifleman.data.arm_raise, 30.0)
	assert_lt(arm.transform.origin.z, -0.1, "총을 든 자세: 팔이 앞으로 올라가 있다")
	var arm_hitbox: Node3D = rifleman.get_node("Visual/ArmLeftHitbox")
	assert_true(arm_hitbox.transform.origin.is_equal_approx(arm.transform.origin), "든 팔의 판정은 팔과 같은 자리")


func test_attack_raises_the_arms() -> void:
	var walker: Enemy = _make(WALKER)
	var arm: Node3D = _mesh(walker, "ArmLeft")
	var before: float = (arm.transform * Vector3(0.0, -0.3, 0.0)).y
	for i: int in 12:
		walker._animator.update(0.05, 0.0, true, true)
	assert_gt(walker._animator.attack_blend, 0.9)
	assert_gt((arm.transform * Vector3(0.0, -0.3, 0.0)).y, before + 0.1, "공격할 때 손이 올라간다")
	var arm_hitbox: Node3D = walker.get_node("Visual/ArmLeftHitbox")
	assert_true(arm_hitbox.transform.origin.is_equal_approx(arm.transform.origin), "공격 자세는 판정도 따라간다")


func test_stalker_extras_share_the_body_material_so_the_cloak_hides_them() -> void:
	var stalker: Stalker = _make(STALKER) as Stalker
	var hand: MeshInstance3D = stalker.get_node("Visual/ArmLeft/Hand")
	assert_same(hand.material_override, _mesh(stalker, "ArmLeft").material_override)
	assert_null(stalker.get_node_or_null("Visual/Head/Eye"), "스토커는 눈이 빛나지 않는다(은신이 깨진다)")


func test_quadruped_and_limbless() -> void:
	var hound: Enemy = _make(HOUND)
	var animator: BodyAnimator = hound._animator
	for i: int in 6:
		animator.update(0.05, hound.data.move_speed, false, true)
	var front_left: float = _mesh(hound, "LegFrontLeft").transform.origin.z - (-0.4)
	var back_right: float = _mesh(hound, "LegBackRight").transform.origin.z - 0.42
	var front_right: float = _mesh(hound, "LegFrontRight").transform.origin.z - (-0.4)
	assert_gt(front_left * back_right, 0.0, "대각선 다리가 함께 나간다")
	assert_lt(front_left * front_right, 0.0)
	var hive: Enemy = _make(HIVE)
	assert_false(hive._animator.has_limbs())
	assert_true(_mesh(hive, "TumorSac").mesh is SphereMesh)
	assert_true(_mesh(hive, "ArmorShell").mesh is BoxMesh)
