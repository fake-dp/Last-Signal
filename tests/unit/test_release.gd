extends GutTest
## M10 출시 준비: 내보내기 설정, 버전·아이콘, 처음 실행 안내, 창 설정, 배포 자료.

const TITLE_SCENE: PackedScene = preload("res://scenes/ui/title.tscn")


func before_each() -> void:
	PlayerProfile.reset()
	Settings.first_run_done = false


func after_each() -> void:
	Settings.first_run_done = false
	Settings.set_value(&"master_volume", 1.0)
	Graphics.use_preset(1)
	PlayerProfile.reset()
	AudioManager.enter_menu(&"")


func _open_title() -> TitleScreen:
	var title: TitleScreen = TITLE_SCENE.instantiate()
	add_child_autofree(title)
	await wait_physics_frames(3)
	return title


func test_export_presets_cover_three_platforms_and_leave_out_dev_files() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	var platforms: Dictionary = {}
	for section: String in presets.get_sections():
		if section.ends_with(".options"):
			continue
		platforms[presets.get_value(section, "platform")] = true
		var excluded: String = presets.get_value(section, "exclude_filter")
		for folder: String in ["tests/*", "tools/*", "docs/*", "addons/gut/*"]:
			assert_string_contains(excluded, folder, "%s 에서 %s 제외" % [section, folder])
		assert_string_contains(str(presets.get_value(section, "include_filter")), "build_info.txt")
		assert_true(str(presets.get_value(section, "export_path")).begins_with("export/"), "커밋되지 않는 폴더로 내보낸다")
	assert_true(platforms.has("Windows Desktop"))
	assert_true(platforms.has("macOS"))
	assert_true(platforms.has("Linux"))
	assert_eq(presets.get_value("preset.1.options", "binary_format/architecture"), "universal", "macOS 는 Intel · Apple Silicon 겸용")
	assert_eq(presets.get_value("preset.1.options", "codesign/codesign"), 1, "임시 서명(Apple Silicon 에서 필요)")


func test_version_icon_and_main_scene() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	assert_eq(version.split(".").size(), 3, "버전은 x.y.z")
	assert_true(ResourceLoader.exists(ProjectSettings.get_setting("application/config/icon")))
	assert_eq(ProjectSettings.get_setting("application/run/main_scene"), "res://scenes/ui/title.tscn")
	assert_true(TitleScreen.version_text().begins_with("v" + version))


func test_first_run_guide_shows_once() -> void:
	var title: TitleScreen = await _open_title()
	var guide: FirstRunGuide = title._guide
	assert_true(guide.visible, "처음 실행하면 안내가 뜬다")
	assert_eq(guide.page, 0)
	watch_signals(guide)
	guide.next()
	assert_eq(guide.page, 1)
	assert_true(guide._pages[1].visible)
	assert_false(guide._pages[0].visible)
	guide.previous()
	assert_eq(guide.page, 0)
	guide.next()
	guide.next()
	assert_eq(guide.page, 2)
	assert_eq(guide._next_button.text, "시작하기")
	assert_false(Settings.first_run_done)
	guide.next()
	assert_false(guide.visible)
	assert_true(Settings.first_run_done)
	assert_signal_emitted(guide, "finished")
	title.free()
	var again: TitleScreen = await _open_title()
	assert_false(again._guide.visible, "두 번째부터는 뜨지 않는다")
	again.open_guide()
	assert_true(again._guide.visible, "타이틀의 '조작 안내'로 다시 볼 수 있다")


func test_guide_lists_controls_and_changes_basic_settings() -> void:
	var guide: FirstRunGuide = FirstRunGuide.new()
	add_child_autofree(guide)
	guide.open()
	for action: StringName in [&"reload", &"interact", &"flashlight", &"grenade"]:
		assert_true(InputMap.has_action(action))
	assert_gte(FirstRunGuide.CONTROLS.size(), 12)
	guide.show_page(2)
	Graphics.use_preset(1)
	guide.cycle_preset()
	assert_eq(Settings.gfx_preset, 2)
	assert_string_contains(guide._preset_button.text, Graphics.preset_name(2))
	guide.cycle_preset()
	guide.cycle_preset()
	assert_eq(Settings.gfx_preset, 0, "최고 다음은 낮음")
	guide.cycle_volume()
	assert_almost_eq(Settings.master_volume, 0.8, 0.001)
	assert_string_contains(guide._volume_button.text, "80%")
	var was_fullscreen: bool = Settings.fullscreen
	guide._fullscreen_button.pressed.emit()
	assert_ne(Settings.fullscreen, was_fullscreen)
	Settings.set_value(&"fullscreen", was_fullscreen)


func test_window_settings_are_saved() -> void:
	var path: String = "user://test_window.cfg"
	Settings.set_value(&"fullscreen", false)
	Settings.set_value(&"vsync", false)
	assert_true(Settings.save_settings(path))
	Settings.set_value(&"fullscreen", true)
	Settings.set_value(&"vsync", true)
	assert_true(Settings.load_settings(path))
	assert_false(Settings.fullscreen)
	assert_false(Settings.vsync)
	Settings.set_value(&"fullscreen", true)
	Settings.set_value(&"vsync", true)
	Settings.first_run_done = false
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_far_lights_fade_out() -> void:
	var light: FlickerLight = FlickerLight.new()
	light.data = load("res://data/graphics/flicker_lamp.tres")
	add_child_autofree(light)
	assert_true(light.distance_fade_enabled, "먼 조명은 꺼서 비용을 줄인다")
	assert_gt(light.distance_fade_begin, light.data.light_range * 2.0, "가까이에서는 눈에 띄지 않게")
	assert_gt(light.distance_fade_length, 0.0)


func test_smoke_test_only_runs_when_asked() -> void:
	assert_false(SmokeTest.requested())
	var title: TitleScreen = await _open_title()
	for child: Node in title.get_children():
		assert_false(child is SmokeTest)


func test_store_material_is_in_place() -> void:
	for path: String in ["res://store/itch_page_ko.md", "res://store/itch_page_en.md", "res://store/UPLOAD.md",
			"res://store/README_PLAYER.txt", "res://store/cover.png", "res://tools/export.sh",
			"res://.github/workflows/release.yml"]:
		assert_true(FileAccess.file_exists(path), path)
	var shots: PackedStringArray = DirAccess.get_files_at("res://store/screenshots")
	var count: int = 0
	for file: String in shots:
		if file.ends_with(".jpg"):
			count += 1
	assert_gte(count, 5, "스크린샷 5장 이상")
	var page: String = FileAccess.get_file_as_string("res://store/itch_page_ko.md")
	assert_string_contains(page, "임시 모형", "미리보기임을 숨기지 않는다")
	var readme: String = FileAccess.get_file_as_string("res://store/README_PLAYER.txt")
	assert_string_contains(readme, "추가 정보", "Windows 경고 안내")
	assert_string_contains(readme, "열기", "macOS 경고 안내")
