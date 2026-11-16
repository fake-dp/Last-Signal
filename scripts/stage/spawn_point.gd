class_name SpawnPoint
extends Marker3D
## 적 생성 지점. 방향·진입로별로 group 을 나눈다.

@export var group: StringName = &""
## true 면 이 그룹을 지정한 웨이브만 쓴다(지붕 위 저격수 자리, 하이브 자리, 브리처의 벽 뒤). 그룹 없는 적은 여기서 나오지 않는다.
@export var exclusive: bool = false
