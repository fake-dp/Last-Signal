extends Node
## user:// 에 JSON으로 진행 상황을 저장/불러온다. 저장 구조가 바뀌면 SAVE_VERSION을 올린다.

const SAVE_VERSION: int = 1
const DEFAULT_PATH: String = "user://save.json"

signal saved(path: String)
signal loaded(path: String)

## 저장 대상 데이터. 시스템들은 자기 키 아래에 읽고 쓴다 (예: "progress", "economy").
var data: Dictionary = {}


func save_game(path: String = DEFAULT_PATH) -> bool:
	var payload: Dictionary = {
		"version": SAVE_VERSION,
		"game_state": GameState.to_dict(),
		"data": data,
	}
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		push_error("저장 실패: %s (오류 %d)" % [path, FileAccess.get_open_error()])
		return false
	file.store_string(JSON.stringify(payload, "\t"))
	file.close()
	saved.emit(path)
	return true


func load_game(path: String = DEFAULT_PATH) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text: String = FileAccess.get_file_as_string(path)
	var json: JSON = JSON.new()
	if json.parse(text) != OK or not (json.data is Dictionary):
		push_warning("저장 파일을 읽을 수 없음: %s" % path)
		return false
	var payload: Dictionary = json.data
	if int(payload.get("version", 0)) > SAVE_VERSION:
		push_warning("더 새로운 버전의 저장 파일: %s" % path)
		return false
	var state: Variant = payload.get("game_state", {})
	if state is Dictionary:
		GameState.from_dict(state)
	var stored: Variant = payload.get("data", {})
	data = stored if stored is Dictionary else {}
	loaded.emit(path)
	return true


func has_save(path: String = DEFAULT_PATH) -> bool:
	return FileAccess.file_exists(path)


func delete_save(path: String = DEFAULT_PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
