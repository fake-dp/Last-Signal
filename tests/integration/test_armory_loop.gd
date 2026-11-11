extends GutTest
## 완료 기준: 1-1 클리어 → 상점(정비) → 재도전. 그리고 일시정지·설정 메뉴.

const ARMORY_SCENE: PackedScene = preload("res://scenes/ui/armory.tscn")
const CH1_1_SCENE: PackedScene = preload("res://scenes/stages/ch1_1/ch1_1.tscn")


func before_each() -> void:
	PlayerProfile.reset()
	SaveManager.delete_save(PlayerProfile.save_path)


func after_each() -> void:
	get_tree().paused = false
	PlayerProfile.reset()
	Radio.clear()
	Settings.reset_bindings()
	Settings.set_value(&"fov", 90.0)
	Settings.set_value(&"head_bob_enabled", true)


func _open_armory() -> Armory:
	var armory: Armory = ARMORY_SCENE.instantiate()
	add_child_autofree(armory)
	await wait_physics_frames(3)
	return armory


func _fast_stage(stage: StageController) -> void:
	var fast: StageData = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	for phase: PhaseData in fast.phases:
		phase.start_delay = 0.1
		if phase.duration > 0.0:
			phase.duration = 1.0
		var waves: WaveSetData = phase.wave_set.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
		waves.first_wave_delay = 0.1
		waves.intermission = 0.1
		for wave: WaveData in waves.waves:
			for entry: WaveEntry in wave.entries:
				entry.start_delay = 0.0
				entry.spawn_interval = 0.02
		phase.wave_set = waves
	stage.stage_data = fast


## 1-1을 끝까지 진행한다(적은 플레이어 이름으로 즉시 처치, 이동은 순간이동).
func _play_through(stage: StageController) -> void:
	var player: PlayerController = stage.get_node("Player")
	var deadline: int = Time.get_ticks_msec() + 60000
	while stage.state != StageController.State.COMPLETE and Time.get_ticks_msec() < deadline:
		await wait_physics_frames(6)
		for node: Node in stage.kit.pool.get_children():
			if (node as Enemy).is_alive():
				var info: DamageInfo = DamageInfo.new()
				info.amount = 9999.0
				info.source = player
				(node as Enemy).health.apply_damage(info)
		if stage.runner == null:
			continue
		var anchor: PhaseAnchor = stage.runner.anchor
		for item: SearchItem in anchor.search_items:
			if item.available and not item.collected:
				item.interact(player)
		if anchor.goal_zone != null and anchor.goal_zone.active and not anchor.goal_zone.contains(player):
			player.teleport(anchor.goal_zone.global_position + Vector3(0.0, 0.05, 0.0))


func test_armory_shows_new_game_state() -> void:
	var armory: Armory = await _open_armory()
	assert_eq(armory._credits.text, "크레딧  0")
	assert_eq(armory.selected_weapon, &"vs5_smg")
	assert_string_contains(armory._weapon_buttons[&"vs5_smg"].text, "장착 중")
	assert_string_contains(armory._weapon_buttons[&"r12_shotgun"].text, "1-1 클리어 시 해금")
	assert_eq(armory.selected_stage.id, "1-1")
	assert_string_contains(armory._stage_info.text, "아직 클리어하지 않음")
	assert_false(armory._deploy_button.disabled)
	armory.select_weapon(&"r12_shotgun")
	assert_true(armory._buy_button.visible)
	assert_true(armory._buy_button.disabled, "잠긴 무기는 살 수 없다")
	assert_false(armory._equip_button.visible)


