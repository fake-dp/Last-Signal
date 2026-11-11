class_name PostProcess
extends CanvasLayer
## 화면 전체 후처리 오버레이(비네트 · 필름 그레인). 그레인은 그래픽 옵션으로 끌 수 있다.

## 그레인을 켰을 때의 양.
@export var grain_amount: float = 0.04

@onready var _rect: ColorRect = $Overlay


func _ready() -> void:
	Settings.changed.connect(_on_setting_changed)
	_apply()


func _apply() -> void:
	(_rect.material as ShaderMaterial).set_shader_parameter(&"grain_amount", grain_amount if Settings.gfx_film_grain else 0.0)


func _on_setting_changed(key: StringName) -> void:
	if key == &"gfx_film_grain":
		_apply()
