class_name PlayerFlashlight
extends SpotLight3D
## 손전등(T). 카메라에 붙어 시선 방향을 비춘다. 어두운 스테이지는 켠 채로 시작한다.

@export var player: PlayerController

var is_on: bool = false

var _was_held: bool = false


func _ready() -> void:
	if not player.is_node_ready():
		await player.ready
	spot_range = player.stats.flashlight_range
	spot_angle = player.stats.flashlight_angle
	light_energy = player.stats.flashlight_energy
	light_color = Color(1.0, 0.96, 0.88)
	shadow_enabled = true
	set_on(false)


func set_on(on: bool) -> void:
	is_on = on
	visible = on


func _physics_process(_delta: float) -> void:
	var held: bool = player.controls_active and Input.is_action_pressed(&"flashlight")
	if held and not _was_held:
		set_on(not is_on)
	_was_held = held
