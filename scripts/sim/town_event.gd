class_name TownEvent
extends RefCounted
## 마을에 생긴 일 하나. 서류에 보일 내용이고, TownEvents.apply()가 마을을 바꾼다.

## 많은 이주민, 가뭄, 전염병, 풍년, 쥐 떼, 좀도둑, 떠돌이 상인
enum Kind { MIGRANTS, DROUGHT, PLAGUE, HARVEST, RATS, THIEF, PEDDLER }

## 긍정 이벤트. 나머지는 부정이다
const GOOD: Array[Kind] = [Kind.MIGRANTS, Kind.HARVEST, Kind.PEDDLER]
## 긍정과 부정의 차이를 맞춰야 하는데 일어날 수 있는 일이 없을 때, 조건을 풀고 내보내는 것
const FILLERS: Array[Kind] = [Kind.MIGRANTS, Kind.DROUGHT, Kind.PLAGUE]

var kind: Kind
## 바뀌는 양: 오는 사람, 줄어드는 사람, 사라진 식량, 사라진 금화
var amount: int = 0
## 풍년이 든 밭의 번호
var field: int = 0
## 이주민을 받으면 하루 뒤에 바뀌는 사기. 받기 전에는 플레이어에게 알려주지 않는다
var morale: float = 0.0
## 떠돌이 상인이 왔을 때만 있다
var peddler: Peddler = null


func _init(new_kind: Kind) -> void:
	kind = new_kind


## 받을지 고를 수 있는지. 아니면 읽지 않아도 바로 일어난다
func has_choice() -> bool:
	return kind == Kind.MIGRANTS
