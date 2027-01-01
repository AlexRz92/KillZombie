shader_type spatial;
// Piel de las bestias. El movimiento es del esqueleto (scripts/beast_rig.gd); aqui solo pintura, brillo y borde de luz.
uniform sampler2D tex : source_color, filter_linear_mipmap;
uniform sampler2D glow : source_color, filter_linear_mipmap, hint_default_black;
uniform bool painted = false;       // sin textura: COLOR = piel y brillo
uniform vec3 glow_col : source_color = vec3(1.0);
uniform vec4 over = vec4(0.0);      // destello al recibir golpes, hielo, veneno
uniform vec3 rim_col : source_color = vec3(0.6, 0.7, 1.0);
uniform float glow_k = 1.6;
varying vec4 skin;

void vertex() {
	skin = COLOR;
}

void fragment() {
	vec3 alb = painted ? skin.rgb : texture(tex, UV).rgb;
	vec3 em = painted ? skin.a * mix(glow_col, alb, step(0.35, alb.r - alb.b)) : texture(glow, UV).rgb;
	ALBEDO = mix(alb, over.rgb, over.a);
	ROUGHNESS = 0.62;
	SPECULAR = 0.35;
	float f = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	EMISSION = em * glow_k * (0.86 + 0.14 * sin(TIME * 3.0)) + rim_col * f * 0.32 + over.rgb * over.a * 0.7;
}
