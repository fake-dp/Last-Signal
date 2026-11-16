class_name PostProcess
extends CanvasLayer
## 화면 전체 후처리 오버레이(비네트 · 필름 그레인 · 피격 시 붉은 가장자리). 그레인은 그래픽 옵션으로 끌 수 있다.

## 그레인을 켰을 때의 양.
@export var grain_amount: float = 0.04
## 맞았을 때: 체력 대비 피해 비율에 곱해 붉은 가장자리의 세기를 정한다 / 한 번에 최소 이만큼 / 초당 줄어드는 양.
@export var hurt_per_damage_ratio: float = 4.0
@export_range(0.0, 1.0) var hurt_minimum: float = 0.35
@export var hurt_fade_per_second: float = 1.6
## 체력이 이 비율 아래로 내려가면 가장자리가 붉게 맥동한다(0이 되면 가장 세다).
@export_range(0.0, 1.0) var danger_health_ratio: float = 0.35
@export_range(0.0, 1.0) var danger_strength: float = 0.7
## "번쩍임 줄이기"를 켰을 때 붉은 효과에 곱하는 값.
@export_range(0.0, 1.0) var reduced_flash_scale: float = 0.4

var hurt: float = 0.0
var danger: float = 0.0

var _health_maximum: float = 0.0

@onready var _rect: ColorRect = $Overlay
@onready var _material: ShaderMaterial = _rect.material as ShaderMaterial


func _ready() -> void:
	Settings.changed.connect(_on_setting_changed)
	EventBus.player_damaged.connect(_on_player_damaged)
	EventBus.player_health_changed.connect(_on_player_health_changed)
	_apply()
	set_process(false)


func _apply() -> void:
	_material.set_shader_parameter(&"grain_amount", grain_amount if Settings.gfx_film_grain else 0.0)


func _process(delta: float) -> void:
	hurt = move_toward(hurt, 0.0, hurt_fade_per_second * delta)
	_push()
	if hurt <= 0.0:
		set_process(false)


func _push() -> void:
	var scale: float = reduced_flash_scale if Settings.reduce_flashes else 1.0
	_material.set_shader_parameter(&"hurt", hurt * scale)
	_material.set_shader_parameter(&"danger", danger * scale)


func _on_player_damaged(info: DamageInfo) -> void:
	var ratio: float = info.amount / _health_maximum if _health_maximum > 0.0 else 0.0
	hurt = clampf(maxf(hurt, maxf(hurt_minimum, ratio * hurt_per_damage_ratio)), 0.0, 1.0)
	_push()
	set_process(true)


func _on_player_health_changed(current: float, maximum: float) -> void:
	_health_maximum = maximum
	var ratio: float = current / maximum if maximum > 0.0 else 1.0
	danger = 0.0
	if ratio > 0.0 and ratio < danger_health_ratio and danger_health_ratio > 0.0:
		danger = (1.0 - ratio / danger_health_ratio) * danger_strength
	_push()


func _on_setting_changed(key: StringName) -> void:
	if key == &"gfx_film_grain":
		_apply()
	elif key == &"reduce_flashes":
		_push()
