extends GutTest
## 다듬기 ②: 총기 모형(8종)과 전투 이펙트(탄피 · 예광 · 착탄 파편 · 폭발 · 불길 · 증기).

const CH1_1: PackedScene = preload("res://scenes/stages/ch1_1/ch1_1.tscn")

var stage: StageController
var player: PlayerController
var effects: EffectsPool


func before_each() -> void:
	stage = CH1_1.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	await wait_physics_frames(20)
	player = stage.get_node("Player")
	effects = stage.kit.effects


func after_each() -> void:
	Input.action_release(&"fire")
	Radio.clear()
	PlayerProfile.reset()


func _top(node: MeshInstance3D) -> float:
	return node.position.y + (node.mesh as BoxMesh).size.y * 0.5


func test_every_weapon_model_has_its_working_parts_and_lined_up_sights() -> void:
	for data: WeaponData in PlayerProfile.CATALOG.weapons:
		var weapon: Weapon = (load(data.scene_path) as PackedScene).instantiate()
		add_child_autofree(weapon)
		var view: WeaponViewmodel = weapon.get_node("Viewmodel")
		var id: String = String(data.id)
		assert_not_null(view.muzzle_flash, id)
		assert_not_null(view.eject_point, id)
		assert_false(view.muzzle_flash.visible, "%s: 쏘기 전에는 화염이 보이지 않는다" % id)
		assert_not_null(view.get_node_or_null("ArmRight"), "%s: 오른팔" % id)
		assert_not_null(view.get_node_or_null("ArmLeft"), "%s: 왼팔" % id)
		# 손은 손바닥 · 손가락 · 엄지로 총을 쥔다(두 손 모두).
		for part: String in ["HandRightPalm", "HandRightFinger0", "HandRightIndex", "HandRightThumb", "HandLeftPalm", "HandLeftFinger0", "HandLeftThumb"]:
			assert_not_null(view.get_node_or_null(part), "%s: %s" % [id, part])
		assert_gt(view.get_child_count(), 12, "%s: 조각 수" % id)
		# 조준선(가늠자 윗면 또는 조준경 중심)이 조준 위치와 맞아야 조준했을 때 화면 한가운데에 온다.
		var sight_line: float = -data.viewmodel_ads_position.y
		var scope: Node3D = view.get_node_or_null("ScopeTube")
		if scope != null:
			assert_almost_eq(scope.position.y, sight_line, 0.002, "%s: 조준경 높이" % id)
		else:
			assert_almost_eq(_top(view.get_node("RearSightLeft")), sight_line, 0.002, "%s: 가늠자 높이" % id)
		# 조준하면 총이 카메라 쪽으로 온다 — 뒤끝이 카메라에 너무 가까우면 화면을 가린다.
		var rear: float = -INF
		for child: Node in view.get_children():
			var part: MeshInstance3D = child as MeshInstance3D
			if part != null and part.mesh is BoxMesh and not part.name.begins_with("Arm"):
				rear = maxf(rear, part.position.z + (part.mesh as BoxMesh).size.z * 0.5)
		assert_lt(rear, -data.viewmodel_ads_position.z - 0.1, "%s: 개머리판이 카메라에서 10cm 이상 떨어져 있다" % id)
		assert_lt((view.get_node("Muzzle") as Node3D).position.z, -0.1, id)


func test_firing_ejects_a_casing_and_draws_a_tracer() -> void:
	watch_signals(EventBus)
	stage.begin_stage()
	await wait_physics_frames(10)
	assert_eq(effects.active_casings(), 0)
	Input.action_press(&"fire")
	await wait_physics_frames(4)
	Input.action_release(&"fire")
	assert_signal_emitted(EventBus, "casing_ejected")
	assert_signal_emitted(EventBus, "tracer_fired")
	assert_gt(effects.active_casings(), 0, "탄피가 튀어나온다")
	await wait_seconds(effects.data.casing_lifetime + 0.3)
	assert_eq(effects.active_casings(), 0, "잠시 뒤 사라진다")
	assert_eq(effects.active_tracers(), 0)


