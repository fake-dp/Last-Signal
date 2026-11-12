class_name InstancedMesh
extends MultiMeshInstance3D
## 같은 조각 여러 개(건물의 창문, 컨테이너의 골)를 한 번에 그린다.
## 맵 생성기는 화면 없이 돌아서 MultiMesh 의 내용이 씬에 저장되지 않는다 → 자리만 저장해 두고 시작할 때 만든다.

@export var mesh: Mesh
@export var transforms: Array[Transform3D] = []


func _ready() -> void:
	var multi: MultiMesh = MultiMesh.new()
	multi.transform_format = MultiMesh.TRANSFORM_3D
	multi.mesh = mesh
	multi.instance_count = transforms.size()
	for i: int in transforms.size():
		multi.set_instance_transform(i, transforms[i])
	multimesh = multi
