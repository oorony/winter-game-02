class_name BalanceTable
extends Node
## 난이도 표 (이슈 #11). 화면 없이 배치 × 적마다 여러 판을 돌려, 맞는 전략이 정말 이기는지 표로 보여준다.
## 실행: godot_console --headless --path . res://tests/balance/balance_table.tscn
## 판 수와 웨이브 한도 바꾸기: 끝에 -- runs=5 waves=15

const RULES: RunRules = preload("res://data/run_rules.tres")
const BATTLE: BattleConfig = preload("res://data/battle.tres")
const PLACEMENT: PackedScene = preload("res://scenes/placement/placement.tscn")

## 성벽 칸을 채우는 순서. SPREAD는 덜 찬 칸부터, CENTER는 성문 위부터
enum Wall { SPREAD, CENTER }

const WALL_ORDER: Array[int] = [5, 4, 6, 3, 7, 2, 8, 1, 9, 0, 10]
const GATE: int = 11
const KEEP: int = 12

## 배치. fronts: 근접(전사 포함)이 갈 구역 (여러 곳이면 덜 찬 곳부터). 비어 있으면 성벽 위
## ranged_front: 원거리도 fronts에 놓는지
const PLANS: Dictionary[String, Dictionary] = {
	"성문 앞, 성벽에 고르게": {"fronts": [GATE], "wall": Wall.SPREAD},
	"성문 앞, 성벽 가운데": {"fronts": [GATE], "wall": Wall.CENTER},
	"성문 앞과 왕의 건물 앞에 반씩": {"fronts": [GATE, KEEP], "wall": Wall.SPREAD},
	"왕의 건물 앞, 성벽에 고르게": {"fronts": [KEEP], "wall": Wall.SPREAD},
	"모두 성문 앞": {"fronts": [GATE], "wall": Wall.SPREAD, "ranged_front": true},
	"모두 성벽 위": {"fronts": [], "wall": Wall.SPREAD},
}

## 배치마다 적마다 몇 판
@export var runs: int = 3
## 이 웨이브까지 막으면 멈춘다
@export var max_waves: int = 12
## 그 적에게 가장 좋은 배치의 이 비율 이상을 막으면 통하는 배치로 센다
@export_range(0.0, 1.0) var good_rate: float = 0.8
## 웨이브 하나의 목표 시간 (초, planning.md 5번)
@export var wave_seconds: Vector2 = Vector2(60.0, 90.0)

## 나눠 띄운 Godot이 결과를 돌려줄 때 줄 앞에 붙이는 표시
const RESULT_MARK: String = "RESULT "

var _jobs: Array[Dictionary] = []


func _ready() -> void:
	var part: int = -1
	var parts: int = maxi(OS.get_processor_count(), 1)
	for argument: String in OS.get_cmdline_user_args():
		var value: int = argument.get_slice("=", 1).to_int()
		match argument.get_slice("=", 0):
			"runs":
				runs = maxi(value, 1)
			"waves":
				max_waves = maxi(value, 1)
			"part":
				part = value
			"parts":
				parts = maxi(value, 1)
	for kind: WaveEntry in RULES.enemies:
		for plan: String in PLANS:
			for i: int in runs:
				_jobs.append({"plan": plan, "kind": kind, "seed": i + 1})
	if part >= 0:
		_play_part(part, parts)
		get_tree().quit()
		return
	var started: int = Time.get_ticks_msec()
	var finished: int = _run_parts(parts)
	if finished == _jobs.size():
		print(report(_jobs, max_waves, good_rate, wave_seconds))
		@warning_ignore("integer_division")
		print("\n%d판, %d초 걸림" % [_jobs.size(), (Time.get_ticks_msec() - started) / 1000])
	else:
		push_error("%d판 가운데 %d판만 끝나서 표를 만들지 않음" % [_jobs.size(), finished])
	get_tree().quit(0 if finished == _jobs.size() else 1)


