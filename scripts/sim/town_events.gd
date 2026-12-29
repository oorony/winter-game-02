class_name TownEvents
extends RefCounted
## 랜덤 이벤트가 언제 생기는지 정하고 마을에 적용한다. 화면은 없다. 규칙은 docs/events.md
## 조건을 채워서 나오는 일(축제, 사기)은 여기서 뽑지도 세지도 않는다.

var rules: TownEventRules
## 이번 스테이지에 생긴 긍정에서 부정을 뺀 수
var balance: int = 0
var _stage: int = 0
## 마지막으로 가뭄이나 전염병이 생긴 웨이브. 아직 없으면 0
var _disaster_wave: int = 0
var _rng: RandomNumberGenerator = RandomNumberGenerator.new()


func _init(new_rules: TownEventRules, random_seed: int) -> void:
	rules = new_rules
	_rng.seed = random_seed


## 웨이브를 준비하는 첫날에 부른다. 섞여서 온 적은 이때 정해지므로 첫날부터 부정 하나로 센다.
func begin_stage(wave_number: int, is_wave_mixed: bool) -> void:
	_stage = wave_number
	balance = -1 if is_wave_mixed else 0


## 하루가 끝난 뒤 한 번 부른다. day는 새로 시작한 날. 생긴 일을 돌려주고, 없으면 null. 하루에 하나까지만 생긴다.
func roll(village: Village, soldiers: int, wave_number: int, day: int) -> TownEvent:
	if wave_number != _stage:
		_stage = wave_number
		balance = 0
	var is_forced: bool = day >= rules.balance_day and absi(balance) > rules.balance_limit
	if not is_forced and _rng.randf() >= rules.chance:
		return null
	var is_good: bool = _rng.randf() < 0.5
	# 이때부터는 차이가 더 벌어지는 쪽 대신 모자란 쪽이 나온다. 그래서 마지막 날에도 차이가 넘지 않는다
	var is_flipped: bool = day >= rules.balance_day and absi(balance + (1 if is_good else -1)) > rules.balance_limit
	if is_flipped:
		is_good = balance < 0
	var kind: int = _pick(is_good, func(option: TownEvent.Kind) -> bool: return can_happen(option, village, soldiers, wave_number))
	# 차이를 맞추는 날에는 그냥 넘어가지 않는다. 식량이 모자라도 이주민이 오고, 가뭄이나 전염병이 웨이브 제한을 넘어 또 나온다
	if kind < 0 and (is_forced or is_flipped):
		kind = _pick(is_good, func(option: TownEvent.Kind) -> bool: return option in TownEvent.FILLERS)
	if kind < 0:
		return null
	balance += 1 if is_good else -1
	return _make(kind as TownEvent.Kind, village, wave_number)


## 지금 일어날 수 있는 일인지. 아니면 뽑지 않는다.
func can_happen(kind: TownEvent.Kind, village: Village, soldiers: int, wave_number: int) -> bool:
	match kind:
		TownEvent.Kind.MIGRANTS:
			return has_plenty(village, soldiers)
		TownEvent.Kind.HARVEST:
			return not village.growable_fields().is_empty()
		TownEvent.Kind.RATS:
			return village.food > 0
		TownEvent.Kind.THIEF:
			return village.gold > 0
		TownEvent.Kind.PEDDLER:
			return true
	return _disaster_wave == 0 or wave_number - _disaster_wave >= rules.disaster_every


## 이주민이 올 만큼 식량이 넉넉한지
func has_plenty(village: Village, soldiers: int) -> bool:
	return village.food >= village.meals(soldiers) * rules.migrants_food_days


## 이주민을 받았거나 고를 수 없는 일이 생겼을 때 한 번 부른다. 이주민을 거절하면 부르지 않는다.
## 사기는 하루 뒤에 떨어지므로 부른 쪽이 event.morale을 보고 챙긴다.
func apply(event: TownEvent, village: Village) -> void:
	match event.kind:
		TownEvent.Kind.MIGRANTS:
			village.people += event.amount
		TownEvent.Kind.HARVEST:
			village.raise_field(event.field)
		TownEvent.Kind.RATS:
			village.food = maxi(village.food - event.amount, 0)
		TownEvent.Kind.THIEF:
			village.gold = maxi(village.gold - event.amount, 0)
		TownEvent.Kind.PLAGUE:
			village.people = maxi(village.people - event.amount, 0)
			village.workers = mini(village.workers, village.people)
		TownEvent.Kind.DROUGHT:
			# 본성까지 공격당했을 때와 같이 모든 밭이 2씩 내려간다
			village.trample_fields(true)
	village.changed.emit()


## accepts를 통과한 것 가운데 잘 나오는 정도에 맞춰 하나를 고른다. 없으면 -1.
func _pick(is_good: bool, accepts: Callable) -> int:
	var kinds: Array[TownEvent.Kind] = []
	var total: float = 0.0
	for kind: TownEvent.Kind in rules.weights:
		if rules.weights[kind] > 0.0 and (kind in TownEvent.GOOD) == is_good and accepts.call(kind):
			kinds.append(kind)
			total += rules.weights[kind]
	if kinds.is_empty():
		return -1
	var left: float = _rng.randf() * total
	for kind: TownEvent.Kind in kinds:
		left -= rules.weights[kind]
		if left < 0.0:
			return kind
	return kinds.back()


func _make(kind: TownEvent.Kind, village: Village, wave_number: int) -> TownEvent:
	var event: TownEvent = TownEvent.new(kind)
	match kind:
		TownEvent.Kind.MIGRANTS:
			event.amount = _share_of(village.people, rules.migrants_share)
			event.morale = -rules.upset_drop if _rng.randf() < rules.upset_chance else 0.0
		TownEvent.Kind.HARVEST:
			var fields: Array[int] = village.growable_fields()
			event.field = fields[_rng.randi_range(0, fields.size() - 1)]
		TownEvent.Kind.RATS:
			event.amount = maxi(roundi(village.food * rules.rats_share), 1)
		TownEvent.Kind.THIEF:
			event.amount = mini(_rng.randi_range(rules.thief_gold.x, rules.thief_gold.y), village.gold)
		TownEvent.Kind.PLAGUE:
			event.amount = _share_of(village.people, rules.plague_share)
			_disaster_wave = wave_number
		TownEvent.Kind.DROUGHT:
			_disaster_wave = wave_number
	return event


## 아무리 적어도 한 명
func _share_of(people: int, share: Vector2) -> int:
	return maxi(roundi(people * _rng.randf_range(share.x, share.y)), 1)