func test_casings_fall_and_tracers_are_brief() -> void:
	effects.eject_casing(Transform3D(Basis.IDENTITY, Vector3(0.0, 2.0, 0.0)), Vector3.RIGHT)
	var casing: MeshInstance3D = effects._casings[effects._next_casing - 1]
	await wait_seconds(0.4)
	assert_gt(casing.global_position.x, 0.3, "옆으로 튀어나가고")
	assert_lt(casing.global_position.y, 1.9, "떨어진다")
	effects.show_tracer(Vector3(0.0, 1.5, 0.0), Vector3(0.0, 1.5, -40.0))
	assert_eq(effects.active_tracers(), 1)
	var tracer: MeshInstance3D = effects._tracers[effects._next_tracer - 1]
	assert_almost_eq(tracer.global_transform.basis.z.length(), 40.0 - effects.data.tracer_start_offset, 0.01, "총구 앞에서 착탄점까지")
	await wait_seconds(effects.data.tracer_time + 0.1)
	assert_eq(effects.active_tracers(), 0, "한순간만 보인다")
	effects.show_tracer(Vector3.ZERO, Vector3(0.0, 0.0, -2.0))
	assert_eq(effects.active_tracers(), 0, "코앞의 착탄에는 그리지 않는다")


func test_launcher_has_no_casing_and_the_pool_reuses_objects() -> void:
	assert_false(PlayerProfile.CATALOG.weapon(&"gl3_launcher").ejects_casing)
	assert_true(PlayerProfile.CATALOG.weapon(&"vk4_rifle").ejects_casing)
	var before: int = effects.get_child_count()
	for i: int in effects.data.casing_pool * 3:
		effects.eject_casing(Transform3D.IDENTITY, Vector3.UP)
		effects.show_tracer(Vector3.ZERO, Vector3(0.0, 0.0, -30.0))
		EventBus.bullet_impact.emit(Vector3.ZERO, Vector3.UP, &"default")
	assert_eq(effects.get_child_count(), before, "쏠 때마다 새로 만들지 않는다")
	assert_eq(effects.active_casings(), effects.data.casing_pool)


func test_impacts_puff_dust_or_blood() -> void:
	EventBus.bullet_impact.emit(Vector3(1.0, 0.0, 1.0), Vector3.UP, &"default")
	var dust: FxBurst = effects._bursts[&"default"][0]
	assert_true(dust.is_flowing())
	assert_almost_eq(dust.global_position.x, 1.0, 0.001)
	EventBus.bullet_impact.emit(Vector3(2.0, 1.0, 0.0), Vector3.UP, &"flesh")
	var blood: FxBurst = effects._bursts[&"flesh"][0]
	assert_true(blood.is_flowing(), "살에 맞으면 다른 효과")
	assert_almost_eq(blood.global_position.x, 2.0, 0.001)


func test_explosion_and_fire_have_particles() -> void:
	var projectile: ThrowableProjectile = (load("res://scenes/weapons/throwable_projectile.tscn") as PackedScene).instantiate()
	add_child_autofree(projectile)
	var firebomb: ThrowableData = (load("res://data/throwables/firebomb.tres") as ThrowableData).duplicate()
	firebomb.burn_duration = 0.6
	projectile.launch(firebomb, Vector3(0.0, 0.5, -20.0), Vector3.DOWN * 5.0, null)
	var exploded: bool = false
	for i: int in 60:
		await wait_physics_frames(2)
		if projectile._exploded:
			exploded = true
			break
	assert_true(exploded)
	assert_true(projectile._explosion_fx.is_flowing(), "폭발 파티클")
	assert_true(projectile._burn_fx.is_flowing(), "불길이 타는 동안 불꽃")
	await wait_seconds(1.0)
	assert_false(projectile._burn_fx.is_flowing(), "불이 꺼지면 멎는다")


