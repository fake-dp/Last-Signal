class_name SupplyCrateData
extends Resource
## 보급 상자가 주는 것. data/stages/supply_*.tres

## 예비탄을 가득 채운다.
@export var refill_ammo: bool = true
## 주는 방탄판 장수.
@export var armor_plates: int = 0
## 투척물을 시작 개수까지 채운다.
@export var refill_throwables: bool = false
