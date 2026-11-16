extends Node
## 그래픽 옵션(Settings 의 gfx_*)을 실제 렌더러에 적용한다.
## 스테이지의 WorldEnvironment 는 StageEnvironment 스크립트로 여기에 등록되어 SSAO·볼류메트릭 안개를 켜고 끈다.

const PRESETS: Array[GraphicsPreset] = [
	preload("res://data/graphics/preset_low.tres"),
	preload("res://data/graphics/preset_medium.tres"),
	preload("res://data/graphics/preset_high.tres"),
	preload("res://data/graphics/preset_ultra.tres"),
]
## 프리셋이 아닌 값이 섞여 있을 때의 gfx_preset 값.
const CUSTOM: int = -1
const DIRECTIONAL_SHADOW_SIZES: Array[int] = [1024, 2048, 4096, 4096]
const POSITIONAL_SHADOW_SIZES: Array[int] = [1024, 2048, 4096, 4096]
const SHADOW_FILTERS: Array[RenderingServer.ShadowQuality] = [
	RenderingServer.SHADOW_QUALITY_HARD,
	RenderingServer.SHADOW_QUALITY_SOFT_LOW,
	RenderingServer.SHADOW_QUALITY_SOFT_MEDIUM,
	RenderingServer.SHADOW_QUALITY_SOFT_HIGH,
]
const FPS_LIMITS: Array[int] = [0, 30, 60, 120, 144]
const VOLUMETRIC_FOG_SIZES: Array[int] = [48, 64, 96, 128]

## 등록된 환경 → 원래 켜져 있던 효과 {"ssao": bool, "volumetric_fog": bool}.
var _environments: Dictionary[Environment, Dictionary] = {}


func _ready() -> void:
	Settings.changed.connect(_on_setting_changed)
	apply()
	# 내보낸 게임은 저장된 창 설정으로 시작한다. 에디터에서 실행할 때는 창 그대로 둔다(개발 편의).
	if not OS.has_feature("editor"):
		apply_window()


## 전체 화면·수직 동기화를 적용한다.
func apply_window() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var mode: DisplayServer.WindowMode = DisplayServer.WINDOW_MODE_FULLSCREEN if Settings.fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	if DisplayServer.window_get_mode() != mode:
		DisplayServer.window_set_mode(mode)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if Settings.vsync else DisplayServer.VSYNC_DISABLED)


## 프리셋의 값을 개별 옵션에 넣는다.
func use_preset(index: int) -> void:
	var preset: GraphicsPreset = PRESETS[clampi(index, 0, PRESETS.size() - 1)]
	Settings.set_value(&"gfx_shadow_quality", preset.shadow_quality)
	Settings.set_value(&"gfx_ssao", preset.ssao)
	Settings.set_value(&"gfx_volumetric_fog", preset.volumetric_fog)
	Settings.set_value(&"gfx_render_scale", preset.render_scale)
	Settings.set_value(&"gfx_fsr", preset.fsr)
	Settings.set_value(&"gfx_antialiasing", preset.antialiasing)
	Settings.set_value(&"gfx_effect_quality", preset.effect_quality)
	Settings.set_value(&"gfx_film_grain", preset.film_grain)
	Settings.set_value(&"gfx_preset", clampi(index, 0, PRESETS.size() - 1))


## 현재 개별 옵션과 똑같은 프리셋 번호. 없으면 CUSTOM.
func matching_preset() -> int:
	for i: int in PRESETS.size():
		var preset: GraphicsPreset = PRESETS[i]
		if preset.shadow_quality == Settings.gfx_shadow_quality and preset.ssao == Settings.gfx_ssao \
				and preset.volumetric_fog == Settings.gfx_volumetric_fog and preset.fsr == Settings.gfx_fsr \
				and is_equal_approx(preset.render_scale, Settings.gfx_render_scale) \
				and preset.antialiasing == Settings.gfx_antialiasing and preset.film_grain == Settings.gfx_film_grain:
			return i
	return CUSTOM


static func preset_name(index: int) -> String:
	return PRESETS[index].display_name if index >= 0 and index < PRESETS.size() else "사용자 지정"


## 스테이지 환경을 등록한다. 지금 켜져 있는 효과를 "이 스테이지가 원하는 것"으로 기억한다.
func register_environment(environment: Environment) -> void:
	if environment == null:
		return
	if not _environments.has(environment):
		_environments[environment] = {
			"ssao": environment.ssao_enabled,
			"volumetric_fog": environment.volumetric_fog_enabled,
		}
	_apply_environment(environment)


func apply() -> void:
	var viewport: Viewport = get_tree().root
	var shadow: int = clampi(Settings.gfx_shadow_quality, 0, 3)
	var quality: int = clampi(Settings.gfx_effect_quality, 0, 3)

	viewport.scaling_3d_scale = clampf(Settings.gfx_render_scale, 0.5, 1.0)
	var upscale: bool = Settings.gfx_fsr and Settings.gfx_render_scale < 1.0
	viewport.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if upscale else Viewport.SCALING_3D_MODE_BILINEAR
	viewport.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if Settings.gfx_antialiasing == 1 else Viewport.SCREEN_SPACE_AA_DISABLED
	viewport.use_taa = Settings.gfx_antialiasing == 2
	viewport.positional_shadow_atlas_size = POSITIONAL_SHADOW_SIZES[shadow]

	RenderingServer.directional_shadow_atlas_set_size(DIRECTIONAL_SHADOW_SIZES[shadow], true)
	RenderingServer.directional_soft_shadow_filter_set_quality(SHADOW_FILTERS[shadow])
	RenderingServer.positional_soft_shadow_filter_set_quality(SHADOW_FILTERS[shadow])
	RenderingServer.environment_set_ssao_quality(quality as RenderingServer.EnvironmentSSAOQuality, true, 0.5, 2, 50.0, 300.0)
	var fog_size: int = VOLUMETRIC_FOG_SIZES[quality]
	RenderingServer.environment_set_volumetric_fog_volume_size(fog_size, fog_size / 2)
	Engine.max_fps = Settings.gfx_fps_limit

	for environment: Environment in _environments:
		_apply_environment(environment)


func _apply_environment(environment: Environment) -> void:
	var wanted: Dictionary = _environments[environment]
	environment.ssao_enabled = wanted["ssao"] and Settings.gfx_ssao
	environment.volumetric_fog_enabled = wanted["volumetric_fog"] and Settings.gfx_volumetric_fog


func _on_setting_changed(key: StringName) -> void:
	if key == &"fullscreen" or key == &"vsync":
		apply_window()
	if String(key).begins_with("gfx_") and key != &"gfx_preset":
		apply()
