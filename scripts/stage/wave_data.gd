class_name WaveData
extends Resource
## 웨이브 하나. 묶음(entries)들은 동시에 진행된다.

@export var entries: Array[WaveEntry] = []


func total_count() -> int:
	var total: int = 0
	for entry: WaveEntry in entries:
		total += entry.count
	return total
