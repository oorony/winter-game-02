class_name Census
extends RefCounted
## 마을에 사는 사람을 모두 세어 세금과 인구 증가를 계산한다. 화면은 없다. 규칙은 docs/gold.md
## total은 일반 인구에 병사, 정예, 기술자를 모두 더한 수. 정찰을 나간 유닛도 센다.

var rules: CensusRules
## 아직 금화 1이 되지 못하고 쌓인 몫. 45명이 하루를 보내면 45가 쌓인다
var _saved: int = 0


func _init(new_rules: CensusRules) -> void:
	rules = new_rules


## 오늘을 끝내면 들어올 세금. 아무것도 바꾸지 않는다
func tax_today(total: int) -> int:
	@warning_ignore("integer_division")
	return (_saved + total) / rules.people_per_gold


## 이 인구로 다음 세금까지 남은 날. 오늘을 끝내면 들어오면 1, 사람이 없으면 -1
func days_to_tax(total: int) -> int:
	return ceili(float(rules.people_per_gold - _saved) / total) if total > 0 else -1


## 하루를 끝낸다. 돌려준 금화를 마을에 더한다. 나머지는 다음 날로 쌓인다
func end_day(total: int) -> int:
	var tax: int = tax_today(total)
	_saved = (_saved + total) % rules.people_per_gold
	return tax


## 오늘 늘거나 줄 인구. 늘 때는 모두 더한 수로 늘고, 굶어서 줄 때는 일반 인구(people)만 준다.
## others는 people에 들지 않는 병사, 정예, 기술자. hunger는 못 먹은 비율. hunger_limit이면 0, 그보다 크면 줄어든다
static func growth(village_rules: VillageRules, people: int, others: int, hunger: float) -> float:
	var rate: float = village_rules.growth_rate * (1.0 - hunger / village_rules.hunger_limit)
	if rate > 0.0:
		return (people + others) * rate
	return people * maxf(rate, -village_rules.max_loss_rate)
