extends GutTest
## 1-1에 실사 재질·밤 분위기·조명·후처리가 실제로 들어가 있는지, 설정 메뉴의 그래픽 옵션이 동작하는지.

const CH1_1_SCENE: PackedScene = preload("res://scenes/stages/ch1_1/ch1_1.tscn")
const ARMORY_SCENE: PackedScene = preload("res://scenes/ui/armory.tscn")

var stage: StageController


func before_each() -> void:
	stage = CH1_1_SCENE.instantiate()
	stage.autostart = false
	add_child_autofree(stage)
	await wait_physics_frames(10)


func after_each() -> void:
	Graphics.use_preset(1)
	Radio.clear()


func test_night_environment_has_fog_and_post_processing() -> void:
	var world: WorldEnvironment = stage.get_node("WorldEnvironment")
	var environment: Environment = world.environment
	assert_eq(environment.resource_path, "res://data/graphics/env_ch1_night.tres")
	assert_true(environment.fog_enabled)
	assert_true(environment.volumetric_fog_enabled)
	assert_true(environment.ssao_enabled)
	assert_true(environment.glow_enabled)
	assert_eq(environment.tonemap_mode, Environment.TONE_MAPPER_AGX)
	assert_true(environment.sky.sky_material is PanoramaSkyMaterial, "밤하늘 HDRI")
	var moon: DirectionalLight3D = stage.get_node("Moon")
	assert_true(moon.shadow_enabled)
	assert_gt(moon.light_color.b, moon.light_color.r, "차가운 달빛")
	assert_not_null(stage.get_node_or_null("LightmapGI"), "베이크용 노드")
	assert_not_null(stage.kit.get_node_or_null("PostProcess"))


func test_graphics_options_reach_the_stage_environment() -> void:
	var environment: Environment = (stage.get_node("WorldEnvironment") as WorldEnvironment).environment
	Graphics.use_preset(0)
	assert_false(environment.volumetric_fog_enabled, "낮음 프리셋")
	assert_false(environment.ssao_enabled)
	assert_true(environment.fog_enabled, "거리 안개는 남아 분위기를 유지한다")
	Graphics.use_preset(1)
	assert_true(environment.volumetric_fog_enabled)
	assert_true(environment.ssao_enabled)


func test_surfaces_use_real_materials() -> void:
	var expected: Dictionary[String, String] = {
		"Ground": "ground", "WallWest": "wall", "ApartmentSW": "block", "Fountain": "prop",
	}
	for node_name: String in expected:
		var mesh: MeshInstance3D = stage.get_node("Navigation/Geometry/%s/Mesh" % node_name)
		var material: Material = (mesh.mesh as BoxMesh).material
		assert_true(material is ORMMaterial3D, "%s 는 실사 재질" % node_name)
		assert_eq(material.resource_path, "res://assets/materials/%s.tres" % expected[node_name])
	var gate_mesh: MeshInstance3D = stage.get_node("Phases/hold/GateToPlaza/Mesh")
	assert_eq(((gate_mesh.mesh as BoxMesh).material as Material).resource_path, "res://assets/materials/marker.tres")


func test_lights_are_placed_and_cheap() -> void:
	var fires: int = 0
	var shadowed: int = 0
	var lights: Node = stage.get_node("Lights")
	for node: Node in lights.get_children():
		var light: FlickerLight = node
		if light.data.resource_path.ends_with("flicker_fire.tres"):
			fires += 1
			assert_gt(light.light_color.r, light.light_color.b, "화재는 주황")
		if light.shadow_enabled:
			shadowed += 1
	assert_gte(fires, 4, "구역마다 불타는 잔해")
	assert_gte(lights.get_child_count(), 12)
	assert_lte(shadowed, 1, "그림자를 드리우는 점광원은 최소로")


func test_post_process_grain_follows_option() -> void:
	var post: PostProcess = stage.kit.get_node("PostProcess")
	var material: ShaderMaterial = (post.get_node("Overlay") as ColorRect).material
	assert_almost_eq(float(material.get_shader_parameter(&"grain_amount")), post.grain_amount, 0.0001)
	Settings.set_value(&"gfx_film_grain", false)
	assert_eq(float(material.get_shader_parameter(&"grain_amount")), 0.0)
	assert_gt(float(material.get_shader_parameter(&"vignette_strength")), 0.0, "비네트는 유지")


func test_debug_overlay_toggles_with_f3() -> void:
	var overlay: DebugOverlay = stage.kit.get_node("DebugOverlay")
	assert_false(overlay.visible)
	var press: InputEventAction = InputEventAction.new()
	press.action = &"debug_overlay"
	press.pressed = true
	Input.parse_input_event(press)
	await wait_physics_frames(3)
	assert_true(overlay.visible)
	var report: String = overlay.report()
	for word: String in ["FPS", "드로우콜", "활성 적", "비디오 메모리"]:
		assert_string_contains(report, word)
	Input.parse_input_event(press)
	await wait_physics_frames(3)
	assert_false(overlay.visible)


func test_settings_menu_graphics_column() -> void:
	var armory: Armory = ARMORY_SCENE.instantiate()
	add_child_autofree(armory)
	await wait_physics_frames(3)
	var menu: SettingsMenu = armory._settings
	menu.open()
	assert_eq(menu._value_labels[&"gfx_preset"][0].text, "중간")
	menu._cycle(&"gfx_preset", -1)
	assert_eq(Settings.gfx_preset, 0)
	assert_eq(menu._value_labels[&"gfx_preset"][0].text, "낮음")
	assert_eq(menu._toggle_buttons[&"gfx_volumetric_fog"][0].text, "꺼짐")
	assert_eq(menu._value_labels[&"gfx_render_scale"][0].text, "0.67")
	menu._cycle(&"gfx_preset", -1)
	assert_eq(Settings.gfx_preset, 0, "더 낮은 프리셋은 없다")
	menu._toggle(&"gfx_ssao")
	assert_eq(menu._value_labels[&"gfx_preset"][0].text, "사용자 지정")
	menu._cycle(&"gfx_preset", 1)
	assert_eq(Settings.gfx_preset, 0, "사용자 지정에서 '다음'은 가장 낮은 프리셋부터")
	menu._cycle(&"gfx_preset", 1)
	assert_eq(menu._value_labels[&"gfx_preset"][0].text, "중간")
	menu._cycle(&"gfx_fps_limit", 1)
	menu._cycle(&"gfx_fps_limit", 1)
	assert_eq(Settings.gfx_fps_limit, 60)
	assert_eq(menu._value_labels[&"gfx_fps_limit"][0].text, "60")
	assert_eq(menu._value_labels[&"gfx_preset"][0].text, "중간", "FPS 제한은 프리셋과 무관")
	menu._cycle(&"gfx_shadow_quality", 1)
	assert_eq(menu._value_labels[&"gfx_shadow_quality"][0].text, "높음")
	menu.close()
	Settings.set_value(&"gfx_fps_limit", 0)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Settings.save_path))
