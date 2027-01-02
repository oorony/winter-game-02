class_name RunState
extends RefCounted
## 한 판의 진행: 지금 몇 웨이브인지, 왕의 건물 체력, 다음에 올 적과 아군. 화면은 없다.

## 정찰을 나간 유닛이 돌아왔다. 살아남은 유닛을 대기 목록에 넣는 일은 받는 쪽이 한다
signal scouts_returned(report: ScoutReport)

const PANTRY: PantryRules = preload("res://data/pantry.tres")
const CENSUS: CensusRules = preload("res://data/census.tres")
const MARKET: MarketRules = preload("res://data/market.tres")
const EVENTS: TownEventRules = preload("res://data/town_events.tres")
const STRANGERS: StrangerRules = preload("res://data/strangers.tres")
const SCOUT: ScoutRules = preload("res://data/scout.tres")
const HOSPITAL: HospitalRules = preload("res://data/hospital.tres")
const LAB: LabRules = preload("res://data/lab.tres")
const FOUND_BY: Dictionary[Buildings.Kind, String] = {
	Buildings.Kind.LUMBER: "목수가 나무를 벨 곳을 찾았습니다. 마을에서 벌목장을 지을 수 있습니다.",
	Buildings.Kind.MINE: "광부가 돌을 캘 곳을 찾았습니다. 마을에서 광산을 지을 수 있습니다.",
	Buildings.Kind.HOSPITAL: "의사가 다친 이들을 돌볼 곳을 찾았습니다. 마을에서 병원을 지을 수 있습니다.",
	Buildings.Kind.LAB: "마법사가 연구할 곳을 찾았습니다. 마을에서 연구소를 지을 수 있습니다.",
}

var rules: RunRules
var wave_number: int = 1
var keep_hp: float
## 준비 며칠째인지. 1부터 센다
var day: int = 1
## 이번에 올 적. 정찰로 미리 알 수 있도록 준비 첫날에 정한다
var wave: WaveData
## 하고 있는 일. 끝나지 않은 일은 웨이브가 지나도 이어진다
var jobs: Array[DayJob] = []
var village: Village
## 식량을 사고, 모자란 날 누구부터 먹일지 정한다
var pantry: Pantry
var census: Census
## 어제 저절로 들어온 것. 하루 보고에 한 줄씩 적는다
var income: PackedStringArray = []
var buildings: Buildings
## 성벽 수리와 건설. 웨이브 사이의 성벽도 여기에 있다
var builders: Builders
## 건물이 서 있는 자리. 새 판은 처음 자리에서 시작한다
var town: TownPlan
## 벌목장과 광산
var sites: Worksites
var forge: Forge
var events: TownEvents
## 아직 읽지 않은 이벤트 서류. 먼저 온 것이 앞에 있다
var letters: Array[Letter] = []
## 읽었거나 지나간 서류와 정찰 보고. 먼저 온 것이 앞에 있다
var past_letters: Array[Letter] = []
## 하루 뒤에 올 서류. 선택 때문에 사기가 떨어지는 일은 이 서류가 오는 날 일어난다
var _late_letters: Array[Letter] = []
## 와 있는 떠돌이 상인. 없으면 null. 하루를 끝내면 떠난다. 전투 바로 전날 밤에 오면 다음 웨이브 1일차까지 머문다
var peddler: Peddler = null
## 지난 웨이브를 한 명도 잃지 않고 막아서 축제를 물어볼 차례인지
var _is_unhurt: bool = false
var morale: Morale
## 살아 있는 모든 병사와 정예의 레벨과 체력. 정찰을 나가 있어도 여기에 있다
var roster: Roster
var training: TrainingGround
var hospital: Hospital
var lab: Lab
var inn: Inn
## 어제 훈련한 결과와 그때 훈련한 병사
var training_results: Array[TrainingGround.Result] = []
var last_trained: Array[UnitData] = []
## 훈련소 명단에서 위에 두고 지켜보는 유닛
var favorites: Dictionary[UnitData, bool] = {}
## 아무도 끼지 않은 아이템. 대장간(#51)에서 끼운다
var items: Array[ItemData] = []
## 재료와 items를 파는 곳
var market: Market
## 정찰에서 찾은 설계도
var blueprints: Array[ItemData] = []
## 나가 있는 정찰대
var scouting: Array[ScoutMission] = []
## 이번 웨이브를 준비하며 정찰을 보낸 적이 있는지. 돌아온 뒤에 또 보낼 수는 있지만 할 일로 알리지는 않는다
var has_scouted: bool = false
## 이번 웨이브를 준비하며 받은 정찰 보고
var reports: Array[ScoutReport] = []
## 이번 판에 죽은 유닛. 먼저 죽은 유닛이 앞에 있다
var graves: Array[Grave] = []
## 지난 전투에서 잃은 방어시설. 쓴 1회용도 들어 있다
var lost_defenses: Array[Defense] = []
## 오늘 여관을 거치지 않고 합류한 정예. 대기 목록에 넣는 일은 부른 쪽이 한다
var joined: Array[UnitData] = []
## 추방한 첩자 때문에 이번 웨이브의 적이 늘었는지
var is_betrayed: bool = false
## 눈에 띄는 이주민에 쓰는 숫자. 테스트에서 바꿔 끼운다
var stranger_rules: StrangerRules = STRANGERS
## 받았지만 아직 "새로 온 이주민" 서류가 오지 않은 무리마다의 사람 수
var _newcomers: Array[int] = []
## 모른 척한 이주민이 떠날 때까지 세는 일. 플레이어는 모르므로 jobs에 넣지 않는다
var _hidden_jobs: Array[DayJob] = []
var _scout_job: DayJob
var _forge_job: DayJob
## 연구하고 있는 재료와, 재료마다 마지막으로 물어본 웨이브. 미루면 다음 웨이브를 준비할 때 다시 묻는다
var _researching: Array[String] = []
var _asked_waves: Dictionary[String, int] = {}
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_rules: RunRules, full_keep_hp: float, random_seed: int = randi(), village_rules: VillageRules = VillageRules.new(), morale_rules: MoraleRules = MoraleRules.new(), growth_rules: GrowthRules = GrowthRules.new(), training_rules: TrainingRules = TrainingRules.new(), inn_rules: InnRules = InnRules.new()) -> void:
	rules = new_rules
	_rng.seed = random_seed
	keep_hp = full_keep_hp
	village = Village.new(village_rules)
	pantry = Pantry.new(PANTRY, village)
	census = Census.new(CENSUS)
	forge = Forge.new(Builders.FORGE, village, items, blueprints)
	events = TownEvents.new(EVENTS, random_seed)
	market = Market.new(MARKET, village, items)
	buildings = Buildings.new(village)
	builders = Builders.new(buildings, rules.build_plans)
	builders.defenses = forge.defenses
	town = TownPlan.new(builders)
	sites = Worksites.new(buildings, builders.crew, random_seed)
	morale = Morale.new(morale_rules)
	roster = Roster.new(growth_rules, random_seed)
	training = TrainingGround.new(training_rules, roster, village, random_seed)
	hospital = Hospital.new(HOSPITAL, roster)
	buildings.locked[Buildings.Kind.HOSPITAL] = "의사가 있어야 함"
	lab = Lab.new(LAB, training_rules, roster)
	buildings.locked[Buildings.Kind.LAB] = "마법사가 있어야 함"
	inn = Inn.new(inn_rules, random_seed)


