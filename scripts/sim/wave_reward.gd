class_name WaveReward
extends RefCounted
## 웨이브 하나를 막고 받는 것. 결과 화면은 이것을 읽어 보여준다.

var gold: int = 0
var people: int = 0
var bone: int = 0
var iron: int = 0
var slime: int = 0
## 새로 얻은 아이템과, 쓰러진 유닛이 끼고 있다가 돌아온 아이템
var items: Array[ItemData] = []


## 막아 낸 웨이브의 보상을 정한다. dropped는 BattleSim.dropped_items. 같은 random_seed면 결과가 항상 같다.
## 두 유형이 섞인 웨이브는 두 유형의 보상을 평균 내고, 반은 올린다.
## morale을 넘기면 마을의 사기에 따라 이주민이 늘거나 준다.
static func of(rules: RewardRules, wave: WaveData, wave_number: int, dropped: Array[ItemData], random_seed: int, morale: Morale = null) -> WaveReward:
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = random_seed
	var data: RewardData = _mean_of(rules, wave.kinds())
	var grown: float = 1.0 + rules.people_growth * (wave_number - 1)
	var reward: WaveReward = WaveReward.new()
	@warning_ignore("integer_division")
	reward.gold = data.gold + (wave_number - 1) / rules.waves_per_gold
	reward.people = roundi(data.people * grown * (morale.people_rate() if morale != null else 1.0))
	reward.bone = data.bone
	reward.iron = data.iron
	reward.slime = data.slime
	reward.items = dropped.duplicate()
	if rng.randf() < data.item_chance and not rules.items.is_empty():
		reward.items.append(rules.items[rng.randi_range(0, rules.items.size() - 1)])
	return reward


static func _mean_of(rules: RewardRules, kinds: Array[UnitData]) -> RewardData:
	var mean: RewardData = RewardData.new()
	var gold: float = 0.0
	var people: float = 0.0
	var bone: float = 0.0
	var iron: float = 0.0
	var slime: float = 0.0
	for kind: UnitData in kinds:
		var data: RewardData = rules.by_enemy[kind.id]
		gold += data.gold
		people += data.people
		bone += data.bone
		iron += data.iron
		slime += data.slime
		mean.item_chance += data.item_chance / kinds.size()
	mean.gold = roundi(gold / kinds.size())
	mean.people = roundi(people / kinds.size())
	mean.bone = roundi(bone / kinds.size())
	mean.iron = roundi(iron / kinds.size())
	mean.slime = roundi(slime / kinds.size())
	return mean


## 금화와 이주민, 적의 재료를 마을에 더한다. 아이템은 보관함이 생기면 부른 쪽이 넣는다.
func give_to(village: Village) -> void:
	village.gold += gold
	village.people += people
	village.bone += bone
	village.iron += iron
	village.slime += slime
	village.changed.emit()
