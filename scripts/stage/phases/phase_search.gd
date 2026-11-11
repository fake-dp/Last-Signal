class_name PhaseSearch
extends PhaseRunner
## 탐색: 맵에 놓인 목표물을 정해진 개수만큼 회수하면 완료. 그동안 적이 산발적으로 나온다.

var _found: int = 0
var _needed: int = 0


func _on_begin() -> void:
	_found = 0
	_needed = data.required_count if data.required_count > 0 else anchor.search_items.size()
	for item: SearchItem in anchor.search_items:
		item.available = true
	EventBus.search_item_collected.connect(_on_item_collected)
	_start_background_waves()


func _on_end() -> void:
	EventBus.search_item_collected.disconnect(_on_item_collected)
	for item: SearchItem in anchor.search_items:
		item.available = false


func detail() -> String:
	return "%d / %d" % [_found, _needed]


func has_marker() -> bool:
	return _nearest_item() != null


func marker_position() -> Vector3:
	var item: SearchItem = _nearest_item()
	return item.global_position if item != null else Vector3.ZERO


func _nearest_item() -> SearchItem:
	var best: SearchItem = null
	var best_distance: float = INF
	for item: SearchItem in anchor.search_items:
		if item.collected:
			continue
		var distance: float = item.global_position.distance_squared_to(player.global_position)
		if distance < best_distance:
			best_distance = distance
			best = item
	return best


func _on_item_collected(item: Node) -> void:
	if not anchor.search_items.has(item as SearchItem):
		return
	_found += 1
	var search_item: SearchItem = item
	if search_item.item_name != "":
		EventBus.announcement.emit("%s 확보  (%d / %d)" % [search_item.item_name, _found, _needed])
	if _found >= _needed:
		completed = true
