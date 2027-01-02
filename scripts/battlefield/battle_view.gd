class_name BattleView
extends Node2D
## BattleSim이 계산한 전투를 마을 그림 위에 그린다. 읽기만 하고 전투 결과는 절대 바꾸지 않는다.
## 일반 병사(SoldierArt), 그림이 있는 정예(EliteArt)와 적(EnemyArt)은 도트 그림이고, 그림이 아직 없는 정예와 적은 네모다.
## 자리는 모두 FieldSpot으로 바꾼다. 층의 순서는 Battlefield에 적혀 있다.

## 전투가 끝나고 플레이어가 돌아가기를 눌렀을 때
signal closed
## 웨이브를 막아서 승리가 보일 때 한 번. 받은 것을 reward_label에 적을 때 쓴다
signal won

## 유닛이 그려지는 층. 뒤에 있는 것부터: 성벽 밖과 구멍 안, 본성 뒤, 성벽 위, 성벽 안, 하늘
enum Layer { OUTSIDE, BEHIND_KEEP, ON_WALL, INSIDE, SKY }

## 땅의 유닛이 이보다 위(적진)에 있으면 성벽보다 뒤에 그린다 (전투의 y)
const INSIDE_Y: float = 1040.0
## 발이 이 사이에 있으면 성벽에 가려진다 (전투의 y)
const HIDDEN_FROM_Y: float = 750.0
## 버튼에 쓸 배속. 0은 정지
const SPEEDS: Dictionary[String, float] = {"정지": 0.0, "1배": 1.0, "2배": 2.0, "4배": 4.0}
## 마법은 계열마다 다른 색으로 보인다
const SCHOOL_COLORS: Dictionary[Combat.School, Color] = {
	Combat.School.FIRE: Color("ff8a2b"), Combat.School.ICE: Color("b8f0ff"),
	Combat.School.WATER: Color("2f7bff"), Combat.School.LIGHTNING: Color("ffe93b"), Combat.School.EARTH: Color("b07a3c"),
}
## 컴퓨터가 느려도 한 화면에 이보다 많이 계산하지 않는다. 대신 전투가 천천히 흐른다
const MAX_STEPS_PER_FRAME: int = 4
## 막고 있는 수: 비어 있는 칸, 찬 칸, 모두 찼을 때의 칸
const BLOCK_EMPTY: Color = Color("1a1a1a")
const BLOCK_USED: Color = Color("ffe600")
const BLOCK_FULL: Color = Color("ff7a00")
const HP_COLOR: Color = Color("57d957")
const MANA_COLOR: Color = Color("3fa9ff")
const SKILL_COLOR: Color = Color("ffd84d")
## 화살의 색과, 어느 바탕에서도 보이게 두르는 색
const ARROW_COLOR: Color = Color("fff1cf")
const SHOT_EDGE: Color = Color("1a1a1a")
const PICKED_COLOR: Color = Color(1.0, 0.85, 0.2)
## 투석기의 바위가 높이 떠오르는 정도와, 떨어진 자리에 보이는 범위의 색
const LOB_HEIGHT: float = 150.0
const BLAST_COLOR: Color = Color("ffb04d")
## 시설에 탄 병사는 시설의 뒤쪽에, 이만큼만 겹치게 비켜 그린다 (px)
const CREW_OVERLAP: float = 16.0
const SHADOW_COLOR: Color = Color(0.0, 0.0, 0.0, 0.4)
## 유닛 둘레의 이만큼까지는 눌러도 고른 것으로 본다 (px)
const PICK_MARGIN: float = 8.0
## 능력치 창이 화면 끝에서 떨어진 거리. 오른쪽 위의 웨이브 표시를 가리지 않게 내린다
const INFO_MARGIN: Vector2 = Vector2(24.0, 56.0)
## 때린 유닛의 몸이 앞으로 실렸다가 제자리로 돌아오는 시간 (초)
const LEAN_BACK: float = 0.17
## 이보다 오래 멈추는 묵직한 공격은, 멈춘 동안 때린 유닛도 잘게 떨린다 (초)와 떨리는 간격
const SHAKE_STOP: float = 0.09
const SHAKE_GAP: float = 0.02
## 때리는 순간의 그림이 없는 유닛과 시설에게 맞았을 때, 맞은 적이 멈칫하는 시간 (초)
const PLAIN_STOP: float = 0.05

## 성벽 밖의 유닛을 그리는 곳. 정면 성벽보다 뒤에 있다
@export var outside: Node2D
## 본성에 가려진 유닛을 그리는 곳. 본성 덮개(KeepCover)보다 뒤에 있다
@export var behind_keep: Node2D
## 성벽의 모습과 가려진 유닛을 알려 줄 전장. 이 화면만 따로 열면 null
@export var battlefield: Battlefield
@export var ui: CanvasLayer
@export var speed_buttons: Container
@export var result_label: Label
@export var close_button: Button
@export var reward_label: Label
@export var unit_info: UnitInfo
@export var damage_board: DamageBoard

@export_group("모양")
## 공중의 유닛을 그림자에서 이만큼 띄워 그린다 (px)
@export var air_height: float = 46.0
## 나는 유닛이 성벽에 이만큼 가까워지면 성벽 위로 오르기 시작하고, 넘어가면 다시 내려온다 (px)
@export var climb_distance: float = 250.0
## 1자리 유닛의 크기. 자리가 늘면 넓이도 그만큼 커진다
@export var unit_size: Vector2 = Vector2(22.0, 32.0)
@export var ally_color: Color = Color("4da3ff")
@export var enemy_color: Color = Color("ff3b30")
## 적의 그림만 이만큼 흩뜨린다 (px). 전투에서 서로 겹치지 않으므로 0으로 둔다
@export var enemy_scatter: float = 0.0
## 공격과 성벽 효과가 보이는 시간 (초)
@export var effect_time: float = 0.25
## 스킬에 맞은 효과가 보이는 시간 (초). 평타와 구별되게 길게 둔다
@export var skill_time: float = 0.5
## 도발의 고리와 기름을 붓는 모습이 보이는 시간 (초)
@export var long_effect_time: float = 1.2
## 죽는 순간의 효과가 보이는 시간 (초). 놓치지 않게 공격보다 길게 둔다
@export var ally_death_time: float = 0.9
@export var enemy_death_time: float = 0.35
## 같은 곳에서 쓰러진 아군의 표시를 떼어 놓는 간격 (px)
@export var fallen_gap: float = 28.0
## 성벽이 무너져서 떨어지는 유닛이 땅에 닿기까지 걸리는 시간 (초)
@export var fall_time: float = 0.2

var sim: BattleSim
## 능력치 창에 레벨을 적을 때 본다. null이면 적지 않는다
var roster: Roster
var speed: float = 1.0
## 눌러서 능력치를 보는 중인 유닛. 없으면 null
var picked: BattleUnit
## 고른 유닛을 가리지 않도록 능력치 창을 반대쪽에 띄운다. 고를 때 한 번만 정한다
var _info_on_left: bool = true

