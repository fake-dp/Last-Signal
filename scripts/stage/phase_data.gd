class_name PhaseData
extends Resource
## 국면 하나의 정의. 맵 씬의 Phases/<id> (PhaseAnchor) 와 짝을 이룬다.

enum Kind { HOLD, SEARCH, PUSH, ESCORT, STEALTH, EXTRACT, BOSS }

## 맵 씬에서 이 국면의 PhaseAnchor 노드 이름.
@export var id: StringName = &""
@export var kind: Kind = Kind.HOLD
## HUD 상단 목표 문구.
@export var objective: String = ""
## 국면 시작 전 휴식(초) — 보급·무전 시간.
@export var start_delay: float = 0.0

@export_group("적")
## HOLD: 전부 막아야 완료. STEALTH: 발각되면 오는 증원. 그 외: 진행 중 나오는 적.
@export var wave_set: WaveSetData
## 웨이브가 끝나면 처음부터 반복 (SEARCH/PUSH/ESCORT/EXTRACT 의 배경 적).
@export var loop_waves: bool = false

@export_group("종류별 설정")
## SEARCH: 찾아야 하는 개수. 0이면 맵에 놓인 전부.
@export var required_count: int = 0
## EXTRACT: 버텨야 하는 시간(초).
@export var duration: float = 0.0
## ESCORT: 생성되는 적 중 호위 대상을 노리는 비율(0~1).
@export_range(0.0, 1.0) var escort_target_ratio: float = 0.0

@export_group("무전")
@export var radio_on_start: Array[RadioLine] = []
## 국면 도중의 사건: STEALTH 발각, EXTRACT 시간 종료, BOSS 단계 변화.
@export var radio_on_event: Array[RadioLine] = []
@export var radio_on_complete: Array[RadioLine] = []
