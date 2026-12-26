class_name DayJob
extends RefCounted
## 며칠이 걸리는 일 하나 (훈련, 공사, 정찰 등). RunState.jobs에 넣으면 하루가 끝날 때마다 줄어든다.

## 정한 날이 모두 지났을 때 한 번. 연결한 함수가 이 일 자신을 붙잡으면 메모리에서 지워지지 않으니 주의
signal finished

var title: String
## 하루를 몇 번 더 끝내야 하는지
var days_left: int


func _init(new_title: String, days: int) -> void:
	title = new_title
	days_left = days
