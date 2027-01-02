class_name RunFlow
extends CanvasLayer
## 준비(7일) → 배치 → 전투를 끝없이 잇는다. 왕의 건물이 함락되면 결과를 보여주고 처음부터 다시 한다.

## 이벤트마다의 아이콘. 여기에 없으면 "새 소식"으로 보인다
const EVENT_LOOKS: Dictionary[TownEvent.Kind, TownIcon.Look] = {
	TownEvent.Kind.MIGRANTS: TownIcon.Look.MIGRANTS, TownEvent.Kind.DROUGHT: TownIcon.Look.DROUGHT, TownEvent.Kind.PLAGUE: TownIcon.Look.PLAGUE,
	TownEvent.Kind.HARVEST: TownIcon.Look.HARVEST, TownEvent.Kind.RATS: TownIcon.Look.RATS, TownEvent.Kind.THIEF: TownIcon.Look.THIEF, TownEvent.Kind.PEDDLER: TownIcon.Look.PEDDLER,
}
const RULES: RunRules = preload("res://data/run_rules.tres")
const BATTLE: BattleConfig = preload("res://data/battle.tres")
const VILLAGE: VillageRules = preload("res://data/village_rules.tres")
const MORALE: MoraleRules = preload("res://data/morale.tres")
const GROWTH: GrowthRules = preload("res://data/growth.tres")
const TRAINING: TrainingRules = preload("res://data/training.tres")
const INN: InnRules = preload("res://data/inn.tres")
const REWARDS: RewardRules = preload("res://data/rewards.tres")

@export var placement: Placement
@export var battle_view: BattleView
@export var battlefield: Battlefield
@export var camera: BattlefieldCamera

@export_group("화면")
## 전투가 시작될 때 이벤트를 알리는 글
@export var notice: BattleNotice
## 오른쪽 위의 웨이브, 왕의 건물 체력, 최고 기록
@export var top: Control
## 마을에서는 재화 판이 그 자리에 있어서 이만큼 아래로 내린다 (px)
@export var town_top_drop: float = 70.0
@export var wave_label: Label
@export var keep_bar: ProgressBar
@export var record_label: Label
@export var office: Office
@export var village_panel: VillagePanel
@export var town: Town
@export var town_hud: TownHud
## 책상 위에 여는 창 뒤를 덮어 다른 물건을 누르지 못하게 한다
@export var cover: Control
@export var scout_desk: ScoutDesk
@export var builder_desk: BuilderDesk
@export var training_desk: TrainingDesk
@export var work_note: WorkNote
@export var inn_desk: InnDesk
@export var day_paper: DayPaper
@export var trade_desk: TradeDesk
@export var site_desk: SiteDesk
@export var forge_desk: ForgeDesk
@export var hospital_desk: HospitalDesk
@export var lab_desk: LabDesk
@export var journal: Journal
@export var peddler_desk: PeddlerDesk
@export var end_warning: LetterPaper
@export var roster_book: RosterBook
@export var graveyard: Graveyard
## 다른 창 위에 뜬다
@export var glossary: Glossary
@export var glossary_button: Button
@export var over_panel: Control
@export var over_label: Label
@export var restart_button: Button

var state: RunState
var record: BestRecord = BestRecord.new()
## 승리 화면에 보인 보상과 실제로 받는 보상이 같도록, 전투를 시작할 때 정해 둔다
var _reward_seed: int = 0
## 일지에서 연 상인의 창인지. 닫으면 일지로 돌아간다
var _is_from_journal: bool = false
## 아직 읽지 않은 정찰 보고
var _unread_reports: Array[ScoutReport] = []
## 이번 웨이브에 새로 온 손님을 보러 여관에 갔는지
var _has_met_guests: bool = false


