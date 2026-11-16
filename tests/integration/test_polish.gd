extends GutTest
## M9 완성도: 난이도 3단계, 별·도전 과제, 수집품과 기록 보관함, 타이틀 화면, 접근성 옵션.

const CH1_1: PackedScene = preload("res://scenes/stages/ch1_1/ch1_1.tscn")
const ARMORY_SCENE: PackedScene = preload("res://scenes/ui/armory.tscn")
const TITLE_SCENE: PackedScene = preload("res://scenes/ui/title.tscn")
const WALKER: PackedScene = preload("res://scenes/enemies/infected/walker.tscn")
const ACCESS_KEYS: Dictionary = {
	&"subtitle_background": 0.5, &"hud_scale": 1.0, &"aim_toggle": false, &"crouch_toggle": false,
	&"reduce_flashes": false, &"hud_accent": 0,
}


func before_each() -> void:
	PlayerProfile.reset()
	SaveManager.delete_save(PlayerProfile.save_path)
	GameState.set_difficulty(GameState.Difficulty.NORMAL)


func after_each() -> void:
	for action: StringName in [&"aim", &"crouch", &"jump"]:
		Input.action_release(action)
	get_tree().paused = false
	GameState.set_difficulty(GameState.Difficulty.NORMAL)
	PlayerProfile.reset()
	SaveManager.delete_save(PlayerProfile.save_path)
	Radio.clear()
	for key: StringName in ACCESS_KEYS:
		Settings.set_value(key, ACCESS_KEYS[key])


func _open_stage(scene: PackedScene = CH1_1) -> StageController:
	var stage: StageController = scene.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	await wait_physics_frames(20)
	stage.stage_data = stage.stage_data.duplicate_deep(Resource.DEEP_DUPLICATE_INTERNAL)
	for phase: PhaseData in stage.stage_data.phases:
		phase.start_delay = 0.1
	return stage


func _stats(time: float = 100.0) -> StageStats:
	var stats: StageStats = StageStats.new()
	stats.time = time
	return stats


# ---------- 난이도 ----------

func test_four_difficulties_get_harder() -> void:
	assert_eq(GameState.RULES.size(), 4)
	assert_eq(GameState.ORDER.size(), 4, "화면에는 쉬움부터 차례로")
	var easy: DifficultyData = GameState.RULES[GameState.Difficulty.EASY]
	assert_eq(GameState.ORDER[0], GameState.Difficulty.EASY)
	assert_lt(easy.enemy_health_multiplier, 1.0)
	assert_lt(easy.enemy_damage_multiplier, 1.0)
	assert_lt(easy.wave_count_multiplier, 1.0)
	assert_gt(easy.ammo_multiplier, 1.0)
	assert_false(easy.earns_hard_star)
	assert_true(GameState.RULES[1].earns_hard_star and GameState.RULES[2].earns_hard_star, "어려움 · 악몽은 별을 준다")
	assert_false(GameState.RULES[0].earns_hard_star)
	var normal: DifficultyData = GameState.RULES[0]
	var hard: DifficultyData = GameState.RULES[1]
	var nightmare: DifficultyData = GameState.RULES[2]
	assert_eq(normal.enemy_health_multiplier, 1.0)
	assert_eq(normal.enemy_damage_multiplier, 1.0)
	assert_eq(normal.retries_per_phase, 0)
	assert_gt(hard.enemy_health_multiplier, 1.0)
	assert_gt(hard.enemy_damage_multiplier, 1.0)
	assert_lt(hard.ammo_multiplier, 1.0)
	assert_true(hard.health_regen)
	assert_false(nightmare.health_regen, "악몽은 자동 회복이 없다")
	assert_gt(nightmare.wave_count_multiplier, 1.0, "악몽은 증원이 늘어난다")
	assert_eq(nightmare.retries_per_phase, 1, "악몽은 체크포인트가 국면당 한 번")
	for rules: DifficultyData in GameState.RULES:
		assert_ne(rules.display_name, "")
		assert_ne(rules.description, "")
	assert_same(GameState.rules(), normal)


