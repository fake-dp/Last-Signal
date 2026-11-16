extends GutTest
## 캠페인 전체(1장 1-1 ~ 1-B, 2장 2-1 ~ 2-B, 3장 3-1 ~ 3-F): 모든 스테이지가 기획대로 구성돼 있고, 길이 이어져 있고, 처음부터 끝까지 진행되는지.
## 시간(대기·웨이브 간격·버티는 시간)만 줄이고 맵·국면·규칙은 실제 그대로 쓴다.

const K: Dictionary = {
	"H": PhaseData.Kind.HOLD, "S": PhaseData.Kind.SEARCH, "P": PhaseData.Kind.PUSH,
	"E": PhaseData.Kind.ESCORT, "X": PhaseData.Kind.EXTRACT, "B": PhaseData.Kind.BOSS,
	"T": PhaseData.Kind.STEALTH,
}
## PLANNING §3.2 의 국면 구성.
const PLAN: Dictionary = {
	"1-1": "SHPX", "1-2": "PSHE", "1-3": "HSPX", "1-4": "PHPH", "1-5": "PSHX", "1-B": "B",
	"2-1": "SHP", "2-2": "TPH", "2-3": "PSHX", "2-4": "PEH", "2-5": "TSPH", "2-B": "B",
	"3-1": "TPH", "3-2": "SHP", "3-3": "PSHX", "3-4": "HPH", "3-5": "PSHT", "3-F": "TPBX",
}


func after_each() -> void:
	Radio.clear()
	PlayerProfile.reset()


func _stage_data(id: String) -> StageData:
	return PlayerProfile.CATALOG.stage(id)


func _open(id: String) -> StageController:
	var stage: StageController = (load(_stage_data(id).scene_path) as PackedScene).instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	await wait_physics_frames(20)
	return stage


func _use_fast_stage(stage: StageController) -> void:
	var fast: StageData = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	for phase: PhaseData in fast.phases:
		phase.start_delay = 0.1
		if phase.duration > 0.0:
			phase.duration = 1.0
		if phase.wave_set != null:
			var waves: WaveSetData = phase.wave_set.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
			waves.first_wave_delay = 0.1
			waves.intermission = 0.1
			waves.spawn_retry_interval = 0.05
			for wave: WaveData in waves.waves:
				for entry: WaveEntry in wave.entries:
					entry.start_delay = 0.0
					entry.spawn_interval = 0.02
			phase.wave_set = waves
	stage.stage_data = fast


## 끝까지 진행한다: 적은 플레이어 이름으로 즉시 처치, 목표물은 직접 회수, 도착 지점은 순간이동, 호위 대상은 빠르게.
func _play_through(stage: StageController, seconds: float = 60.0) -> void:
	var player: PlayerController = stage.get_node("Player")
	var deadline: int = Time.get_ticks_msec() + int(seconds * 1000.0)
	while stage.state != StageController.State.COMPLETE and Time.get_ticks_msec() < deadline:
		await wait_physics_frames(6)
		for node: Node in stage.kit.pool.get_children():
			if (node as Enemy).is_alive():
				var info: DamageInfo = DamageInfo.new()
				info.amount = 99999.0
				info.source = player
				(node as Enemy).health.apply_damage(info)
		if stage.state == StageController.State.FAILED:
			fail_test("스테이지 실패: 국면 %d" % stage.phase_index)
			return
		if stage.runner == null:
			continue
		var anchor: PhaseAnchor = stage.runner.anchor
		for item: SearchItem in anchor.search_items:
			if item.available and not item.collected:
				item.interact(player)
		if anchor.goal_zone != null and anchor.goal_zone.active and not anchor.goal_zone.contains(player):
			player.teleport(anchor.goal_zone.global_position + Vector3(0.0, 0.05, 0.0))
		if anchor.escort != null and anchor.escort.escorting:
			anchor.escort.data = anchor.escort.data.duplicate()
			anchor.escort.data.move_speed = 30.0
			anchor.escort.data.follow_radius = 1000.0
			anchor.escort.data.threat_radius = 0.0


func test_catalog_lists_stages_in_order() -> void:
	var ids: Array[String] = []
	for stage: StageData in PlayerProfile.CATALOG.stages:
		ids.append(stage.id)
		assert_eq(stage.chapter, int(stage.id.left(1)))
		assert_true(ResourceLoader.exists(stage.scene_path), "씬 없음: %s" % stage.scene_path)
		assert_ne(stage.briefing, "")
		assert_gt(stage.clear_credits, 0)
	assert_eq(ids, ["1-1", "1-2", "1-3", "1-4", "1-5", "1-B", "2-1", "2-2", "2-3", "2-4", "2-5", "2-B",
		"3-1", "3-2", "3-3", "3-4", "3-5", "3-F"] as Array[String])