## 웨이브를 준비하는 첫날을 연다. soldiers는 end_day()에 넣는 수와 같고, 축제에 드는 식량을 정할 때 쓴다.
func begin_prep(soldiers: int = 0) -> void:
	day = 1
	wave = make_wave()
	events.begin_stage(wave_number, wave.is_mixed())
	reports.clear()
	has_scouted = false
	village.growth_boost = 1.0
	is_betrayed = false
	_meet_strangers()
	if _is_unhurt:
		_is_unhurt = false
		var rations: Pantry.Rations = rations_for(soldiers)
		letters.append(Letter.festival(ceili((rations.army_meals + rations.people_meals) * events.rules.festival_food_days), events.rules))


## 웨이브가 오기까지 끝내야 하는 날 수. 0이면 준비가 끝났다
func days_left() -> int:
	return rules.prep_days - day + 1


## 하루를 끝낸다. soldiers는 식량을 먹을 병사 수이고 정예와 오늘 뽑은 새 병사도 똑같이 센다.
## 새 병사는 training_results에 있다. 대기 목록에 넣는 일은 부른 쪽이 한다.
## 다 된 일은 목록에서 빼고 finished를 보낸다.
func end_day(soldiers: int = 0) -> void:
	day += 1
	joined.clear()
	# 오늘 모자란 식량을 보고 바뀌므로 먹기 전에 부른다
	morale.end_day(village, soldiers)
	for letter: Letter in _late_letters:
		morale.change(letter.morale)
		letters.append(letter)
	_late_letters.clear()
	var rations: Pantry.Rations = rations_for(soldiers)
	roster.end_day(rations.is_army_fed(), hospital)
	var healed: Array[UnitData] = hospital.discharge()
	last_trained = training.trainees.duplicate()
	# 오늘 훈련한 마법사는 연구하지 않으므로, 훈련을 끝내기 전에 본다
	var students: Array[Soldier] = studying()
	training.has_lab = buildings.is_built(Buildings.Kind.LAB)
	training_results = training.end_day()
	income.clear()
	var tax: int = census.end_day(village.people + soldiers)
	if tax > 0:
		village.gold += tax
		income.append("세금: 금화 +%d" % tax)
	income.append_array(sites.end_day())
	if not healed.is_empty():
		income.append("병원에서 다 나음: %s" % ScoutPaper.count_names(healed))
	for mage: Soldier in lab.study(students):
		income.append("연구소에서 자람: %s Lv %d" % [mage.unit.display_name, mage.level])
	if buildings.is_built(Buildings.Kind.FORGE):
		for item: ItemData in forge.open_new(roster.has_mage()):
			letters.append(Letter.opened(item.display_name, "대장간에서 마법사와 이야기하다 만드는 법을 알아냈습니다."))
		var fresh: Array[DefenseData] = forge.open_defenses(roster.has_builder())
		if not fresh.is_empty():
			letters.append(Letter.opened(", ".join(fresh.map(func(data: DefenseData) -> String: return data.display_name)), "이제 대장간에서 만들 수 있습니다."))
	_ask_research("뼈", village.bone)
	_ask_research("철", village.iron)
	village.end_day(soldiers, rations.people_hunger())
	peddler = null
	var event: TownEvent = events.roll(village, soldiers, wave_number, day)
	if event != null:
		if event.kind == TownEvent.Kind.PEDDLER:
			# 아직 대장간에서 만들 수 없는 장비도 가져온다
			peddler = Peddler.new(events.rules, forge.rules.items, _rng.randi())
			event.peddler = peddler
		# 막을 수 없는 일은 읽지 않아도 바로 일어난다
		if not event.has_choice():
			events.apply(event, village)
		letters.append(Letter.of_event(event))
	# 결과가 나오기 전에 웨이브가 오면 다음 웨이브의 첫날로 미룬다
	if day + stranger_rules.result_days <= rules.prep_days:
		_meet_strangers()
	# 일이 끝나면서 새 일이 생겨도 그 일은 다음 날부터 센다
	for job: DayJob in jobs + _hidden_jobs:
		job.days_left -= 1
		if job.days_left <= 0:
			jobs.erase(job)
			_hidden_jobs.erase(job)
			job.finished.emit()


