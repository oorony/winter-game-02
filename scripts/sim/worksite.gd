class_name Worksite
extends RefCounted
## 벌목장이나 광산 하나. 언제 지을 수 있게 되는지와 하루에 버는 것을 계산한다. 화면은 없다.

## 하루 동안 번 것
class Haul:
	var gold: int = 0
	var goods: Dictionary[WorksiteRules.Goods, int] = {}

	func count(kind: WorksiteRules.Goods) -> int:
		return goods.get(kind, 0)

	func is_empty() -> bool:
		return gold == 0 and goods.is_empty()

var rules: WorksiteRules
## 지을 수 있게 됐는지. 한 번 열리면 그 정예가 없어져도 닫히지 않는다
var is_open: bool = false
## 다음 금화까지 쌓인 일. 사람을 모두 빼도 남는다
var _work: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_rules: WorksiteRules, random_seed: int) -> void:
	rules = new_rules
	_rng.seed = random_seed


## 날마다 부른다. 이번에 새로 열렸을 때만 true라서 알림에 쓴다.
func open_with(roster: Roster) -> bool:
	if is_open or not roster.has_trade(rules.trade):
		return false
	is_open = true
	return true


## 이 사람 수로 다음 금화까지 남은 날. 사람이 없으면 -1
func days_to_gold(workers: int) -> int:
	return ceili(float(rules.work_per_gold - _work) / workers) if workers > 0 else -1


## 하루를 끝낸다. 다 지은 뒤에만, 그날 일한 사람 수를 넣어 부른다. 맞는 정예는 농부 여러 명 몫으로 센다 (WorksiteRules.expert_power).
func end_day(workers: int) -> Haul:
	var haul: Haul = Haul.new()
	_work += workers
	@warning_ignore("integer_division")
	haul.gold = _work / rules.work_per_gold
	_work %= rules.work_per_gold
	if _rng.randf() < rules.find_chance * workers:
		for i: int in _rng.randi_range(rules.find_min, rules.find_max):
			var kind: WorksiteRules.Goods = rules.goods[_rng.randi_range(0, rules.goods.size() - 1)]
			haul.goods[kind] = haul.count(kind) + 1
	return haul
