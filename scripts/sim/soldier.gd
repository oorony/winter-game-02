class_name Soldier
extends RefCounted
## 병사나 정예 한 명: 레벨, 경험치, 잠재력, 지금 체력, 자란 능력치.

## 이 병사만의 유닛. 배치와 전투에 이것을 넣는다. 자라거나 아이템을 껴도 다른 것으로 바뀌지 않는다
var unit: UnitData
var level: int = 1
## 이번 레벨에서 모은 경험치
var experience: float = 0.0
var potential: int
## 지금 체력. 다친 채로 다음 웨이브로 이어진다
var hp: float
## 어제 하루를 끝내기 전의 체력. 하루 보고에서 얼마나 변했는지 보일 때 쓴다
var last_hp: float
var rules: GrowthRules
## 이번 전투 동안 능력치 하나를 바꾸는 일. 없으면 null
var spirit: MoraleEvent = null:
	set(event):
		spirit = event
		_rebuild()
## 병종의 원래 데이터. 여럿이 함께 쓰므로 바꾸지 않는다
var _kind: UnitData
## 자란 양. StatBlock과 SkillData의 이름 -> 더한 값
var _grown: Dictionary[StringName, float] = {}


func _init(kind: UnitData, new_potential: int, new_rules: GrowthRules) -> void:
	_kind = kind
	potential = new_potential
	rules = new_rules
	unit = kind.duplicate()
	_rebuild()
	hp = unit.stats.max_hp
	last_hp = hp


## 경험치를 얻는다. 차면 레벨이 오르고, 한 번에 여러 번 오를 수도 있다. 오른 레벨 수를 돌려준다.
## is_physical: 몸을 쓰는 훈련인지. 이때 레벨이 오르면 마법사도 AP 대신 AD가 오른다
func gain(amount: float, rng: RandomNumberGenerator, is_physical: bool = false) -> int:
	var before: int = level
	experience += amount
	while experience >= rules.exp_for(level):
		experience -= rules.exp_for(level)
		_grow(rng, is_physical)
		level += 1
	return level - before


## 지금 체력이 최대 체력의 몇 퍼센트인지. 100이면 다치지 않았다
func health() -> int:
	return ceili(snappedf(hp / unit.stats.max_hp * 100.0, 0.01))


## 하루가 지나 조금 회복한다. rate: 최대 체력에 대한 비율
func heal(rate: float = rules.daily_heal) -> void:
	hp = minf(hp + unit.stats.max_hp * rate, unit.stats.max_hp)


## 전투 밖에서 다친다. 죽지는 않고 체력이 1은 남는다. 실제로 줄어든 체력을 돌려준다.
func hurt(amount: float) -> float:
	var before: float = hp
	hp = clampf(hp - amount, minf(hp, 1.0), hp)
	return before - hp


## 지금까지 레벨이 오르며 자란 양. 이름 -> 더한 값
func growth() -> Dictionary[StringName, float]:
	return _grown.duplicate()


## 아이템을 낀다. UnitData.with_item()은 다른 유닛을 돌려주므로 병사에게는 이것을 쓴다. 정예가 아니거나 자리가 없으면 false.
func equip(item: ItemData) -> bool:
	if not unit.can_equip():
		return false
	unit.items.append(item)
	_rebuild()
	return true


func unequip(item: ItemData) -> bool:
	if item not in unit.items:
		return false
	unit.items.erase(item)
	_rebuild()
	return true


func _grow(rng: RandomNumberGenerator, is_physical: bool) -> void:
	var power: StringName = &"ap" if not is_physical and _kind.stats.ap > _kind.stats.ad else &"ad"
	_add(&"max_hp", rules.roll_points(potential, level, rng) * rules.hp_per_point * _kind.stats.max_hp)
	# 몸을 쓰는 훈련을 한 마법사는 원래 AD가 0이므로, AP를 기준으로 AD가 오른다
	_add(power, rules.roll_points(potential, level, rng) * rules.power_per_point * maxf(_kind.stats.ad, _kind.stats.ap))
	var small: Dictionary[StringName, float] = rules.small_stats.merged(rules.small_skills)
	if not small.is_empty():
		var stat: StringName = small.keys()[rng.randi_range(0, small.size() - 1)]
		_add(stat, small[stat])
	_rebuild()


func _add(stat: StringName, amount: float) -> void:
	_grown[stat] = _grown.get(stat, 0.0) + amount


## 원래 데이터 + 자란 양 + 아이템 + 이번 전투의 사기로 능력치를 다시 만든다. 지금 체력의 비율은 그대로라, 아이템을 뺐다 껴도 회복되지 않는다.
func _rebuild() -> void:
	var hp_rate: float = hp / unit.stats.max_hp
	unit.stats = _kind.stats.duplicate()
	for stat: StringName in _grown:
		if stat in unit.stats:
			_raise(unit.stats, stat, _grown[stat])
	for item: ItemData in unit.items:
		for stat: StringName in item.bonus:
			_raise(unit.stats, stat, item.bonus[stat])
	if spirit != null and spirit.stat in unit.stats:
		unit.stats.set(spirit.stat, spirit.changed(unit.stats.get(spirit.stat)))
	unit.weight = _kind.weight_with(unit.items)
	unit.skills = _grown_skills()
	hp = unit.stats.max_hp * hp_rate


func _grown_skills() -> Array[SkillData]:
	var skills: Array[SkillData] = []
	for origin: SkillData in _kind.skills:
		var skill: SkillData = origin.duplicate()
		for stat: StringName in _grown:
			# 원래 출혈이나 기절 확률이 없는 기술에는 새로 생기지 않는다
			if stat in skill and skill.get(stat) != 0.0:
				_raise(skill, stat, _grown[stat])
		if skill.damage_kind == Combat.DamageKind.PHYSICAL:
			for item: ItemData in unit.items:
				skill.bleed += item.bleed
		if spirit != null and spirit.stat == &"cooldown":
			skill.cooldown = spirit.changed(skill.cooldown)
		# 많이 빨라져도 0초가 되지는 않게 한다
		skill.cooldown = maxf(skill.cooldown, BattleSim.TICK)
		skills.append(skill)
	return skills


func _raise(target: Resource, stat: StringName, amount: float) -> void:
	target.set(stat, target.get(stat) + amount)
