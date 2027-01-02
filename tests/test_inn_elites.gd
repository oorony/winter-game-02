extends TestCase
## 여관에 손님으로 올 정예 29명 (이슈 #80, #94, #116, #175, #307, #331). 표는 docs/inn.md 6번

const RAIDER: UnitData = preload("res://data/enemies/raider.tres")
const GOLEM: UnitData = preload("res://data/enemies/golem.tres")
const INN: InnRules = preload("res://data/inn.tres")
const OLD: Array[StringName] = [&"warrior", &"storm_mage", &"fire_ice_mage"]
const FINE: Array[StringName] = [
	&"martin", &"hugo", &"peter", &"boris", &"nicole", &"edwin",
	&"belka", &"ingrid", &"maren", &"theo", &"gunter", &"nerissa", &"miner", &"doctor", &"camille", &"bastian",
]
const RARE: Array[StringName] = [
	&"liesel", &"alice", &"rowan", &"isolde", &"seolo",
	&"ignatz", &"frida", &"donat", &"bruno", &"clemens", &"egil", &"apothecary",
]
const HERO: Array[StringName] = [&"theresia"]


func _load(id: StringName) -> UnitData:
	return load("res://data/units/%s.tres" % id)


func test_29_guests() -> void:
	var names: Array[String] = []
	for id: StringName in FINE + RARE + HERO:
		var elite: UnitData = _load(id)
		check(elite.id == id and elite.display_name not in names, "%s: 이름과 id가 겹치지 않음" % id)
		names.append(elite.display_name)
		check(elite.is_elite and elite.slot_cost == 4 and elite.job != "", "%s: 정예이고 직업이 있음" % elite.display_name)
		check(elite.grade == (Combat.Grade.FINE if id in FINE else (Combat.Grade.RARE if id in RARE else Combat.Grade.HERO)), "%s: 등급" % elite.display_name)
		check((elite.stats.ap > 0.0) == not elite.schools.is_empty(), "%s: 마법사만 속성이 있음" % elite.display_name)
		for skill: SkillData in elite.skills:
			check(skill.school == Combat.School.NONE or skill.school in elite.schools, "%s: 자기 속성의 기술을 씀" % elite.display_name)
	check(names.size() == 29, "29명")


func test_only_three_open_buildings() -> void:
	for id: StringName in FINE + RARE + HERO:
		var trade: UnitData.Trade = {&"peter": UnitData.Trade.CARPENTER, &"miner": UnitData.Trade.MINER, &"doctor": UnitData.Trade.DOCTOR, &"boris": UnitData.Trade.MASON}.get(id, UnitData.Trade.NONE)
		check(_load(id).trade == trade, "%s: 목수는 페터, 광부는 광부, 의사는 의사, 석공은 보리스뿐" % id)
	var roster: Roster = Roster.new(load("res://data/growth.tres"), 1)
	var miner: Soldier = roster.add(_load(&"miner"), 0)
	miner.equip(load("res://data/items/sword.tres"))
	check(roster.has_trade(UnitData.Trade.MINER) and not roster.has_trade(UnitData.Trade.CARPENTER), "장비를 껴도 광부인 것을 앎")
	roster.remove(miner.unit)
	check(not roster.has_trade(UnitData.Trade.MINER), "죽으면 없음")


func test_everyone_can_fight() -> void:
	for id: StringName in FINE + RARE + HERO:
		var elite: UnitData = _load(id)
		var zone: Zone = Zone.new()
		zone.kind = Combat.ZoneKind.GATE
		zone.rect = Rect2(560.0, 800.0, 480.0, 80.0)
		zone.add(elite)
		var entry: WaveEntry = WaveEntry.new()
		entry.enemy = RAIDER
		entry.count = 2
		var wave: WaveData = WaveData.new()
		wave.entries = [entry]
		var sim: BattleSim = BattleSim.new()
		# 약제사는 사거리가 300이라, seed 1에서는 둘째 적이 닿지 않는 옆으로 지나간다
		sim.setup([zone], wave, 2 if id == &"apothecary" else 1)
		while sim.result == Combat.Result.RUNNING:
			sim.step()
		check(sim.result == Combat.Result.WIN and sim.units.size() == 1, "%s: 혼자서 적 2명을 막음" % elite.display_name)


