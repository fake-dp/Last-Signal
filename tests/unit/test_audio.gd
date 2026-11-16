extends GutTest
## 소리: 뱅크 구성, 버스별 음량, 사건 → 소리, 환경음·음악 전환, 실내 잔향.

const BUSES: Array[StringName] = [&"Gunfire", &"Enemies", &"Ambient", &"Music", &"Radio", &"UI"]


func after_each() -> void:
	for key: StringName in AudioManager.VOLUME_KEYS:
		Settings.set_value(key, 1.0)
	Settings.set_value(&"volume_ambient", 0.8)
	Settings.set_value(&"volume_music", 0.6)
	Settings.set_value(&"volume_ui", 0.8)
	Settings.set_value(&"master_volume", 1.0)
	AudioManager.enter_menu(&"")
	Radio.clear()


func test_every_sound_has_a_stream_and_a_real_bus() -> void:
	var bank: SoundBank = AudioManager.BANK
	assert_gt(bank.entries.size(), 30)
	var ids: Dictionary = {}
	for entry: SoundEntry in bank.entries:
		assert_false(ids.has(entry.id), "id 중복: %s" % entry.id)
		ids[entry.id] = true
		assert_gt(entry.streams.size(), 0, String(entry.id))
		for stream: AudioStream in entry.streams:
			assert_not_null(stream, String(entry.id))
		assert_true(BUSES.has(entry.bus), "%s 의 버스 %s" % [entry.id, entry.bus])
	for id: StringName in [bank.music_calm, bank.music_combat, bank.music_title, bank.dark_ambience]:
		assert_true(bank.entry(id).looping, String(id))
	for chapter: int in [1, 2, 3]:
		assert_true(bank.has(bank.chapter_ambience[chapter]))
	assert_null(bank.entry(&"no_such_sound"))


func test_every_enemy_kind_has_its_three_sounds() -> void:
	var sets: Dictionary = {}
	var dir: DirAccess = DirAccess.open("res://data/enemies")
	for file: String in dir.get_files():
		var data: EnemyData = load("res://data/enemies/" + file.trim_suffix(".remap")) as EnemyData
		if data != null:
			sets[data.sound_set] = true
	assert_eq(sets.size(), 3, "감염자 · 병사 · 실험체")
	for sound_set: StringName in sets:
		for kind: String in ["growl", "attack", "death"]:
			assert_true(AudioManager.BANK.has(StringName("%s_%s" % [sound_set, kind])), "%s_%s" % [sound_set, kind])
	assert_eq((load("res://data/enemies/soldier_rifleman.tres") as EnemyData).sound_set, &"soldier")
	assert_eq((load("res://data/enemies/creature_hound.tres") as EnemyData).sound_set, &"creature")
	assert_eq((load("res://data/enemies/walker.tres") as EnemyData).sound_set, &"infected")


func test_weapons_have_their_own_fire_sounds() -> void:
	var seen: Dictionary = {}
	for weapon: WeaponData in PlayerProfile.CATALOG.weapons:
		assert_not_null(weapon.fire_sound, String(weapon.id))
		assert_not_null(weapon.reload_sound, String(weapon.id))
		assert_not_null(weapon.dry_fire_sound, String(weapon.id))
		seen[weapon.fire_sound] = true
	assert_eq(seen.size(), PlayerProfile.CATALOG.weapons.size(), "무기마다 다른 발사음")


func test_bus_volumes_follow_settings() -> void:
	Settings.set_value(&"volume_music", 0.5)
	var music: int = AudioServer.get_bus_index(&"Music")
	assert_almost_eq(AudioServer.get_bus_volume_db(music), linear_to_db(0.5), 0.01)
	Settings.set_value(&"volume_gunfire", 0.0)
	assert_lt(AudioServer.get_bus_volume_db(AudioServer.get_bus_index(&"Gunfire")), -60.0, "0이면 사실상 무음")
	Settings.set_value(&"master_volume", 0.25)
	assert_almost_eq(AudioServer.get_bus_volume_db(0), linear_to_db(0.25), 0.01)
	assert_almost_eq(AudioServer.get_bus_volume_db(music), linear_to_db(0.5), 0.01, "다른 버스는 그대로")