## 상태 표시의 움직임에 쓰는 시간. 정지하면 함께 멈춘다
var _mark_time: float = 0.0
## 아직 계산하지 않은 시간. TICK이 모이면 step()을 한 번 부른다
var _pending: float = 0.0
## uid -> 바로 전 step에 그린 위치. 지금 위치와 이어서 부드럽게 움직인다
var _previous: Dictionary[int, Vector2] = {}
## 그림이 있는 병사의 uid -> 보고 있는 쪽, 지금까지 걸은 거리 (px)
var _ways: Dictionary[int, SoldierArt.Way] = {}
var _walked: Dictionary[int, float] = {}
## 그림이 있는 정예가 지금까지 때린 수. 공격 그림을 번갈아 쓰는 데 쓴다
var _blows: Dictionary[int, int] = {}
## 마지막 공격이 조준하는 스킬이었던 정예. 다음 평타까지 스킬의 그림을 쓴다
var _strong: Dictionary[int, bool] = {}
## 막 때리거나 쏜 유닛의 uid -> {"age": 지난 시간, "stop": 멈추는 시간, "push": 몸이 실리는 거리 (px)}. 전투의 자리는 그대로고 그림만 움직인다
var _leans: Dictionary[int, Dictionary] = {}
## 그림이 있는 적의 uid -> 마지막으로 맞은 것: {"age": 지난 시간, "stop": 멈칫하는 시간, "hurt": 맞는 동작, "side": 맞은 쪽}. 쓰러질 때도 이것을 본다
var _blows_taken: Dictionary[int, Dictionary] = {}
## 맞는 동작을 하고 있는 적의 uid -> 그 동작을 시작하게 한 것. 모양은 _blows_taken과 같다
var _hurts: Dictionary[int, Dictionary] = {}
## uid -> 성벽 위나 떨어지는 중인 유닛이 땅에서 떠 있는 높이 (px)
var _lifts: Dictionary[int, float] = {}
## 이번 전투에 나온 유닛. 쓰러진 유닛이 쏜 화살이 나중에 맞기도 해서 지우지 않는다
var _known: Dictionary[int, BattleUnit] = {}
## 날아가는 화살과 마법 -> 바로 전 step에 그린 위치
var _shots: Dictionary[Shot, Vector2] = {}
## 그림이 있는 정예가 쏜 화살이 떠난 곳. 몸의 가운데에서 잰 거리 (px)
var _muzzles: Dictionary[Shot, Vector2] = {}
## 보여주는 중인 효과: {"type": StringName, "age": float, ...}
var _effects: Array[Dictionary] = []
## 쓰러진 아군: {"at": 쓰러진 몸의 가운데, "mark": 표시를 그릴 곳, "size": 크기, "layer": 층, "cell": 성벽의 칸}. 그림이 있으면 "body"나 "mourn"도 있다. 전투가 끝날 때까지 남는다
var _fallen: Array[Dictionary] = []
## 시작할 때 배치되어 있던 아군. 구역 순서대로
var _placed: Array[BattleUnit] = []
## 방어시설에 탄 병사 -> 그 시설
var _posts: Dictionary[BattleUnit, BattleUnit] = {}
## 설오와 까치의 모습
var _magpies: MagpieView = MagpieView.new(self)
## 아군이 맞고 쓰러지는 모습과, 바스티안의 도발
var _reactions: ReactionView = ReactionView.new(self)
## 골렘의 모습
var _golems: GolemView = GolemView.new(self)
var _taunts: TauntView = TauntView.new(self)
## 약제사의 물약과 치료 표시
var _potions: PotionView = PotionView.new(self)


func _ready() -> void:
	outside.draw.connect(_draw_behind.bind(outside, Layer.OUTSIDE))
	behind_keep.draw.connect(_draw_behind.bind(behind_keep, Layer.BEHIND_KEEP))
	var group: ButtonGroup = ButtonGroup.new()
	for title: String in SPEEDS:
		var button: Button = Button.new()
		button.text = title
		button.toggle_mode = true
		button.button_group = group
		button.button_pressed = SPEEDS[title] == speed
		button.custom_minimum_size = Vector2(90.0, 60.0)
		button.add_theme_font_size_override(&"font_size", 32)
		button.pressed.connect(func() -> void: speed = SPEEDS[title])
		speed_buttons.add_child(button)
	close_button.pressed.connect(_close)
	_set_open(false)


## keep_hp: 왕의 건물이 이 체력으로 시작한다. 음수면 가득 찬 체력
## old_wall: 앞 전투의 성벽. null이면 멀쩡한 성벽
func start(zones: Array[Zone], wave: WaveData, random_seed: int = randi(), keep_hp: float = -1.0, old_wall: BattleWall = null) -> void:
	sim = BattleSim.new()
	sim.setup(zones, wave, random_seed, old_wall)
	if keep_hp >= 0.0:
		sim.keep_hp = keep_hp
	# 방어시설은 병사가 아니므로 죽은 수나 준 피해에 넣지 않는다
	_posts.clear()
	for body: BattleUnit in sim.defenses:
		if body.defense in sim.crews:
			_posts[sim.crews[body.defense]] = body
	_placed.assign(sim.units.filter(func(unit: BattleUnit) -> bool: return unit.defense == null))
	_pending = 0.0
	_previous.clear()
	_known.clear()
	_ways.clear()
	_walked.clear()
	_blows.clear()
	_strong.clear()
	_leans.clear()
	_blows_taken.clear()
	_hurts.clear()
	_lifts.clear()
	_shots.clear()
	_muzzles.clear()
	_effects.clear()
	_fallen.clear()
	_magpies.clear()
	_reactions.clear()
	_golems.clear()
	_golems.prepare(wave)
	_taunts.clear()
	_potions.clear()
	pick(null)
	damage_board.show_units(_placed, sim.defenses, _posts)
	result_label.text = ""
	reward_label.text = ""
	close_button.hide()
	_set_open(true)
	_redraw()


func _unhandled_input(event: InputEvent) -> void:
	var click: InputEventMouseButton = event as InputEventMouseButton
	if visible and sim != null and click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		pick(unit_at((make_input_local(click) as InputEventMouseButton).position))


## 능력치를 볼 유닛을 고른다. null이면 창을 닫는다.
func pick(unit: BattleUnit) -> void:
	var width: float = get_viewport_rect().size.x
	if unit != null and unit != picked:
		_info_on_left = (get_global_transform_with_canvas() * _spot(unit, _ratio())).x > width / 2.0
	picked = unit
	if picked == null:
		unit_info.hide()
	else:
		unit_info.show_unit(picked, sim.status_rules, null if roster == null else roster.soldier_of(picked.data), _note_of(picked))
		unit_info.position = INFO_MARGIN if _info_on_left else Vector2(damage_board.position.x - unit_info.size.x - INFO_MARGIN.x, INFO_MARGIN.y)
	queue_redraw()


## 능력치 창의 이름 아래에 적을 말. 시설과 거기 탄 병사에게만 있다
func _note_of(unit: BattleUnit) -> String:
	if unit.defense != null:
		if not unit.defense.data.needs_crew:
			return ""
		var crew: BattleUnit = sim.crews.get(unit.defense)
		return "탄 병사: %s" % crew.data.display_name if crew != null and crew.hp > 0.0 else "탄 병사가 없어서 움직이지 않음"
	return "%s에 타고 있음. 시설이 대신 맞음" % _posts[unit].data.display_name if unit.covered_by != 0 else ""


## 그 자리에 그려진 유닛. 겹쳐 있으면 가운데가 가장 가까운 유닛이고, 없으면 null
func unit_at(point: Vector2) -> BattleUnit:
	var found: BattleUnit = null
	var nearest: float = INF
	for unit: BattleUnit in sim.units:
		var box: Rect2 = _box(unit, _ratio())
		var distance: float = box.get_center().distance_to(point)
		if box.grow(PICK_MARGIN).has_point(point) and distance < nearest:
			found = unit
			nearest = distance
	return found


func _process(delta: float) -> void:
	if speed == 0.0:
		return
	_mark_time += delta
	_pending += delta * speed
	var steps: int = 0
	while _pending >= BattleSim.TICK and sim.result == Combat.Result.RUNNING:
		if steps == MAX_STEPS_PER_FRAME:
			_pending = 0.0
			break
		_step()
		_pending -= BattleSim.TICK
		steps += 1
	if steps > 0:
		damage_board.show_units(_placed, sim.defenses, _posts)
	for effect: Dictionary in _effects:
		effect["age"] += delta
	_effects = _effects.filter(func(effect: Dictionary) -> bool: return effect["age"] < _time_of(effect))
	for uid: int in _leans.keys():
		_leans[uid]["age"] += delta * speed
		if _leans[uid]["age"] >= _leans[uid]["stop"] + LEAN_BACK:
			_leans.erase(uid)
	for blow: Dictionary in _blows_taken.values() + _hurts.values():
		blow["age"] += delta * speed
	_magpies.advance(delta * speed, _ratio())
	_reactions.advance(delta * speed)
	_golems.advance(delta * speed)
	_taunts.advance(delta * speed)
	_potions.advance(delta * speed)
	for uid: int in _hurts.keys():
		if _hurts[uid]["age"] >= _hurts[uid]["stop"] + EnemyArt.hurt_time(_hurts[uid]["hurt"]):
			_hurts.erase(uid)
	if sim.result != Combat.Result.RUNNING and not close_button.visible:
		var is_win: bool = sim.result == Combat.Result.WIN
		result_label.text = "승리!" if is_win else "패배..."
		close_button.text = "다음 웨이브" if is_win else "결과 보기"
		close_button.show()
		if is_win:
			won.emit()
	if picked != null:
		# 쓰러지면 창을 닫는다
		pick(picked if picked.hp > 0.0 else null)
	_redraw()