func test_hard_scales_enemy_health_damage_and_ammo() -> void:
	var base_reserve: int = PlayerProfile.build_weapon_data(&"vs5_smg").reserve_ammo_start
	GameState.set_difficulty(GameState.Difficulty.HARD)
	var rules: DifficultyData = GameState.rules()
	var stage: StageController = await _open_stage()
	var player: PlayerController = stage.get_node("Player")
	var walker: Enemy = stage.kit.pool.spawn(WALKER, Vector3(0.0, 0.1, -30.0), player)
	assert_almost_eq(walker.health.max_health, walker.data.max_health * rules.enemy_health_multiplier, 0.01)
	player.vitals.restore(0, 0.0)
	var before: float = player.health.current_health
	var info: DamageInfo = DamageInfo.new()
	info.amount = 10.0
	player.take_damage(info)
	assert_almost_eq(before - player.health.current_health, 10.0 * rules.enemy_damage_multiplier, 0.01)
	assert_eq(PlayerProfile.build_weapon_data(&"vs5_smg").reserve_ammo_start, roundi(base_reserve * rules.ammo_multiplier))


func test_nightmare_has_no_regen_and_bigger_waves() -> void:
	GameState.set_difficulty(GameState.Difficulty.NIGHTMARE)
	var stage: StageController = await _open_stage()
	var player: PlayerController = stage.get_node("Player")
	player.stats = player.stats.duplicate()
	player.stats.regen_delay = 0.1
	player.vitals.setup(player.stats, player.health)
	player.vitals.restore(0, 0.0)
	var info: DamageInfo = DamageInfo.new()
	info.amount = 70.0
	player.vitals.apply_damage(info)
	var hurt: float = player.health.current_health
	await wait_seconds(0.6)
	assert_eq(player.health.current_health, hurt, "회복되지 않는다")
	GameState.set_difficulty(GameState.Difficulty.NORMAL)
	await wait_seconds(0.4)
	assert_gt(player.health.current_health, hurt, "보통에서는 회복된다")

	GameState.set_difficulty(GameState.Difficulty.NIGHTMARE)
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy_scene = WALKER
	entry.count = 4
	entry.start_delay = 99.0
	var wave: WaveData = WaveData.new()
	wave.entries = [entry] as Array[WaveEntry]
	var waves: WaveSetData = WaveSetData.new()
	waves.waves = [wave] as Array[WaveData]
	waves.first_wave_delay = 0.05
	waves.max_active_enemies = 30
	var anchor: PhaseAnchor = stage.get_node("Phases/hold")
	stage.kit.director.start(waves, anchor.spawn_points)
	await wait_seconds(0.3)
	assert_eq(stage.kit.director.remaining_count(), ceili(4 * GameState.rules().wave_count_multiplier))
	stage.kit.director.stop()


func test_nightmare_allows_one_checkpoint_retry_per_phase() -> void:
	GameState.set_difficulty(GameState.Difficulty.NIGHTMARE)
	var stage: StageController = await _open_stage()
	stage.begin_stage()
	await wait_seconds(0.4)
	assert_eq(stage.retries_left(), 1)
	stage._fail("사망")
	assert_false(stage.needs_full_restart)
	assert_string_contains((stage.kit.result.get_node("%ResultHint") as Label).text, "남은 횟수 1")
	stage._on_result_accepted()
	assert_eq(stage.retries_left(), 0)
	await wait_seconds(StageController.RETRY_DELAY + 0.3)
	stage._fail("사망")
	assert_true(stage.needs_full_restart, "두 번째에는 스테이지를 처음부터")
	assert_string_contains((stage.kit.result.get_node("%ResultHint") as Label).text, "처음부터")
	GameState.set_difficulty(GameState.Difficulty.NORMAL)
	assert_eq(stage.retries_left(), -1, "보통은 제한이 없다")


func test_difficulty_is_chosen_in_the_armory_and_saved() -> void:
	var armory: Armory = ARMORY_SCENE.instantiate()
	add_child_autofree(armory)
	await wait_physics_frames(3)
	assert_string_contains(armory._difficulty_button.text, "보통")
	armory.cycle_difficulty()
	assert_eq(GameState.difficulty, GameState.Difficulty.HARD)
	assert_string_contains(armory._difficulty_button.text, "어려움")
	GameState.set_difficulty(GameState.Difficulty.NORMAL)
	assert_true(PlayerProfile.load_profile())
	assert_eq(GameState.difficulty, GameState.Difficulty.HARD, "저장 파일에 남는다")
	armory.cycle_difficulty()
	armory.cycle_difficulty()
	assert_eq(GameState.difficulty, GameState.Difficulty.EASY, "악몽 다음은 쉬움")
	armory.cycle_difficulty()
	assert_eq(GameState.difficulty, GameState.Difficulty.NORMAL, "쉬움 다음은 보통")


# ---------- 별 · 도전 과제 ----------

