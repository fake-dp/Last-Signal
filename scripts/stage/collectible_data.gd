class_name CollectibleData
extends Resource
## 수집품(문서·녹음) 하나. 맵의 position 에 놓이고, 주우면 기록 보관함에서 읽을 수 있다.

enum Kind { DOCUMENT, RECORDING }

@export var id: StringName = &""
@export var title: String = ""
@export var kind: Kind = Kind.DOCUMENT
@export_multiline var text: String = ""
## 스테이지 씬 안의 위치(바닥).
@export var position: Vector3 = Vector3.ZERO


func kind_name() -> String:
	return "녹음" if kind == Kind.RECORDING else "문서"
