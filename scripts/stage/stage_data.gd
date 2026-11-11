class_name StageData
extends Resource
## 스테이지 하나: 브리핑 정보 + 국면 목록. data/stages/*.tres

## 표시용 번호 (예: "1-1").
@export var id: String = ""
@export var chapter: int = 1
@export var title: String = ""
@export var location: String = ""
@export_multiline var briefing: String = ""
@export var phases: Array[PhaseData] = []
## 이 스테이지의 맵 씬.
@export_file("*.tscn") var scene_path: String = ""

## 어두운 스테이지: 손전등을 켠 채로 시작한다.
@export var dark: bool = false
## 0보다 크면 이 스테이지를 깼을 때 그 번호의 장이 열린다(장 보스).
@export var unlocks_chapter: int = 0

@export_group("보상")
@export var clear_credits: int = 0
@export var clear_parts: int = 0
## 맵에 놓인 부품 상자 하나가 주는 부품 수.
@export var parts_per_pickup: int = 0
