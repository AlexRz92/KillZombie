shader_type spatial;
// Bestias: los modelos no traen esqueleto, asi que el movimiento sale de los pesos horneados por vertice.
// Con textura: COLOR = ala, pata, desfase de la pata. Pintadas por vertice: COLOR = piel y brillo, UV = pata, desfase.
// UV2 = cabeza, cola
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D glow : source_color, filter_linear_mipmap, hint_default_black;
uniform bool painted = false;
uniform bool boned = false;         // trae esqueleto: el shader solo pinta
uniform vec3 glow_col : source_color = vec3(1.0);
uniform vec4 over = vec4(0.0);      // destello al recibir golpes, hielo, veneno
uniform vec3 rim_col : source_color = vec3(0.6, 0.7, 1.0);
uniform float glow_k = 1.6;
uniform vec2 hinge = vec2(0.2, 1.0);
uniform float hip = 0.5;
uniform float stride = 0.7;
uniform float neck_sway = 0.05;
uniform float phase = 0.0;
uniform float gait = 0.0;
uniform float flap = 0.0;
uniform float fold = 0.0;
uniform float lunge = 0.0;
uniform float lift = 0.0;
varying vec4 skin;

void vertex() {
	skin = COLOR;
	if (!boned) {
	vec3 p = VERTEX;
	float wing = painted ? 0.0 : COLOR.r;
	float leg = painted ? UV.x : COLOR.g;
	float off = painted ? UV.y : COLOR.b;
	float s = sign(p.x);
	float a = (fold + flap * sin(phase - wing * 1.3)) * wing;
	vec2 q = vec2(abs(p.x) - hinge.x, p.y - hinge.y);
	vec2 r = vec2(q.x * cos(a) - q.y * sin(a), q.x * sin(a) + q.y * cos(a));
	vec2 w = mix(q, r, step(0.001, wing));
	p.x = s * (w.x + hinge.x);
	p.y = w.y + hinge.y;
	float lp = phase + off * TAU;
	float la = gait * stride * sin(lp) * leg;
	float dy = max(0.0, hip - VERTEX.y);
	p.z += sin(la) * dy;
	p.y += (1.0 - cos(la)) * dy + max(0.0, cos(lp)) * gait * leg * hip * 0.28;
	float body = 1.0 - leg;
	p.y += body * (abs(sin(phase)) * gait * 0.07 + sin(TIME * 2.1) * 0.012 * p.y);
	p.x += sin(TIME * 2.2 + p.z * 2.4) * UV2.y * 0.16;
	p.x += sin(TIME * 1.6 + VERTEX.x * 5.0) * UV2.x * neck_sway;
	p.y += sin(TIME * 1.9 + VERTEX.x * 7.0) * UV2.x * neck_sway * 0.6;
	p.z += lunge * UV2.x * 0.42;
	p.y -= lunge * UV2.x * 0.22;
	p.y += lift;
	VERTEX = p;
	}
}

void fragment() {
	vec3 alb = painted ? skin.rgb : texture(tex, UV).rgb;
	vec3 em = painted ? skin.a * mix(glow_col, alb, step(0.35, alb.r - alb.b)) : texture(glow, UV).rgb;
	ALBEDO = mix(alb, over.rgb, over.a);
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = em * glow_k * (0.86 + 0.14 * sin(TIME * 3.0)) + rim_col * f * 0.45 + over.rgb * over.a * 0.7;
}