func _ready() -> void:
	placement.battle_started.connect(_on_battle_started)
	placement.planned.connect(_show_town.bind(false))
	battle_view.closed.connect(_on_battle_closed)
	battle_view.won.connect(func() -> void: battle_view.reward_label.text = _reward_text(_reward()))
	restart_button.pressed.connect(start_run)
	office.day_ended.connect(_on_day_ended)
	office.map_opened.connect(_show_town.bind(true))
	office.map.set_ready(true)
	office.chess_opened.connect(_open_placement.bind(true))
	office.chess.set_ready(true)
	town.castle_opened.connect(_show_town.bind(false))
	town.building_opened.connect(_open_building)
	var top_y: float = top.position.y
	town.visibility_changed.connect(func() -> void: top.position.y = top_y + (town_top_drop if town.visible else 0.0))
	town.moved.connect(_show_day)
	town.placed.connect(_on_building_placed)
	town.wall_opened.connect(_open_wall)
	for over: Control in [cover, glossary]:
		over.visibility_changed.connect(func() -> void: town.is_still = cover.visible or glossary.visible)
	training_desk.changed.connect(_show_day)
	training_desk.graduated.connect(_on_graduated)
	training_desk.closed.connect(_on_training_closed)
	work_note.job_started.connect(_on_job_started)
	work_note.closed.connect(_close_windows)
	builder_desk.changed.connect(_show_day)
	builder_desk.closed.connect(_close_windows)
	builder_desk.plan_picked.connect(_on_plan_picked)
	builder_desk.defense_picked.connect(_open_fix)
	inn_desk.hired.connect(_on_guest_hired)
	inn_desk.closed.connect(_close_windows)
	journal.answered.connect(_on_letter_answered)
	journal.peddler_asked.connect(_open_peddler.bind(true))
	journal.glossary_asked.connect(_open_glossary)
	journal.closed.connect(_close_windows)
	roster_book.glossary_asked.connect(_open_glossary)
	glossary_button.pressed.connect(_open_glossary)
	glossary.closed.connect(glossary.hide)
	peddler_desk.bought.connect(_on_offer_bought)
	peddler_desk.closed.connect(_on_peddler_closed)
	end_warning.answered.connect(_on_end_answered)
	office.end_asked.connect(_on_end_asked)
	town_hud.opened.connect(_open_todo)
	town_hud.event_opened.connect(_open_event)
	town_hud.ended.connect(_on_town_day_ended)
	forge_desk.changed.connect(_show_day)
	forge_desk.closed.connect(_close_windows)
	hospital_desk.changed.connect(_show_day)
	hospital_desk.closed.connect(_close_windows)
	lab_desk.closed.connect(_close_windows)
	site_desk.changed.connect(_show_day)
	site_desk.closed.connect(_close_windows)
	office.book_opened.connect(_open_roster_book)
	office.book.set_ready(true)
	roster_book.changed.connect(_show_day)
	roster_book.closed.connect(_close_windows)
	graveyard.closed.connect(_close_windows)
	office.pen_opened.connect(_open_trade_desk)
	office.pen.set_ready(true)
	trade_desk.changed.connect(_show_day)
	trade_desk.closed.connect(_close_windows)
	office.compass_opened.connect(_open_scout_desk)
	office.papers_opened.connect(_open_papers)
	scout_desk.mission_sent.connect(_on_mission_sent)
	scout_desk.closed.connect(_close_windows)
	day_paper.closed.connect(_on_paper_closed)
	keep_bar.max_value = BATTLE.keep_max_hp
	start_run()


func _process(_delta: float) -> void:
	keep_bar.value = battle_view.sim.keep_hp if battle_view.visible else state.keep_hp


func start_run() -> void:
	state = RunState.new(RULES, BATTLE.keep_max_hp, randi(), VILLAGE, MORALE, GROWTH, TRAINING, INN)
	state.scouts_returned.connect(_on_scouts_returned)
	state.begin_prep()
	placement.board.roster = state.roster
	placement.board.training = state.training
	placement.board.defenses = state.forge.defenses
	# 지난 판에 놓은 방어시설을 치운다. 유닛은 setup()이 치운다
	for zone: Zone in placement.board.zones:
		for defense: Defense in zone.defenses.duplicate():
			zone.remove_defense(defense)
	battle_view.roster = state.roster
	placement.setup(state.start_units(), state.wave)
	_open_prep()