func test_env_hazard_particles_follow_its_state() -> void:
	var data: EnvHazardData = (load("res://data/stages/hazard_steam.tres") as EnvHazardData).duplicate()
	data.idle_time = 0.3
	data.warn_time = 0.2
	data.active_time = 0.5
	assert_not_null(data.effect)
	var hazard: EnvHazard = EnvHazard.new()
	hazard.data = data
	hazard.size = Vector3(4.0, 3.0, 2.0)
	add_child_autofree(hazard)
	hazard.global_position = Vector3(0.0, 0.0, -40.0)
	assert_false(hazard._fx.is_flowing(), "꺼져 있을 때는 나오지 않는다")
	var on: bool = false
	for i: int in 60:
		await wait_physics_frames(2)
		if hazard.is_active():
			on = true
			break
	assert_true(on)
	assert_true(hazard._fx.is_flowing(), "켜져 있는 동안 증기가 나온다")
	assert_not_null((load("res://data/stages/hazard_electric.tres") as EnvHazardData).effect)


func test_soldier_shots_leave_tracers() -> void:
	watch_signals(EventBus)
	player.stats.max_health = 100000.0
	player.health.setup(100000.0)
	player.teleport(Vector3(0.0, 0.05, -8.0))
	var soldier: Soldier = stage.kit.pool.spawn(load("res://scenes/enemies/soldiers/shotgunner.tscn"), Vector3(0.0, 0.1, -16.0), player) as Soldier
	var fired: bool = false
	for i: int in 200:
		await wait_physics_frames(3)
		if soldier.ammo < soldier.soldier_data().magazine:
			fired = true
			break
	assert_true(fired)
	assert_signal_emitted(EventBus, "tracer_fired")


func test_left_hand_swaps_the_magazine_while_reloading() -> void:
	for data: WeaponData in PlayerProfile.CATALOG.weapons:
		var weapon: Weapon = (load(data.scene_path) as PackedScene).instantiate()
		add_child_autofree(weapon)
		var view: WeaponViewmodel = weapon.get_node("Viewmodel")
		var id: String = String(data.id)
		var palm: Node3D = view.get_node("HandLeftPalm")
		var arm: Node3D = view.get_node("ArmLeft")
		var right: Node3D = view.get_node("HandRightPalm")
		var magazine: Node3D = null
		for magazine_name: String in WeaponViewmodel.MAGAZINE_NAMES:
			if magazine == null:
				magazine = view.get_node_or_null(magazine_name)
		assert_not_null(magazine, "%s: 탄창(또는 한 발씩 넣는 탄)" % id)
		var palm_rest: Vector3 = palm.position
		var arm_rest: Vector3 = arm.position
		var right_rest: Vector3 = right.position
		var magazine_rest: Vector3 = magazine.position
		weapon.set_ammo(0, data.magazine_size)
		assert_true(weapon.request_reload(), id)
		# 탄창을 빼 내린 한가운데까지 기다린다.
		var window: Vector2 = data.viewmodel_reload_swap_window
		await wait_seconds(data.reload_time_empty * (window.x + window.y) * 0.5)
		assert_true(weapon.is_reloading, "%s: 아직 재장전 중" % id)
		assert_lt(palm.position.y, palm_rest.y - data.viewmodel_reload_hand_drop * 0.5, "%s: 왼손이 내려갔다" % id)
		assert_lt(magazine.position.y, magazine_rest.y - data.viewmodel_reload_hand_drop * 0.5, "%s: 탄창이 손을 따라 내려갔다" % id)
		assert_almost_eq((arm.position - arm_rest).y, (palm.position - palm_rest).y, 0.001, "%s: 팔이 손과 함께 움직인다" % id)
		assert_eq(right.position, right_rest, "%s: 오른손은 손잡이에 그대로" % id)
		weapon.cancel_reload()
		await wait_seconds(0.5)
		assert_almost_eq(palm.position, palm_rest, Vector3.ONE * 0.001, "%s: 왼손이 제자리로" % id)
		assert_almost_eq(magazine.position, magazine_rest, Vector3.ONE * 0.001, "%s: 탄창이 제자리로" % id)
		weapon.queue_free()


