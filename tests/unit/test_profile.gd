extends GutTest
## PlayerProfile: 구매·장착·강화·특성·저장.


func before_each() -> void:
	PlayerProfile.reset()


func after_all() -> void:
	PlayerProfile.reset()
	SaveManager.delete_save(PlayerProfile.save_path)


func _clear_stage(credits: int, parts: int) -> void:
	var stats: StageStats = StageStats.new()
	stats.credits = credits
	stats.parts = parts
	stats.time = 600.0
	PlayerProfile.record_clear("1-1", stats)


func test_new_game_state() -> void:
	assert_eq(PlayerProfile.credits, 0)
	assert_eq(PlayerProfile.primary_id, &"vs5_smg")
	assert_eq(PlayerProfile.secondary_id, &"k7_pistol")
	assert_eq(PlayerProfile.loadout_ids(), [&"vs5_smg", &"k7_pistol"] as Array[StringName])
	assert_true(PlayerProfile.owns_weapon(&"k7_pistol"))
	assert_false(PlayerProfile.owns_weapon(&"r12_shotgun"))
	assert_eq(PlayerProfile.perk_slots(), 1)


func test_catalog_weapons_are_complete() -> void:
	var slots: Dictionary = {}
	for data: WeaponData in PlayerProfile.CATALOG.weapons:
		assert_ne(data.display_name, "", String(data.id))
		assert_true(ResourceLoader.exists(data.scene_path), "씬 없음: %s" % data.scene_path)
		assert_gt(data.damage, 0.0)
		assert_gt(data.magazine_size, 0)
		assert_gt(data.equip_time, 0.0)
		slots[data.slot] = true
	assert_eq(PlayerProfile.CATALOG.weapons.size(), 8)
	assert_eq(slots.size(), 2, "주무기와 보조무기가 모두 있어야 한다")
	assert_eq(PlayerProfile.CATALOG.throwables.size(), 2)
	assert_gte(PlayerProfile.CATALOG.perks.size(), 4)


func test_chapter_two_weapons_have_distinct_roles() -> void:
	var dmr: WeaponData = PlayerProfile.CATALOG.weapon(&"dr7_dmr")
	var sniper: WeaponData = PlayerProfile.CATALOG.weapon(&"sv9_sniper")
	var lmg: WeaponData = PlayerProfile.CATALOG.weapon(&"lm6_lmg")
	var rifle: WeaponData = PlayerProfile.CATALOG.weapon(&"vk4_rifle")
	assert_false(dmr.automatic, "지정사수소총은 반자동")
	assert_gt(dmr.damage, rifle.damage * 1.8)
	assert_lt(dmr.ads_fov_multiplier, rifle.ads_fov_multiplier, "더 확대된다")
	assert_gte(sniper.damage, 150.0, "저격소총은 일격")
	assert_lt(sniper.fire_rate_rpm, 60.0, "볼트액션: 느린 연사")
	assert_lt(sniper.ads_fov_multiplier, dmr.ads_fov_multiplier)
	assert_gte(lmg.magazine_size, 100, "경기관총은 대용량 탄창")
	assert_true(lmg.automatic)
	assert_gt(lmg.reload_time, rifle.reload_time * 2.0, "재장전이 길다")
	assert_eq(dmr.unlock_stage, "1-B")
	assert_eq(sniper.unlock_stage, "2-1")
	assert_eq(lmg.unlock_stage, "2-3")


func test_locked_weapon_cannot_be_bought_until_stage_cleared() -> void:
	PlayerProfile.credits = 5000
	assert_false(PlayerProfile.buy_weapon(&"r12_shotgun"), "1-1 클리어 전에는 잠김")
	_clear_stage(0, 0)
	assert_true(PlayerProfile.buy_weapon(&"r12_shotgun"))
	assert_eq(PlayerProfile.credits, 5000 - PlayerProfile.CATALOG.weapon(&"r12_shotgun").price)
	assert_false(PlayerProfile.buy_weapon(&"r12_shotgun"), "이미 가진 무기는 다시 못 산다")
	assert_false(PlayerProfile.buy_weapon(&"vk4_rifle"), "1-2 클리어 전에는 잠김")


func test_cannot_buy_without_credits() -> void:
	_clear_stage(100, 0)
	assert_false(PlayerProfile.buy_weapon(&"r12_shotgun"))
	assert_eq(PlayerProfile.credits, 100)


func test_equip_goes_to_the_weapons_slot() -> void:
	_clear_stage(5000, 0)
	assert_false(PlayerProfile.equip_weapon(&"r12_shotgun"), "없는 무기는 장착 불가")
	PlayerProfile.buy_weapon(&"r12_shotgun")
	assert_true(PlayerProfile.equip_weapon(&"r12_shotgun"))
	assert_eq(PlayerProfile.primary_id, &"r12_shotgun")
	assert_eq(PlayerProfile.secondary_id, &"k7_pistol", "보조무기는 그대로")


