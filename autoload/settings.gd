extends Node
## 사용자 설정(입력 감도·시야각·화면 흔들림·볼륨). user://settings.cfg 에 보관한다.
## 설정 메뉴 UI는 M4에서 붙인다. 여기 기본값은 게임 수치가 아니라 사용자 환경 기본값이다.

const DEFAULT_PATH: String = "user://settings.cfg"
const FOV_MIN: float = 70.0
const FOV_MAX: float = 110.0

signal changed(key: StringName)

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

const _KEYS: Array[StringName] = [
	&"mouse_sensitivity", &"ads_sensitivity_multiplier", &"gamepad_look_speed",
	&"fov", &"head_bob_enabled", &"camera_shake_enabled", &"objective_markers", &"master_volume",
]


func _ready() -> void:
	load_settings()


func set_value(key: StringName, value: Variant) -> void:
	if not _KEYS.has(key):
		push_warning("알 수 없는 설정 키: %s" % key)
		return
	if key == &"fov":
		value = clampf(float(value), FOV_MIN, FOV_MAX)
	set(key, value)
	changed.emit(key)


func save_settings(path: String = DEFAULT_PATH) -> bool:
	var config: ConfigFile = ConfigFile.new()
	for key: StringName in _KEYS:
		config.set_value("settings", key, get(key))
	return config.save(path) == OK


func load_settings(path: String = DEFAULT_PATH) -> bool:
	var config: ConfigFile = ConfigFile.new()
	if config.load(path) != OK:
		return false
	for key: StringName in _KEYS:
		if config.has_section_key("settings", key):
			set_value(key, config.get_value("settings", key))
	return true