func _step() -> void:
	_previous.clear()
	for unit: BattleUnit in sim.units:
		_previous[unit.uid] = _body_spot(unit)
		_known[unit.uid] = unit
	_shots.clear()
	for shot: Shot in sim.flying:
		_shots[shot] = _shot_spot(shot)
	var keep_hp: float = sim.keep_hp
	var last_hit: Dictionary = {}
	var waits: Dictionary[int, float] = {}
	for unit: BattleUnit in sim.units:
		if EliteArt.has(unit.data) or GolemView.has(unit.data):
			waits[unit.uid] = unit.cooldowns[0]
	sim.step()
	for unit: BattleUnit in sim.units:
		_known[unit.uid] = unit
		_update_lift(unit)
		if unit.uid in waits and GolemView.has(unit.data):
			if unit.cooldowns[0] > waits[unit.uid]:
				_golems.strike(unit)
		elif unit.uid in waits and unit.cooldowns[0] > waits[unit.uid]:
			# 때리면 다시 기다리는 시간이 늘어난다
			_blows[unit.uid] = _blows.get(unit.uid, 0) + 1
			_strong[unit.uid] = EliteArt.has_strong(unit.data.id) and unit.shots_left > 0 and unit.volley.aim_time > 0.0
		if _has_art(unit):
			_update_way(unit)
	_update_muzzles()
	_magpies.follow(sim)
	_potions.follow(sim)
	for event: Dictionary in sim.events:
		if _magpies.show_event(event):
			continue
		match event["type"]:
			&"attack":
				var from: BattleUnit = _known[event["from"]]
				var to: BattleUnit = _known[event["to"]]
				if to.is_enemy and _has_art(to):
					_take_blow(from, to, event["skill"])
				elif ReactionView.has(to):
					_reactions.take_blow(from, to)
				if PotionView.throws(from):
					_potions.strike(from, to)
					continue
				if _has_hit_art(from):
					_show_hit(from, to, event["skill"])
					continue
				if GolemView.has(from.data) and _golems.has_struck(from):
					continue
				# 기름은 쏟아지는 것이 보이므로 맞은 자리만 그린다
				var is_oil: bool = from.defense != null and from.defense.data.pour_gap > 0.0
				var start: Vector2 = _spot(to if is_oil else from, 1.0)
				if event["skill"].flight_speed > 0.0:
					# 날아온 것은 맞은 자리만 보인다. 연쇄는 앞에 맞은 상대에게서 이어진다
					# 발리스타의 큰 화살도 앞에 맞은 상대를 지나 다음 상대로 이어진다
					var is_chained: bool = event["skill"].form in [Combat.Form.CHAIN, Combat.Form.LINE] and last_hit.get("from") == event["from"] and last_hit.get("skill") == event["skill"]
					start = _spot(_known[last_hit["to"]] if is_chained else to, 1.0)
				if from.defense != null and not is_oil and event["skill"].form == Combat.Form.AREA and (last_hit.get("from") != event["from"] or last_hit.get("skill") != event["skill"]):
					# 처음 맞은 상대가 노린 상대라서, 그 발밑이 범위의 가운데다
					_effects.append({"type": &"blast", "age": 0.0, "at": FieldSpot.of(to.position, _lift_of(to)), "radius": event["skill"].radius})
				last_hit = event
				_effects.append({"type": &"skill_hit" if event["skill"] == from.data.mana_skill else &"attack", "age": 0.0, "from": start, "to": _spot(to, 1.0), "color": SCHOOL_COLORS.get(event["skill"].school, _side_color(from))})
			&"recoil":
				_show_recoil(_known[event["uid"]], _known[event["to"]], event["cell"])
			&"pour":
				var pot: BattleUnit = _known[event["uid"]]
				_effects.append({"type": &"pour", "age": 0.0, "from": _spot(pot, 1.0) - Vector2(0.0, _size(pot).y / 2.0), "at": FieldSpot.of(event["at"]), "radius": event["skill"].radius})
			&"skill":
				if event["skill"].taunt_time > 0.0:
					var user: BattleUnit = _known[event["uid"]]
					if TauntView.has(user):
						_taunts.start(user)
						continue
					_effects.append({"type": &"taunt", "age": 0.0, "unit": user, "radius": event["skill"].attack_range + user.data.body_radius})
			&"step":
				if GolemView.has(_known[event["uid"]].data):
					_golems.tread(_known[event["uid"]], event["count"])
			&"status":
				if event["name"] == StatusEffects.TAUNT:
					_taunts.mark(_known[event["uid"]])
				elif event["name"] == StatusEffects.CURE:
					_potions.cure(_known[event["uid"]])
			&"burst":
				_potions.burst(event["at"], event["place"])
			&"death":
				var dead: BattleUnit = _known[event["uid"]]
				if ReactionView.has(dead):
					_reactions.fall(dead)
					continue
				if GolemView.has(dead.data):
					_golems.fall(dead)
					continue
				if dead.is_enemy and EnemyArt.has(dead.data):
					_break_apart(dead)
					continue
				var at: Vector2 = _spot(dead, 1.0)
				var body: Vector2 = _size(dead)
				# 옆으로 누운 몸이 발의 자리에 놓이게 한다
				var fallen: Dictionary = {"at": at, "mark": _mark_spot(at + Vector2(0.0, (body.y - body.x) / 2.0)), "size": body, "layer": _layer_of(dead), "cell": BattleWall.cell_at(dead.position.x)}
				if not dead.is_enemy and dead.defense == null:
					_fallen.append(fallen)
				_effects.append(fallen.merged({"type": &"enemy_death" if dead.is_enemy else &"ally_death", "age": 0.0}))
			&"wall_break", &"wall_collapse":
				_effects.append({"type": &"wall", "age": 0.0, "box": WallArt.cell_rect(event["cell"])})
				if event["type"] == &"wall_collapse":
					_drop_fallen(event["cell"])
	if sim.keep_hp < keep_hp:
		_effects.append({"type": &"keep", "age": 0.0})


## 때리는 순간의 그림(HitArt)이 있는 유닛인지. 방어시설에 탄 병사는 시설이 대신 때린다
static func _has_hit_art(unit: BattleUnit) -> bool:
	return _has_art(unit) and HitArt.has(unit.data.id)


## 맞은 자리의 효과. 직접 때린 유닛은 몸이 실리고 먼지가 난다. 쏘는 유닛의 몸은 쏠 때 이미 움직였다
func _show_hit(from: BattleUnit, to: BattleUnit, skill: SkillData) -> void:
	var blow: Dictionary = HitArt.blow_of(from.data.id, skill == from.data.mana_skill, _blows.get(from.uid, 0))
	var way: SoldierArt.Way = HitArt.way_of(_spot(to, 1.0) - _spot(from, 1.0))
	if skill.flight_speed <= 0.0:
		way = _ways.get(from.uid, way)
		_show_blow(from, blow, way)
	var height: float = HitArt.height_above_feet(from.data.id)
	var at: Vector2 = _spot(to, 1.0) if height < 0.0 else _feet(to, 1.0) - Vector2(0.0, height)
	if from.data.id in HitArt.PICTURES:
		_effects.append({"type": &"hit", "age": 0.0, "id": from.data.id, "block": blow["block"], "way": way, "at": at})
	else:
		_effects.append({"type": &"clang", "age": 0.0, "at": at})
	if HitArt.crack_of(from.data.id) != &"" and to.place == Combat.Place.GROUND:
		_effects.append({"type": HitArt.crack_of(from.data.id), "age": 0.0, "row": 0, "at": _feet(to, 1.0), "layer": _layer_of(to)})
	if blow["ground"] >= 0 and to.place == Combat.Place.GROUND:
		for kind: StringName in [&"crack", &"burst"]:
			_effects.append({"type": kind, "age": 0.0, "row": int(blow["ground"]), "at": _feet(to, 1.0), "layer": _layer_of(to)})


