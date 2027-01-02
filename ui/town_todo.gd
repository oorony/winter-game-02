class_name TownTodo
extends RefCounted
## 오늘 할 일의 순서와, 무엇을 지나갔고 무엇을 끝냈는지. 화면은 없다. 규칙은 docs/town-ui.md 3번

## 적은 순서대로 바퀴에 놓인다
enum Kind { INN, TRAINING, SCOUT, FORGE, BUILDER }

## 이벤트의 번호는 여기서부터 온 차례대로 붙는다. 바퀴에서는 훈련 다음에 놓인다
const EVENT: int = 100

## 할 일이 아니라 하루를 보내는 자리. 늘 맨 끝에 있다
const END: int = -1
## 사람이 바퀴를 직접 돌려 고른 것이 없음
const NOT_PICKED: int = -2

## 지금 할 수 있는 일
var _ready_now: Array[int] = []
var _passed: Array[int] = []
## 오늘 한 번이라도 뜬 일. 끝내도 바퀴에는 묶인 채 남는다
var _today: Array[int] = []
var _picked: int = NOT_PICKED
## 마지막으로 지나갔거나 끝낸 일. 다음 일은 이 뒤에서부터 찾는다
var _last: int = END
var _is_new_day: bool = true


## 할 수 있는 일이 바뀔 때마다 부른다. 이미 한 일은 지나간 목록에서도 사라진다.
func update(ready_now: Array[int]) -> void:
	_ready_now = ready_now.duplicate()
	_passed = _passed.filter(func(kind: int) -> bool: return kind in ready_now)
	if _is_new_day:
		_today.clear()
		_is_new_day = false
	for kind: int in ready_now:
		if kind not in _today:
			_today.append(kind)
	_today.sort_custom(func(a: int, b: int) -> bool: return _rank(a) < _rank(b))
	if _picked >= 0 and _picked not in ready_now:
		_last = _picked
		_picked = NOT_PICKED


## 오늘 바퀴에 놓인 일. 순서는 하루 내내 바뀌지 않는다
func today() -> Array[int]:
	return _today


## 오늘 떴다가 더 할 것이 없어진 일인지
func is_done(kind: int) -> bool:
	return kind in _today and kind not in _ready_now


## 아직 할 수 있는 일의 수. 지나간 것도 센다
func left() -> int:
	return _ready_now.size()


## 바퀴의 가운데에 올 일. 더 없으면 END
func current() -> int:
	if _picked != NOT_PICKED:
		return _picked
	var waiting: Array[int] = _today.filter(func(kind: int) -> bool: return kind in _ready_now and kind not in _passed)
	for kind: int in waiting:
		if _last == END or _rank(kind) > _rank(_last):
			return kind
	return END if waiting.is_empty() else waiting[0]


## 바퀴에 놓이는 차례. 이벤트는 그날이 지나면 사라지므로 앞쪽에 둔다
static func _rank(kind: int) -> int:
	if kind >= EVENT or kind <= Kind.TRAINING:
		return kind
	return kind + EVENT * EVENT


## 바퀴를 직접 돌려 가운데에 둔다. END도 고를 수 있다
func pick(kind: int) -> void:
	_picked = kind


## 한 번 누른 일은 하지 않아도 지나간 것으로 친다.
func pass_by(kind: int) -> void:
	_picked = NOT_PICKED
	_last = kind
	if kind in _ready_now and kind not in _passed:
		_passed.append(kind)


## 지나갔지만 아직 할 수 있는 일
func left_behind() -> Array[int]:
	return _passed


func new_day() -> void:
	_passed.clear()
	_picked = NOT_PICKED
	_last = END
	_is_new_day = true
