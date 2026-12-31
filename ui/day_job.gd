class_name DayJob
extends RefCounted
## 며칠이 걸리는 일 하나 (훈련, 공사, 정찰 등). RunState.jobs에 넣으면 하루가 끝날 때마다 줄어든다.

## 정한 날이 모두 지났을 때 한 번. 연결한 함수가 이 일 자신을 붙잡으면 메모리에서 지워지지 않으니 주의
signal finished

## 무슨 일인지. 마을 화면이 그림과 색을 고를 때 쓴다
enum Kind { BUILD, REPAIR, MAKE, SCOUT, RESEARCH, STRANGER }

var title: String
## 하루를 몇 번 더 끝내야 하는지
var days_left: int
## 처음에 며칠짜리였는지
var days: int
var kind: Kind
## 일하는 곳. 건설이면 Buildings.Kind, 수리나 이주민의 일이면 성벽 칸 번호. 정해지지 않았으면 -1
var place: int


func _init(new_title: String, new_days: int, new_kind: Kind = Kind.BUILD, new_place: int = -1) -> void:
	title = new_title
	days = new_days
	days_left = new_days
	kind = new_kind
	place = new_place
