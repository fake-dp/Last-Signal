class_name FlickerLight
extends OmniLight3D
## 불·비상등처럼 밝기가 흔들리는 조명. 자식 MeshInstance3D(불꽃 모형)가 있으면 같이 밝아진다.

@export var data: FlickerData

var _time: float = 0.0
var _phase: float = 0.0


func _ready() -> void:
	light_color = data.color
	light_energy = data.energy
	omni_range = data.light_range
	if data.fade_begin > 0.0:
		distance_fade_enabled = true
		distance_fade_begin = data.fade_begin
		distance_fade_length = data.fade_length
	# 여러 개가 같이 깜빡이지 않게 시작 위상을 위치로 흩뜨린다.
	_phase = global_position.x * 1.7 + global_position.z * 0.9


func _process(delta: float) -> void:
	if Settings.reduce_flashes:
		# 접근성: 깜빡이지 않고 평균 밝기로 고정한다.
		light_energy = data.energy
		return
	_time += delta * data.flicker_speed
	var wave: float = sin(_time + _phase)
	if data.irregular:
		wave = (wave + sin(_time * 2.31 + _phase * 1.7) * 0.6 + sin(_time * 5.17 + _phase * 0.3) * 0.3) / 1.9
	light_energy = data.energy * (1.0 + wave * data.flicker_amount)