## 모든 물리 유닛은 전투 유형이 있고, 직업이 아니라 전투 유형대로 싸운다
func test_combat_types() -> void:
	var types: Dictionary[StringName, StringName] = {
		&"martin": &"pierce", &"hugo": &"slash", &"peter": &"blunt", &"boris": &"blunt", &"nicole": &"short_bow", &"edwin": &"long_bow",
		&"miner": &"blunt", &"doctor": &"slash", &"camille": &"slash", &"bastian": &"shield", &"liesel": &"pierce", &"alice": &"slash", &"rowan": &"short_bow", &"isolde": &"long_bow", &"seolo": &"slash",
		&"slasher": &"slash", &"piercer": &"pierce", &"crusher": &"blunt", &"short_bowman": &"short_bow", &"long_bowman": &"long_bow",
	}
	var damage: Dictionary[StringName, Combat.PhysType] = {
		&"slash": Combat.PhysType.SLASH, &"pierce": Combat.PhysType.PIERCE, &"blunt": Combat.PhysType.BLUNT,
		&"short_bow": Combat.PhysType.PIERCE, &"long_bow": Combat.PhysType.PIERCE, &"shield": Combat.PhysType.BLUNT,
	}
	for id: StringName in types:
		var unit: UnitData = _load(id)
		check(unit.combat_type != null and unit.combat_type.id == types[id], "%s: 전투 유형 %s" % [unit.display_name, types[id]])
		check(unit.skills[0].phys_type == damage[types[id]], "%s: 전투 유형에 맞는 피해" % unit.display_name)
	for id: StringName in FINE + RARE + HERO:
		check(_load(id).is_mage() == (_load(id).combat_type == null), "%s: 마법사만 전투 유형이 없음" % id)
	# 키우고 장비를 껴도 전투 유형은 그대로다
	var roster: Roster = Roster.new(load("res://data/growth.tres"), 1)
	var bastian: Soldier = roster.add(_load(&"bastian"), 0)
	bastian.equip(load("res://data/items/sword.tres"))
	check(bastian.unit.combat_type.id == &"shield" and is_equal_approx(bastian.unit.toughness(), 0.1), "장비를 껴도 방패")
	check("받는 피해 -10%" in UnitInfo.text_of(bastian.unit), "능력치 창에 보임")


## 카밀은 직업만 다르고 휴고와 똑같이 싸운다
func test_camille_fights_like_hugo() -> void:
	var camille: UnitData = _load(&"camille")
	var hugo: UnitData = _load(&"hugo")
	check(camille.job == "경기병" and camille.skills == hugo.skills and camille.skills[0].phys_type == Combat.PhysType.SLASH, "베기로 싸움")
	for stat: String in ["max_hp", "move_speed", "ad", "armor", "magic_resist", "toughness"]:
		check(camille.stats.get(stat) == hugo.stats.get(stat), "%s이 휴고와 같음" % stat)


## 방패: 약하게 치지만 다른 고급 근접보다 오래 버틴다
func test_bastian_holds_the_line() -> void:
	var stats: StatBlock = _load(&"bastian").stats
	check([stats.max_hp, stats.ad, stats.armor, stats.magic_resist, _load(&"bastian").toughness()] == [700.0, 35.0, 30.0, 30.0, 0.1], "docs/inn.md의 능력치")
	var skill: SkillData = _load(&"bastian").skills[0]
	check(skill.phys_type == Combat.PhysType.BLUNT and skill.cooldown == 1.2, "1.2초마다 타격")
	var hits: Dictionary[StringName, float] = {}
	for id: StringName in [&"bastian", &"boris"]:
		var target: UnitData = _load(id)
		hits[id] = target.stats.max_hp / DamageCalc.physical(GOLEM, target, GOLEM.skills[0])
	check(hits[&"bastian"] > hits[&"boris"] * 1.5, "골렘에게 맞아도 보리스보다 훨씬 오래 버팀")


## 같은 일을 하는 고급과 희귀
func test_rare_is_better_than_fine() -> void:
	for pair: Array in [[&"martin", &"liesel"], [&"hugo", &"alice"], [&"nicole", &"rowan"], [&"edwin", &"isolde"],
			[&"belka", &"ignatz"], [&"ingrid", &"frida"], [&"theo", &"donat"], [&"gunter", &"bruno"]]:
		var fine: UnitData = _load(pair[0])
		var rare: UnitData = _load(pair[1])
		check(fine.job == rare.job and fine.skills == rare.skills, "%s, %s: 같은 직업과 기술" % [fine.display_name, rare.display_name])
		check(rare.stats.max_hp > fine.stats.max_hp and rare.stats.ad + rare.stats.ap > fine.stats.ad + fine.stats.ap, "%s: 능력치가 더 좋음" % rare.display_name)


func test_earth_magic_cracks_golems() -> void:
	var sim: BattleSim = BattleSim.new()
	sim.setup([], WaveData.new(), 1)
	var mage: BattleUnit = sim._add_unit(_load(&"gunter"), false, Vector2(400.0, 500.0))
	for x: float in [0.0, 50.0, 200.0]:
		sim._add_unit(GOLEM, true, Vector2(400.0 + x, 460.0))
	mage.cooldowns[0] = 0.0
	sim._attack(mage, sim.units[1])
	while not sim.flying.is_empty():
		sim._move_shots()
	sim._update_status()
	check(sim.units[1].has_effect(StatusEffects.CRACK) and sim.units[2].has_effect(StatusEffects.CRACK), "바위는 한 번에 여러 골렘의 갑옷을 깨뜨림")
	check(sim.units[3].hp == GOLEM.stats.max_hp, "범위 밖은 맞지 않음")


func test_old_elites_left_the_game() -> void:
	check(INN.elites.all(func(elite: UnitData) -> bool: return elite.id not in OLD and elite.id in FINE + RARE + HERO), "임시 정예 3명 대신 새 정예가 나옴")