## 이 서류의 첫 단추를 누를 수 있는지. 축제는 금화나 식량이 모자라면 열 수 없다
func can_accept(letter: Letter) -> bool:
	return shortage_for(letter).is_empty()


## 이 서류를 받아들이기에 모자란 것. 모자라지 않으면 빈 글
func shortage_for(letter: Letter) -> String:
	var lacks: PackedStringArray = []
	if village.gold < letter.gold_cost:
		lacks.append("금화가 %d" % (letter.gold_cost - village.gold))
	if village.food < letter.food_cost:
		lacks.append("식량이 %d" % (letter.food_cost - village.food))
	return "" if lacks.is_empty() else "%s 모자랍니다" % ", ".join(lacks)


## 읽기만 하면 되는 서류를 모두 지난 서류로 옮긴다. 골라야 하는 서류는 남는다.
func read_letters() -> void:
	for letter: Letter in letters.duplicate():
		if not letter.has_choice():
			letters.erase(letter)
			_file(letter)


## 하루 보고처럼 이미 보여준 것을 일지에 남긴다. when을 비우면 오늘 날짜를 적는다.
func record(letter: Letter, when: String = "") -> void:
	letter.is_read = true
	_file(letter)
	if not when.is_empty():
		letter.date = when


## 단추가 둘인 서류를 받아들이거나 거절한다.
func answer_letter(is_accepted: bool, letter: Letter = null) -> void:
	choose(0 if is_accepted else 1, letter)


## 서류에 답하고 치운다. choice는 고른 단추의 번호이고, letter를 비우면 맨 앞의 서류다. can_accept()가 아니면 받아들여도 거절한 것과 같다. 받고 나서야 알게 되는 일이 있으면 그 서류가 하루 뒤에 온다.
func choose(choice: int, letter: Letter = null) -> void:
	if letters.is_empty():
		return
	if letter == null:
		letter = letters[0]
	letters.erase(letter)
	letter.is_read = true
	if choice == 0 and letter.has_choice() and not can_accept(letter):
		choice = 1
	var is_accepted: bool = choice == 0
	_file(letter, letter.choices[choice] if letter.has_choice() else "")
	if letter.has_choice() and letter.stranger != null:
		if letter.asks_sentence:
			_punish(choice as Stranger.Sentence)
		else:
			_treat(letter.stranger, choice as Stranger.Action)
		return
	if letter.asks_research and is_accepted:
		_start_research(letter.material)
	if letter.asks_festival and is_accepted:
		_hold_festival(letter)
	var next: Letter = letter.answer(is_accepted, events, village)
	if next != null:
		_late_letters.append(next)
	if is_accepted and letter.event != null and letter.event.kind == TownEvent.Kind.MIGRANTS:
		_newcomers.append(letter.event.amount)


## 받은 무리마다 눈에 띄는 한 명의 서류를 보낸다.
func _meet_strangers() -> void:
	for group: int in _newcomers:
		var one: Stranger = Stranger.roll(stranger_rules, group, inn.strangers(), _rng)
		if one.elite != null:
			inn.set_aside(one.elite)
		letters.append(Letter.of_stranger(one))
	_newcomers.clear()


## 눈에 띄는 이주민에게 고른 일을 한다. 결과는 며칠 뒤에 온다.
func _treat(one: Stranger, action: Stranger.Action) -> void:
	var title: String = "성벽 일 돕기 (이주민)" if action == Stranger.Action.WORK else "이주민 심문"
	var job: DayJob = DayJob.new(title, stranger_rules.result_days, DayJob.Kind.STRANGER, Field.GATE_FIRST_CELL if action == Stranger.Action.WORK else -1)
	match action:
		Stranger.Action.JAIL:
			# 농사짓는 사람이 없으면 뺄 농부도 없다
			var jailed: int = mini(village.farmers(), 1)
			village.jailed += jailed
			job.finished.connect(_finish_jail.bind(one, jailed))
			jobs.append(job)
		Stranger.Action.WORK:
			job.finished.connect(_finish_work.bind(one))
			jobs.append(job)
		Stranger.Action.IGNORE:
			job.finished.connect(_finish_ignored.bind(one))
			_hidden_jobs.append(job)
	village.changed.emit()


