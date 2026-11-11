class_name PartsPickup
extends Interactable
## 맵에 놓인 부품 상자. 주우면 이번 판의 부품에 더해진다(클리어해야 지급). 한 번 주우면 체크포인트로 돌아가도 다시 생기지 않는다.

var collected: bool = false


func can_interact(_player: PlayerController) -> bool:
	return not collected


func interact(_player: PlayerController) -> void:
	if collected:
		return
	collected = true
	visible = false
	EventBus.parts_collected.emit(1)