## 때리거나 쏜 유닛의 몸이 실리고 발밑에 먼지가 난다. 한 번에 여럿을 맞혀도 한 번만 난다
func _show_blow(unit: BattleUnit, blow: Dictionary, way: SoldierArt.Way) -> void:
	if unit.uid in _leans and is_zero_approx(_leans[unit.uid]["age"]):
		return
	# 위아래는 비스듬히 내려다보여서 짧다
	var push: Vector2 = Vector2.DOWN.rotated(way * PI / 4.0) * Vector2(1.0, 0.8) * blow["lean"] * Town.DOT
	_leans[unit.uid] = {"age": 0.0, "stop": blow["stop"] / 1000.0, "push": push}
	if blow["dust"] >= 0:
		_effects.append({"type": &"dust", "age": 0.0, "row": int(blow["dust"]), "at": _feet(unit, 1.0) + push.normalized() * _size(unit).x * 0.4, "layer": _layer_of(unit)})


## 막 때린 유닛의 그림이 제자리에서 비켜난 거리 (px)
func _lean_of(unit: BattleUnit) -> Vector2:
	if unit.uid not in _leans:
		return Vector2.ZERO
	var lean: Dictionary = _leans[unit.uid]
	var late: float = lean["age"] - lean["stop"]
	if late > 0.0:
		return lean["push"] * maxf(1.0 - late / LEAN_BACK, 0.0)
	var is_shaking: bool = lean["stop"] >= SHAKE_STOP and floori(lean["age"] / SHAKE_GAP) % 2 == 1
	return lean["push"] + (Vector2(Town.DOT, 0.0) if is_shaking else Vector2.ZERO)


## 그림이 있는 적이 맞았다. 맞을 때마다 멈칫하며 비쳐 보이고, 걷던 중이든 싸우던 중이든 맞은 쪽대로 밀렸다가 발로 돌아오는 동작을 한다.
## 여럿이 이어서 때려도 하던 동작은 끝까지 한다. 올려 맞거나 머리를 찍힌 것만 끼어든다
## 골렘은 맞는 동작 없이 돌만 튄다
## origin: 맞은 것이 날아온 자리 (px)
func _take_blow(from: BattleUnit, to: BattleUnit, skill: SkillData, origin: Vector2 = _spot(from, 1.0)) -> void:
	if GolemView.has(to.data):
		_golems.take_blow(to, origin)
		return
	var stop: float = PLAIN_STOP
	var hurt: EnemyArt.Hurt = EnemyArt.Hurt.SIDE
	if _has_hit_art(from) and not PotionView.throws(from):
		var facts: Dictionary = HitArt.blow_of(from.data.id, skill == from.data.mana_skill, _blows.get(from.uid, 0))
		stop = facts["stop"] / 1000.0
		hurt = facts["hurt"]
	var way: SoldierArt.Way = HitArt.way_of(_spot(to, 1.0) - origin)
	var blow: Dictionary = {"age": 0.0, "stop": stop, "hurt": hurt, "side": EnemyArt.side_of(way, _ways.get(to.uid, SoldierArt.Way.S))}
	_blows_taken[to.uid] = blow
	if to.uid not in _hurts or hurt != EnemyArt.Hurt.SIDE:
		_hurts[to.uid] = blow.duplicate()


## 그림이 있는 적은 쓰러진 자리에서 부서진다
func _break_apart(dead: BattleUnit) -> void:
	var blow: Dictionary = _blows_taken.get(dead.uid, {"stop": 0.0, "hurt": EnemyArt.Hurt.SIDE, "side": 0})
	_effects.append({"type": &"break", "age": 0.0, "id": dead.data.id, "at": _feet(dead, 1.0), "way": _ways.get(dead.uid, SoldierArt.Way.S), "stop": blow["stop"], "hurt": blow["hurt"], "side": blow["side"], "layer": _layer_of(dead)})


## 대포가 쏘는 순간: 포구의 불꽃과 연기, 그리고 밑의 성벽 칸에서 떨어지는 돌가루
func _show_recoil(cannon: BattleUnit, target: BattleUnit, cell: int) -> void:
	var muzzle: Vector2 = _spot(cannon, 1.0) - Vector2(0.0, _size(cannon).y / 2.0)
	_effects.append({"type": &"muzzle", "age": 0.0, "at": muzzle, "way": muzzle.direction_to(_spot(target, 1.0))})
	_effects.append({"type": &"recoil", "age": 0.0, "box": WallArt.cell_rect(cell)})


func _redraw() -> void:
	queue_redraw()
	outside.queue_redraw()
	behind_keep.queue_redraw()
	if battlefield != null:
		battlefield.cover.show_wall(sim.wall)
		battlefield.cover.show_circles(_circles(is_behind_wall))
		battlefield.keep.show_circles(_keep_circles())


## 가려진 유닛마다, 가린 그림이 옅어질 원
func _circles(is_hidden: Callable) -> PackedVector3Array:
	var circles: PackedVector3Array = []
	for unit: BattleUnit in sim.units:
		if is_hidden.call(unit):
			circles.append(WallCover.circle_of(_box(unit, _ratio())))
	return circles


## 본성에 가려진 유닛과 쓰러진 아군의 표시마다, 본성이 옅어질 원
func _keep_circles() -> PackedVector3Array:
	var circles: PackedVector3Array = _circles(func(unit: BattleUnit) -> bool: return _layer_of(unit) == Layer.BEHIND_KEEP)
	for fallen: Dictionary in _fallen:
		if fallen["layer"] == Layer.BEHIND_KEEP:
			circles.append(WallCover.circle_of(Rect2(fallen["mark"] - fallen["size"] / 2.0, fallen["size"])))
	return circles


static func is_behind_wall(unit: BattleUnit) -> bool:
	return unit.place == Combat.Place.GROUND and unit.position.y > HIDDEN_FROM_Y and unit.position.y < INSIDE_Y


static func _layer_of(unit: BattleUnit) -> Layer:
	return layer_at(unit.place, unit.position, unit.data.body_radius)


## spot: 발의 자리 (전투의 좌표)
static func layer_at(place: Combat.Place, spot: Vector2, radius: float) -> Layer:
	match place:
		Combat.Place.WALL:
			return Layer.ON_WALL
		Combat.Place.AIR:
			return Layer.SKY
	if spot.y < INSIDE_Y:
		return Layer.OUTSIDE
	return Layer.BEHIND_KEEP if KeepCover.hides(spot, radius) else Layer.INSIDE


func _draw_behind(canvas: Node2D, layer: Layer) -> void:
	if sim != null:
		_draw_layer(canvas, layer, _ratio())


func _draw() -> void:
	if sim == null:
		return
	var ratio: float = _ratio()
	for layer: Layer in [Layer.ON_WALL, Layer.INSIDE]:
		_draw_layer(self, layer, ratio)
	# 나는 유닛의 그림자가 몸을 가리지 않게 그림자부터 모두 그린다
	for unit: BattleUnit in sim.units:
		if unit.place == Combat.Place.AIR:
			_draw_shadow(unit, ratio)
	_draw_layer(self, Layer.SKY, ratio)
	for unit: BattleUnit in sim.units:
		_draw_block(unit, ratio)
		_draw_bars(unit, ratio)
	for shot: Shot in sim.flying:
		_draw_shot(shot, ratio)
	_potions.draw_flying(self, ratio)
	_magpies.draw_sky(self)
	if picked != null:
		draw_rect(_box(picked, ratio).grow(5.0), PICKED_COLOR, false, 4.0)
	WallArt.draw_hp(self, sim.wall)
	for effect: Dictionary in _effects:
		_draw_effect(effect, effect["age"] / _time_of(effect))


