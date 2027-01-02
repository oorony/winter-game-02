class_name TownTodo
extends RefCounted
## 오늘 할 일의 순서와, 무엇을 지나갔고 무엇을 끝냈는지. 화면은 없다. 규칙은 docs/town-ui.md 3번

## 적은 순서대로 바퀴에 놓인다
enum Kind { INN, TRAINING, PAPERS, SCOUT, FORGE, BUILDER }

## 할 일이 아니라 하루를 보내는 자리. 늘 맨 끝에 있다
const END: int = -1
## 사람이 바퀴를 직접 돌려 고른 것이 없음
const NOT_PICKED: int = -2

## 지금 할 수 있는 일
var _ready_now: Array[Kind] = []
var _passed: Array[Kind] = []
## 오늘 한 번이라도 뜬 일. 끝내도 바퀴에는 묶인 채 남는다
var _today: Array[Kind] = []
var _picked: int = NOT_PICKED
## 마지막으로 지나갔거나 끝낸 일. 다음 일은 이 뒤에서부터 찾는다
var _last: int = END
var _is_new_day: bool = true


## 할 수 있는 일이 바뀔 때마다 부른다. 이미 한 일은 지나간 목록에서도 사라진다.
func update(ready_now: Array[Kind]) -> void:
	_ready_now = ready_now
	_passed = _passed.filter(func(kind: Kind) -> bool: return kind in ready_now)
	if _is_new_day:
		_today.clear()
		_is_new_day = false
	var both: Array[Kind] = ready_now + _today
	_today.assign(Kind.values().filter(func(kind: Kind) -> bool: return kind in both))
	if _picked >= 0 and _picked not in ready_now:
		_last = _picked
		_picked = NOT_PICKED


## 오늘 바퀴에 놓인 일. 순서는 하루 내내 바뀌지 않는다
func today() -> Array[Kind]:
	return _today


## 오늘 떴다가 더 할 것이 없어진 일인지
func is_done(kind: Kind) -> bool:
	return kind in _today and kind not in _ready_now


## 아직 할 수 있는 일의 수. 지나간 것도 센다
func left() -> int:
	return _ready_now.size()


## 바퀴의 가운데에 올 일. 더 없으면 END
func current() -> int:
	if _picked != NOT_PICKED:
		return _picked
	var waiting: Array[Kind] = []
	waiting.assign(Kind.values().filter(func(kind: Kind) -> bool: return kind in _ready_now and kind not in _passed))
	for kind: Kind in waiting:
		if kind > _last:
			return kind
	return END if waiting.is_empty() else waiting[0]


## 바퀴를 직접 돌려 가운데에 둔다. END도 고를 수 있다
func pick(kind: int) -> void:
	_picked = kind


## 한 번 누른 일은 하지 않아도 지나간 것으로 친다.
func pass_by(kind: Kind) -> void:
	_picked = NOT_PICKED
	_last = kind
	if kind in _ready_now and kind not in _passed:
		_passed.append(kind)


## 지나갔지만 아직 할 수 있는 일
func left_behind() -> Array[Kind]:
	return _passed


func new_day() -> void:
	_passed.clear()
	_picked = NOT_PICKED
	_last = END
	_is_new_day = true