func test_every_stage_has_a_challenge_and_collectibles() -> void:
	var catalog: ArmoryCatalog = PlayerProfile.CATALOG
	var ids: Dictionary = {}
	for stage: StageData in catalog.stages:
		var extra: StageExtraData = catalog.extra(stage.id)
		assert_not_null(extra, stage.id)
		assert_ne(extra.challenge_text, "", stage.id)
		var is_boss: bool = stage.phases.size() == 1 or stage.is_finale
		assert_eq(extra.collectibles.size(), 1 if is_boss else 3, "%s 수집품 수" % stage.id)
		for collectible: CollectibleData in extra.collectibles:
			assert_false(ids.has(collectible.id), "id 중복: %s" % collectible.id)
			ids[collectible.id] = true
			assert_ne(collectible.title, "")
			assert_gt(collectible.text.length(), 20)
	assert_eq(catalog.collectible_count(), 48)
	assert_gt(catalog.credits_per_collectible, 0)
	assert_gt(catalog.parts_per_star, 0)


func test_challenge_kinds() -> void:
	var extra: StageExtraData = StageExtraData.new()
	var stats: StageStats = _stats(300.0)
	extra.challenge = StageExtraData.Challenge.HEADSHOT_KILLS
	extra.challenge_value = 5.0
	stats.headshot_kills = 4
	assert_false(extra.challenge_met(stats))
	stats.headshot_kills = 5
	assert_true(extra.challenge_met(stats))
	extra.challenge = StageExtraData.Challenge.NO_DETECTION
	assert_true(extra.challenge_met(stats))
	stats.detections = 1
	assert_false(extra.challenge_met(stats))
	extra.challenge = StageExtraData.Challenge.TIME_UNDER
	extra.challenge_value = 300.0
	assert_true(extra.challenge_met(stats))
	stats.time = 301.0
	assert_false(extra.challenge_met(stats))
	extra.challenge = StageExtraData.Challenge.NO_DEATHS
	assert_true(extra.challenge_met(stats))
	stats.deaths = 1
	assert_false(extra.challenge_met(stats))
	extra.challenge = StageExtraData.Challenge.ACCURACY
	extra.challenge_value = 0.5
	assert_false(extra.challenge_met(stats), "한 발도 안 쏘면 달성이 아니다")
	stats.shots_fired = 10
	stats.shots_hit = 5
	assert_true(extra.challenge_met(stats))


func test_stars_for_clear_hard_and_challenge() -> void:
	# 1-2 의 도전: 한 번도 쓰러지지 않기.
	var stats: StageStats = _stats()
	stats.deaths = 2
	PlayerProfile.record_clear("1-2", stats)
	assert_eq(PlayerProfile.star_count("1-2"), 1, "클리어만")
	assert_eq(stats.new_stars, 1)
	assert_eq(stats.parts, PlayerProfile.CATALOG.parts_per_star, "새 별마다 부품")
	stats = _stats()
	PlayerProfile.record_clear("1-2", stats)
	assert_eq(PlayerProfile.star_count("1-2"), 2, "도전 과제 달성")
	assert_eq(stats.new_stars, 1)
	assert_ne(stats.stars & PlayerProfile.STAR_CHALLENGE, 0)
	stats = _stats()
	stats.deaths = 3
	GameState.set_difficulty(GameState.Difficulty.HARD)
	PlayerProfile.record_clear("1-2", stats)
	assert_eq(PlayerProfile.star_count("1-2"), 3, "어려움 이상으로 클리어. 이미 딴 별은 사라지지 않는다")
	stats = _stats()
	PlayerProfile.record_clear("1-2", stats)
	assert_eq(stats.new_stars, 0, "같은 별은 다시 주지 않는다")
	assert_eq(PlayerProfile.total_stars(), 3)
	var parts: int = PlayerProfile.parts
	var saved: Dictionary = PlayerProfile.to_dict()
	PlayerProfile.reset()
	assert_eq(PlayerProfile.total_stars(), 0)
	PlayerProfile.from_dict(saved)
	assert_eq(PlayerProfile.star_count("1-2"), 3, "저장된다")
	assert_eq(PlayerProfile.parts, parts)


func test_old_saves_get_the_clear_star() -> void:
	PlayerProfile.from_dict({"cleared": {"1-1": {"clears": 2, "best_time": 500.0}}})
	assert_eq(PlayerProfile.star_count("1-1"), 1)