func _on_battle_started(zones: Array[Zone], wave: WaveData) -> void:
	# 왕의 건물 쪽을 보다가 시작해도 싸움이 보이게 한다
	camera.look_at_wall()
	# 떠난 병사는 나오지 않고 바뀐 능력치로 싸우도록, 전투를 만들기 전에 정한다
	var spirit: MoraleEvent = state.start_battle(placement.board.all_units(), placement.board.placed_units() + placement.board.crew())
	if spirit != null:
		placement.board.dismiss(spirit.deserters)
	battle_view.start(zones, wave, randi(), state.keep_hp, state.builders.keeper.wall)
	state.roster.start_battle(battle_view.sim)
	_tell_events(wave, spirit)
	_reward_seed = randi()


## 이번 전투에 생긴 이벤트를 알린다. spirit: 사기 때문에 생긴 일. 없으면 null
func _tell_events(wave: WaveData, spirit: MoraleEvent = null) -> void:
	notice.clear()
	if wave.is_mixed():
		var names: Array = wave.kinds().map(func(enemy: UnitData) -> String: return enemy.display_name)
		notice.tell("두 유형의 적이 섞여서 몰려옵니다: %s" % ", ".join(names), false)
	if state.is_betrayed:
		notice.tell("추방한 첩자가 적을 더 데려왔습니다", false)
	if spirit == null:
		return
	notice.tell(_spirit_text(spirit), spirit.kind == MoraleEvent.Kind.HIGH)
	if not spirit.deserters.is_empty():
		# 돌아오지 않으므로 전투가 끝난 뒤에도 볼 수 있게 남긴다
		_record("탈영병", _spirit_text(spirit), Letter.Kind.NEWS, "%d웨이브 전투" % state.wave_number)


static func _spirit_text(spirit: MoraleEvent) -> String:
	if spirit.kind == MoraleEvent.Kind.DESERTERS:
		return "사기가 낮아 병사 %d명이 떠났습니다: %s" % [spirit.deserters.size(), ScoutPaper.count_names(spirit.deserters)]
	# 비율인 내구력은 다른 화면처럼 퍼센트로 적는다
	var is_percent: bool = spirit.add == 0.0 or spirit.stat == &"toughness"
	var amount: String = "%d%%" % roundi(absf(spirit.rate + spirit.add) * 100.0) if is_percent else "%d" % roundi(absf(spirit.add))
	var title: String = "공격 속도" if spirit.stat == &"cooldown" else DayPaper.STAT_NAMES[spirit.stat]
	if spirit.kind == MoraleEvent.Kind.HIGH:
		return "사기가 드높습니다. 이번 전투 동안 %s +%s" % [title, amount]
	return "병사들이 겁먹었습니다. 이번 전투 동안 %s -%s" % [title, amount]


func _on_battle_closed() -> void:
	notice.clear()
	if battle_view.sim.result == Combat.Result.WIN:
		_next_wave()
	else:
		_show_over()


