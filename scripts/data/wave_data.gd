class_name WaveData
extends Resource
## 웨이브 하나의 구성

@export var entries: Array[WaveEntry] = []


## 나오는 적의 종류. 강한 적은 원래 적과 같은 종류로 보고, 먼저 나오는 쪽이 앞에 있다
func kinds() -> Array[UnitData]:
	var found: Array[UnitData] = []
	for entry: WaveEntry in entries:
		if not found.any(func(enemy: UnitData) -> bool: return enemy.id == entry.enemy.id):
			found.append(entry.enemy)
	return found


## 두 유형이 섞여서 온 웨이브인지
func is_mixed() -> bool:
	return kinds().size() > 1