func test_clear_reward_is_scaled_by_difficulty_and_result_shows_stars() -> void:
	GameState.set_difficulty(GameState.Difficulty.HARD)
	var stage: StageController = await _open_stage()
	stage.begin_stage(stage.stage_data.phases.size() - 1)
	await wait_seconds(0.4)
	stage.stats.shots_fired = 10
	stage.stats.shots_hit = 9
	stage.runner.completed = true
	await wait_physics_frames(3)
	assert_eq(stage.state, StageController.State.COMPLETE)
	assert_eq(stage.stats.credits, roundi(stage.stage_data.clear_credits * GameState.rules().reward_multiplier))
	assert_eq(PlayerProfile.star_count("1-1"), 3, "클리어 + 어려움 + 명중률 도전")
	var values: String = (stage.kit.result.get_node("%ResultValues") as Label).text
	assert_string_contains(values, "어려움")
	assert_eq(values.count("달성"), 3)
	assert_string_contains((stage.kit.result.get_node("%ResultStats") as Label).text, "명중률 45% 이상")


func test_detected_stealth_phase_is_recorded() -> void:
	var stage: StageController = await _open_stage(load("res://scenes/stages/ch2_2/ch2_2.tscn") as PackedScene)
	for phase: PhaseData in stage.stage_data.phases:
		phase.wave_set = null
	stage.begin_stage()
	await wait_seconds(0.4)
	assert_true(stage.runner is PhaseStealth)
	EventBus.enemy_alerted.emit(stage.kit.pool.get_child(0))
	stage.runner.completed = true
	await wait_physics_frames(3)
	assert_eq(stage.stats.detections, 1)
	assert_false(PlayerProfile.CATALOG.extra("2-2").challenge_met(stage.stats), "2-2 의 도전은 들키지 않기")


# ---------- 수집품 ----------

func test_collectibles_are_placed_picked_up_and_kept() -> void:
	watch_signals(EventBus)
	var stage: StageController = await _open_stage()
	var player: PlayerController = stage.get_node("Player")
	var holder: Node = stage.get_node("Collectibles")
	assert_eq(holder.get_child_count(), 3)
	var pickup: LorePickup = holder.get_child(0)
	assert_true(pickup.can_interact(player))
	assert_string_contains(pickup.prompt, "확보")
	pickup.interact(player)
	assert_signal_emitted(EventBus, "collectible_found")
	assert_signal_emitted(EventBus, "announcement")
	assert_true(PlayerProfile.has_lore(pickup.data.id))
	assert_eq(stage.stats.collectibles, 1)
	assert_eq(stage.stats.credits, PlayerProfile.CATALOG.credits_per_collectible)
	assert_false(pickup.can_interact(player))
	pickup.interact(player)
	assert_eq(stage.stats.collectibles, 1, "두 번 줍지 못한다")
	# 스테이지를 깨지 못해도 남고, 다음에 들어가면 그 자리에 없다.
	PlayerProfile.reset()
	assert_true(PlayerProfile.load_profile())
	assert_true(PlayerProfile.has_lore(pickup.data.id), "주운 즉시 저장된다")
	var again: StageController = await _open_stage()
	assert_eq(again.get_node("Collectibles").get_child_count(), 2)
	assert_string_contains(BriefingScreen.info_text(again.stage_data), "기록   1 / 3")


func test_archive_lists_found_records_and_reads_them() -> void:
	var extra: StageExtraData = PlayerProfile.CATALOG.extra("1-1")
	PlayerProfile.collect_lore(extra.collectibles[1].id)
	var armory: Armory = ARMORY_SCENE.instantiate()
	add_child_autofree(armory)
	await wait_physics_frames(3)
	assert_string_contains(armory._archive_button.text, "1 / 48")
	armory.open_archive()
	var archive: LoreArchive = armory._archive
	assert_true(archive.visible)
	assert_eq(archive._buttons.size(), 48)
	assert_true(archive._buttons[extra.collectibles[0].id].disabled, "못 찾은 기록은 읽을 수 없다")
	assert_false(archive._buttons[extra.collectibles[1].id].disabled)
	assert_same(archive.selected, extra.collectibles[1], "찾은 첫 기록이 열려 있다")
	assert_eq(archive._title.text, extra.collectibles[1].title)
	assert_eq(archive._body.text, extra.collectibles[1].text)
	archive.select(extra.collectibles[0])
	assert_same(archive.selected, extra.collectibles[1], "못 찾은 것은 고를 수 없다")
	assert_false(archive._ending_button.visible)
	PlayerProfile.record_clear("3-F", _stats())
	archive.open()
	assert_true(archive._ending_button.visible, "엔딩을 본 뒤에는 다시 볼 수 있다")
	archive.close()
	assert_false(archive.visible)