## 살아남은 유닛은 자리를 지키고, 새 유닛은 대기 목록으로 온다.
func _next_wave() -> void:
	var alive: Array[bool] = battle_view.placed_alive()
	var board: PlacementBoard = placement.board
	# 보상과 쓰러진 유닛은 배치에서 빼기 전에, 잃은 시설은 뺀 뒤에 안다
	var news: String = _reward_text(_reward())
	var trained: Dictionary[UnitData, float] = state.training.finish_battle(state.roster.finish_battle(battle_view.sim))
	if not trained.is_empty():
		news += "\n훈련하다 싸운 유닛: %s" % ", ".join(trained.keys().map(func(unit: UnitData) -> String: return "%s 경험치 +%d" % [unit.display_name, roundi(trained[unit])]))
	# 보상은 막아 낸 웨이브의 번호로 정하므로 번호가 올라가기 전에 받는다
	var dead: Array[UnitData] = state.clean_up(battle_view.sim, board.zones, alive)
	if not state.lost_defenses.is_empty():
		news += "\n잃거나 쓴 방어시설: %s" % _count_defenses(state.lost_defenses)
	_record("%d웨이브를 막아 냄" % state.wave_number, news, Letter.Kind.WAVE, "%d웨이브 전투" % state.wave_number)
	state.take_reward(_reward(), dead, alive.size() + battle_view.sim.crews.size())
	state.builders.keeper.after_battle(battle_view.sim.wall)
	if battle_view.sim.was_breached or battle_view.sim.was_keep_hit:
		state.village.trample_fields(battle_view.sim.was_keep_hit)
	state.clear_wave(battle_view.sim.keep_hp)
	board.refill(board.waiting)
	state.begin_prep(_soldiers())
	placement.show_wave(state.wave)
	_open_prep()


static func _count_defenses(defenses: Array[Defense]) -> String:
	var counts: Dictionary[String, int] = {}
	for defense: Defense in defenses:
		counts[defense.data.display_name] = counts.get(defense.data.display_name, 0) + 1
	return ", ".join(counts.keys().map(func(title: String) -> String: return "%s %d" % [title, counts[title]]))


func _record(title: String, text: String, kind: Letter.Kind, when: String = "") -> void:
	var letter: Letter = Letter.new(title, text)
	letter.kind = kind
	state.record(letter, when)


func _reward() -> WaveReward:
	return WaveReward.of(REWARDS, state.wave, state.wave_number, battle_view.sim.dropped_items, _reward_seed, state.morale)


func _reward_text(reward: WaveReward) -> String:
	var gains: PackedStringArray = ["금화 +%d   이주민 +%d" % [reward.gold, reward.people]]
	var materials: Dictionary[String, int] = {"뼈": reward.bone, "철": reward.iron, "점액": reward.slime}
	for material: String in materials:
		if materials[material] > 0:
			gains.append("%s +%d" % [material, materials[material]])
	var lines: PackedStringArray = ["   ".join(gains)]
	if not reward.items.is_empty():
		var names: PackedStringArray = []
		for item: ItemData in reward.items:
			names.append(item.display_name)
		lines.append("장비: %s" % ", ".join(names))
	if battle_view.sim.was_keep_hit:
		lines.append("적이 왕의 건물까지 와서 모든 밭의 단계가 %d씩 내려감" % VILLAGE.trample_drop)
	elif battle_view.sim.was_breached:
		lines.append("적이 성벽 안으로 들어와 밭 절반의 단계가 %d씩 내려감" % VILLAGE.trample_drop)
	lines.append(_fallen_text())
	return "\n".join(lines)


## 이번 전투에서 쓰러진 유닛. 배치에서 빼기 전에 부른다
func _fallen_text() -> String:
	var alive: Array[bool] = battle_view.placed_alive()
	var placed: Array[UnitData] = placement.board.placed_units()
	var fallen: Array[UnitData] = []
	for i: int in alive.size():
		if not alive[i]:
			fallen.append(placed[i])
	fallen.append_array(RunState.dead_crew(battle_view.sim))
	return "잃은 유닛: %s" % ScoutPaper.count_names(fallen)


## 준비 첫날의 화면. 배치 화면은 준비가 끝나면 연다.
func _open_prep() -> void:
	_unread_reports.clear()
	_has_met_guests = false
	over_panel.hide()
	placement.close()
	_close_windows()
	_show_town(false)
	town_hud.new_day()
	_show_day()
	wave_label.text = "웨이브 %d" % state.wave_number
	record_label.text = "최고 기록 %d" % record.waves