## jailed는 가둘 때 농부에서 뺀 수
func _finish_jail(one: Stranger, jailed: int) -> void:
	village.jailed = maxi(village.jailed - jailed, 0)
	match one.kind:
		Stranger.Kind.PLAIN:
			_tell_result(one, "죄 없는 사람", Letter.Picture.INNOCENT, "아무 죄도 없어 풀어 주었습니다. 죄 없는 사람을 가뒀다는 소문에 사기가 %d 떨어졌습니다." % roundi(stranger_rules.jail_drop), -stranger_rules.jail_drop)
		Stranger.Kind.SPY:
			village.change_people(-1)
			letters.append(Letter.confession(one, _interrogate()))
		Stranger.Kind.ELITE:
			village.change_people(-1)
			_tell_result(one, "떠난 정예", Letter.Picture.LEFT, "가둔 이주민의 이름은 %s. 이런 대접을 하는 성에는 머물 수 없다며 떠났습니다. 사기가 %d 떨어졌습니다." % [one.elite.display_name, roundi(stranger_rules.jail_drop)], -stranger_rules.jail_drop)
	village.changed.emit()


func _finish_work(one: Stranger) -> void:
	match one.kind:
		Stranger.Kind.PLAIN:
			if _rng.randf() < stranger_rules.fall_chance:
				village.change_people(-1)
				_tell_result(one, "성벽의 사고", Letter.Picture.ACCIDENT, "일을 맡긴 이주민이 성벽에서 떨어져 죽었습니다. 인구가 1 줄었습니다.")
			else:
				village.wood += stranger_rules.work_wood
				_tell_result(one, "고마운 일손", Letter.Picture.HELPER, "이주민이 성벽 일을 잘 도왔습니다. 남은 나무 %d개를 가져왔습니다." % stranger_rules.work_wood)
		Stranger.Kind.SPY:
			village.change_people(-1)
			var stolen: int = _steal(stranger_rules.work_gold)
			builders.keeper.wall.weaken(Field.GATE_FIRST_CELL, stranger_rules.gate_damage, stranger_rules.gate_left)
			_tell_result(one, "달아난 첩자", Letter.Picture.SPY, "일을 맡긴 이주민은 적의 첩자였습니다. 밤사이 %s성문을 크게 망가뜨려 놓고 달아났습니다." % ("금화 %d개를 훔치고 " % stolen if stolen > 0 else ""))
		Stranger.Kind.ELITE:
			village.change_people(-1)
			joined.append(_welcome(one.elite))
			_tell_result(one, "숨은 정예", Letter.Picture.ELITE, "이주민이 무너지는 돌을 받쳐 사람들을 구했습니다. 이름은 %s. 이 성을 위해 싸우겠다고 합니다." % one.elite.display_name)
	village.changed.emit()


## 평범한 사람이면 아무 일도 없으므로 알리지 않는다.
func _finish_ignored(one: Stranger) -> void:
	match one.kind:
		Stranger.Kind.SPY:
			village.change_people(-1)
			var stolen: int = _steal(stranger_rules.ignored_gold)
			_tell_result(one, "달아난 첩자", Letter.Picture.SPY, "모른 척한 이주민은 적의 첩자였습니다. 밤사이 %s달아났습니다." % ("금화 %d개를 훔쳐 " % stolen if stolen > 0 else ""))
		Stranger.Kind.ELITE:
			village.change_people(-1)
			_tell_result(one, "남겨진 편지", Letter.Picture.NOTE, "이주민 하나가 편지를 남기고 떠났습니다. 편지에 적힌 이름은 %s." % one.elite.display_name)
	village.changed.emit()


## amount만큼 금화를 잃는다. 가진 것보다 많이 잃지는 않는다. 잃은 양을 돌려준다.
func _steal(amount: int) -> int:
	var stolen: int = mini(amount, village.gold)
	village.gold -= stolen
	return stolen


## 이주민의 결과를 알리는 서류. morale은 바로 바뀌는 사기
func _tell_result(one: Stranger, title: String, picture: Letter.Picture, text: String, change: float = 0.0) -> void:
	var letter: Letter = Letter.new(title, text, picture)
	letter.stranger = one
	letter.morale = change
	if change != 0.0:
		morale.change(change)
	letters.append(letter)


## 첩자에게 이번 적을 캐묻는다. 섞여서 온 적이어도 하나만 말한다. 이미 확실히 아는 적이면 아직 확실히 모르는 특징을 하나 말한다. 배치 화면에도 보이게 보고로 남긴다.
func _interrogate() -> String:
	var finding: ScoutReport.Finding = ScoutReport.Finding.new()
	finding.trust = ScoutReport.Trust.SURE
	var known: Array[UnitData] = []
	var known_traits: Array[EnemyTraits.Kind] = []
	for report: ScoutReport in reports:
		for old: ScoutReport.Finding in report.findings:
			if old.trust == ScoutReport.Trust.SURE and old.enemy != null:
				known.append(old.enemy)
			elif old.trust == ScoutReport.Trust.SURE:
				known_traits.append(old.enemy_trait)
	var kinds: Array[UnitData] = wave.kinds()
	var enemy: UnitData = kinds[_rng.randi_range(0, kinds.size() - 1)]
	for kind: UnitData in kinds:
		if known.any(func(one: UnitData) -> bool: return one.id == kind.id):
			enemy = kind
	finding.enemy = enemy
	if known.any(func(one: UnitData) -> bool: return one.id == enemy.id):
		var fresh: Array[EnemyTraits.Kind] = EnemyTraits.of(enemy, SCOUT.armored_from).filter(func(kind: EnemyTraits.Kind) -> bool: return kind not in known_traits)
		if not fresh.is_empty():
			finding.enemy = null
			finding.enemy_trait = fresh[_rng.randi_range(0, fresh.size() - 1)]
	var confessed: ScoutReport = ScoutReport.new()
	confessed.findings = [finding]
	reports.append(confessed)
	return ScoutPaper.news(confessed)


