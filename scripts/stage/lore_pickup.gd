class_name LorePickup
extends Interactable
## 맵에 놓인 수집품(문서·녹음). 주우면 바로 프로필에 남는다(스테이지를 못 깨도 유지).

var data: CollectibleData
var collected: bool = false


func setup(collectible: CollectibleData) -> void:
	data = collectible
	prompt = "%s 확보" % collectible.kind_name()


func can_interact(_player: PlayerController) -> bool:
	return not collected and data != null


func interact(_player: PlayerController) -> void:
	if collected or data == null:
		return
	collected = true
	visible = false
	EventBus.collectible_found.emit(data)