func test_screen_edges_redden_when_hit_and_pulse_at_low_health() -> void:
	var post: PostProcess = stage.get_node("PostProcess") if stage.has_node("PostProcess") else stage.kit.get_node("PostProcess")
	assert_eq(post.hurt, 0.0)
	assert_eq(post.danger, 0.0)
	EventBus.player_health_changed.emit(100.0, 100.0)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 20.0
	EventBus.player_damaged.emit(info)
	assert_gt(post.hurt, 0.3, "맞으면 가장자리가 붉어진다")
	var first: float = post.hurt
	await wait_seconds(0.3)
	assert_lt(post.hurt, first, "곧 가라앉는다")
	EventBus.player_health_changed.emit(80.0, 100.0)
	assert_eq(post.danger, 0.0, "체력이 넉넉하면 맥동하지 않는다")
	EventBus.player_health_changed.emit(10.0, 100.0)
	assert_gt(post.danger, 0.3, "체력이 낮으면 붉게 맥동한다")
	var low: float = post.danger
	EventBus.player_health_changed.emit(25.0, 100.0)
	assert_lt(post.danger, low, "체력이 조금 차면 약해진다")
	EventBus.player_health_changed.emit(100.0, 100.0)
	assert_eq(post.danger, 0.0)


func test_dead_enemies_leave_spreading_blood_and_the_pool_recycles() -> void:
	var blood: BloodPools = stage.kit.get_node("BloodPools")
	assert_eq(blood.active_count(), 0)
	var walker: PackedScene = load("res://scenes/enemies/infected/walker.tscn")
	var enemy: Enemy = stage.kit.pool.spawn(walker, player.global_position + Vector3(0.0, 0.0, -6.0), player)
	await wait_physics_frames(3)
	var at: Vector3 = enemy.global_position
	var info: DamageInfo = DamageInfo.new()
	info.amount = 99999.0
	info.source = player
	enemy.health.apply_damage(info)
	assert_eq(blood.active_count(), 1, "쓰러진 자리에 핏자국")
	var pool: MeshInstance3D = blood.get_child(0)
	assert_almost_eq(pool.global_position.x, at.x, 0.01)
	assert_almost_eq(pool.global_position.z, at.z, 0.01)
	var small: float = pool.scale.x
	await wait_seconds(0.6)
	assert_gt(pool.scale.x, small, "천천히 번진다")
	for i: int in blood.data.blood_pool_size + 5:
		EventBus.enemy_died.emit(enemy, info)
	assert_eq(blood.active_count(), blood.data.blood_pool_size, "개수는 풀 크기를 넘지 않는다")


func test_stages_have_ground_grime_and_air_particles() -> void:
	var grime: Node = stage.get_node("Grime")
	for kind: String in ["Stains", "Puddles", "Debris", "Litter"]:
		assert_gt((grime.get_node(kind) as InstancedMesh).transforms.size(), 10, kind)
	assert_null(grime.find_child("CollisionShape3D", true, false), "흔적에는 충돌이 없다")
	var air: AirParticles = stage.get_node("AirParticles")
	assert_true(air.emitting)
	assert_false(air.local_coords, "입자는 월드에 남는다")
	await wait_physics_frames(3)
	assert_almost_eq(air.global_position, player.camera.global_position, Vector3.ONE * 0.5, "카메라를 따라다닌다")
	# 3장 설산은 얼룩 대신 눈이 내린다.
	var snow: StageController = (load("res://scenes/stages/ch3_1/ch3_1.tscn") as PackedScene).instantiate()
	snow.autostart = false
	add_child_autofree(snow)
	await wait_physics_frames(5)
	assert_gt((snow.get_node("AirParticles") as AirParticles).amount, air.amount * 3, "눈은 훨씬 많다")
	assert_null(snow.get_node("Grime").get_node_or_null("Stains"), "눈 위에는 얼룩이 없다")
