extends Node
## 현재 진행 상태(장·스테이지·난이도). 영구 저장은 SaveManager가 맡는다.

## 값은 저장 파일에 숫자로 남는다 → 새 단계는 뒤에 붙인다(쉬움이 나중에 생겨 3번이다).
enum Difficulty { NORMAL, HARD, NIGHTMARE, EASY }

## 난이도별 규칙(Difficulty 값 순서).
const RULES: Array[DifficultyData] = [
	preload("res://data/difficulty/normal.tres"),
	preload("res://data/difficulty/hard.tres"),
	preload("res://data/difficulty/nightmare.tres"),
	preload("res://data/difficulty/easy.tres"),
]
## 화면에 보여 주는 순서(쉬운 것부터).
const ORDER: Array[Difficulty] = [Difficulty.EASY, Difficulty.NORMAL, Difficulty.HARD, Difficulty.NIGHTMARE]

signal difficulty_changed(difficulty: Difficulty)
signal stage_changed(chapter: int, stage_id: String)

var difficulty: Difficulty = Difficulty.NORMAL
var current_chapter: int = 1
var current_stage_id: String = ""
## 현재 스테이지의 시정(눈보라 등). 대기 중인 적의 시야 거리에 곱한다.
var enemy_sight_multiplier: float = 1.0


func set_difficulty(value: Difficulty) -> void:
	if difficulty == value:
		return
	difficulty = value
	difficulty_changed.emit(difficulty)


## 현재 난이도의 규칙.
func rules() -> DifficultyData:
	return RULES[difficulty]


func set_stage(chapter: int, stage_id: String) -> void:
	current_chapter = chapter
	current_stage_id = stage_id
	stage_changed.emit(chapter, stage_id)


func to_dict() -> Dictionary:
	return {
		"difficulty": int(difficulty),
		"current_chapter": current_chapter,
		"current_stage_id": current_stage_id,
	}


func from_dict(data: Dictionary) -> void:
	difficulty = clampi(int(data.get("difficulty", Difficulty.NORMAL)), 0, RULES.size() - 1) as Difficulty
	current_chapter = int(data.get("current_chapter", 1))
	current_stage_id = str(data.get("current_stage_id", ""))
