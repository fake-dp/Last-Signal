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