func test_upgrades_cost_parts_and_change_weapon() -> void:
	var base: WeaponData = PlayerProfile.CATALOG.weapon(&"vs5_smg")
	var rules: UpgradeRules = PlayerProfile.CATALOG.upgrade_rules
	assert_false(PlayerProfile.buy_upgrade(&"vs5_smg", UpgradeRules.TRACK_DAMAGE), "부품이 없으면 불가")
	PlayerProfile.parts = 100
	assert_true(PlayerProfile.buy_upgrade(&"vs5_smg", UpgradeRules.TRACK_DAMAGE))
	assert_eq(PlayerProfile.parts, 100 - rules.part_costs[0])
	assert_true(PlayerProfile.buy_upgrade(&"vs5_smg", UpgradeRules.TRACK_MAGAZINE))
	assert_true(PlayerProfile.buy_upgrade(&"vs5_smg", UpgradeRules.TRACK_RECOIL))
	var built: WeaponData = PlayerProfile.build_weapon_data(&"vs5_smg")
	assert_almost_eq(built.damage, base.damage * (1.0 + rules.damage_per_level), 0.001)
	assert_eq(built.magazine_size, roundi(base.magazine_size * (1.0 + rules.magazine_per_level)))
	assert_almost_eq(built.recoil_pattern[0].y, base.recoil_pattern[0].y * (1.0 - rules.recoil_per_level), 0.001)
	assert_eq(base.magazine_size, 30, "원본 데이터는 바뀌지 않는다")
	for i: int in rules.max_level() - 1:
		assert_true(PlayerProfile.buy_upgrade(&"vs5_smg", UpgradeRules.TRACK_DAMAGE))
	assert_eq(PlayerProfile.upgrade_cost(&"vs5_smg", UpgradeRules.TRACK_DAMAGE), -1)
	assert_false(PlayerProfile.buy_upgrade(&"vs5_smg", UpgradeRules.TRACK_DAMAGE), "최대 단계")


func test_perks_buy_equip_and_slot_limit() -> void:
	PlayerProfile.credits = 2000
	assert_false(PlayerProfile.toggle_perk(&"vitality"), "사기 전에는 장착 불가")
	assert_true(PlayerProfile.buy_perk(&"vitality"))
	assert_true(PlayerProfile.buy_perk(&"fast_reload"))
	assert_true(PlayerProfile.toggle_perk(&"vitality"))
	assert_false(PlayerProfile.toggle_perk(&"fast_reload"), "1장에서는 한 칸뿐")
	assert_true(PlayerProfile.toggle_perk(&"vitality"), "해제")
	assert_true(PlayerProfile.toggle_perk(&"fast_reload"))
	assert_eq(PlayerProfile.equipped_perks, [&"fast_reload"] as Array[StringName])


func test_perk_effects() -> void:
	PlayerProfile.credits = 5000
	var base_weapon: WeaponData = PlayerProfile.CATALOG.weapon(&"vs5_smg")
	var base_stats: PlayerStatsData = load("res://data/player/stats.tres")
	var base_movement: PlayerMovementData = load("res://data/player/movement.tres")
	for id: StringName in [&"fast_reload", &"vitality", &"scavenger", &"plate_carrier", &"sprinter", &"grenadier"]:
		PlayerProfile.buy_perk(id)
	PlayerProfile.equipped_perks = [&"fast_reload", &"vitality", &"scavenger", &"plate_carrier", &"sprinter", &"grenadier"]
	var weapon: WeaponData = PlayerProfile.build_weapon_data(&"vs5_smg")
	assert_almost_eq(weapon.reload_time, base_weapon.reload_time * 0.8, 0.001)
	assert_eq(weapon.reserve_ammo_start, roundi(base_weapon.reserve_ammo_start * 1.3))
	var stats: PlayerStatsData = PlayerProfile.build_player_stats(base_stats)
	assert_eq(stats.max_health, base_stats.max_health + 25.0)
	assert_eq(stats.start_armor_plates, base_stats.start_armor_plates + 1)
	assert_almost_eq(PlayerProfile.build_player_movement(base_movement).sprint_speed, base_movement.sprint_speed * 1.1, 0.001)
	assert_eq(PlayerProfile.extra_throwables(), 1)
	assert_eq(base_stats.max_health, 100.0, "원본 데이터는 바뀌지 않는다")


func test_record_clear_grants_rewards_and_keeps_best_time() -> void:
	_clear_stage(700, 4)
	assert_eq(PlayerProfile.credits, 700)
	assert_eq(PlayerProfile.parts, 4 + PlayerProfile.CATALOG.parts_per_star, "첫 클리어의 별 하나만큼 부품이 더 들어온다")
	assert_true(PlayerProfile.is_stage_cleared("1-1"))
	var slower: StageStats = StageStats.new()
	slower.time = 900.0
	slower.credits = 50
	PlayerProfile.record_clear("1-1", slower)
	assert_eq(int(PlayerProfile.cleared["1-1"]["clears"]), 2)
	assert_eq(float(PlayerProfile.cleared["1-1"]["best_time"]), 600.0)
	assert_eq(PlayerProfile.credits, 750)


func test_save_and_load_roundtrip() -> void:
	_clear_stage(3000, 10)
	PlayerProfile.buy_weapon(&"r12_shotgun")
	PlayerProfile.equip_weapon(&"r12_shotgun")
	PlayerProfile.buy_upgrade(&"r12_shotgun", UpgradeRules.TRACK_DAMAGE)
	PlayerProfile.buy_perk(&"vitality")
	PlayerProfile.toggle_perk(&"vitality")
	var credits: int = PlayerProfile.credits
	var parts: int = PlayerProfile.parts
	assert_true(PlayerProfile.save())

	PlayerProfile.reset()
	assert_false(PlayerProfile.owns_weapon(&"r12_shotgun"))
	assert_true(PlayerProfile.load_profile())
	assert_eq(PlayerProfile.credits, credits)
	assert_eq(PlayerProfile.parts, parts)
	assert_true(PlayerProfile.owns_weapon(&"r12_shotgun"))
	assert_eq(PlayerProfile.primary_id, &"r12_shotgun")
	assert_eq(PlayerProfile.upgrade_level(&"r12_shotgun", UpgradeRules.TRACK_DAMAGE), 1)
	assert_eq(PlayerProfile.equipped_perks, [&"vitality"] as Array[StringName])
	assert_true(PlayerProfile.is_stage_cleared("1-1"))
	assert_eq(int(PlayerProfile.cleared["1-1"]["clears"]), 1)