## 같은 씬을 CPU 코어 수만큼 따로 띄워 나눠 돌리고, 결과가 온 판의 수를 돌려준다.
## 한 Godot 안에서 스레드로 나누면 같은 데이터를 두고 서로 기다려 오히려 느려진다.
func _run_parts(parts: int) -> int:
	var threads: Array[Thread] = []
	for part: int in parts:
		var thread: Thread = Thread.new()
		thread.start(_launch.bind(PackedStringArray([
			"--headless", "--path", ProjectSettings.globalize_path("res://"), scene_file_path,
			"--", "runs=%d" % runs, "waves=%d" % max_waves, "part=%d" % part, "parts=%d" % parts,
		])))
		threads.append(thread)
	var finished: int = 0
	for thread: Thread in threads:
		for line: String in str(thread.wait_to_finish()).split("\n"):
			if line.begins_with(RESULT_MARK):
				var result: Dictionary = JSON.parse_string(line.trim_prefix(RESULT_MARK))
				_jobs[int(result["job"])].merge({"cleared": int(result["cleared"]), "seconds": result["seconds"]})
				finished += 1
	return finished


static func _launch(arguments: PackedStringArray) -> String:
	var output: Array = []
	OS.execute(OS.get_executable_path(), arguments, output)
	return "".join(output)


## 맡은 판만 돌리고 결과를 한 줄씩 출력한다.
func _play_part(part: int, parts: int) -> void:
	var zones: Array[Zone] = screen_zones(self)
	for index: int in range(part, _jobs.size(), parts):
		var job: Dictionary = _jobs[index]
		var result: Dictionary = play(zones, job["plan"], job["kind"], job["seed"], max_waves)
		result["job"] = index
		print(RESULT_MARK + JSON.stringify(result))


## 배치 화면이 쓰는 구역. 자리가 바뀌어도 따로 고치지 않게 화면에서 읽는다.
static func screen_zones(parent: Node) -> Array[Zone]:
	var screen: Placement = PLACEMENT.instantiate()
	parent.add_child(screen)
	var zones: Array[Zone] = empty_copy(screen.board.zones)
	parent.remove_child(screen)
	screen.free()
	return zones


static func empty_copy(zones: Array[Zone]) -> Array[Zone]:
	var copies: Array[Zone] = []
	for zone: Zone in zones:
		var copy: Zone = Zone.new()
		copy.kind = zone.kind
		copy.rect = zone.rect
		copies.append(copy)
	return copies


## 한 종류의 적만 나오는 한 판. {"cleared": 막은 웨이브 수, "seconds": 막은 웨이브마다 걸린 시간}
static func play(screen: Array[Zone], plan: String, kind: WaveEntry, random_seed: int, waves: int) -> Dictionary:
	var rules: RunRules = RULES.duplicate()
	rules.enemies = [kind]
	var state: RunState = RunState.new(rules, BATTLE.keep_max_hp, random_seed)
	var zones: Array[Zone] = empty_copy(screen)
	var waiting: Array[UnitData] = state.start_units()
	var seconds: Array[float] = []
	while state.cleared() < waves:
		waiting = place(zones, waiting, plan)
		var sim: BattleSim = BattleSim.new()
		sim.setup(zones, state.make_wave(), random_seed * 1000 + state.wave_number)
		sim.keep_hp = state.keep_hp
		var placed: Array[BattleUnit] = sim.units.duplicate()
		var steps: int = 0
		while sim.result == Combat.Result.RUNNING:
			sim.step()
			steps += 1
		if sim.result != Combat.Result.WIN:
			break
		seconds.append(steps * BattleSim.TICK)
		var alive: Array[bool] = []
		for unit: BattleUnit in placed:
			alive.append(unit.hp > 0.0)
		var left: Array[Array] = RunState.survivors(zones, alive)
		for i: int in zones.size():
			zones[i].units.assign(left[i])
		state.clear_wave(sim.keep_hp)
		waiting.append_array(state.reinforcements())
	return {"cleared": state.cleared(), "seconds": seconds}


## 배치대로 놓고, 자리가 없어 남은 유닛을 돌려준다.
static func place(zones: Array[Zone], units: Array[UnitData], plan: String) -> Array[UnitData]:
	var left: Array[UnitData] = []
	for unit: UnitData in units:
		var placed: bool = false
		for index: int in _order(zones, unit, PLANS[plan]):
			if zones[index].add(unit):
				placed = true
				break
		if not placed:
			left.append(unit)
	return left


