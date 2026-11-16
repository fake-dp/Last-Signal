class_name Interactable
extends Area3D
## 플레이어가 바라보고 상호작용(F)할 수 있는 대상의 공통 부모. 충돌 레이어는 interactable(5).

## HUD에 띄울 안내 문구 (예: "탄약 보급").
@export var prompt: String = ""


func can_interact(_player: PlayerController) -> bool:
	return true


func interact(_player: PlayerController) -> void:
	pass