func test_clear_shop_retry_loop() -> void:
	# --- 1) 1-1 클리어: 보상이 지급되고 저장된다 ---
	var first: StageController = CH1_1_SCENE.instantiate()
	first.autostart = false
	add_child(first)
	await wait_physics_frames(20)
	var first_player: PlayerController = first.get_node("Player")
	assert_eq(first_player.current_weapon().data.id, &"vs5_smg", "처음에는 기관단총")
	_fast_stage(first)
	first.begin_stage()
	await wait_physics_frames(10)
	# 부품 상자 하나 줍기
	(first.get_node("Pickups/PartsCourtyard") as PartsPickup).interact(first_player)
	await _play_through(first)
	assert_eq(first.state, StageController.State.COMPLETE)
	var earned_credits: int = first.stats.credits
	var earned_parts: int = first.stats.parts
	assert_gt(earned_credits, first.stage_data.clear_credits, "처치 보상 + 클리어 보상")
	assert_eq(earned_parts, first.stage_data.clear_parts + first.stage_data.parts_per_pickup + first.stats.new_stars * PlayerProfile.CATALOG.parts_per_star)
	assert_eq(PlayerProfile.credits, earned_credits)
	assert_eq(PlayerProfile.parts, earned_parts)
	assert_true(PlayerProfile.is_stage_cleared("1-1"))
	var result: ResultScreen = first.kit.result
	assert_string_contains((result.get_node("%ResultStats") as Label).text, "획득 크레딧")
	assert_string_contains((result.get_node("%ResultValues") as Label).text, str(earned_credits))
	assert_eq((result.get_node("%ResultHint") as Label).text, "Enter  정비로")
	assert_true(SaveManager.has_save(PlayerProfile.save_path), "클리어하면 자동 저장")
	first.free()
	Radio.clear()
	await wait_physics_frames(3)

	# --- 2) 정비: 산탄총 구매·장착, 강화, 특성 ---
	PlayerProfile.credits = maxi(PlayerProfile.credits, 2000)
	var before: int = PlayerProfile.credits
	var armory: Armory = await _open_armory()
	assert_eq(armory.selected_stage.id, "1-2", "다음 스테이지가 열리고 선택된다")
	assert_false(armory._stage_buttons["1-2"].disabled)
	assert_true(armory._stage_buttons["1-3"].disabled, "그다음은 아직 잠겨 있다")
	armory.select_stage(PlayerProfile.CATALOG.stage("1-1"))
	assert_string_contains(armory._stage_info.text, "클리어 1회")
	armory.select_weapon(&"r12_shotgun")
	assert_false(armory._buy_button.disabled, "1-1을 깼으니 산탄총이 풀린다")
	armory.buy_selected_weapon()
	assert_true(PlayerProfile.owns_weapon(&"r12_shotgun"))
	assert_eq(PlayerProfile.credits, before - 800)
	assert_true(armory._equip_button.visible)
	armory.equip_selected_weapon()
	assert_eq(PlayerProfile.primary_id, &"r12_shotgun")
	assert_string_contains(armory._weapon_buttons[&"r12_shotgun"].text, "장착 중")
	armory.upgrade_selected_weapon(UpgradeRules.TRACK_DAMAGE)
	assert_eq(PlayerProfile.upgrade_level(&"r12_shotgun", UpgradeRules.TRACK_DAMAGE), 1)
	assert_eq(PlayerProfile.parts, earned_parts - 2)
	assert_eq(armory._upgrade_labels[UpgradeRules.TRACK_DAMAGE].text, "데미지   1 / 3")
	armory.use_perk(&"vitality")
	assert_true(PlayerProfile.owned_perks.has(&"vitality"))
	armory.use_perk(&"vitality")
	assert_eq(PlayerProfile.equipped_perks, [&"vitality"] as Array[StringName])
	assert_eq(armory._perk_caption.text, "특성   1 / 1 칸")
	assert_eq(armory._credits.text, "크레딧  %d" % PlayerProfile.credits)

	# --- 3) 저장이 남아 있는지: 껐다 켠 것처럼 다시 읽는다 ---
	var credits_after_shop: int = PlayerProfile.credits
	PlayerProfile.reset()
	assert_true(PlayerProfile.load_profile())
	assert_eq(PlayerProfile.credits, credits_after_shop)
	assert_eq(PlayerProfile.primary_id, &"r12_shotgun")

	# --- 4) 재도전: 산 장비와 특성으로 시작한다 ---
	var second: StageController = CH1_1_SCENE.instantiate()
	second.autostart = false
	add_child_autofree(second)
	await wait_physics_frames(20)
	var second_player: PlayerController = second.get_node("Player")
	var shotgun: Weapon = second_player.current_weapon()
	assert_eq(shotgun.data.id, &"r12_shotgun")
	assert_almost_eq(shotgun.data.damage, 16.0 * 1.1, 0.001, "강화가 반영된다")
	assert_eq(second_player.weapon_handler.weapons[1].data.id, &"k7_pistol")
	assert_eq(second_player.stats.max_health, 125.0, "특성이 반영된다")
	_fast_stage(second)
	second.begin_stage()
	await _play_through(second)
	assert_eq(second.state, StageController.State.COMPLETE)
	assert_eq(int(PlayerProfile.cleared["1-1"]["clears"]), 2)
	assert_gt(PlayerProfile.credits, credits_after_shop, "다시 깨면 또 번다")


