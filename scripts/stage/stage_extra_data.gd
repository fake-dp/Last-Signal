class_name StageExtraData
extends Resource
## 스테이지에 덧붙는 재도전 요소: 도전 과제(세 번째 별)와 수집품.
## tools/gen_stage_extras.py 가 data/story/stage_extras.tres 로 만든다(맵 생성기와 따로 관리).

enum Challenge { HEADSHOT_KILLS, NO_DETECTION, TIME_UNDER, NO_DEATHS, ACCURACY }

@export var stage_id: String = ""
@export var challenge: Challenge = Challenge.NO_DEATHS
## 종류별 기준값: 헤드샷 처치 수 / 제한 시간(초) / 명중률(0~1). 나머지는 쓰지 않는다.
@export var challenge_value: float = 0.0
@export var challenge_text: String = ""
@export var collectibles: Array[CollectibleData] = []


## 이번 판의 기록이 도전 과제를 채웠는가.
func challenge_met(stats: StageStats) -> bool:
	match challenge:
		Challenge.HEADSHOT_KILLS:
			return stats.headshot_kills >= int(challenge_value)
		Challenge.NO_DETECTION:
			return stats.detections == 0
		Challenge.TIME_UNDER:
			return stats.time <= challenge_value
		Challenge.NO_DEATHS:
			return stats.deaths == 0
		_:
			return stats.shots_fired > 0 and stats.accuracy() >= challenge_value