## 자백한 첩자를 처형하거나 추방한다. 사기는 하루 뒤에 바뀐다.
func _punish(sentence: Stranger.Sentence) -> void:
	var late: Letter
	if sentence == Stranger.Sentence.EXECUTE:
		late = Letter.new("겁에 질린 마을", "첩자를 처형하는 것을 보고 마을이 겁에 질렸습니다. 사기가 %d 떨어졌습니다." % roundi(stranger_rules.execute_drop), Letter.Picture.FEAR)
		late.morale = -stranger_rules.execute_drop
	else:
		late = Letter.new("자비로운 성주", "첩자를 살려 보낸 성주를 마을이 칭송합니다. 사기가 %d 올랐습니다." % roundi(stranger_rules.exile_gain), Letter.Picture.MERCY)
		late.morale = stranger_rules.exile_gain
		if not is_betrayed and _rng.randf() < stranger_rules.betray_chance:
			is_betrayed = true
			_grow_wave(stranger_rules.betray_share)
	_late_letters.append(late)


## 이미 정해진 이번 웨이브의 적을 share만큼 늘린다. 적어도 하나는 늘고, 맨 마지막의 강한 적은 그대로다. 뒤의 무리는 늘어난 만큼 늦게 나온다.
func _grow_wave(share: float) -> void:
	var entries: Array[WaveEntry] = wave.entries.slice(0, wave.entries.size() - int(_has_boss()))
	var total: int = entries.reduce(func(sum: int, entry: WaveEntry) -> int: return sum + entry.count, 0)
	var rate: float = maxf(total * share, 1.0) / total
	var seen: int = 0
	var added: int = 0
	# 함께 나오기 시작하는 무리는 함께 늦춘다
	var group_start: float = entries[0].start_time
	var delay: float = 0.0
	var group_delay: float = 0.0
	for entry: WaveEntry in wave.entries:
		if entry.start_time > group_start:
			group_start = entry.start_time
			delay += group_delay
			group_delay = 0.0
		entry.start_time += delay
		if entry not in entries:
			continue
		# 무리마다 따로 반올림하면 합이 달라지므로, 지금까지 늘린 수로 센다
		seen += entry.count
		var more: int = roundi(seen * rate) - added
		added += more
		entry.count += more
		group_delay = maxf(group_delay, more * entry.interval)


func _hold_festival(letter: Letter) -> void:
	village.gold -= letter.gold_cost
	village.food -= letter.food_cost
	village.growth_boost = events.rules.festival_growth
	morale.change(events.rules.festival_morale)
	village.changed.emit()


## 떠돌이 상인에게 물건 하나를 산다. 산 것은 상인의 서류에 적힌다. 상인이 없거나 살 수 없으면 아무것도 바꾸지 않고 false.
func buy_offer(index: int) -> bool:
	if peddler == null or not peddler.buy(index, village, items):
		return false
	for letter: Letter in letters + past_letters:
		if letter.event != null and letter.event.peddler == peddler:
			letter.text += "\n→ %s 삼" % peddler.offers[index].label()
	return true


## 대장간이 있고 재료가 생기면 연구를 해도 되는지 묻는다. material은 "뼈"나 "철", amount는 가진 수
func _ask_research(material: String, amount: int) -> void:
	if material in _researching or _asked_waves.get(material, 0) == wave_number or amount == 0 or _locked_items(material).is_empty():
		return
	if buildings.is_built(Buildings.Kind.FORGE):
		_asked_waves[material] = wave_number
		letters.append(Letter.research(material, forge.rules.research_days))


func _locked_items(material: String) -> Array[ItemData]:
	return forge.locked_iron_items() if material == "철" else forge.locked_bone_items()


func _start_research(material: String) -> void:
	_researching.append(material)
	var job: DayJob = DayJob.new("재료 연구 (%s)" % material, forge.rules.research_days, DayJob.Kind.RESEARCH)
	job.finished.connect(_finish_research.bind(material))
	jobs.append(job)


func _finish_research(material: String) -> void:
	_researching.erase(material)
	var fresh: Array[ItemData] = _locked_items(material)
	forge.opened.append_array(fresh)
	letters.append(Letter.opened("%s 장비" % material, "이제 대장간에서 %s을 만들 수 있습니다." % ", ".join(fresh.map(func(item: ItemData) -> String: return item.display_name))))


## 읽지 않은 이벤트를 모두 지나 보낸다. 찾아온 이주민은 떠난다. 저절로 고르는 단추가 있으면 그것을 고른 것이 된다.
func skip_letters() -> void:
	for letter: Letter in letters.duplicate():
		if letter.default_choice >= 0:
			choose(letter.default_choice, letter)
	for letter: Letter in letters:
		letter.is_read = true
		_file(letter, "읽지 않고 지나감")
	letters.clear()


## 지난 서류에 적는 오늘 날짜
func date() -> String:
	return "%d웨이브 %d일째" % [wave_number, day]


## 지난 서류에 넣는다. note는 어떻게 했는지
func _file(letter: Letter, note: String = "") -> void:
	letter.date = date()
	if not note.is_empty():
		letter.text += "\n→ %s" % note
	past_letters.append(letter)