func test_phase_layout_matches_plan() -> void:
	for id: String in PLAN:
		var data: StageData = _stage_data(id)
		var layout: String = ""
		for phase: PhaseData in data.phases:
			layout += str(K.find_key(phase.kind))
			assert_ne(phase.objective, "", "%s/%s 목표 문구" % [id, phase.id])
			assert_gt(phase.radio_on_start.size(), 0, "%s/%s 시작 무전" % [id, phase.id])
		assert_eq(layout, PLAN[id], "%s 국면 구성" % id)


func test_every_enemy_type_appears_in_its_chapter() -> void:
	var seen: Dictionary = {}
	for stage: StageData in PlayerProfile.CATALOG.stages:
		for phase: PhaseData in stage.phases:
			if phase.wave_set == null:
				continue
			for wave: WaveData in phase.wave_set.waves:
				for entry: WaveEntry in wave.entries:
					var kind: String = entry.enemy_scene.resource_path.get_file().get_basename()
					if not seen.has(kind):
						seen[kind] = stage.chapter
	for kind: String in ["walker", "runner", "bloater", "screamer", "crawler", "armored"]:
		assert_eq(seen.get(kind, 0), 1, "1장에 %s 가 나와야 한다" % kind)
	for kind: String in ["rifleman", "shotgunner", "sniper", "shield", "grenadier", "medic", "drone"]:
		assert_eq(seen.get(kind, 0), 2, "2장에 %s 가 나와야 한다" % kind)
	for kind: String in ["hound", "stalker", "spitter", "breacher", "hive"]:
		assert_eq(seen.get(kind, 0), 3, "3장에 %s 가 나와야 한다" % kind)


func test_every_stage_is_connected() -> void:
	# 모든 생성 지점에서 그 국면의 체크포인트·도착 지점·목표물까지 내비메시 경로가 닿아야 한다.
	for id: String in PLAN:
		var stage: StageController = await _open(id)
		var map: RID = stage.get_world_3d().navigation_map
		for phase: PhaseData in stage.stage_data.phases:
			var anchor: PhaseAnchor = stage.get_node("Phases/" + String(phase.id))
			assert_not_null(anchor.checkpoint, "%s/%s 체크포인트" % [id, phase.id])
			var targets: Array[Vector3] = [anchor.checkpoint_position()]
			if anchor.goal_zone != null:
				targets.append(anchor.goal_zone.global_position)
			for item: SearchItem in anchor.search_items:
				# 목표물은 받침대 위(0.8m)에 있다 → 바로 앞 바닥까지 닿는지 본다.
				targets.append(item.global_position - Vector3(0.0, 0.8, 0.0))
			assert_gt(anchor.spawn_points.size(), 0, "%s/%s 생성 지점" % [id, phase.id])
			for point: SpawnPoint in anchor.spawn_points:
				if point.group == &"roof":
					continue  # 지붕 위 저격수 자리: 내려오지 않는다
				for target: Vector3 in targets:
					var path: PackedVector3Array = NavigationServer3D.map_get_path(map, point.global_position, target, true)
					var reached: bool = path.size() > 1 and path[path.size() - 1].distance_to(target) < 2.0
					assert_true(reached, "%s/%s: %s → %s 경로가 닿지 않음" % [id, phase.id, point.name, target])
		# 수집품: 첫 체크포인트에서 걸어서 닿을 수 있어야 한다.
		var first: PhaseAnchor = stage.get_node("Phases/" + String(stage.stage_data.phases[0].id))
		for collectible: CollectibleData in PlayerProfile.CATALOG.extra(id).collectibles:
			var route: PackedVector3Array = NavigationServer3D.map_get_path(map, first.checkpoint_position(), collectible.position, true)
			var found: bool = route.size() > 1 and route[route.size() - 1].distance_to(collectible.position) < 1.5
			assert_true(found, "%s 수집품 %s 에 닿지 않음" % [id, collectible.id])
		stage.free()
		await wait_physics_frames(2)


func test_every_stage_plays_from_start_to_finish() -> void:
	for id: String in PLAN:
		PlayerProfile.reset()
		var stage: StageController = await _open(id)
		_use_fast_stage(stage)
		stage.begin_stage()
		await _play_through(stage)
		assert_eq(stage.state, StageController.State.COMPLETE, "%s 클리어" % id)
		assert_eq(stage.phase_index, stage.stage_data.phases.size() - 1, "%s 마지막 국면까지" % id)
		assert_true(PlayerProfile.is_stage_cleared(id))
		assert_gt(stage.stats.credits, 0)
		stage.free()
		Radio.clear()
		await wait_physics_frames(3)


