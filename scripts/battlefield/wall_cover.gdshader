shader_type canvas_item;
// 가려진 유닛 둘레의 성벽이나 본성을 옅게 한다. 규칙은 WallCover.left_at과 같다.

uniform vec3 circles[256];
uniform int circle_count = 0;
uniform float strength = 0.5;
// 도트 하나가 이 노드에서 차지하는 크기
uniform float dot_size = 2.0;

varying vec2 place;

void vertex() {
	place = VERTEX;
}

void fragment() {
	// 도트 단위로 딱 끊어지게 한다
	vec2 cell = floor(place / dot_size);
	// 원의 가장자리에서 가장 깊이 들어온 정도. 가장 깊은 값 하나만 쓰므로 겹쳐도 더 옅어지지 않는다
	float depth = 0.0;
	for (int i = 0; i < circle_count; i++) {
		depth = max(depth, circles[i].z - distance(cell, circles[i].xy));
	}
	float left = 1.0;
	if (depth > 5.0) {
		left = strength;
	} else if (depth > 2.0) {
		left = mix(strength, 1.0, 0.35);
	} else if (depth > 0.0) {
		left = mix(strength, 1.0, 0.6);
	}
	COLOR.a *= left;
}