## 오늘 누가 얼마나 굶는지. soldiers는 end_day()에 넣는 수와 같다
func rations_for(soldiers: int) -> Pantry.Rations:
	var crafters: int = mini(builders.crew.eaters(), soldiers)
	return pantry.rations(soldiers - crafters, crafters)


## 대장간에 앉은 사람이 장비를 만들기 시작한다. 시작할 수 없으면 아무것도 바꾸지 않고 false.
func make_item(item: ItemData) -> bool:
	return _work_at_forge(forge.start(item, _idle_smiths().size()))


## make_item()과 같지만 방어시설을 만든다.
func make_defense(data: DefenseData) -> bool:
	return _work_at_forge(forge.start_defense(data, _idle_smiths().size()))


func _idle_smiths() -> Array[Crafter]:
	return builders.crew.idle_at(Crafter.Skill.SMITH)


## 시작한 일에 쉬는 사람을 붙이고 날을 센다. 시작하지 못했으면(null) false
func _work_at_forge(job: DayJob) -> bool:
	if job == null:
		return false
	builders.crew.work_on(job, _idle_smiths()[0])
	jobs.append(job)
	_forge_job = job
	return true


## 만드는 장비나 방어시설이 다 될 때까지 남은 날. 만들고 있지 않으면 0
func forge_days_left() -> int:
	return _forge_job.days_left if forge.is_busy() else 0


## 이 유닛이 지금 하는 일. 쉬고 있으면 빈 글자
func where_is(unit: UnitData) -> String:
	if unit in training.teachers:
		return "교관"
	if unit in training.trainees:
		return "훈련 중"
	if scouting.any(func(mission: ScoutMission) -> bool: return unit in mission.squad):
		return "정찰 중"
	if hospital.has(unit):
		return Buildings.NAMES[Buildings.Kind.HOSPITAL]
	for one: Crafter in builders.crew.members:
		if one.unit == unit:
			return Buildings.NAMES[Buildings.Kind.FORGE if one.place == Crafter.Skill.SMITH else Buildings.Kind.BUILDER]
	for kind: Buildings.Kind in sites.sites:
		if unit in sites.experts(kind):
			return Buildings.NAMES[kind]
	return ""


## 지금 연구소에 있는 마법사. 다른 일을 하지 않으면 알아서 들어간다. 연구소가 없으면 비어 있다
func studying() -> Array[Soldier]:
	if not buildings.is_built(Buildings.Kind.LAB):
		return []
	return lab.mages().filter(func(mage: Soldier) -> bool: return where_is(mage.unit).is_empty())


## 정찰대는 한 번에 하나만 나간다
func can_scout() -> bool:
	return scouting.is_empty()


## 떠난 정찰대를 센다. 돌아오는 날이 되면 scouts_returned를 보낸다. 이미 나간 정찰대가 있으면 아무것도 바꾸지 않고 false.
func send_scouts(mission: ScoutMission) -> bool:
	if not can_scout():
		return false
	scouting.append(mission)
	has_scouted = true
	var job: DayJob = DayJob.new("정찰 (%d명)" % mission.squad.size(), mission.days, DayJob.Kind.SCOUT)
	job.finished.connect(_finish_scouting.bind(mission))
	jobs.append(job)
	_scout_job = job
	return true


## 나가 있는 정찰대가 돌아올 때까지 남은 날. 없으면 0
func scout_days_left() -> int:
	return 0 if can_scout() else _scout_job.days_left


## 정찰을 나가 있는 유닛의 수. 나가 있어도 식량은 먹는다
func scouts_out() -> int:
	return scouting.reduce(func(total: int, mission: ScoutMission) -> int: return total + mission.squad.size(), 0)


func _finish_scouting(mission: ScoutMission) -> void:
	scouting.erase(mission)
	var enemies: Array[UnitData] = []
	for entry: WaveEntry in rules.enemies:
		enemies.append(entry.enemy)
	var locked: Array[ItemData] = rules.blueprints.filter(func(item: ItemData) -> bool: return item not in blueprints)
	var report: ScoutReport = mission.finish(wave, enemies, locked, _rng.randi())
	reports.append(report)
	var letter: Letter = Letter.new("정찰 보고", "%s\n%s" % [ScoutPaper.news(report), ScoutPaper.result(report)])
	letter.kind = Letter.Kind.SCOUT
	_file(letter)
	items.append_array(report.items)
	if report.blueprint != null:
		blueprints.append(report.blueprint)
	_forget(report.dead, "정찰")
	income.append("정찰대가 돌아옴. 잃은 유닛: %s" % ScoutPaper.count_names(report.dead))
	village.gold += report.gold
	village.wood += report.wood
	village.stone += report.stone
	village.changed.emit()
	scouts_returned.emit(report)


## 전투를 만들기 바로 전에 한 번 부른다. 사기 때문에 생긴 일을 정하고, 떠나는 병사를 빼거나 모두의 능력치를 바꾼다. 없으면 null.
## units: 마을에 있는 유닛 모두. placed: 그 가운데 배치한 유닛. 떠난 병사를 배치에서 빼는 일은 부른 쪽이 한다.
func start_battle(units: Array[UnitData], placed: Array[UnitData]) -> MoraleEvent:
	var event: MoraleEvent = morale.roll_event(units, placed, _rng)
	if event == null:
		return null
	for unit: UnitData in event.deserters:
		roster.dismiss(unit)
		_let_go(unit)
	if event.stat != &"":
		roster.set_spirit(event)
	return event


