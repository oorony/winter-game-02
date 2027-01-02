extends SceneTree
## 화면 없이 여러 배치를 돌려, 적마다 몇 웨이브까지 막는지 표로 보여준다. 검사가 아니라 숫자를 맞출 때 쓰는 도구다.
## 사용: godot --headless --path . --script tests/balance.gd -- [적 id] [판 수] [style=배치 번호] [first=첫 판 번호] [숫자 바꾸기: 이름=값 ...]
## 적 id를 빼거나 all이면 모든 적, random이면 실제 게임처럼 웨이브마다 무작위. 적마다 따로 켜면 한꺼번에 돌릴 수 있다.
## 판 번호가 같으면 결과도 같다. first로 판을 나눠 켜면 많은 판도 빨리 돌릴 수 있다.

const RULES: RunRules = preload("res://data/run_rules.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const TRAINING: TrainingRules = preload("res://data/training.tres")
const INN: InnRules = preload("res://data/inn.tres")
const REWARDS: RewardRules = preload("res://data/rewards.tres")
const BATTLE: BattleConfig = preload("res://data/battle.tres")
## 이만큼 막으면 그만 센다
const MAX_WAVES: int = 12
const MIDDLE: Array[int] = [5, 4, 6, 3, 7, 2, 8, 1, 9, 0, 10]
const SPREAD: Array[int] = [5, 2, 8, 0, 10, 4, 6, 3, 7, 1, 9]
## 마을에 남겨 두는 농부. 이보다 많으면 병사로 뽑는다
const FARMERS: int = 20
## 성벽이 다치면 건설소에 앉히는 사람
const BUILDERS: int = 2
## 훈련소의 칸 가운데 농부에게 먼저 쓰는 수. 나머지에는 등급이 높은 정예부터 넣는다. farmer_places=1처럼 바꿔 볼 수 있다
static var farmer_places: int = 2
## 정예를 데려온 뒤에도 남겨 두는 금화
const SPARE_GOLD: int = 2
const GATE: int = 11
const KEEP: int = 12
## 정한 구역이 다 차면 넘치는 유닛이 가는 곳
const REST: Array[int] = [GATE, KEEP, 5, 4, 6, 3, 7, 2, 8, 1, 9, 0, 10]
## 배치 이름 -> [근접을 놓을 구역, 원거리를 놓을 구역, 나눠 놓을지]. 앞에서부터 채우고, 셋째 값이 true면 원거리를 한 명씩 돌아가며 놓는다.
## 첫째 배치는 게임의 "자동 채우기"와 같다
const STYLES: Dictionary[String, Array] = {
	"근접 성문 앞, 원거리 가운데": [[GATE], MIDDLE, false],
	"근접 성문 앞, 원거리 고르게": [[GATE], SPREAD, true],
	"근접 본성 앞, 원거리 가운데": [[KEEP, GATE], MIDDLE, false],
	"근접 본성 앞, 원거리 고르게": [[KEEP, GATE], SPREAD, true],
	"모두 본성 앞": [[KEEP, GATE], [KEEP, GATE], false],
	"모두 성문 앞": [[GATE], [GATE], false],
	"모두 성벽 위": [MIDDLE, SPREAD, true],
	"적에 맞춰 바꿈": [],
}
## "적에 맞춰 바꿈"이 쓰는 배치. 적마다 결과가 가장 좋았던 것을 적는다
const ANSWERS: Dictionary[StringName, String] = {
	&"giant": "근접 성문 앞, 원거리 가운데", &"rat": "모두 성문 앞", &"wolf": "근접 본성 앞, 원거리 가운데",
	&"golem": "모두 본성 앞", &"skeleton": "근접 본성 앞, 원거리 가운데", &"slime": "근접 본성 앞, 원거리 가운데",
}


func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var wanted: String = args[0] if args.size() > 0 else "all"
	var runs: int = int(args[1]) if args.size() > 1 else 2
	var only: int = -1
	var first: int = 0
	for change: String in args.slice(2):
		if change.begins_with("style="):
			only = int(change.get_slice("=", 1))
			continue
		if change.begins_with("first="):
			first = int(change.get_slice("=", 1))
			continue
		if change.begins_with("farmer_places="):
			farmer_places = int(change.get_slice("=", 1))
			continue
		_change(change.get_slice("=", 0), float(change.get_slice("=", 1)))
	var pools: Array[Array] = []
	if wanted == "random":
		pools.append(RULES.enemies)
	for kind: WaveEntry in RULES.enemies:
		if wanted == "all" or wanted == kind.enemy.id:
			pools.append([kind])
	for pool: Array in pools:
		for title: String in STYLES:
			if only >= 0 and title != STYLES.keys()[only]:
				continue
			var cleared: Array[int] = []
			var seconds: Array[float] = []
			var armies: Array[String] = []
			for run: int in range(first, first + runs):
				cleared.append(_play(pool, STYLES[title], run, seconds, armies))
			print("| %s | %s | %s | %d~%d초 | 웨이브마다 병력 %s |" % ["무작위" if pool.size() > 1 else pool[0].enemy.display_name, title,
				", ".join(cleared.map(func(count: int) -> String: return "%d%s" % [count, " 이상" if count == MAX_WAVES else ""])), seconds.min(), seconds.max(), " / ".join(armies)])
	quit()


## 한 판을 끝까지 하고 막아 낸 웨이브 수를 돌려준다.
func _play(pool: Array, style: Array, run: int, seconds: Array[float], armies: Array[String]) -> int:
	var rules: RunRules = RULES.duplicate()
	# duplicate()는 배열을 함께 쓰므로, 원본이 바뀌지 않게 새 배열을 넣는다
	var kinds: Array[WaveEntry] = []
	kinds.assign(pool)
	rules.enemies = kinds
	var state: RunState = RunState.new(rules, BATTLE.keep_max_hp, run, VILLAGE, MoraleRules.new(), GROWTH, TRAINING, INN)
	var army: Array[UnitData] = state.start_units()
	_prepare(state, army)
	var counts: PackedStringArray = []
	while state.cleared() < MAX_WAVES:
		counts.append(str(army.size()))
		var wave: WaveData = state.make_wave()
		var now: Array = style
		if now.is_empty():
			now = STYLES[ANSWERS[wave.entries[0].enemy.id]]
		var zones: Array[Zone] = _place(army, now)
		var sim: BattleSim = BattleSim.new()
		sim.setup(zones, wave, run * 100 + state.wave_number, state.builders.keeper.wall)
		sim.keep_hp = state.keep_hp
		state.roster.start_battle(sim)
		var placed: Array[BattleUnit] = sim.units.duplicate()
		var time: float = 0.0
		while sim.result == Combat.Result.RUNNING:
			sim.step()
			time += BattleSim.TICK
		seconds.append(time)
		if sim.result == Combat.Result.LOSE:
			break
		state.training.finish_battle(state.roster.finish_battle(sim))
		var dead: Array[UnitData] = []
		for unit: BattleUnit in placed:
			if unit.hp <= 0.0:
				dead.append(unit.data)
				army.erase(unit.data)
		state.take_reward(WaveReward.of(REWARDS, wave, state.wave_number, sim.dropped_items, run * 100 + state.wave_number, state.morale), dead, placed.size())
		state.builders.keeper.after_battle(sim.wall)
		if sim.was_breached or sim.was_keep_hit:
			state.village.trample_fields(sim.was_keep_hit)
		state.clear_wave(sim.keep_hp)
		_prepare(state, army)
	armies.append(" ".join(counts))
	return state.cleared()


## 웨이브까지 날마다 남는 식량을 팔아 성벽을 고치고, 훈련소의 빈칸에 농부와 유닛을 넣는다. 새 병사는 army에 넣는다.
func _prepare(state: RunState, army: Array[UnitData]) -> void:
	_hire(state, army)
	var ground: TrainingGround = state.training
	state.day = 1
	ground.is_resting = true
	for day: int in state.rules.prep_days:
		var crew: Crew = state.builders.crew
		var need: int = state.village.meals(army.size() + crew.eaters() + ground.farmers()) * 2
		state.village.sell_food(maxi(state.village.food - need, 0) / state.village.rules.food_per_gold)
		_repair(state)
		_use_hospital(state)
		_build(state, Buildings.Kind.LAB)
		_fill_training(state, army)
		state.end_day(army.size() + ground.farmers() + crew.eaters())
		while not state.letters.is_empty():
			# 눈에 띄는 이주민은 모른 척한다
			state.choose(maxi(state.letters[0].default_choice, 0))
		army.append_array(state.joined)
		# 지금 가장 적은 병종으로 만든다
		for place: int in ground.ready_places():
			var fewest: Array[UnitData] = ground.rules.kinds.duplicate()
			fewest.sort_custom(func(a: UnitData, b: UnitData) -> bool: return _count(army, a) < _count(army, b))
			army.append(ground.graduate(place, fewest[0]))


static func _count(army: Array[UnitData], kind: UnitData) -> int:
	return army.filter(func(unit: UnitData) -> bool: return unit.id == kind.id).size()


## 정한 칸까지 농부를 넣고, 남은 칸에 등급과 레벨이 높은 유닛부터 넣는다. 연구소가 있으면 마법사는 거기서 자란다.
func _fill_training(state: RunState, army: Array[UnitData]) -> void:
	var ground: TrainingGround = state.training
	while ground.farmers() < farmer_places and state.village.farmers() > FARMERS and ground.add_farmer():
		pass
	var free: Array[UnitData] = army.filter(func(unit: UnitData) -> bool: return state.where_is(unit).is_empty() and not (unit.is_mage() and state.buildings.is_built(Buildings.Kind.LAB)))
	free.sort_custom(func(a: UnitData, b: UnitData) -> bool:
		return a.grade > b.grade if a.grade != b.grade else state.roster.soldier_of(a).level > state.roster.soldier_of(b).level)
	for unit: UnitData in free:
		if not ground.train(unit):
			break


## 쉬는 사람과 재료, 금화가 되는 만큼 성벽을 고친다. 장비를 만들지 않으므로 재료부터 쓴다. 많이 부서진 곳부터 고친다.
func _repair(state: RunState) -> void:
	var keeper: WallKeeper = state.builders.keeper
	var cells: Array[int] = keeper.damaged_cells()
	if cells.is_empty():
		return
	while state.builders.total() < BUILDERS and state.builders.crew.add_farmer(Crafter.Skill.BUILD) != null:
		pass
	cells.sort_custom(func(a: int, b: int) -> bool: return keeper.wall.hp_ratio(a) < keeper.wall.hp_ratio(b))
	for cell: int in cells:
		var job: DayJob = state.builders.repair(cell, state.builders.can_repair_with_goods(cell))
		if job != null:
			state.jobs.append(job)


## 지을 수 있으면 금화를 조금 남기고 짓는다.
func _build(state: RunState, kind: Buildings.Kind) -> void:
	var plan: BuildPlan = state.builders.plan_of(kind)
	if state.builders.can_build(plan) and state.village.gold >= plan.gold + SPARE_GOLD:
		state.jobs.append(state.builders.build(plan))


## 의사를 데려와 병원이 열렸으면 짓고, 많이 다친 유닛부터 침대에 눕힌다.
func _use_hospital(state: RunState) -> void:
	_build(state, Buildings.Kind.HOSPITAL)
	if not state.buildings.is_built(Buildings.Kind.HOSPITAL):
		return
	var hurt: Array[Soldier] = state.roster.all().filter(func(soldier: Soldier) -> bool: return state.where_is(soldier.unit).is_empty())
	hurt.sort_custom(func(a: Soldier, b: Soldier) -> bool: return a.health() < b.health())
	for soldier: Soldier in hurt:
		state.hospital.admit(soldier.unit)


## 여관에서 등급이 높은 손님부터 데려온다. 병사를 뽑을 금화는 남긴다.
func _hire(state: RunState, army: Array[UnitData]) -> void:
	var guests: Array[UnitData] = state.inn.guests.duplicate()
	guests.sort_custom(func(a: UnitData, b: UnitData) -> bool: return a.grade > b.grade)
	for guest: UnitData in guests:
		if state.inn.is_free or state.village.gold >= state.inn.price_of(guest) + SPARE_GOLD:
			army.append(state.hire_guest(guest))


func _place(army: Array[UnitData], style: Array) -> Array[Zone]:
	var board: Placement = (load("res://scenes/placement/placement.tscn") as PackedScene).instantiate()
	var zones: Array[Zone] = board._make_zones()
	board.free()
	# 자동 채우기처럼 자리가 큰 정예부터, 그다음은 사거리가 짧은 순서로 놓는다
	var order: Array[UnitData] = army.duplicate()
	order.sort_custom(func(a: UnitData, b: UnitData) -> bool:
		return a.slot_cost > b.slot_cost if a.slot_cost != b.slot_cost else a.longest_reach() < b.longest_reach())
	var turn: int = 0
	for unit: UnitData in order:
		var melee: bool = unit.longest_reach() < PlacementBoard.MELEE_REACH
		var spots: Array = style[0 if melee else 1]
		var first: int = 0
		if style[2] and not melee:
			first = turn
			turn += 1
		var tries: Array = range(spots.size()).map(func(i: int) -> int: return spots[(first + i) % spots.size()]) + REST
		for index: int in tries:
			if zones[index].add(unit):
				break
	return zones


## 파일을 고치지 않고 숫자만 바꿔 본다. 예: count_growth=0.4, golem.count=5, golem.max_hp=400, golem.radius=60 (기술), slasher.ad=40
func _change(path: String, value: float) -> void:
	var id: String = path.get_slice(".", 0)
	var property: String = path.get_slice(".", path.count("."))
	if not "." in path:
		(BATTLE if property in BATTLE else RULES).set(property, value)
		return
	for kind: WaveEntry in RULES.enemies:
		if kind.enemy.id == id:
			_put(kind if property in kind else kind.enemy, property, value)
	for unit: UnitData in INN.elites + RULES.melee + RULES.ranged:
		if unit.id == id:
			_put(unit, property, value)


## 유닛에 없는 이름은 능력치에서, 능력치에도 없으면 첫째 기술에서 찾는다.
func _put(target: Resource, property: String, value: float) -> void:
	if not property in target:
		var unit: UnitData = target as UnitData
		target = unit.stats if property in unit.stats else unit.skills[0]
	if not property in target:
		push_error("모르는 이름: " + property)
	target.set(property, value)