## 한 층의 쓰러진 아군과 유닛. 발이 아래에 있는 유닛을 나중에 그린다.
func _draw_layer(canvas: Node2D, layer: Layer, ratio: float) -> void:
	for fallen: Dictionary in _fallen:
		if fallen["layer"] == layer and fallen.has("mourn"):
			_magpies.draw_fallen(canvas, fallen)
		elif fallen["layer"] == layer and fallen.has("body"):
			_reactions.draw_fallen(canvas, fallen)
		elif fallen["layer"] == layer:
			_draw_fallen(canvas, fallen)
	# 갈라진 땅과 먼지, 물약의 웅덩이는 유닛의 발밑에 있다
	for effect: Dictionary in _effects:
		if (effect["type"] == &"dust" or effect["type"] in HitArt.CRACKS) and effect["layer"] == layer:
			HitArt.draw_ground(canvas, effect["type"], effect["row"], effect["at"], effect["age"])
		elif effect["type"] == &"pool" and effect["layer"] == layer:
			PotionView.draw_pool(canvas, effect["kind"], effect["at"], effect["age"])
	# 부서진 뼈는 서 있는 유닛의 발밑에 깔린다
	for effect: Dictionary in _effects:
		if effect["type"] == &"break" and effect["layer"] == layer:
			_draw_break(canvas, effect)
		elif effect["type"] == &"golem_death" and effect["layer"] == layer:
			_golems.draw_death(canvas, effect)
		elif effect["type"] == &"golem" and effect["is_under"] and effect["layer"] == layer:
			_golems.draw_effect(canvas, effect)
	var units: Array[BattleUnit] = sim.units.filter(func(unit: BattleUnit) -> bool: return _layer_of(unit) == layer)
	units.sort_custom(func(a: BattleUnit, b: BattleUnit) -> bool: return a.position.y < b.position.y or (a.position.y == b.position.y and a.uid < b.uid))
	# 그림자가 옆 유닛의 몸을 가리지 않게 먼저 모두 그린다
	for unit: BattleUnit in units:
		if GolemView.has(unit.data):
			GolemView.draw_shadow(canvas, _feet(unit, ratio))
		elif _has_art(unit) and layer != Layer.SKY:
			SoldierArt.draw_shadow(canvas, _feet(unit, ratio))
	_magpies.draw_rings(canvas, units, ratio, false)
	_taunts.draw_waves(canvas, units, ratio, false)
	for unit: BattleUnit in units:
		var box: Rect2 = _box(unit, ratio)
		if unit.defense != null:
			DefenseArt.draw(canvas, unit.data.id, box, Color.WHITE if _is_working(unit) else DefenseArt.IDLE_SHADE, not unit.has_poured)
			continue
		if _has_art(unit):
			var way: SoldierArt.Way = _ways.get(unit.uid, SoldierArt.Way.N)
			if GolemView.has(unit.data):
				_golems.draw_unit(canvas, unit, ratio)
			elif unit.is_enemy:
				_draw_enemy(canvas, unit, ratio)
			elif MagpieView.is_keeper(unit):
				_magpies.draw_unit(canvas, unit, ratio)
			elif _taunts.draw_unit(canvas, unit, ratio) or _reactions.draw_hurt(canvas, unit, ratio):
				pass
			elif EliteArt.has(unit.data):
				EliteArt.draw(canvas, unit.data.id, _feet(unit, ratio) + _lean_of(unit), way, _frame_of(unit, ratio))
			else:
				SoldierArt.draw(canvas, unit.data.id, _feet(unit, ratio) + _lean_of(unit), way, _frame_of(unit, ratio))
			continue
		canvas.draw_rect(box, _side_color(unit))
		canvas.draw_rect(box.grow(-4.0), unit.data.color)
	_magpies.draw_rings(canvas, units, ratio, true)
	_taunts.draw_waves(canvas, units, ratio, true)
	# 옆 유닛에 가려지지 않도록 유닛을 모두 그린 뒤에 그린다
	for unit: BattleUnit in units:
		var marks: Array[StringName] = StatusMarks.marks_of(unit, sim.status_rules.spread_wet)
		if _taunts.is_marked(unit):
			marks.erase(StatusEffects.TAUNT)
			_taunts.draw_mark(canvas, unit, ratio)
		StatusMarks.draw(canvas, _box(unit, ratio), marks, _mark_time)
		_potions.draw_cure(canvas, unit, ratio)


## 도트 그림으로 그리는 유닛인지
static func _has_art(unit: BattleUnit) -> bool:
	if unit.is_enemy:
		return EnemyArt.has(unit.data) or GolemView.has(unit.data)
	return unit.defense == null and (SoldierArt.has(unit.data) or EliteArt.has(unit.data))


## 그림이 있는 적. 맞은 동안은 비쳐 보이며 떨린다
func _draw_enemy(canvas: Node2D, unit: BattleUnit, ratio: float) -> void:
	var id: StringName = unit.data.id
	var way: SoldierArt.Way = _ways.get(unit.uid, SoldierArt.Way.S)
	var feet: Vector2 = _feet(unit, ratio)
	var shade: float = 1.0
	if unit.uid in _blows_taken:
		var blow: Dictionary = _blows_taken[unit.uid]
		feet += EnemyArt.shake_at(blow["age"], blow["stop"])
		shade = EnemyArt.shade_at(blow["age"], blow["stop"])
	if _is_reeling(unit):
		var hurt: Dictionary = _hurts[unit.uid]
		EnemyArt.draw_hurt(canvas, id, feet, way, hurt["hurt"], hurt["side"], maxf(hurt["age"] - hurt["stop"], 0.0), shade)
	else:
		EnemyArt.draw(canvas, id, feet, way, _enemy_frame_of(unit, ratio), shade)


## 맞는 동작을 보여 줄 때인지. 얼었거나 곧 때릴 차례면 아니다. 걷는 적은 때릴 차례가 아니므로 늘 보여 준다
func _is_reeling(unit: BattleUnit) -> bool:
	if unit.uid not in _hurts or not unit.can_act():
		return false
	return _is_moving(unit) or is_zero_approx(unit.cooldowns[0]) or unit.cooldowns[0] > EnemyArt.STRIKE_ROOM


## 적의 지금 보일 장. 성벽과 본성을 칠 때는 노리는 유닛이 없으므로, 병사와 달리 상대가 없어도 무기를 든다
func _enemy_frame_of(unit: BattleUnit, ratio: float) -> int:
	if not unit.can_act() or sim.result != Combat.Result.RUNNING:
		return SoldierArt.STAND
	if _is_moving(unit) and _walked.has(unit.uid):
		return EnemyArt.walk_frame(unit.data.id, _walked[unit.uid] - _spot(unit, 1.0).distance_to(_spot(unit, ratio)))
	if is_zero_approx(unit.cooldowns[0]):
		return SoldierArt.STAND
	return EnemyArt.attack_frame(unit.data.id, maxf(unit.cooldowns[0] - BattleSim.TICK * ratio, 0.001), unit.data.skills[0].cooldown)


func _draw_break(canvas: Node2D, effect: Dictionary) -> void:
	var age: float = effect["age"]
	var stop: float = effect["stop"]
	SoldierArt.draw_shadow(canvas, effect["at"], clampf(1.0 - (age - stop) / 0.3, 0.0, 1.0))
	EnemyArt.draw_death(canvas, effect["id"], effect["at"] + EnemyArt.shake_at(age, stop), effect["way"], effect["hurt"], effect["side"], maxf(age - stop, 0.0), EnemyArt.shade_at(age, stop))