# ---------- 타이틀 ----------

func test_title_offers_continue_only_with_progress() -> void:
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/ui/title.tscn")
	var title: TitleScreen = TITLE_SCENE.instantiate()
	add_child_autofree(title)
	await wait_physics_frames(3)
	assert_false(title.has_progress())
	assert_false(title._continue_button.visible)
	assert_true(AudioManager.music_playing(AudioManager.BANK.music_title))
	PlayerProfile.record_clear("1-1", _stats())
	title.refresh()
	assert_true(title._continue_button.visible)
	assert_string_contains(title._status.text, "클리어 1 / 18")


func test_new_game_asks_twice_before_wiping_progress() -> void:
	PlayerProfile.record_clear("1-1", _stats())
	GameState.set_difficulty(GameState.Difficulty.HARD)
	var title: TitleScreen = TITLE_SCENE.instantiate()
	add_child_autofree(title)
	await wait_physics_frames(3)
	title.new_game()
	assert_true(title.confirming_new_game)
	assert_true(PlayerProfile.is_stage_cleared("1-1"), "한 번 눌러서는 지워지지 않는다")
	title.new_game()
	assert_true(title.choosing_difficulty, "두 번째에는 난이도를 묻는다")
	assert_true(title._difficulty_panel.visible)
	assert_false(title._menu.visible)
	assert_eq(title._difficulty_buttons.size(), 4)
	assert_true(PlayerProfile.is_stage_cleared("1-1"), "난이도를 고르기 전에는 지워지지 않는다")
	title.cancel_new_game()
	assert_false(title.choosing_difficulty)
	assert_true(title._menu.visible)
	title.new_game()
	title.new_game()
	title.start_new_game(GameState.Difficulty.EASY)
	assert_false(PlayerProfile.is_stage_cleared("1-1"))
	assert_eq(GameState.difficulty, GameState.Difficulty.EASY)
	assert_true(PlayerProfile.load_profile())
	assert_false(PlayerProfile.is_stage_cleared("1-1"), "지운 상태가 저장된다")


# ---------- 접근성 ----------

func test_accessibility_settings_are_saved() -> void:
	var path: String = "user://test_access.cfg"
	Settings.set_value(&"hud_scale", 1.3)
	Settings.set_value(&"aim_toggle", true)
	Settings.set_value(&"hud_accent", 2)
	Settings.set_value(&"volume_music", 0.2)
	assert_true(Settings.save_settings(path))
	Settings.set_value(&"hud_scale", 1.0)
	Settings.set_value(&"aim_toggle", false)
	Settings.set_value(&"hud_accent", 0)
	Settings.set_value(&"volume_music", 0.6)
	assert_true(Settings.load_settings(path))
	assert_almost_eq(Settings.hud_scale, 1.3, 0.001)
	assert_true(Settings.aim_toggle)
	assert_eq(Settings.hud_accent, 2)
	assert_almost_eq(Settings.volume_music, 0.2, 0.001)
	Settings.set_value(&"volume_music", 0.6)
	Settings.set_value(&"hud_accent", 9)
	assert_eq(Settings.hud_accent, Settings.ACCENTS.size() - 1, "범위를 벗어나지 않는다")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_hud_scale_subtitle_background_and_accent() -> void:
	var stage: StageController = await _open_stage()
	var hud: Hud = stage.kit.hud
	var root: Control = hud.get_node("Root")
	var screen: Vector2 = Vector2(hud.get_viewport().get_visible_rect().size)
	assert_almost_eq(root.scale.x, 1.0, 0.001)
	Settings.set_value(&"hud_scale", 1.4)
	assert_almost_eq(root.scale.x, 1.4, 0.001)
	assert_almost_eq(root.size.x * root.scale.x, screen.x, 1.0, "키워도 화면을 정확히 채운다")
	assert_almost_eq(root.size.y * root.scale.y, screen.y, 1.0)
	Settings.set_value(&"subtitle_background", 0.9)
	assert_almost_eq(hud._subtitle_style.bg_color.a, 0.9, 0.001)
	Settings.set_value(&"hud_accent", 1)
	assert_eq(hud.accent_color, Settings.ACCENTS[1])
	assert_eq((hud.get_node("%Speaker") as Label).get_theme_color(&"font_color"), Settings.ACCENTS[1])
	EventBus.player_health_changed.emit(10.0, 100.0)
	assert_eq((hud.get_node("%HealthValue") as Label).get_theme_color(&"font_color"), Settings.ACCENTS[1], "낮은 체력 경고도 같은 색")