func _on_day_ended() -> void:
	var food: int = state.village.food
	var people: int = state.village.people
	state.end_day(_soldiers())
	town_hud.new_day()
	day_paper.write(state.training_results, [food, state.village.food], [people, state.village.people], state.income)
	_record("하루 보고", day_paper.text(), Letter.Kind.DAY)
	placement.board.refill(placement.board.waiting + state.joined)
	# 전투로 바로 넘어가는 날에도, 전날 끝난 일이 전장에 보이게 한다
	_show_day()
	# 병종을 고를 농부가 있으면 고른 뒤에 배치 화면으로 간다
	if state.days_left() > 0 or not state.training.ready_places().is_empty():
		_show_town(true)
		town.fade_in()
	else:
		_open_placement(false)
	cover.show()
	day_paper.open()


func _open_placement(is_planning: bool) -> void:
	office.hide()
	town.hide()
	battlefield.show()
	# 집무실에서 마우스가 화면 끝에 닿아 움직인 카메라를 되돌린다
	camera.look_at_wall()
	placement.open(is_planning)


func _show_day() -> void:
	var news: PackedStringArray = []
	if state.inn.is_free:
		news.append("여관에서 첫 정예를 공짜로 데려올 수 있음")
	for kind: Buildings.Kind in state.sites.sites.keys() + [Buildings.Kind.HOSPITAL, Buildings.Kind.LAB]:
		if kind not in state.buildings.locked and not state.buildings.is_built(kind) and kind not in state.builders.building:
			news.append("%s%s 지을 수 있음" % [Buildings.NAMES[kind], "를" if kind == Buildings.Kind.LAB else "을"])
	office.show_day(state.day, state.days_left(), state.jobs, "\n".join(news))
	# 웨이브 전에 돌아올 수 없는 날에는 정찰을 보내지 않는다
	office.compass.set_ready(state.days_left() > 1, "늦음")
	var unread: int = state.letters.size() + _unread_reports.size()
	office.papers.set_ready(unread > 0 or not state.past_letters.is_empty(), "없음")
	office.papers.badge = unread
	office.asks_first = not state.letters.is_empty()
	town_hud.show_day(_todo_notes(), _news())
	village_panel.show_village(state, _soldiers())
	town.show_town(state.town, _soldiers(), state.training, state.inn.is_free, state.sites, state.graves.size(), state.hospital, state.studying().size(), state.lab.mages().size())
	battlefield.show_town(town.spots, town.sites, state.village)
	town_hud.show_state(state, _soldiers())
	battlefield.cover.show_wall(state.builders.keeper.wall)
	placement.show_news(ScoutPaper.all_news(state.reports))


## 훈련소나 건설소, 벌목장 같은 곳에 있어서 정찰을 보낼 수 없는 유닛인지
func _is_busy(unit: UnitData) -> bool:
	return not state.where_is(unit).is_empty()


## 오늘 아직 할 수 있는 일과 그 설명. 뜨는 때는 docs/town-ui.md 3번의 표를 따른다
func _todo_notes() -> Dictionary[TownTodo.Kind, String]:
	var notes: Dictionary[TownTodo.Kind, String] = {}
	# 손님은 웨이브마다 첫날에 새로 온다
	if state.day == 1 and not _has_met_guests and not state.inn.guests.is_empty():
		notes[TownTodo.Kind.INN] = "새 손님 %d명" % state.inn.guests.size()
	if not state.training.ready_places().is_empty():
		notes[TownTodo.Kind.TRAINING] = "병종을 고를 농부 %d명" % state.training.ready_places().size()
	elif _can_train_more():
		notes[TownTodo.Kind.TRAINING] = "훈련 자리 %d개" % state.training.free_places()
	if not state.has_scouted and state.can_scout() and state.days_left() > 1 and not placement.board.scout_units(_is_busy).is_empty():
		notes[TownTodo.Kind.SCOUT] = "보낼 수 있음"
	if state.buildings.is_built(Buildings.Kind.FORGE):
		var smiths: int = state.builders.crew.at(Crafter.Skill.SMITH).size()
		if state.forge.rules.items.any(func(item: ItemData) -> bool: return state.forge.can_make(item, smiths)) or state.forge.rules.defenses.any(func(data: DefenseData) -> bool: return state.forge.can_make_defense(data, smiths)):
			notes[TownTodo.Kind.FORGE] = "만들 수 있음"
	if state.builders.has_work():
		notes[TownTodo.Kind.BUILDER] = "쉬는 인부 %d명" % state.builders.idle()
	return notes