func test_game_events_make_sounds() -> void:
	var before: Dictionary = AudioManager.play_counts.duplicate()
	var played: Callable = func(id: StringName) -> int: return AudioManager.times_played(id) - int(before.get(id, 0))
	EventBus.hit_confirmed.emit(Hitbox.Zone.BODY, false)
	assert_eq(played.call(&"hit_tick"), 1)
	EventBus.hit_confirmed.emit(Hitbox.Zone.HEAD, true)
	assert_eq(played.call(&"kill_tick"), 1)
	EventBus.bullet_impact.emit(Vector3.ZERO, Vector3.UP, &"flesh")
	assert_eq(played.call(&"impact_flesh"), 1)
	EventBus.bullet_impact.emit(Vector3.ZERO, Vector3.UP, &"default")
	assert_eq(played.call(&"impact_default"), 0, "착탄음은 너무 촘촘히 겹치지 않는다")
	EventBus.parts_collected.emit(1)
	assert_eq(played.call(&"pickup"), 1)
	EventBus.stage_failed.emit("사망")
	assert_eq(played.call(&"stage_fail"), 1)
	EventBus.stage_completed.emit(StageStats.new())
	assert_eq(played.call(&"stage_clear"), 1)
	EventBus.boss_phase_changed.emit(1)
	assert_eq(played.call(&"boss_roar"), 1)
	var line: RadioLine = RadioLine.new()
	line.speaker = "시그널"
	line.text = "들리나."
	Radio.say(line)
	await wait_seconds(0.3)
	assert_eq(played.call(&"radio_static"), 1, "무전이 뜰 때 잡음")
	assert_true(AudioManager._radio_active, "무전 중에는 음악을 줄인다")
	Radio.clear()
	assert_false(AudioManager._radio_active)
	AudioManager.play(&"no_such_sound")
	assert_eq(played.call(&"no_such_sound"), 0, "없는 소리는 조용히 무시")


func test_enemy_death_and_alert_use_the_enemy_sound_set() -> void:
	var hound: Enemy = (load("res://scenes/enemies/creatures/hound.tscn") as PackedScene).instantiate()
	add_child_autofree(hound)
	var deaths: int = AudioManager.times_played(&"creature_death")
	var growls: int = AudioManager.times_played(&"creature_growl")
	var stings: int = AudioManager.times_played(&"alert_sting")
	AudioManager._alert_cooldown = 0.0
	EventBus.enemy_died.emit(hound, DamageInfo.new())
	assert_eq(AudioManager.times_played(&"creature_death"), deaths + 1)
	EventBus.enemy_alerted.emit(hound)
	EventBus.enemy_alerted.emit(hound)
	assert_eq(AudioManager.times_played(&"creature_growl"), growls + 2)
	assert_eq(AudioManager.times_played(&"alert_sting"), stings + 1, "발각 알림은 연달아 울리지 않는다")


func test_stage_ambience_reverb_and_combat_music() -> void:
	var catalog: ArmoryCatalog = PlayerProfile.CATALOG
	var bank: SoundBank = AudioManager.BANK
	var gunfire: int = AudioServer.get_bus_index(&"Gunfire")
	var reverb: int = AudioServer.get_bus_effect_count(gunfire) - 1
	AudioManager.enter_stage(catalog.stage("1-1"))
	assert_eq(AudioManager.ambience, &"amb_city_night")
	assert_false(AudioManager.indoor)
	assert_false(AudioServer.is_bus_effect_enabled(gunfire, reverb))
	assert_true(AudioManager.music_playing(bank.music_calm))
	assert_true(AudioManager.music_playing(bank.music_combat), "전투 음악도 함께 돌고 음량만 섞는다")
	AudioManager.enter_stage(catalog.stage("1-4"))
	assert_eq(AudioManager.ambience, &"amb_lab_hum", "어두운 스테이지는 실내 환경음")
	assert_true(AudioManager.indoor)
	assert_true(AudioServer.is_bus_effect_enabled(gunfire, reverb), "실내에서는 총성에 잔향")
	AudioManager.enter_stage(catalog.stage("2-1"))
	assert_eq(AudioManager.ambience, &"amb_forest")
	AudioManager.enter_stage(catalog.stage("3-1"))
	assert_eq(AudioManager.ambience, &"amb_wind", "3-1 은 눈보라")
	AudioManager.enter_stage(catalog.stage("3-3"))
	assert_true(AudioManager.indoor)

	assert_false(AudioManager.combat)
	EventBus.wave_started.emit(1, 3)
	assert_true(AudioManager.combat)
	await wait_seconds(0.5)
	assert_gt(AudioManager._combat_mix, 0.1, "전투 음악이 서서히 올라온다")
	assert_lt(AudioManager._combat_mix, 1.0)
	EventBus.wave_cleared.emit(1, 3)
	assert_false(AudioManager.combat)
	EventBus.boss_health_changed.emit("브루트", 100.0, 100.0)
	assert_true(AudioManager.combat, "보스전은 계속 전투 음악")
	EventBus.boss_defeated.emit()
	assert_false(AudioManager.combat)
	AudioManager.enter_menu(bank.music_title)
	assert_eq(AudioManager.ambience, &"")
	assert_true(AudioManager.music_playing(bank.music_title))
	assert_false(AudioManager.music_playing(bank.music_combat))
