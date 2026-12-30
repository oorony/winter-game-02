class_name WaveEntry
extends Resource
## 웨이브 안의 한 묶음: 어떤 적을 몇 마리, 언제부터 몇 초 간격으로 내보낼지

@export var enemy: UnitData
@export var count: int = 1
## 이 묶음의 대장. count 가운데 맨 처음 나오는 하나가 이것이 된다. 비우면 대장이 없다
@export var leader: UnitData
## 이 묶음에서 UnitData.mate가 차지하는 비율. 뒤에 나오는 것부터 바뀌고, 전체 수는 그대로다
@export_range(0.0, 1.0) var mate_share: float = 0.0
@export var start_time: float = 0.0
@export var interval: float = 0.5
