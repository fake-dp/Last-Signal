class_name AirParticles
extends GPUParticles3D
## 공중에 떠다니는 먼지 · 눈. 카메라를 따라다니며 그 주변에만 뿌린다(입자는 월드에 남는다).
## 맵 생성기가 스테이지 분위기에 맞춰 만들어 넣는다.


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		global_position = camera.global_position
