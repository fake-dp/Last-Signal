extends Node
## 사용자 설정(입력 감도·시야각·화면 흔들림·볼륨). user://settings.cfg 에 보관한다.
## 설정 메뉴 UI는 M4에서 붙인다. 여기 기본값은 게임 수치가 아니라 사용자 환경 기본값이다.

const DEFAULT_PATH: String = "user://settings.cfg"
## 설정 메뉴에서 키를 바꿀 수 있는 액션과 표시 이름(순서대로).
const REBINDABLE: Dictionary[StringName, String] = {
	&"move_forward": "앞으로", &"move_back": "뒤로", &"move_left": "왼쪽", &"move_right": "오른쪽",
	&"jump": "점프", &"sprint": "질주", &"crouch": "앉기 / 슬라이딩",
	&"lean_left": "왼쪽 기울이기", &"lean_right": "오른쪽 기울이기",
	&"fire": "사격", &"aim": "조준", &"reload": "재장전", &"interact": "상호작용",
	&"weapon_1": "주무기", &"weapon_2": "보조무기",
	&"grenade": "수류탄", &"throw_secondary": "보조 투척", &"flashlight": "손전등",
}
const FOV_MIN: float = 70.0
const FOV_MAX: float = 110.0

signal changed(key: StringName)
signal bindings_changed

var save_path: String = DEFAULT_PATH

## 마우스 1픽셀 이동당 회전 각도(도).
var mouse_sensitivity: float = 0.1
## 조준 중 감도 배율.
var ads_sensitivity_multiplier: float = 0.7
## 게임패드 시점 회전 속도(도/초).
var gamepad_look_speed: float = 180.0
var fov: float = 90.0
var head_bob_enabled: bool = true
var camera_shake_enabled: bool = true
## 목표 위치 표시(화면 마커).
var objective_markers: bool = true
var master_volume: float = 1.0
## 무전 자막 글자 크기.
var subtitle_size: int = 22

# --- 소리: 버스별 음량(0~1). AudioManager 가 적용한다 ---
var volume_gunfire: float = 1.0
var volume_enemies: float = 1.0
var volume_ambient: float = 0.8
var volume_music: float = 0.6
var volume_radio: float = 1.0
var volume_ui: float = 0.8

# --- 접근성 ---
## 자막 배경의 불투명도(0 = 없음, 1 = 완전히 가림).
var subtitle_background: float = 0.5
## HUD 전체 크기 배율.
var hud_scale: float = 1.0
## 조준·앉기를 누르고 있지 않고 한 번 눌러 켜고 끈다.
var aim_toggle: bool = false
var crouch_toggle: bool = false
## 총구 화염·폭발 섬광·깜빡이는 조명을 줄인다.
var reduce_flashes: bool = false
## HUD 강조색: ACCENTS 의 번호(색각 보정용).
var hud_accent: int = 0

## 고를 수 있는 강조색과 이름. 0번이 기본(신호 주황).
const ACCENTS: Array[Color] = [Color(1.0, 0.45, 0.1), Color(0.2, 0.85, 0.9), Color(1.0, 0.9, 0.25)]
const ACCENT_NAMES: Array[String] = ["주황", "청록", "노랑"]

# --- 그래픽 (Graphics 오토로드가 적용한다. 기본값 = 중간 프리셋) ---
## 고른 프리셋 번호(0 낮음 ~ 3 최고). 개별 옵션을 따로 바꿨으면 -1.
var gfx_preset: int = 1
var gfx_shadow_quality: int = 1
var gfx_ssao: bool = true
var gfx_volumetric_fog: bool = true
var gfx_render_scale: float = 1.0
var gfx_fsr: bool = false
## 0 없음, 1 FXAA, 2 TAA.
var gfx_antialiasing: int = 1
var gfx_effect_quality: int = 1
var gfx_film_grain: bool = true
## 0 = 제한 없음.
var gfx_fps_limit: int = 0
## 전체 화면(내보낸 게임의 기본값). 에디터에서 실행할 때는 직접 바꾸기 전까지 창으로 뜬다.
var fullscreen: bool = true
var vsync: bool = true
## 처음 실행 안내를 봤다.
var first_run_done: bool = false
## 바꾼 키: 액션 → {"type": "key"|"mouse", "code": int}. 없는 액션은 기본 키.
var bindings: Dictionary = {}