## 읽지 않은 서류마다 하나. 이벤트가 먼저이고 정찰 보고가 뒤다. 만나고 나온 상인은 떠날 때까지 맨 뒤에 남는다
func _news() -> Array[TownNews]:
	var news: Array[TownNews] = []
	for letter: Letter in state.letters:
		if not _is_peddler_letter(letter):
			news.append(TownNews.new(letter, letter.title, letter.picture))
	for report: ScoutReport in _unread_reports:
		news.append(TownNews.new(report, "정찰 보고", Letter.Picture.REPORT))
	if state.peddler != null:
		news.append(TownNews.new(state.peddler, "떠돌이 상인", Letter.Picture.PEDDLER, "오늘만 머무름"))
	return news


## 서류나 일지의 기록 하나에 어울리는 그림
static func look_of(letter: Letter) -> TownIcon.Look:
	match letter.kind:
		Letter.Kind.SCOUT:
			return TownIcon.Look.REPORT
		Letter.Kind.DAY:
			return TownIcon.Look.PAPERS
		Letter.Kind.WAVE:
			return TownIcon.Look.TRAINING
	if letter.event != null:
		return EVENT_LOOKS.get(letter.event.kind, TownIcon.Look.NEWS)
	if letter.stranger != null:
		return TownIcon.Look.STRANGER
	return TownIcon.Look.ANGER if letter.morale < 0.0 else TownIcon.Look.NEWS


## 훈련 자리가 남아 있고, 넣을 수 있는 농부나 유닛이 있는지
func _can_train_more() -> bool:
	return state.training.can_add_farmer() or placement.board.all_units().any(func(unit: UnitData) -> bool: return not _is_busy(unit) and state.training.can_train(unit))


## 식량을 먹는 병사. 정찰을 나가 있는 유닛, 훈련소의 농부, 기술자도 센다
func _soldiers() -> int:
	return placement.board.unit_count() + state.scouts_out() + state.training.farmers() + state.builders.crew.eaters()


func _open_training_desk() -> void:
	cover.show()
	training_desk.open(state, placement.board.all_units().filter(func(unit: UnitData) -> bool: return not state.builders.crew.has(unit) and not state.sites.has(unit) and not state.hospital.has(unit)))


## 새로 된 병사는 바로 대기 목록으로 온다.
func _on_graduated(unit: UnitData) -> void:
	var fresh: Array[UnitData] = [unit]
	placement.board.refill(placement.board.waiting + fresh)
	_show_day()
	if state.days_left() <= 0 and state.training.ready_places().is_empty():
		_on_training_closed()


## 웨이브 직전에 병종을 고르러 열었으면, 닫을 때 배치 화면으로 간다.
func _on_training_closed() -> void:
	_close_windows()
	if state.days_left() <= 0:
		_open_placement(false)


func _on_paper_closed() -> void:
	_close_windows()
	if state.days_left() <= 0 and not state.training.ready_places().is_empty():
		_open_training_desk()
		training_desk.ask_ready()


func _open_builder_desk() -> void:
	cover.show()
	builder_desk.open(state.builders, _elites(), state.where_is)