func test_stages_unlock_in_order_and_bosses_unlock_chapters() -> void:
	var stages: Array[StageData] = PlayerProfile.CATALOG.stages
	assert_true(PlayerProfile.is_stage_unlocked(stages[0]))
	assert_false(PlayerProfile.is_stage_unlocked(stages[1]))
	assert_eq(PlayerProfile.chapters_unlocked(), 1)
	var stats: StageStats = StageStats.new()
	for i: int in stages.size():
		assert_true(PlayerProfile.is_stage_unlocked(stages[i]), "%s 가 열려 있어야 한다" % stages[i].id)
		if i + 1 < stages.size():
			assert_false(PlayerProfile.is_stage_unlocked(stages[i + 1]))
		PlayerProfile.record_clear(stages[i].id, stats)
		if stages[i].id == "1-B":
			assert_eq(PlayerProfile.chapters_unlocked(), 2, "1장 보스를 깨면 2장이 열린다")
			assert_eq(PlayerProfile.perk_slots(), 2, "장이 열리면 특성 칸이 하나 늘어난다")
			assert_true(PlayerProfile.is_weapon_unlocked(PlayerProfile.CATALOG.weapon(&"dr7_dmr")))
			assert_false(PlayerProfile.is_weapon_unlocked(PlayerProfile.CATALOG.weapon(&"lm6_lmg")))
		if stages[i].id == "2-B":
			assert_eq(PlayerProfile.chapters_unlocked(), 3, "2장 보스를 깨면 3장이 열린다")
			assert_false(PlayerProfile.is_weapon_unlocked(PlayerProfile.CATALOG.weapon(&"gl3_launcher")))
	assert_eq(PlayerProfile.chapters_unlocked(), 3, "마지막 스테이지는 새 장을 열지 않는다")
	assert_eq(PlayerProfile.perk_slots(), 3)
	for weapon: WeaponData in PlayerProfile.CATALOG.weapons:
		assert_true(PlayerProfile.is_weapon_unlocked(weapon), "%s 해금" % weapon.id)
	assert_true(PlayerProfile.is_weapon_unlocked(PlayerProfile.CATALOG.weapon(&"vk4_rifle")), "1-2 클리어로 돌격소총 해금")
	SaveManager.delete_save(PlayerProfile.save_path)


func test_dark_stage_starts_with_flashlight_on() -> void:
	var subway: StageController = await _open("1-4")
	var player: PlayerController = subway.get_node("Player")
	assert_true(subway.stage_data.dark)
	assert_false(player.flashlight.is_on)
	subway.begin_stage()
	assert_true(player.flashlight.is_on, "어두운 스테이지는 켠 채로 시작")
	assert_true(player.flashlight.visible)
	Input.action_press(&"flashlight")
	await wait_physics_frames(3)
	Input.action_release(&"flashlight")
	assert_false(player.flashlight.is_on, "T 로 끈다")
	var environment: Environment = (subway.get_node("WorldEnvironment") as WorldEnvironment).environment
	assert_lt(environment.ambient_light_energy, 0.3, "지하는 거의 암흑")


func test_power_restore_turns_on_lights() -> void:
	var subway: StageController = await _open("1-4")
	var track: PhaseAnchor = subway.get_node("Phases/track")
	assert_gt(track.phase_lights.size(), 5)
	for light: Light3D in track.phase_lights:
		assert_false(light.visible, "전원 복구 전에는 꺼져 있다")
	_use_fast_stage(subway)
	subway.begin_stage(2)
	for light: Light3D in track.phase_lights:
		assert_true(light.visible, "선로 국면이 시작되면 켜진다")


## 1-3: 2층의 적이 경사로를 타고 옥상의 플레이어에게 올라온다(경사로 옆 턱에 걸려 서 있던 문제).
func test_hospital_enemies_climb_from_the_second_floor_to_the_roof() -> void:
	var stage: StageController = await _open("1-3")
	var player: PlayerController = stage.get_node("Player")
	var roof: PhaseAnchor = stage.get_node("Phases").get_child(3)
	player.teleport(roof.checkpoint.global_position + Vector3(0.0, 0.05, 0.0))
	assert_gt(player.global_position.y, 8.0, "플레이어는 옥상에 있다")
	var runner: PackedScene = load("res://scenes/enemies/infected/runner.tscn")
	var climbers: Array[Enemy] = []
	for at: Vector3 in [Vector3(0.0, 4.3, -50.0), Vector3(-8.0, 4.3, -57.0), Vector3(5.0, 4.3, -47.0)]:
		climbers.append(stage.kit.pool.spawn(runner, at, player))
	var deadline: int = Time.get_ticks_msec() + 20000
	var on_roof: int = 0
	while on_roof < climbers.size() and Time.get_ticks_msec() < deadline:
		await wait_physics_frames(10)
		on_roof = 0
		for enemy: Enemy in climbers:
			if enemy.global_position.y > 8.0:
				on_roof += 1
	assert_eq(on_roof, climbers.size(), "2층에서 출발한 적이 모두 옥상에 올라왔다")
