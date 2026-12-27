class_name Grave
extends RefCounted
## 묘지의 비석 하나: 누가, 몇 레벨에, 언제 어디서 죽었는지. RunState.graves에 모인다.

var unit: UnitData
var level: int
var wave: int
## "전투" 또는 "정찰"
var place: String


func _init(new_unit: UnitData, new_level: int, new_wave: int, new_place: String) -> void:
	unit = new_unit
	level = new_level
	wave = new_wave
	place = new_place
