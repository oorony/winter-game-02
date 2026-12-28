class_name TownEvent
extends RefCounted
## 마을에 생긴 일 하나. 서류에 보일 내용이고, 받아들일 때 TownEvents.apply()가 마을을 바꾼다.

enum Kind { MIGRANTS, DROUGHT, PLAGUE }

var kind: Kind
## 이주민이면 오는 사람, 전염병이면 줄어드는 사람
var people: int = 0
## 이주민을 받으면 하루 뒤에 바뀌는 사기. 받기 전에는 플레이어에게 알려주지 않는다
var morale: float = 0.0


func _init(new_kind: Kind) -> void:
	kind = new_kind


## 받을지 고를 수 있는지. 아니면 막을 수 없는 나쁜 일이다
func has_choice() -> bool:
	return kind == Kind.MIGRANTS