const _KEYS: Array[StringName] = [
	&"mouse_sensitivity", &"ads_sensitivity_multiplier", &"gamepad_look_speed",
	&"fov", &"head_bob_enabled", &"camera_shake_enabled", &"objective_markers", &"master_volume", &"subtitle_size",
	&"gfx_preset", &"gfx_shadow_quality", &"gfx_ssao", &"gfx_volumetric_fog", &"gfx_render_scale", &"gfx_fsr",
	&"gfx_antialiasing", &"gfx_effect_quality", &"gfx_film_grain", &"gfx_fps_limit",
	&"volume_gunfire", &"volume_enemies", &"volume_ambient", &"volume_music", &"volume_radio", &"volume_ui",
	&"fullscreen", &"vsync", &"first_run_done",
	&"subtitle_background", &"hud_scale", &"aim_toggle", &"crouch_toggle", &"reduce_flashes", &"hud_accent",
]


func _ready() -> void:
	load_settings()


func set_value(key: StringName, value: Variant) -> void:
	if not _KEYS.has(key):
		push_warning("알 수 없는 설정 키: %s" % key)
		return
	if key == &"fov":
		value = clampf(float(value), FOV_MIN, FOV_MAX)
	elif key == &"hud_accent":
		value = clampi(int(value), 0, ACCENTS.size() - 1)
	set(key, value)
	changed.emit(key)


## 현재 강조색. alpha 를 주면 그 불투명도로.
func accent_color(alpha: float = 1.0) -> Color:
	var color: Color = ACCENTS[clampi(hud_accent, 0, ACCENTS.size() - 1)]
	color.a = alpha
	return color


func save_settings(path: String = save_path) -> bool:
	var config: ConfigFile = ConfigFile.new()
	for key: StringName in _KEYS:
		config.set_value("settings", key, get(key))
	for action: StringName in bindings:
		config.set_value("input", action, bindings[action])
	return config.save(path) == OK


func load_settings(path: String = save_path) -> bool:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return false
	for key: StringName in _KEYS:
		if config.has_section_key("settings", key):
			set_value(key, config.get_value("settings", key))
	if config.has_section("input"):
		for action: String in config.get_section_keys("input"):
			var stored: Variant = config.get_value("input", action)
			if stored is Dictionary and REBINDABLE.has(StringName(action)):
				_apply_binding(StringName(action), stored)
	bindings_changed.emit()
	return true


## 액션의 키보드·마우스 입력을 event 하나로 바꾼다(게임패드 입력은 그대로). 키·마우스 버튼만 받는다.
func rebind(action: StringName, event: InputEvent) -> bool:
	var stored: Dictionary = {}
	if event is InputEventKey:
		var key_event: InputEventKey = event
		var code: int = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
		stored = {"type": "key", "code": code}
	elif event is InputEventMouseButton:
		stored = {"type": "mouse", "code": (event as InputEventMouseButton).button_index}
	else:
		return false
	_apply_binding(action, stored)
	bindings_changed.emit()
	return true


## 모든 키를 프로젝트 기본값으로 되돌린다.
func reset_bindings() -> void:
	bindings.clear()
	InputMap.load_from_project_settings()
	bindings_changed.emit()


## 액션에 걸린 키보드·마우스 입력의 표시 이름.
func binding_text(action: StringName) -> String:
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey:
			var key_event: InputEventKey = event
			var code: int = key_event.physical_keycode if key_event.physical_keycode != 0 else key_event.keycode
			return OS.get_keycode_string(code)
		if event is InputEventMouseButton:
			match (event as InputEventMouseButton).button_index:
				MOUSE_BUTTON_LEFT:
					return "마우스 왼쪽"
				MOUSE_BUTTON_RIGHT:
					return "마우스 오른쪽"
				MOUSE_BUTTON_MIDDLE:
					return "마우스 가운데"
				MOUSE_BUTTON_WHEEL_UP:
					return "휠 위로"
				MOUSE_BUTTON_WHEEL_DOWN:
					return "휠 아래로"
				_:
					return "마우스 버튼 %d" % (event as InputEventMouseButton).button_index
	return "—"


func _apply_binding(action: StringName, stored: Dictionary) -> void:
	if not InputMap.has_action(action):
		return
	var replacement: InputEvent = null
	if stored.get("type") == "key":
		var key_event: InputEventKey = InputEventKey.new()
		key_event.physical_keycode = int(stored.get("code", 0)) as Key
		replacement = key_event
	elif stored.get("type") == "mouse":
		var mouse_event: InputEventMouseButton = InputEventMouseButton.new()
		mouse_event.button_index = int(stored.get("code", 0)) as MouseButton
		replacement = mouse_event
	if replacement == null:
		return
	replacement.device = -1
	for event: InputEvent in InputMap.action_get_events(action):
		if event is InputEventKey or event is InputEventMouseButton:
			InputMap.action_erase_event(action, event)
	InputMap.action_add_event(action, replacement)
	bindings[action] = stored