func _open_forge_desk() -> void:
	cover.show()
	forge_desk.open_forge(state, _elites(), placement.board.all_units().filter(func(unit: UnitData) -> bool: return unit.is_elite))


## 정찰을 나간 정예까지 모두
func _elites() -> Array[UnitData]:
	var elites: Array[UnitData] = []
	for soldier: Soldier in state.roster.all():
		if soldier.unit.is_elite:
			elites.append(soldier.unit)
	return elites


func _open_building(kind: Buildings.Kind) -> void:
	match kind:
		Buildings.Kind.TRAINING:
			_open_training_desk()
		Buildings.Kind.BUILDER:
			_open_builder_desk()
		Buildings.Kind.FORGE:
			_open_forge_desk()
		Buildings.Kind.GRAVE:
			cover.show()
			graveyard.open(state.graves)
		Buildings.Kind.INN:
			cover.show()
			inn_desk.open(state.inn, state.village)
			_has_met_guests = true
			_show_day()
		Buildings.Kind.LUMBER, Buildings.Kind.MINE:
			cover.show()
			site_desk.open(state, kind)
		Buildings.Kind.HOSPITAL:
			cover.show()
			hospital_desk.open(state)
		Buildings.Kind.LAB:
			cover.show()
			lab_desk.open(state)


## 데려온 정예는 바로 대기 목록으로 온다.
func _on_guest_hired(guest: UnitData) -> void:
	var elite: UnitData = state.hire_guest(guest)
	if elite != null:
		var joined: Array[UnitData] = [elite]
		placement.board.refill(placement.board.waiting + joined)
		_show_day()
	inn_desk.refresh()


func _on_plan_picked(plan: BuildPlan) -> void:
	_close_windows()
	town.start_placing(plan)


func _on_building_placed(plan: BuildPlan, at: Vector2) -> void:
	var job: DayJob = state.town.build(plan, at)
	if job != null:
		_on_job_started(job)


func _open_wall(cell: int) -> void:
	cover.show()
	work_note.open_repair(state.builders, cell)


func _open_fix(defense: Defense) -> void:
	_close_windows()
	cover.show()
	work_note.open_fix(state.builders, defense)


func _on_job_started(job: DayJob) -> void:
	state.jobs.append(job)
	_show_day()


func _open_roster_book() -> void:
	cover.show()
	roster_book.open(state)


func _open_trade_desk() -> void:
	cover.show()
	trade_desk.open(state)


func _open_scout_desk() -> void:
	cover.show()
	scout_desk.open(placement.board.scout_units(_is_busy), state.roster, state.days_left(), state.scout_days_left())


func _on_mission_sent(mission: ScoutMission) -> void:
	if not state.can_scout():
		return
	var board: PlacementBoard = placement.board
	board.call_back(mission.squad)
	if mission.leave(board.waiting):
		state.send_scouts(mission)
	board.refill(board.waiting)
	_close_windows()
	_show_day()


func _on_scouts_returned(report: ScoutReport) -> void:
	placement.board.refill(placement.board.waiting + report.survivors)
	_unread_reports.append(report)


## 활동 일지를 연다. 읽기만 하는 서류와 정찰 보고는 모두 읽은 것이 되고, 고를 것만 남는다.
func _open_papers() -> void:
	_close_windows()
	cover.show()
	_unread_reports.clear()
	journal.open(state)
	_show_day()


## 와 있는 떠돌이 상인을 만난다.
func _open_peddler(is_from_journal: bool) -> void:
	_close_windows()
	_is_from_journal = is_from_journal
	cover.show()
	peddler_desk.open(state.peddler, state.village)


func _open_glossary() -> void:
	glossary.open()


func _is_peddler_letter(letter: Letter) -> bool:
	return letter.event != null and letter.event.kind == TownEvent.Kind.PEDDLER


func _on_offer_bought(index: int) -> void:
	state.buy_offer(index)
	_show_day()
	peddler_desk.refresh()


