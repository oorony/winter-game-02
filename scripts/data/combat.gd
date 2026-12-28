class_name Combat
extends RefCounted
## 전투에서 함께 쓰는 종류 이름 모음. 로직은 넣지 않는다.

## 피해가 물리력(AD)으로 계산되는지, 마법력(AP)으로 계산되는지
enum DamageKind { PHYSICAL, MAGIC }
## 물리 공격 유형. 마법은 NONE
enum PhysType { NONE, SLASH, PIERCE, BLUNT }
## 마법 계열. 물리는 NONE
enum School { NONE, FIRE, ICE, WATER, LIGHTNING, EARTH, WIND, LIGHT, DARK }
## 기술이 닿는 모양. LINE은 상대 쪽으로 곧게 뻗어 한 줄을 모두, NEAREST는 나와 가까운 상대부터 정한 수만큼 맞힌다
enum Form { SINGLE, AREA, CHAIN, FIELD, SUMMON, BUFF, LINE, NEAREST }
## 몸 상태
enum Status { HEAT, WET, CRACK, SHOCK }
## 배치 구역 종류. WALL = 성벽 위 한 칸, GATE = 성벽 앞, KEEP = 왕의 건물 앞
enum ZoneKind { WALL, GATE, KEEP }
## 정예의 등급: 고급, 희귀, 영웅, 전설. 정예가 아니면 NONE
enum Grade { NONE, FINE, RARE, HERO, LEGEND }
## 유닛이 있는 곳. 때릴 수 있는 곳(UnitData.hits)에는 여럿을 더해서 쓴다. BUILDING은 성벽과 왕의 건물이라 유닛이 있을 수는 없다
enum Place { GROUND = 1, WALL = 2, AIR = 4, BUILDING = 8 }
## 전투 결과
enum Result { RUNNING, WIN, LOSE }
