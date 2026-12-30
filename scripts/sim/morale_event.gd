class_name MoraleEvent
extends RefCounted
## 사기 때문에 이번 전투에 생긴 일. 규칙은 docs/events.md 2번, 뽑는 일은 Morale.roll_event()

## 드높은 사기, 겁먹은 병사들, 탈영병
enum Kind { HIGH, SCARED, DESERTERS }

var kind: Kind
## 떠난 병사. 탈영병일 때만 있다
var deserters: Array[UnitData] = []
## 이 전투 동안 바뀌는 능력치. StatBlock의 이름이거나, 공격 속도면 cooldown. 탈영병이면 비어 있다
var stat: StringName = &""
## 비율로 바뀌는 양(0.1 = 10%)과 더하는 양. 둘 중 하나만 쓰고, 내려가면 음수다
var rate: float = 0.0
var add: float = 0.0


func _init(new_kind: Kind) -> void:
	kind = new_kind


func changed(value: float) -> float:
	# 공격 속도가 오르면 다시 치기까지의 시간이 줄어든다
	return value / (1.0 + rate) if stat == &"cooldown" else value * (1.0 + rate) + add
