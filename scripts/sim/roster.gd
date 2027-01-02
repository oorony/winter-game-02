class_name Roster
extends RefCounted
## 살아 있는 모든 병사와 정예. 전투에 지금 체력을 넘기고, 끝나면 체력과 경험치를 돌려받는다.

var rules: GrowthRules
var _soldiers: Dictionary[UnitData, Soldier] = {}
## 이번 판에 죽은 유닛. 묘지에 레벨을 적을 때 쓴다
var dead: Dictionary[UnitData, Soldier] = {}
## 이번 전투에 나간 유닛
var _fighting: Array[UnitData] = []
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_rules: GrowthRules, random_seed: int) -> void:
	rules = new_rules
	_rng.seed = random_seed


## 새 병사. 잠재력은 무작위로 정한다. 돌려준 병사의 unit을 대기 목록에 넣는다.
func recruit(kind: UnitData) -> Soldier:
	return add(kind, rules.roll_potential(_rng))


## 잠재력이 정해져 있는 정예
func add(kind: UnitData, potential: int) -> Soldier:
	var soldier: Soldier = Soldier.new(kind, potential, rules)
	_soldiers[soldier.unit] = soldier
	return soldier


func soldier_of(unit: UnitData) -> Soldier:
	return _soldiers.get(unit)


func all() -> Array[Soldier]:
	return _soldiers.values()


## 이 직업의 정예가 살아 있는지. 정찰을 나가 있어도 센다
func has_trade(trade: UnitData.Trade) -> bool:
	return all().any(func(soldier: Soldier) -> bool: return soldier.unit.trade == trade)


## 투석기를 만드는 법을 아는 목수나 석공이 있는지
func has_builder() -> bool:
	return has_trade(UnitData.Trade.CARPENTER) or has_trade(UnitData.Trade.MASON)


## 마법사가 한 명이라도 있는지
func has_mage() -> bool:
	return all().any(func(soldier: Soldier) -> bool: return soldier.unit.is_mage())


## 정찰처럼 전투 밖에서 죽었을 때. 전투에서 쓰러진 병사는 finish_battle()이 뺀다.
func remove(unit: UnitData) -> void:
	if unit in _soldiers:
		dead[unit] = _soldiers[unit]
		_soldiers.erase(unit)


## 탈영처럼 살아서 떠났을 때. 죽은 유닛으로 남지 않는다.
func dismiss(unit: UnitData) -> void:
	_soldiers.erase(unit)


## 사기 때문에 생긴 일을 모두에게 적용한다. 전투를 만들기 전에 부르고, 전투가 끝나면 finish_battle()이 되돌린다.
func set_spirit(event: MoraleEvent) -> void:
	for soldier: Soldier in all():
		soldier.spirit = event


func gain(unit: UnitData, amount: float, is_physical: bool = false) -> int:
	return _soldiers[unit].gain(amount, _rng, is_physical)


## sim.setup() 바로 뒤에 부른다. 다친 병사는 다친 채로 싸움을 시작한다.
func start_battle(sim: BattleSim) -> void:
	_fighting.clear()
	for fighter: BattleUnit in sim.units:
		var soldier: Soldier = soldier_of(fighter.data)
		if soldier != null:
			fighter.start_with(soldier.hp)
			_fighting.append(fighter.data)


## 웨이브를 막은 뒤 한 번 부른다. 쓰러진 병사는 빠지고, 살아남은 병사는 체력이 이어지고 경험치를 얻는다. 사기로 바뀐 능력치도 돌아온다. 싸우고 살아남은 유닛을 돌려준다.
func finish_battle(sim: BattleSim) -> Array[UnitData]:
	var survivors: Array[UnitData] = []
	var alive: Dictionary[UnitData, BattleUnit] = {}
	for fighter: BattleUnit in sim.units:
		alive[fighter.data] = fighter
	for unit: UnitData in _fighting:
		if unit in alive:
			_soldiers[unit].hp = alive[unit].hp
			gain(unit, exp_of(alive[unit]))
			survivors.append(unit)
		else:
			remove(unit)
	_fighting.clear()
	set_spirit(null)
	return survivors


## 살아남은 유닛이 이번 전투에서 얻는 경험치
func exp_of(fighter: BattleUnit) -> float:
	var total: float = rules.battle_exp + rules.kill_exp * fighter.kills
	return total + (rules.close_call_exp if had_close_call(fighter) else 0.0)


## 생사의 고비를 넘겼는지. 다친 채로 나가 조금만 맞은 경우는 세지 않는다.
func had_close_call(fighter: BattleUnit) -> bool:
	var full: float = fighter.data.stats.max_hp
	return fighter.lowest_hp < full * rules.close_call_below and fighter.start_hp - fighter.lowest_hp >= full * rules.close_call_loss


## 하루가 지났다. 병사가 굶은 날은 회복하지 않는다. hospital을 넘기면 누워 있는 유닛은 더 빨리 낫는다.
func end_day(is_fed: bool = true, hospital: Hospital = null) -> void:
	for soldier: Soldier in all():
		if is_fed:
			soldier.heal(rules.daily_heal if hospital == null else hospital.heal_rate(soldier.unit))
