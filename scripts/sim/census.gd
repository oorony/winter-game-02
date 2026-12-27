class_name Census
extends RefCounted
## 마을에 사는 사람을 모두 세어 세금과 인구 증가를 계산한다. 상태를 바꾸지 않고 숫자만 돌려준다.
## others는 Village.people에 들지 않는 사람: 병사, 정예, 기술자. 정찰을 나간 유닛도 센다.


## 웨이브를 막으면 들어올 세금. 집무실에 미리 보여줄 때도 쓴다. 모자란 나머지는 버린다
static func tax(rules: CensusRules, people: int, others: int) -> int:
	@warning_ignore("integer_division")
	return (people + others) / rules.people_per_gold


## 오늘 늘거나 줄 인구. 늘 때는 모두 더한 수로 늘고, 굶어서 줄 때는 일반 인구만 준다.
## hunger는 못 먹은 비율. hunger_limit이면 0, 그보다 크면 줄어든다
static func growth(rules: VillageRules, people: int, others: int, hunger: float) -> float:
	var rate: float = rules.growth_rate * (1.0 - hunger / rules.hunger_limit)
	if rate > 0.0:
		return (people + others) * rate
	return people * maxf(rate, -rules.max_loss_rate)