## 새로 쏜 화살은 그림의 활이나 석궁에서 떠난다. 쏜 뒤에 유닛이 돌아서도 바뀌지 않는다. 쏘는 순간에는 활 앞에 고리가 퍼지고 몸이 뒤로 밀린다
func _update_muzzles() -> void:
	var left: Dictionary[Shot, Vector2] = {}
	for shot: Shot in sim.flying:
		var from: BattleUnit = shot.shooter
		if shot in _muzzles:
			left[shot] = _muzzles[shot]
		elif from.is_enemy and from.data.id in EnemyArt.ARROWS and shot not in _shots:
			left[shot] = EnemyArt.muzzle_of(from.data.id, _ways[from.uid]) + Vector2(0.0, _size(from).y / 2.0)
		elif PotionView.throws(from) and shot not in _shots:
			left[shot] = PotionView.hand_of(PotionView.Kind.PURPLE, _ways[from.uid]) + Vector2(0.0, _size(from).y / 2.0)
		elif _has_hit_art(from) and shot not in _shots:
			var id: StringName = from.data.id
			var way: SoldierArt.Way = _ways[from.uid]
			var bow: Vector2 = EliteArt.muzzle_of(id, way, _strong.get(from.uid, false)) if EliteArt.has(from.data) else HitArt.muzzle_of(id, way)
			left[shot] = bow + Vector2(0.0, _size(from).y / 2.0)
			var blow: Dictionary = HitArt.blow_of(id, shot.skill == from.data.mana_skill, _blows.get(from.uid, 0))
			_show_blow(from, blow, way)
			_effects.append({"type": &"hit", "age": 0.0, "id": id, "block": HitArt.release_block(id, blow["block"]), "way": way, "at": _feet(from, 1.0) + bow})
	_muzzles = left


## 걷는 병사는 가는 쪽을, 싸우는 병사는 상대를, 제자리에 돌아온 병사는 적진을 본다.
func _update_way(unit: BattleUnit) -> void:
	var before: SoldierArt.Way = _ways.get(unit.uid, SoldierArt.Way.S if unit.is_enemy else SoldierArt.Way.N)
	var target: BattleUnit = _known.get(unit.target_uid)
	if PotionView.is_throwing(unit):
		_ways[unit.uid] = _potions.way_of(unit, before)
	elif _is_moving(unit):
		_walked[unit.uid] = _walked.get(unit.uid, 0.0) + _spot(unit, 1.0).distance_to(_spot(unit, 0.0))
		_ways[unit.uid] = SoldierArt.way_of(unit.heading, before)
	elif target != null and unit.target_uid != 0:
		_ways[unit.uid] = SoldierArt.way_of(_spot(target, 1.0) - _spot(unit, 1.0), before)
	elif unit.is_returning:
		# 제자리에 돌아왔으면 다시 적진을 본다
		_ways[unit.uid] = SoldierArt.Way.N


## 이번 step에 실제로 걸었는지. 제자리에 돌아와 있거나 길이 막힌 유닛도 is_walking은 true다
func _is_moving(unit: BattleUnit) -> bool:
	return unit.is_walking and not _spot(unit, 1.0).is_equal_approx(_spot(unit, 0.0))


## 지금 보일 장. 때리는 순간은 전투가 정하고, 그림은 거기에 맞춘다
func _frame_of(unit: BattleUnit, ratio: float) -> int:
	var id: StringName = unit.data.id
	# 기름솥을 지키는 병사는 자기 무기로 싸운다
	var is_busy: bool = unit.covered_by != 0 and _posts[unit].defense.data.pour_gap <= 0.0
	if not unit.can_act() or is_busy or sim.result != Combat.Result.RUNNING:
		return SoldierArt.STAND
	if PotionView.is_throwing(unit):
		return PotionView.frame_of(unit, ratio)
	if _is_moving(unit) and _walked.has(unit.uid):
		var walked: float = _walked[unit.uid] - _spot(unit, 1.0).distance_to(_spot(unit, ratio))
		return EliteArt.walk_frame(id, walked) if EliteArt.has(unit.data) else SoldierArt.walk_frame(id, walked)
	if _strong.get(unit.uid, false) and unit.shots_left > 0:
		var wait: float = maxf(unit.shot_wait - BattleSim.TICK * ratio, 0.0)
		if unit.shots_left < unit.volley.shots:
			wait = HitArt.held(wait, unit.volley.shot_gap, _stop_of(unit))
		return EliteArt.strong_frame(id, unit.volley, unit.shots_left, wait)
	var cooldown: float = unit.data.skills[0].cooldown
	var left: float = unit.cooldowns[0]
	if is_zero_approx(left):
		return SoldierArt.STAND
	# 맞은 표시와 화살은 step이 끝나자마자 보이므로, 맞는 장도 그때 시작해서 다음 step까지 이어진다
	left = maxf(left - BattleSim.TICK * ratio, 0.001)
	if EliteArt.has(unit.data):
		if _strong.get(unit.uid, false):
			return EliteArt.settle_frame(id, unit.volley, HitArt.held(left, EliteArt.settle_time(unit.volley), _stop_of(unit)))
		left = HitArt.held(left, cooldown, _stop_of(unit))
		var blows: int = _blows.get(unit.uid, 0)
		if unit.target_uid == 0 and EliteArt.is_winding_up(id, left, cooldown, blows):
			return SoldierArt.STAND
		return EliteArt.attack_frame(id, left, cooldown, blows)
	left = HitArt.held(left, cooldown, _stop_of(unit))
	if unit.target_uid == 0 and SoldierArt.is_winding_up(id, left, cooldown):
		return SoldierArt.STAND
	return SoldierArt.attack_frame(id, left, cooldown)


## 마지막 공격에서 그림이 멈추는 시간 (초)
func _stop_of(unit: BattleUnit) -> float:
	return HitArt.blow_of(unit.data.id, _strong.get(unit.uid, false), _blows.get(unit.uid, 0))["stop"] / 1000.0


## 화살은 가는 쪽을 향한 화살로, 마법은 계열 색의 구슬과 꼬리로 그린다. 정예의 스킬은 노란 테두리로 더 크게 그린다.
func _draw_shot(shot: Shot, ratio: float) -> void:
	var now: Vector2 = _shot_spot(shot)
	var before: Vector2 = _shots.get(shot, _launch_spot(shot))
	var at: Vector2 = before.lerp(now, ratio)
	var way: Vector2 = at.direction_to(_spot(shot.target, ratio))
	if shot.shooter.defense != null:
		if shot.skill.phys_type == Combat.PhysType.PIERCE:
			DefenseArt.draw_bolt(self, at, way)
		else:
			DefenseArt.draw_ball(self, at, _is_lobbed(shot))
		return
	if PotionView.throws(shot.shooter):
		var passed: float = shot.skill.flight_speed * BattleSim.TICK * (1.0 - ratio) / maxf(shot.position.distance_to(shot.shooter.position) + shot.position.distance_to(shot.target.position), 1.0)
		PotionView.draw_potion(self, PotionView.Kind.PURPLE, at, maxf(_progress_of(shot) - passed, 0.0), way.x < 0.0)
		return
	var is_skill: bool = shot.skill == shot.shooter.data.mana_skill
	if shot.shooter.data.id in EliteArt.ARROWS:
		# 불꽃 꼬리가 쏜 유닛의 몸을 덮지 않게, 꼬리의 길이만큼 날아간 뒤부터 보인다
		var is_clear: bool = at.distance_to(_launch_spot(shot)) >= EliteArt.TRAIL
		EliteArt.draw_arrow(self, shot.shooter.data.id, at, way, is_skill and is_clear)
		return
	if shot.shooter.data.id in EnemyArt.ARROWS:
		EnemyArt.draw_arrow(self, shot.shooter.data.id, at, way)
		return
	if shot.shooter.data.id in SoldierArt.ARROWS:
		SoldierArt.draw_arrow(self, shot.shooter.data.id, at, way)
		return
	var scale: float = 1.5 if is_skill else 1.0
	var edge: Color = SKILL_COLOR if is_skill else SHOT_EDGE
	if shot.skill.school == Combat.School.NONE:
		var tail: Vector2 = at - way * 20.0 * scale
		var side: Vector2 = way.orthogonal() * 5.0 * scale
		var head: PackedVector2Array = [at + way * 4.0 * scale, at - way * 7.0 * scale + side, at - way * 7.0 * scale - side]
		draw_line(tail - way * 2.0, at, edge, 7.0 * scale)
		draw_polyline(head + PackedVector2Array([head[0]]), edge, 4.0)
		draw_line(tail, at, ARROW_COLOR, 3.0 * scale)
		draw_colored_polygon(head, ARROW_COLOR)
		return
	var color: Color = SCHOOL_COLORS.get(shot.skill.school, ARROW_COLOR)
	for i: int in range(3, 0, -1):
		draw_circle(at - way * 8.0 * i * scale, (8.0 - i * 1.8) * scale, Color(color, 0.7 - i * 0.17))
	draw_circle(at, 9.5 * scale, edge)
	draw_circle(at, 7.5 * scale, color)
	draw_circle(at, 3.0 * scale, Color.WHITE)