## 이 유닛을 놓아 볼 구역의 순서
static func _order(zones: Array[Zone], unit: UnitData, plan: Dictionary) -> Array:
	var emptier: Callable = func(a: int, b: int) -> bool:
		return a < b if zones[a].used_slots() == zones[b].used_slots() else zones[a].used_slots() < zones[b].used_slots()
	var fronts: Array = plan["fronts"].duplicate()
	fronts.sort_custom(emptier)
	var wall: Array = WALL_ORDER.duplicate()
	if plan["wall"] == Wall.SPREAD:
		wall.sort_custom(emptier)
	if _is_ranged(unit) and not plan.get("ranged_front", false):
		return wall
	return fronts if not fronts.is_empty() else wall


## 사거리가 일반 원거리의 절반을 넘으면 원거리로 본다 (마법사 포함)
static func _is_ranged(unit: UnitData) -> bool:
	var limit: float = RULES.ranged.skills[0].attack_range / 2.0
	return unit.skills.any(func(skill: SkillData) -> bool: return skill.attack_range > limit)


## 결과를 PR에 붙일 수 있는 표와 판정으로 만든다.
static func report(jobs: Array[Dictionary], waves: int, rate: float, goal: Vector2) -> String:
	var enemies: Array[String] = []
	var plans: Array[String] = []
	var cells: Dictionary[String, Dictionary] = {}
	for job: Dictionary in jobs:
		var enemy: String = job["kind"].enemy.display_name
		if enemy not in enemies:
			enemies.append(enemy)
		if job["plan"] not in plans:
			plans.append(job["plan"])
		var cell: Dictionary = cells.get_or_add(enemy + "/" + job["plan"], {"cleared": [], "seconds": []})
		cell["cleared"].append(job["cleared"])
		cell["seconds"].append_array(job["seconds"])

	var good: Dictionary[String, Array] = {}
	for enemy: String in enemies:
		good[enemy] = good_plans(plans, plans.map(func(plan: String) -> float: return _mean(cells[enemy + "/" + plan]["cleared"])), rate)

	var lines: PackedStringArray = ["막은 웨이브 (최대 %d) / 웨이브 하나의 평균 시간. **굵은 글씨** = 통하는 배치" % waves, ""]
	lines.append("| 배치 | %s |" % " | ".join(enemies))
	lines.append("|---|" + "---|".repeat(enemies.size()))
	for plan: String in plans:
		var row: PackedStringArray = []
		for enemy: String in enemies:
			var text: String = _cell_text(cells[enemy + "/" + plan])
			row.append("**%s**" % text if plan in good[enemy] else text)
		lines.append("| %s | %s |" % [plan, " | ".join(row)])

	lines.append("")
	for enemy: String in enemies:
		lines.append("- [%s] %s: 통하는 배치 %d가지 (2가지 이상이어야 함)" % ["x" if good[enemy].size() >= 2 else " ", enemy, good[enemy].size()])
	var universal: Array[String] = plans.filter(func(plan: String) -> bool:
		return enemies.all(func(enemy: String) -> bool: return plan in good[enemy]))
	lines.append("- [%s] 모든 적에게 통하는 만능 배치: %s" % ["x" if universal.is_empty() else " ", "없음" if universal.is_empty() else " / ".join(universal)])
	for enemy: String in enemies:
		var seconds: Array = []
		for plan: String in good[enemy]:
			seconds.append_array(cells[enemy + "/" + plan]["seconds"])
		var mean: float = _mean(seconds)
		lines.append("- [%s] %s: 통하는 배치에서 웨이브 하나에 평균 %d초 (%d~%d초여야 함)" % ["x" if mean >= goal.x and mean <= goal.y else " ", enemy, roundi(mean), roundi(goal.x), roundi(goal.y)])
	return "\n".join(lines)


## 가장 좋은 배치의 rate 이상을 막은 배치들. 하나도 못 막았으면 통하는 배치가 없다.
static func good_plans(plans: Array[String], cleared: Array, rate: float) -> Array[String]:
	var best: float = cleared.max()
	var good: Array[String] = []
	for i: int in plans.size():
		if best > 0.0 and cleared[i] >= best * rate:
			good.append(plans[i])
	return good


static func _cell_text(cell: Dictionary) -> String:
	var low: int = cell["cleared"].min()
	var high: int = cell["cleared"].max()
	var waves: String = str(low) if low == high else "%d~%d" % [low, high]
	return waves if cell["seconds"].is_empty() else "%s / %d초" % [waves, roundi(_mean(cell["seconds"]))]


static func _mean(values: Array) -> float:
	return 0.0 if values.is_empty() else values.reduce(func(sum: float, value: float) -> float: return sum + value, 0.0) / values.size()