## 웨이브를 막아 냈다. 왕의 건물이 입은 피해는 다음 웨이브로 이어지고, 여관에 새 손님이 온다.
func clear_wave(left_keep_hp: float) -> void:
	keep_hp = left_keep_hp
	wave_number += 1
	inn.welcome()


## 웨이브를 막은 뒤 한 번 부른다. 쓰러진 유닛을 구역에서 빼고 방어시설을 정리한다. 시설에 탔던 병사까지, 쓰러진 유닛을 모두 돌려준다.
## alive는 구역 순서대로 이어 붙인 유닛들의 생존 여부
func clean_up(sim: BattleSim, zones: Array[Zone], alive: Array[bool]) -> Array[UnitData]:
	var dead: Array[UnitData] = remove_dead(zones, alive) + dead_crew(sim)
	lost_defenses = forge.finish_battle(sim, zones)
	return dead


## 방어시설에 탔다가 쓰러진 병사
static func dead_crew(sim: BattleSim) -> Array[UnitData]:
	var dead: Array[UnitData] = []
	for fighter: BattleUnit in sim.crews.values():
		if fighter.hp <= 0.0:
			dead.append(fighter.data)
	return dead


## 막아 낸 보상을 받고 사기를 바꾼다. dead는 이번 전투에서 잃은 유닛, total은 싸운 유닛의 수.
func take_reward(reward: WaveReward, dead: Array[UnitData], total: int) -> void:
	reward.give_to(village)
	items.append_array(reward.items)
	_forget(dead, "전투")
	morale.win_wave(dead.size(), total)
	_is_unhurt = dead.is_empty()


## place: 죽은 곳. "전투" 또는 "정찰"
func _forget(dead: Array[UnitData], place: String) -> void:
	for unit: UnitData in dead:
		roster.remove(unit)
		graves.append(Grave.new(unit, roster.dead[unit].level if unit in roster.dead else 1, wave_number, place))
		_let_go(unit)
		if unit.is_elite:
			morale.leave(unit)


## 이제 없는 유닛을 일하던 자리와 명단에서 뺀다.
func _let_go(unit: UnitData) -> void:
	training.leave(unit)
	builders.crew.forget(unit)
	sites.remove_expert(unit)
	hospital.leave(unit)
	favorites.erase(unit)


## 지금까지 막아 낸 웨이브 수
func cleared() -> int:
	return wave_number - 1


func start_units() -> Array[UnitData]:
	var units: Array[UnitData] = []
	for i: int in rules.start_melee:
		units.append(roster.recruit(rules.melee[i % rules.melee.size()]).unit)
	for i: int in rules.start_ranged:
		units.append(roster.recruit(rules.ranged[i % rules.ranged.size()]).unit)
	return units


## 여관 손님을 데려온다. 돌려준 정예를 대기 목록에 넣는다. 금화가 모자라면 아무것도 바꾸지 않고 null.
func hire_guest(guest: UnitData) -> UnitData:
	return _welcome(guest) if inn.hire(guest, village) else null


## 정예가 합류한다. 새로 지을 수 있게 된 건물도 알린다.
func _welcome(guest: UnitData) -> UnitData:
	morale.join(guest)
	var elite: UnitData = roster.add(guest, guest.potential).unit
	var fresh: Array[Buildings.Kind] = sites.unlock(roster)
	# 한 번 열리면 의사나 마법사가 없어져도 닫히지 않는다
	if elite.trade == UnitData.Trade.DOCTOR and buildings.locked.erase(Buildings.Kind.HOSPITAL):
		fresh.append(Buildings.Kind.HOSPITAL)
	if elite.is_mage() and buildings.locked.erase(Buildings.Kind.LAB):
		fresh.append(Buildings.Kind.LAB)
	for kind: Buildings.Kind in fresh:
		letters.append(Letter.opened(Buildings.NAMES[kind], FOUND_BY[kind]))
	return elite


## 지금 웨이브에 나올 적. 한 종류만 무작위로 고르고(아주 드물게 두 종류), 웨이브가 갈수록 많아지고 강해진다. 여러 무리로 나뉘어 몰려오고, 강한 적은 맨 마지막에 나온다.
func make_wave() -> WaveData:
	var grown: int = wave_number - 1
	var power: float = 1.0 + rules.power_growth * grown
	var kind: WaveEntry = rules.enemies[_rng.randi_range(0, rules.enemies.size() - 1)]
	var wave: WaveData = WaveData.new()
	var has_boss: bool = _has_boss()
	if wave_number >= rules.mix_from and not has_boss and rules.enemies.size() > 1 and _rng.randf() < rules.mix_chance:
		var others: Array[WaveEntry] = rules.enemies.filter(func(entry: WaveEntry) -> bool: return entry != kind)
		wave.entries = _mixed_rushes(kind, others[_rng.randi_range(0, others.size() - 1)], grown)
		return wave
	wave.entries = _rushes(kind, power, _count_of(kind, grown), kind.interval * rules.rush_interval_rate)
	if has_boss:
		# 수가 적은 종류라도 보통 적보다 약해지지는 않게 한다
		var boss: UnitData = _stronger(kind.enemy, power * maxf(kind.count * rules.boss_hp_share, 1.0), power * maxf(kind.count * rules.boss_ad_share, 1.0))
		boss.display_name = "강한 " + kind.enemy.display_name
		# 화면에서 두 배로 크게 보이게 한다
		boss.slot_cost *= 4
		boss.body_radius *= 2.0
		boss.block_cost = rules.boss_block_cost
		@warning_ignore("integer_division")
		var bosses: WaveEntry = _entry(boss, wave_number / rules.boss_every, kind.interval)
		bosses.start_time = _end_of(wave.entries.back()) + kind.interval
		wave.entries.append(bosses)
	return wave


