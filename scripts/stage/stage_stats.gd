class_name StageStats
extends RefCounted
## 스테이지 한 판의 기록 (결과 화면용).

var time: float = 0.0
var kills: int = 0
var headshot_kills: int = 0
var shots_fired: int = 0
var shots_hit: int = 0
var deaths: int = 0
## 이번 판에서 번 크레딧·부품 (클리어해야 지급된다).
var credits: int = 0
var parts: int = 0
## 잠입 국면을 발각된 채로 끝낸 횟수.
var detections: int = 0
## 이번 판에서 주운 수집품 수.
var collectibles: int = 0
## 클리어 뒤 PlayerProfile 이 채운다: 이 스테이지의 별(비트: 1 클리어, 2 어려움 이상, 4 도전 과제)과 이번에 새로 딴 수.
var stars: int = 0
var new_stars: int = 0


func accuracy() -> float:
	return float(shots_hit) / float(shots_fired) if shots_fired > 0 else 0.0


func time_text() -> String:
	var seconds: int = int(time)
	return "%d:%02d" % [seconds / 60, seconds % 60]