func test_aim_and_crouch_toggles() -> void:
	var stage: StageController = await _open_stage()
	stage.begin_stage()
	var player: PlayerController = stage.get_node("Player")
	await wait_physics_frames(5)
	Settings.set_value(&"aim_toggle", true)
	Settings.set_value(&"crouch_toggle", true)
	Input.action_press(&"aim")
	await wait_physics_frames(3)
	Input.action_release(&"aim")
	await wait_seconds(0.5)
	assert_gt(player.aim_blend, 0.9, "손을 떼도 조준이 유지된다")
	Input.action_press(&"aim")
	await wait_physics_frames(3)
	Input.action_release(&"aim")
	await wait_seconds(0.5)
	assert_lt(player.aim_blend, 0.1, "다시 누르면 풀린다")
	Input.action_press(&"crouch")
	await wait_physics_frames(3)
	Input.action_release(&"crouch")
	await wait_physics_frames(10)
	assert_true(player.is_crouching, "손을 떼도 앉아 있다")
	Input.action_press(&"crouch")
	await wait_physics_frames(3)
	Input.action_release(&"crouch")
	await wait_physics_frames(10)
	assert_false(player.is_crouching)
	Settings.set_value(&"crouch_toggle", false)
	Input.action_press(&"crouch")
	await wait_physics_frames(5)
	assert_true(player.is_crouching)
	Input.action_release(&"crouch")
	await wait_physics_frames(10)
	assert_false(player.is_crouching, "토글이 꺼져 있으면 누르는 동안만")


func test_reduce_flashes_steadies_lights() -> void:
	var light: FlickerLight = FlickerLight.new()
	light.data = load("res://data/graphics/flicker_fire.tres")
	add_child_autofree(light)
	var seen: Dictionary = {}
	for i: int in 12:
		await wait_process_frames(2)
		seen[snappedf(light.light_energy, 0.001)] = true
	assert_gt(seen.size(), 3, "평소에는 밝기가 흔들린다")
	Settings.set_value(&"reduce_flashes", true)
	seen.clear()
	for i: int in 6:
		await wait_process_frames(2)
		seen[snappedf(light.light_energy, 0.001)] = true
	assert_eq(seen.size(), 1, "번쩍임 줄이기: 고정된다")
	assert_almost_eq(light.light_energy, light.data.energy, 0.001)


func test_settings_menu_second_page() -> void:
	var menu: SettingsMenu = SettingsMenu.new()
	add_child_autofree(menu)
	menu.open()
	assert_eq(menu.page, 0)
	assert_true(menu._pages[0].visible)
	assert_false(menu._pages[1].visible)
	menu._on_page_pressed()
	assert_eq(menu.page, 1)
	assert_true(menu._pages[1].visible)
	for key: StringName in [&"volume_gunfire", &"volume_music", &"subtitle_background", &"hud_scale", &"hud_accent"]:
		assert_true(menu._value_labels.has(key), String(key))
	for key: StringName in [&"aim_toggle", &"crouch_toggle", &"reduce_flashes"]:
		assert_true(menu._toggle_buttons.has(key), String(key))
	menu._cycle(&"hud_accent", 1)
	assert_eq(Settings.hud_accent, 1)
	assert_eq((menu._value_labels[&"hud_accent"][0] as Label).text, "청록")
	menu._step(&"master_volume", -0.1, 0.0, 1.0)
	assert_eq((menu._value_labels[&"master_volume"][0] as Label).text, (menu._value_labels[&"master_volume"][1] as Label).text,
			"두 쪽에 다 있는 옵션은 함께 바뀐다")
	Settings.set_value(&"master_volume", 1.0)
	menu.close()


func test_easy_weakens_enemies_and_gives_no_hard_star() -> void:
	GameState.set_difficulty(GameState.Difficulty.EASY)
	PlayerProfile.record_clear("1-1", _stats())
	assert_eq(PlayerProfile.stars.get("1-1", 0) & PlayerProfile.STAR_HARD, 0, "쉬움으로는 어려움 별이 없다")
	assert_true(PlayerProfile.is_stage_cleared("1-1"))
	GameState.set_difficulty(GameState.Difficulty.NORMAL)