func test_chapter_tabs_show_that_chapters_stages() -> void:
	var stats: StageStats = StageStats.new()
	var armory: Armory = await _open_armory()
	assert_true(armory._chapter_buttons[2].disabled, "2장은 1장 보스를 깨야 열린다")
	armory.select_chapter(2)
	assert_eq(armory.selected_chapter, 1, "잠긴 장은 고를 수 없다")
	assert_true(armory._stage_buttons.has("1-B"))
	assert_false(armory._stage_buttons.has("2-1"))
	for id: String in ["1-1", "1-2", "1-3", "1-4", "1-5", "1-B"]:
		PlayerProfile.record_clear(id, stats)
	assert_false(armory._chapter_buttons[2].disabled)
	armory.select_chapter(2)
	assert_eq(armory.selected_chapter, 2)
	assert_true(armory._stage_buttons.has("2-1"))
	assert_false(armory._stage_buttons.has("1-1"), "선택한 장의 스테이지만 보인다")
	assert_false(armory._stage_buttons["2-1"].disabled)
	assert_true(armory._stage_buttons["2-2"].disabled)
	armory.select_stage(PlayerProfile.CATALOG.stage("2-1"))
	assert_string_contains(armory._stage_info.text, "추락한 헬기")
	assert_eq(armory._weapon_buttons.size(), 8)
	SaveManager.delete_save(PlayerProfile.save_path)


func test_failed_run_gives_nothing() -> void:
	var stage: StageController = CH1_1_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	await wait_physics_frames(20)
	_fast_stage(stage)
	stage.begin_stage()
	await wait_seconds(0.5)
	stage.stats.credits = 500
	var info: DamageInfo = DamageInfo.new()
	info.amount = 9999.0
	(stage.get_node("Player") as PlayerController).take_damage(info)
	await wait_physics_frames(3)
	assert_eq(stage.state, StageController.State.FAILED)
	assert_eq(PlayerProfile.credits, 0, "클리어해야 지급된다")
	assert_false(PlayerProfile.is_stage_cleared("1-1"))


func test_pause_menu_pauses_and_resumes() -> void:
	var stage: StageController = CH1_1_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	await wait_physics_frames(20)
	_fast_stage(stage)
	stage.begin_stage()
	await wait_physics_frames(5)
	var menu: PauseMenu = stage.kit.pause_menu
	assert_false(menu.is_open())
	# 멈춘 동안에는 프레임을 기다리지 않는다(테스트 러너도 멈춘다).
	menu.open()
	assert_true(menu.is_open())
	assert_true(get_tree().paused)
	assert_true(menu._restart_button.visible)
	menu.resume()
	assert_false(menu.is_open())
	assert_false(get_tree().paused)

	# 체크포인트에서 다시 시작
	var player: PlayerController = stage.get_node("Player")
	player.teleport(Vector3(20.0, 0.05, 20.0))
	menu.open()
	menu._on_restart_pressed()
	assert_false(get_tree().paused)
	await wait_physics_frames(3)
	assert_lt(player.global_position.distance_to(stage.get_node("Phases/search").call(&"checkpoint_position")), 0.5)
	assert_eq(stage.stats.deaths, 1)


func test_pause_menu_does_not_open_over_briefing() -> void:
	var stage: StageController = CH1_1_SCENE.instantiate()
	add_child_autofree(stage)
	await wait_physics_frames(5)
	assert_true(stage.kit.briefing.visible)
	stage.kit.pause_menu.open()
	assert_false(stage.kit.pause_menu.is_open())
	assert_false(get_tree().paused)


func test_settings_menu_changes_values_and_rebinds() -> void:
	var armory: Armory = await _open_armory()
	var menu: SettingsMenu = armory._settings
	assert_false(menu.visible)
	armory._on_settings_pressed()
	assert_true(menu.visible)
	menu._step(&"fov", 5.0, Settings.FOV_MIN, Settings.FOV_MAX)
	assert_eq(Settings.fov, 95.0)
	assert_eq(menu._value_labels[&"fov"][0].text, "95")
	for i: int in 10:
		menu._step(&"fov", 5.0, Settings.FOV_MIN, Settings.FOV_MAX)
	assert_eq(Settings.fov, Settings.FOV_MAX, "한계를 넘지 않는다")
	menu._toggle(&"head_bob_enabled")
	assert_false(Settings.head_bob_enabled)
	assert_eq(menu._toggle_buttons[&"head_bob_enabled"][0].text, "꺼짐")

	menu._on_binding_pressed(&"jump")
	assert_true(menu.is_listening())
	assert_eq(menu._binding_buttons[&"jump"].text, "입력 대기…")
	var key: InputEventKey = InputEventKey.new()
	key.physical_keycode = KEY_J
	key.pressed = true
	menu._input(key)
	assert_false(menu.is_listening())
	assert_eq(menu._binding_buttons[&"jump"].text, "J")
	assert_true(InputMap.action_has_event(&"jump", key))

	menu.close()
	assert_false(menu.visible)
	var config: ConfigFile = ConfigFile.new()
	assert_eq(config.load(Settings.save_path), OK, "닫을 때 저장한다")
	assert_eq(float(config.get_value("settings", "fov")), Settings.FOV_MAX)
	assert_true(config.has_section_key("input", "jump"))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.save_path))