## 적을 막는 동안 발밑에 저지 수만큼 칸을 그리고, 쓴 만큼 채운다. 모두 차면 색이 바뀌어 더 막지 못하는 것이 보인다.
func _draw_block(unit: BattleUnit, ratio: float) -> void:
	if unit.blocking == 0:
		return
	var cell: Vector2 = Vector2(9.0, 7.0)
	var top_left: Vector2 = _spot(unit, ratio) + Vector2(-cell.x * unit.data.block / 2.0, _size(unit).y / 2.0 + 5.0)
	draw_rect(Rect2(top_left, Vector2(cell.x * unit.data.block, cell.y)).grow(1.0), BLOCK_EMPTY)
	for i: int in unit.blocking:
		draw_rect(Rect2(top_left + Vector2(cell.x * i, 0.0), cell).grow(-1.0), BLOCK_FULL if unit.blocking >= unit.data.block else BLOCK_USED)


## 정예와 다친 방어시설의 발밑에 체력 바를, 스킬이 있으면 그 아래에 마나 바를 그린다. 막고 있는 수의 칸보다 아래에 둔다.
func _draw_bars(unit: BattleUnit, ratio: float) -> void:
	var is_hurt_defense: bool = unit.defense != null and unit.hp < unit.data.stats.max_hp
	if not unit.data.is_elite and unit.data.mana_skill == null and not is_hurt_defense:
		return
	var bar: Vector2 = Vector2(maxf(_size(unit).x, 44.0), 6.0)
	var top_left: Vector2 = _spot(unit, ratio) + Vector2(-bar.x / 2.0, _size(unit).y / 2.0 + 15.0)
	var parts: Array[Array] = [[unit.hp / unit.data.stats.max_hp, HP_COLOR]]
	if unit.data.mana_skill != null:
		# 가득 차면 색이 바뀌어 곧 스킬을 쓸 것이 보인다
		parts.append([unit.mana / unit.data.mana_max, SKILL_COLOR if unit.is_skill_ready() else MANA_COLOR])
	draw_rect(Rect2(top_left, Vector2(bar.x, bar.y * parts.size())).grow(1.5), BLOCK_EMPTY)
	for i: int in parts.size():
		draw_rect(Rect2(top_left + Vector2(0.0, bar.y * i), Vector2(bar.x * clampf(parts[i][0], 0.0, 1.0), bar.y - 1.0)), parts[i][1])


## 나는 유닛이 실제로 있는 땅에 떨어지는 그림자
func _draw_shadow(unit: BattleUnit, ratio: float) -> void:
	var size: Vector2 = _size(unit)
	var height: float = _lift_of(unit)
	if absf(unit.position.y - Field.WALL_Y) <= Placement.ZONE_HEIGHT / 2.0:
		# 성벽 위를 지날 때는 그림자가 성벽 위에 떨어진다
		height = maxf(height - FieldSpot.WALL_LIFT, 0.0)
	var feet: Vector2 = _spot(unit, ratio) + Vector2(0.0, height + size.y / 2.0)
	for part: Vector2 in [Vector2(1.3, 0.2), Vector2(0.9, 0.34)]:
		var shadow: Vector2 = Vector2(size.x * part.x, size.y * part.y)
		draw_rect(Rect2(feet - shadow / 2.0, shadow), SHADOW_COLOR)


## progress: 0에서 시작해 1이면 사라진다
func _draw_effect(effect: Dictionary, progress: float) -> void:
	var fade: float = 1.0 - progress
	match effect["type"]:
		&"hit":
			HitArt.draw_hit(self, effect["id"], effect["block"], effect["way"], effect["at"], effect["age"])
		&"golem":
			if not effect["is_under"]:
				_golems.draw_effect(self, effect)
		&"clang":
			HitArt.draw_clang(self, 0, effect["at"], effect["age"])
		&"potion_burst":
			PotionView.draw_burst(self, effect["kind"], effect["at"], effect["age"])
		&"burst":
			HitArt.draw_ground(self, &"burst", effect["row"], effect["at"], effect["age"])
		&"attack":
			draw_line(effect["from"], effect["to"], Color(effect["color"], fade * 0.7), 3.0)
			draw_circle(effect["to"], 7.0, Color(1.0, 1.0, 1.0, fade))
		&"skill_hit":
			# 굵은 선과 퍼지는 고리로 평타와 구별한다
			draw_line(effect["from"], effect["to"], Color(SKILL_COLOR, fade), 9.0)
			draw_line(effect["from"], effect["to"], Color(1.0, 1.0, 1.0, fade), 3.0)
			draw_arc(effect["to"], 12.0 + progress * 34.0, 0.0, TAU, 24, Color(SKILL_COLOR, fade), 6.0)
		&"taunt":
			# 도발이 닿는 곳까지 고리가 퍼진다
			var user: BattleUnit = effect["unit"]
			var center: Vector2 = _spot(user, _ratio()) + Vector2(0.0, _size(user).y / 2.0)
			var radius: float = effect["radius"] * minf(progress * 2.0, 1.0)
			draw_circle(center, radius, Color(StatusMarks.ANGER, fade * 0.15))
			draw_arc(center, radius, 0.0, TAU, 48, Color(StatusMarks.ANGER, fade), 5.0)
		&"blast":
			# 바위가 떨어진 범위. 바닥에 납작하게 보이지 않고 전투의 거리 그대로 원이다
			draw_circle(effect["at"], effect["radius"], Color(BLAST_COLOR, fade * 0.3))
			draw_arc(effect["at"], effect["radius"], 0.0, TAU, 40, Color(BLAST_COLOR, fade), 4.0)
		&"muzzle":
			DefenseArt.draw_muzzle(self, effect["at"], effect["way"], progress)
		&"recoil":
			DefenseArt.draw_dust(self, effect["box"], progress)
		&"pour":
			DefenseArt.draw_pour(self, effect["from"], effect["at"], effect["radius"], progress)
		&"ally_death":
			# 하얗게 번쩍인 뒤 파란 고리가 크게 퍼진다
			var body: Vector2 = effect["size"] * (1.0 + progress * 0.5)
			draw_rect(Rect2(effect["at"] - body / 2.0, body), Color(1.0, 1.0, 1.0, fade * fade))
			draw_arc(effect["at"], effect["size"].y * (0.6 + progress * 1.4), 0.0, TAU, 32, Color(ally_color, fade), 6.0)
		&"enemy_death":
			# 그 자리에서 작아지며 사라진다
			var body: Vector2 = effect["size"] * fade
			draw_rect(Rect2(effect["at"] - body / 2.0, body), Color(enemy_color, fade))
		&"wall":
			draw_rect(effect["box"].grow(progress * 30.0), Color(1.0, 1.0, 1.0, fade * 0.8))
		&"keep":
			draw_rect(Rect2(FieldSpot.of(Field.KEEP_BASE.position), Field.KEEP_BASE.size).grow(progress * 30.0), Color(enemy_color, fade * 0.5))


## 쓰러진 아군: 옆으로 누운 어두운 몸과 흰 가위표
func _draw_fallen(canvas: Node2D, fallen: Dictionary) -> void:
	var body: Vector2 = Vector2(fallen["size"].y, fallen["size"].x)
	var box: Rect2 = Rect2(fallen["mark"] - body / 2.0, body)
	canvas.draw_rect(box, ally_color.darkened(0.65))
	canvas.draw_rect(box, Color.BLACK, false, 2.0)
	var arm: Vector2 = Vector2.ONE * body.y * 0.3
	for tip: Vector2 in [arm, Vector2(arm.x, -arm.y)]:
		canvas.draw_line(fallen["mark"] - tip, fallen["mark"] + tip, Color.WHITE, 4.0)