func _on_peddler_closed() -> void:
	_close_windows()
	if _is_from_journal:
		_open_papers()


## 할 일 버튼이 데려간 곳에서 그 창을 연다.
func _open_todo(kind: TownTodo.Kind) -> void:
	match kind:
		TownTodo.Kind.SCOUT:
			_open_scout_desk()
		_:
			_open_building(TownHud.PLACES[kind])


## 집무실로 가서 일지를 연다. 상인만 바로 만난다.
func _open_event(news: TownNews) -> void:
	_show_town(false)
	if news.source is Peddler and news.source == state.peddler:
		_open_peddler(false)
	else:
		_open_papers()


## 마을에서 하루를 보낸다. 집무실의 촛불이 꺼지는 것을 잠깐 보여준다.
func _on_town_day_ended() -> void:
	_show_town(false)
	if office.asks_first:
		_on_end_asked()
	else:
		office.end_day(true)


func _on_letter_answered(letter: Letter, choice: int) -> void:
	state.choose(choice, letter)
	_show_day()
	journal.refresh()


## 하루를 끝내려 하는데 읽지 않은 이벤트가 있다. 그대로 끝내면 이벤트는 사라지고 이주민은 떠난다.
## 빈 훈련 자리는 마을의 할 일 버튼이 알려 주므로 묻지 않는다.
func _on_end_asked() -> void:
	var warning: Letter = Letter.new("읽지 않은 이벤트 %d개" % state.letters.size(), "지금 하루를 끝내면 이벤트가 사라집니다.")
	if state.letters.any(func(letter: Letter) -> bool: return letter.event != null and letter.event.has_choice()):
		warning.text += "\n찾아온 이주민도 떠납니다."
	if state.letters.any(func(letter: Letter) -> bool: return letter.stranger != null and letter.default_choice == Stranger.Action.IGNORE):
		warning.text += "\n눈에 띄는 이주민은 모른 척합니다."
	if state.letters.any(func(letter: Letter) -> bool: return letter.asks_sentence):
		warning.text += "\n자백한 첩자는 추방합니다."
	if state.letters.any(_is_peddler_letter):
		warning.text += "\n떠돌이 상인도 떠납니다."
	warning.choices = ["이벤트 읽기", "그냥 끝내기"]
	cover.show()
	end_warning.open(warning)


## 첫 단추는 읽으러 가고, 둘째 단추는 그대로 끝낸다.
func _on_end_answered(goes_there: bool) -> void:
	_close_windows()
	if goes_there:
		_open_papers()
		return
	state.skip_letters()
	_show_day()
	office.end_day()


func _close_windows() -> void:
	cover.hide()
	scout_desk.hide()
	day_paper.hide()
	trade_desk.hide()
	site_desk.hide()
	forge_desk.hide()
	hospital_desk.hide()
	lab_desk.hide()
	journal.hide()
	peddler_desk.hide()
	end_warning.hide()
	roster_book.hide()
	graveyard.hide()
	builder_desk.hide()
	training_desk.hide()
	work_note.hide()
	inn_desk.hide()


## 마을과 집무실 가운데 하나만 보여준다.
func _show_town(is_town: bool) -> void:
	if is_town:
		town.look_at_gate()
	town.visible = is_town
	office.visible = not is_town
	# 마을과 집무실에 가려져 있는 동안에는 전장을 그리지 않는다
	battlefield.hide()


func _show_over() -> void:
	var is_new: bool = record.submit(state.cleared())
	var reason: String = "왕의 건물이 함락되었습니다" if battle_view.sim.keep_hp <= 0.0 else "시간 안에 막지 못했습니다"
	over_label.text = "%s\n막아 낸 웨이브: %d%s\n%s" % [reason, state.cleared(), "\n최고 기록!" if is_new else "", _fallen_text()]
	record_label.text = "최고 기록 %d" % record.waves
	state.keep_hp = battle_view.sim.keep_hp
	over_panel.show()
