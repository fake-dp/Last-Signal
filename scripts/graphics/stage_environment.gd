class_name StageEnvironment
extends WorldEnvironment
## 스테이지의 환경(하늘·안개·후처리). 그래픽 옵션이 SSAO·볼류메트릭 안개를 켜고 끌 수 있게 Graphics 에 등록한다.

func _ready() -> void:
	Graphics.register_environment(environment)
