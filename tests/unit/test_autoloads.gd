extends GutTest
## 오토로드: 저장/불러오기, 설정, 오디오 버스.

const SAVE_PATH: String = "user://test_save.json"
const SETTINGS_PATH: String = "user://test_settings.cfg"


func after_each() -> void:
	SaveManager.delete_save(SAVE_PATH)
	if FileAccess.file_exists(SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	SaveManager.data = {}
	GameState.set_difficulty(GameState.Difficulty.NORMAL)
	GameState.set_stage(1, "")
	Settings.set_value(&"fov", 90.0)


func test_save_and_load_roundtrip() -> void:
	GameState.set_difficulty(GameState.Difficulty.HARD)
	GameState.set_stage(2, "2-3")
	SaveManager.data = {"credits": 1200}
	assert_true(SaveManager.save_game(SAVE_PATH))

	GameState.set_difficulty(GameState.Difficulty.NORMAL)
	GameState.set_stage(1, "")
	SaveManager.data = {}
	assert_true(SaveManager.load_game(SAVE_PATH))
	assert_eq(GameState.difficulty, GameState.Difficulty.HARD)
	assert_eq(GameState.current_chapter, 2)
	assert_eq(GameState.current_stage_id, "2-3")
	assert_eq(int(SaveManager.data["credits"]), 1200)


func test_save_file_has_version() -> void:
	SaveManager.save_game(SAVE_PATH)
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	assert_eq(int(parsed["version"]), SaveManager.SAVE_VERSION)


func test_load_missing_or_broken_file_fails_safely() -> void:
	assert_false(SaveManager.load_game("user://does_not_exist.json"))
	var file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	assert_false(SaveManager.load_game(SAVE_PATH))


func test_settings_fov_is_clamped() -> void:
	Settings.set_value(&"fov", 500.0)
	assert_eq(Settings.fov, Settings.FOV_MAX)
	Settings.set_value(&"fov", 10.0)
	assert_eq(Settings.fov, Settings.FOV_MIN)


func test_settings_roundtrip() -> void:
	Settings.set_value(&"fov", 100.0)
	assert_true(Settings.save_settings(SETTINGS_PATH))
	Settings.set_value(&"fov", 80.0)
	assert_true(Settings.load_settings(SETTINGS_PATH))
	assert_eq(Settings.fov, 100.0)


func test_audio_buses_exist() -> void:
	for bus: StringName in [AudioManager.BUS_GUNFIRE, AudioManager.BUS_ENEMIES, AudioManager.BUS_AMBIENT,
			AudioManager.BUS_MUSIC, AudioManager.BUS_RADIO, AudioManager.BUS_UI]:
		assert_ne(AudioServer.get_bus_index(bus), -1, "버스 없음: %s" % bus)


func test_input_actions_exist() -> void:
	for action: StringName in [&"move_forward", &"move_back", &"move_left", &"move_right", &"jump", &"sprint",
			&"crouch", &"lean_left", &"lean_right", &"fire", &"aim", &"reload", &"interact", &"pause"]:
		assert_true(InputMap.has_action(action), "입력 액션 없음: %s" % action)