## 이미 표시가 있는 곳이면 둘레로 비켜 준다. 몇 명이 쓰러졌는지 셀 수 있게 하기 위해서다.
func _mark_spot(at: Vector2) -> Vector2:
	var spot: Vector2 = at
	var tries: int = 0
	while _fallen.any(func(other: Dictionary) -> bool: return spot.distance_to(other["mark"]) < fallen_gap):
		tries += 1
		# 바깥으로 조금씩 넓어지는 나선
		spot = at + Vector2.from_angle(tries * 2.4) * fallen_gap * sqrt(tries)
	return spot


func _time_of(effect: Dictionary) -> float:
	match effect["type"]:
		&"hit":
			return HitArt.hit_time()
		&"potion_burst":
			return PotionView.burst_time()
		&"pool":
			return PotionView.pool_time(effect["kind"])
		&"break":
			return effect["stop"] + EnemyArt.death_time()
		&"golem", &"golem_death":
			return GolemView.time_of(effect)
		&"clang":
			return HitArt.clang_time()
		&"dust", &"burst", &"crack", &"miner_crack":
			return HitArt.ground_time(effect["type"])
		&"skill_hit", &"blast", &"muzzle", &"recoil":
			return skill_time
		&"taunt", &"pour":
			return long_effect_time
		&"ally_death":
			return ally_death_time
		&"enemy_death":
			return enemy_death_time
	return effect_time


## 바로 전 step과 지금 사이의 어디를 그리는지. 전투가 끝나면 마지막 위치에 멈춘다
func _ratio() -> float:
	return clampf(_pending / BattleSim.TICK, 0.0, 1.0) if sim.result == Combat.Result.RUNNING else 1.0


## 화면에 그릴 가운데 위치. ratio가 0이면 바로 전 step, 1이면 지금 위치
func _spot(unit: BattleUnit, ratio: float) -> Vector2:
	var now: Vector2 = _body_spot(unit)
	var before: Vector2 = _previous.get(unit.uid, now)
	var spot: Vector2 = before.lerp(now, ratio)
	if unit.is_enemy:
		# uid로 정해서 같은 적은 항상 같은 쪽으로 비켜 선다
		spot += Vector2.from_angle(unit.uid * 2.4) * enemy_scatter
	return spot + _magpies.offset_of(unit)


## 몸이 그려지는 네모
func _box(unit: BattleUnit, ratio: float) -> Rect2:
	var size: Vector2 = _size(unit)
	return Rect2(_spot(unit, ratio) - size / 2.0, size)


## 몸이 서 있는 자리
func _feet(unit: BattleUnit, ratio: float) -> Vector2:
	return _spot(unit, ratio) + Vector2(0.0, _size(unit).y / 2.0)


## 지금 몸의 가운데를 그릴 곳. 전투의 좌표는 발의 자리라서 몸은 그 위에 있다
func _body_spot(unit: BattleUnit) -> Vector2:
	var spot: Vector2 = FieldSpot.of(unit.position, _lift_of(unit) + _size(unit).y / 2.0)
	if unit.covered_by != 0:
		spot.y += (_size(_posts[unit]).y + _size(unit).y) / 2.0 - CREW_OVERLAP
	return spot


## 땅에서 떠 있는 높이 (px)
func _lift_of(unit: BattleUnit) -> float:
	if unit.place == Combat.Place.AIR:
		# 뛰어오른 유닛은 성벽을 넘지 않으므로 오르지 않는다
		if unit.data.place != Combat.Place.AIR:
			return air_height
		var near: float = 1.0 - minf(absf(unit.position.y - Field.WALL_Y) / climb_distance, 1.0)
		return air_height + FieldSpot.WALL_LIFT * smoothstep(0.0, 1.0, near)
	return _lifts.get(unit.uid, FieldSpot.WALL_LIFT if unit.place == Combat.Place.WALL else 0.0)


## 성벽 위에 있거나 날던 유닛은 fall_time에 걸쳐 땅으로 내려온다
func _update_lift(unit: BattleUnit) -> void:
	if unit.place == Combat.Place.WALL:
		_lifts[unit.uid] = FieldSpot.WALL_LIFT
	elif unit.place == Combat.Place.AIR and unit.data.place == Combat.Place.AIR:
		_lifts[unit.uid] = _lift_of(unit)
	elif unit.uid in _lifts:
		_lifts[unit.uid] = move_toward(_lifts[unit.uid], 0.0, FieldSpot.WALL_LIFT * BattleSim.TICK / fall_time)


## 무너진 칸의 위에 있던 표시를 땅으로 내린다
func _drop_fallen(cell: int) -> void:
	for fallen: Dictionary in _fallen:
		if fallen["layer"] == Layer.ON_WALL and fallen["cell"] == cell:
			fallen["layer"] = Layer.INSIDE
			fallen["mark"] += Vector2(0.0, FieldSpot.WALL_LIFT)


## 날아가는 것을 그릴 곳. 공중의 유닛에게 가까워질수록 그 높이로 올라간다
func _shot_spot(shot: Shot) -> Vector2:
	var progress: float = _progress_of(shot)
	if PotionView.throws(shot.shooter):
		# 물약은 몸이 아니라 발밑에서 터진다. 나는 적에게는 몸에서 터진다
		var ground: Vector2 = Vector2.ZERO if shot.target.place == Combat.Place.AIR else Vector2(0.0, _size(shot.target).y / 2.0)
		return PotionView.spot_at(PotionView.Kind.PURPLE, _launch_spot(shot), _body_spot(shot.target) + ground, progress)
	var lob: Vector2 = Vector2(0.0, LOB_HEIGHT * sin(progress * PI)) if _is_lobbed(shot) else Vector2.ZERO
	return shot.position - lob + (_launch_spot(shot) - shot.shooter.position).lerp(_body_spot(shot.target) - shot.target.position, progress)


## 얼마나 날아갔는지 (0~1)
static func _progress_of(shot: Shot) -> float:
	var gone: float = shot.position.distance_to(shot.shooter.position)
	return gone / maxf(gone + shot.position.distance_to(shot.target.position), 1.0)


## 화살이나 마법이 떠나는 곳. 활이나 석궁의 자리를 모르면 몸의 가운데다
func _launch_spot(shot: Shot) -> Vector2:
	return _body_spot(shot.shooter) + _muzzles.get(shot, Vector2.ZERO)


## 투석기처럼 머리 위로 높이 던지는 것인지. 그래서 가까운 적은 노리지 못한다
static func _is_lobbed(shot: Shot) -> bool:
	return shot.skill.min_range > 0.0


## 일할 수 있는 시설인지. 탈 병사가 없거나 쓰러졌으면 어둡게 그린다
func _is_working(unit: BattleUnit) -> bool:
	return not unit.defense.data.needs_crew or (unit.defense in sim.crews and sim.crews[unit.defense].hp > 0.0)


## 구역에 배치된 순서대로, 아직 살아 있는지. 방어시설에 탄 병사는 구역의 유닛이 아니라서 빠진다
func placed_alive() -> Array[bool]:
	var alive: Array[bool] = []
	for unit: BattleUnit in _placed:
		if not unit.is_crew:
			alive.append(unit.hp > 0.0)
	return alive


func size_of(data: UnitData) -> Vector2:
	if GolemView.has(data):
		return GolemView.body()
	if EnemyArt.has(data):
		return EnemyArt.body_of(data.id)
	if EliteArt.has(data):
		return EliteArt.body_of(data.id)
	return SoldierArt.BODY if SoldierArt.has(data) else unit_size * sqrt(data.slot_cost)


func _size(unit: BattleUnit) -> Vector2:
	return DefenseArt.SIZES.get(unit.data.id, size_of(unit.data)) if unit.defense != null else size_of(unit.data)


func _side_color(unit: BattleUnit) -> Color:
	return enemy_color if unit.is_enemy else ally_color


func _close() -> void:
	_set_open(false)
	_golems.release()
	if battlefield != null:
		battlefield.cover.show_circles([])
		battlefield.keep.show_circles([])
	closed.emit()


func _set_open(open: bool) -> void:
	visible = open
	ui.visible = open
	set_process(open)