## 지금 웨이브의 맨 마지막에 강한 적이 나오는지
func _has_boss() -> bool:
	return wave_number % rules.boss_every == 0


## 웨이브가 이만큼 지났을 때 이 종류가 혼자 나오는 수
func _count_of(kind: WaveEntry, grown: int) -> int:
	return mini(roundi(kind.count * (1.0 + rules.count_growth * grown)), rules.max_count)


## 두 종류가 무리마다 함께 나온다. 수가 줄어든 만큼 천천히 나와서, 한 종류만 나올 때와 비슷한 빠르기로 몰려온다.
func _mixed_rushes(first: WaveEntry, second: WaveEntry, grown: int) -> Array[WaveEntry]:
	var power: float = 1.0 + rules.power_growth * grown
	var shares: Dictionary[WaveEntry, float] = {first: rules.mix_share, second: 1.0 - rules.mix_share}
	var sides: Array[Array] = []
	for kind: WaveEntry in shares:
		sides.append(_rushes(kind, power, maxi(roundi(_count_of(kind, grown) * shares[kind]), 1), kind.interval * rules.rush_interval_rate / shares[kind]))
	var mixed: Array[WaveEntry] = []
	var start: float = 0.0
	for i: int in maxi(sides[0].size(), sides[1].size()):
		var last: float = start
		for side: Array in sides:
			if i < side.size():
				side[i].start_time = start
				last = maxf(last, _end_of(side[i]))
				mixed.append(side[i])
		start = last + rules.rest_time
	return mixed


## count마리를 비율대로 여러 무리로 나눈다. 앞 무리가 다 나오고 잠깐 쉰 뒤에 다음 무리가 나온다. 대장이 있는 적은 무리마다 대장이 하나씩 앞장선다.
func _rushes(kind: WaveEntry, power: float, count: int, interval: float) -> Array[WaveEntry]:
	var rushes: Array[WaveEntry] = []
	var enemy: UnitData = _stronger(kind.enemy, power, power)
	var share: float = 0.0
	var sent: int = 0
	var mates: int = 0
	for part: float in rules.rush_shares:
		share += part
		# 무리마다 따로 반올림하면 합이 달라지므로, 지금까지 나온 수로 센다
		var size: int = roundi(count * share) - sent
		if size <= 0:
			continue
		var rush: WaveEntry = _entry(enemy, size, interval)
		if enemy.mate != null:
			# 무리가 작아도 전체의 비율이 맞게, 섞인 수도 지금까지 나온 수로 센다
			var more: int = clampi(roundi((sent + size) * kind.mate_share) - mates, 0, size)
			rush.mate_share = float(more) / size
			mates += more
		if kind.leader != null:
			# 대장이 죽으면 그 대장을 따르던 무리만 물러나게, 무리마다 이름을 다르게 한다
			var pack: StringName = StringName("%s_%d" % [enemy.id, rushes.size() + 1])
			rush.enemy = _in_pack(enemy, pack)
			rush.leader = _in_pack(_stronger(kind.leader, power, power), pack)
		if not rushes.is_empty():
			rush.start_time = _end_of(rushes.back()) + rules.rest_time
		rushes.append(rush)
		sent += size
	return rushes


func _in_pack(enemy: UnitData, pack: StringName) -> UnitData:
	var member: UnitData = enemy.duplicate()
	member.behavior = enemy.behavior.duplicate()
	member.behavior.pack = pack
	return member


## 마지막 한 마리가 나오는 때
static func _end_of(entry: WaveEntry) -> float:
	return entry.start_time + entry.interval * (entry.count - 1)


## 쓰러진 유닛을 배치에서 빼서 돌려준다. 산 유닛은 제 칸에 남는다. alive는 구역 순서대로 이어 붙인 유닛들의 생존 여부.
static func remove_dead(zones: Array[Zone], alive: Array[bool]) -> Array[UnitData]:
	var dead: Array[UnitData] = []
	var index: int = alive.size()
	# 앞에서부터 빼면 번호가 밀리므로 뒤에서부터 본다
	for z: int in range(zones.size() - 1, -1, -1):
		for i: int in range(zones[z].units.size() - 1, -1, -1):
			index -= 1
			if not alive[index]:
				dead.append(zones[z].units[i])
				zones[z].remove_at(i)
	return dead


func _entry(enemy: UnitData, count: int, interval: float) -> WaveEntry:
	var entry: WaveEntry = WaveEntry.new()
	entry.enemy = enemy
	entry.count = count
	entry.interval = interval
	return entry


## 원래 데이터는 그대로 두고, 체력과 공격력만 키운 복사본을 만든다.
static func _stronger(base: UnitData, hp_rate: float, ad_rate: float) -> UnitData:
	var unit: UnitData = base.duplicate()
	unit.stats = base.stats.duplicate()
	unit.stats.max_hp *= hp_rate
	unit.stats.ad *= ad_rate
	if base.mate != null:
		unit.mate = _stronger(base.mate, hp_rate, ad_rate)
	return unit
