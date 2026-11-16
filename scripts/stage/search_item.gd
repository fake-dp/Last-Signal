class_name SearchItem
extends Interactable
## 탐색 국면의 목표물. 상호작용하면 회수된다.

@export var item_name: String = ""

var collected: bool = false
## 자기 국면이 진행 중일 때만 주울 수 있다.
var available: bool = false


func can_interact(_player: PlayerController) -> bool:
	return available and not collected


func interact(_player: PlayerController) -> void:
	if not can_interact(_player):
		return
	collected = true
	visible = false
	EventBus.search_item_collected.emit(self)


func reset_phase_state() -> void:
	collected = false
	visible = true
