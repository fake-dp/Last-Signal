class_name WaveSetData
extends Resource
## 방어 국면 하나의 웨이브 목록과 생성 규칙. data/stages/*.tres
## M3의 StageData 가 국면마다 이 Resource 를 참조하게 된다.

@export var waves: Array[WaveData] = []
## 첫 웨이브 전 준비 시간(초).
@export var first_wave_delay: float = 0.0
## 웨이브 사이 휴식(초).
@export var intermission: float = 0.0
## 동시에 살아 있을 수 있는 적 수 상한.
@export var max_active_enemies: int = 0
## 플레이어에게서 이보다 가까운 지점에는 생성하지 않는다(m).
@export var min_spawn_distance: float = 0.0
## 상한에 걸렸거나 쓸 지점이 없을 때 다시 시도하는 간격(초).
@export var spawn_retry_interval: float = 0.0
