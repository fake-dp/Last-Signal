extends GutTest
## 그래픽 프리셋·개별 옵션 적용, 에셋 목록과 실제 파일, 깜빡이는 조명.


func after_each() -> void:
	Graphics.use_preset(1)
	Settings.set_value(&"gfx_fps_limit", 0)


func test_defaults_are_the_medium_preset() -> void:
	assert_eq(Graphics.PRESETS.size(), 4)
	assert_eq(Graphics.matching_preset(), 1)
	assert_eq(Graphics.preset_name(1), "중간")
	assert_eq(Graphics.preset_name(Graphics.CUSTOM), "사용자 지정")


func test_presets_get_heavier_in_order() -> void:
	for i: int in range(1, Graphics.PRESETS.size()):
		assert_gte(Graphics.PRESETS[i].shadow_quality, Graphics.PRESETS[i - 1].shadow_quality)
		assert_gte(Graphics.PRESETS[i].render_scale, Graphics.PRESETS[i - 1].render_scale)
		assert_gte(Graphics.PRESETS[i].effect_quality, Graphics.PRESETS[i - 1].effect_quality)
	assert_false(Graphics.PRESETS[0].volumetric_fog, "낮음은 무거운 효과를 끈다")
	assert_false(Graphics.PRESETS[0].ssao)
	assert_lt(Graphics.PRESETS[0].render_scale, 1.0)


func test_low_preset_is_applied_to_the_renderer() -> void:
	Graphics.use_preset(0)
	var viewport: Viewport = get_tree().root
	assert_eq(Settings.gfx_preset, 0)
	assert_almost_eq(viewport.scaling_3d_scale, 0.67, 0.001)
	assert_eq(viewport.scaling_3d_mode, Viewport.SCALING_3D_MODE_FSR)
	assert_eq(viewport.screen_space_aa, Viewport.SCREEN_SPACE_AA_DISABLED)
	assert_eq(viewport.positional_shadow_atlas_size, Graphics.POSITIONAL_SHADOW_SIZES[0])
	assert_false(Settings.gfx_film_grain)
	Graphics.use_preset(3)
	assert_almost_eq(viewport.scaling_3d_scale, 1.0, 0.001)
	assert_eq(viewport.scaling_3d_mode, Viewport.SCALING_3D_MODE_BILINEAR)
	assert_true(viewport.use_taa)


func test_changing_one_option_makes_it_custom() -> void:
	Settings.set_value(&"gfx_ssao", false)
	assert_eq(Graphics.matching_preset(), Graphics.CUSTOM)
	Settings.set_value(&"gfx_ssao", true)
	assert_eq(Graphics.matching_preset(), 1)


func test_fps_limit() -> void:
	Settings.set_value(&"gfx_fps_limit", 60)
	assert_eq(Engine.max_fps, 60)
	Settings.set_value(&"gfx_fps_limit", 0)
	assert_eq(Engine.max_fps, 0)


func test_environment_effects_follow_options_but_never_exceed_the_stage() -> void:
	var foggy: Environment = Environment.new()
	foggy.ssao_enabled = true
	foggy.volumetric_fog_enabled = true
	var plain: Environment = Environment.new()
	Graphics.register_environment(foggy)
	Graphics.register_environment(plain)
	assert_true(foggy.volumetric_fog_enabled)
	Settings.set_value(&"gfx_volumetric_fog", false)
	Settings.set_value(&"gfx_ssao", false)
	assert_false(foggy.volumetric_fog_enabled)
	assert_false(foggy.ssao_enabled)
	Settings.set_value(&"gfx_volumetric_fog", true)
	Settings.set_value(&"gfx_ssao", true)
	assert_true(foggy.volumetric_fog_enabled)
	assert_true(foggy.ssao_enabled)
	assert_false(plain.volumetric_fog_enabled, "스테이지가 쓰지 않는 효과는 켜지 않는다")
	assert_false(plain.ssao_enabled)


func test_graphics_options_are_saved() -> void:
	var path: String = "user://test_graphics.cfg"
	Graphics.use_preset(0)
	Settings.set_value(&"gfx_fps_limit", 120)
	assert_true(Settings.save_settings(path))
	Graphics.use_preset(3)
	Settings.set_value(&"gfx_fps_limit", 0)
	assert_true(Settings.load_settings(path))
	assert_eq(Settings.gfx_preset, 0)
	assert_almost_eq(Settings.gfx_render_scale, 0.67, 0.001)
	assert_eq(Settings.gfx_fps_limit, 120)
	assert_eq(Engine.max_fps, 120)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func test_manifest_assets_exist_and_are_licensed() -> void:
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://tools/assets_manifest.json"))
	var license_text: String = FileAccess.get_file_as_string("res://ASSETS_LICENSE.md")
	assert_gt((manifest["assets"] as Array).size(), 0)
	for asset: Dictionary in manifest["assets"]:
		var id: String = asset["id"]
		assert_string_contains(license_text, "`%s`" % id, "ASSETS_LICENSE.md 에 기록되어야 한다")
		if asset["type"] == "hdri":
			assert_true(ResourceLoader.exists("res://assets/hdri/%s_%s.hdr" % [id, asset["resolution"]]), id)
			continue
		if asset["type"] == "model":
			assert_true(ResourceLoader.exists("res://assets/models/%s/%s_%s.gltf" % [id, id, asset["resolution"]]), id)
			continue
		for suffix: String in ["diff", "nor_gl", "arm"]:
			var path: String = "res://assets/textures/%s/%s_%s_%s.jpg" % [id, id, suffix, asset["resolution"]]
			assert_true(ResourceLoader.exists(path), path)
		var material: ORMMaterial3D = load("res://assets/materials/%s.tres" % asset["use"])
		assert_not_null(material, "재질 없음: %s" % asset["use"])
		assert_not_null(material.albedo_texture)
		assert_not_null(material.normal_texture)
		assert_not_null(material.orm_texture)
		assert_true(material.uv1_world_triplanar, "상자 크기와 무관하게 같은 밀도로 깔린다")


func test_flicker_light_stays_within_its_range() -> void:
	var data: FlickerData = load("res://data/graphics/flicker_fire.tres")
	var light: FlickerLight = FlickerLight.new()
	light.data = data
	add_child_autofree(light)
	assert_eq(light.omni_range, data.light_range)
	var lowest: float = INF
	var highest: float = 0.0
	for i: int in 300:
		light._process(1.0 / 60.0)
		lowest = minf(lowest, light.light_energy)
		highest = maxf(highest, light.light_energy)
	assert_gte(lowest, data.energy * (1.0 - data.flicker_amount) - 0.001)
	assert_lte(highest, data.energy * (1.0 + data.flicker_amount) + 0.001)
	assert_gt(highest - lowest, data.energy * 0.1, "실제로 흔들린다")
