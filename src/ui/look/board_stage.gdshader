// board_stage.gdshader: the game board's backdrop (src/ui/entropy_backdrop.gd).
// The landing page's stage (stage_main.gdshaderinc: ground, each lit pill's
// tint wash, the pills' soft floor reflection, vignette, tone curve and the
// grain that steps), then two of the game's own terms over it:
//   - u_flat 0..1 mixes it all towards the flat bg.base of high contrast; the
//     backdrop eases it (never in one frame), so the stage, its reflection
//     and its grain leave and come back softly.
//   - The entropy patterns of spec 15.13 (order lattice, balance rings, chaos
//     contours), unchanged from the Dark Stage backdrop: dim, slow, never a
//     flash, damped towards the edges. They are added after the stage, so the
//     page's tone curve never touches them.
// The page's own helpers are named hash21 / vnoise; the patterns keep their
// own hash as e_hash / e_vnoise.
shader_type canvas_item;
render_mode unshaded;

#define STAGE_OWN_FRAGMENT
#include "landing_lib.gdshaderinc"
#include "stage_main.gdshaderinc"

uniform vec4 base_color : source_color = vec4(0.04, 0.04, 0.1, 1.0);
uniform float u_flat = 0.0;
uniform vec4 order_tint : source_color = vec4(0.23, 0.51, 0.96, 1.0);
uniform vec4 chaos_tint : source_color = vec4(0.94, 0.37, 0.2, 1.0);
uniform vec4 calm_tint : source_color = vec4(0.2, 0.83, 0.6, 1.0);
uniform float mood = 0.0;
uniform float flow = 0.0;
uniform float breath = 0.5;
uniform float strength = 1.0;
uniform float pattern_boost = 0.0;
uniform float desaturate = 0.0;
uniform vec2 rect_size = vec2(1280.0, 720.0);
uniform bool entropy_on = false;

float e_hash(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float e_vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(mix(e_hash(i), e_hash(i + vec2(1.0, 0.0)), u.x),
			mix(e_hash(i + vec2(0.0, 1.0)), e_hash(i + vec2(1.0, 1.0)), u.x), u.y);
}

vec3 tone(vec3 tint) {
	float grey = dot(tint, vec3(0.299, 0.587, 0.114));
	return mix(tint, vec3(grey), desaturate);
}

void fragment() {
	vec3 col = base_color.rgb;
	if (u_flat < 0.999) {
		vec3 stage = stage_main(vec2(FRAGCOORD.x, u_res.y - FRAGCOORD.y));
		col = mix(stage, base_color.rgb, u_flat);
	}
	if (entropy_on) {
		vec2 px = UV * rect_size;
		float order_amt = clamp(-mood, 0.0, 1.0);
		float chaos_amt = clamp(mood, 0.0, 1.0);
		float calm_amt = 1.0 - clamp(abs(mood) / 0.25, 0.0, 1.0);
		float widen = 1.0 + pattern_boost;
		float k = 0.13 * strength;
		vec3 pat = vec3(0.0);

		// ORDER: a rigid lattice with a heavier line every fourth cell; still.
		if (order_amt > 0.001) {
			float cell = 44.0;
			vec2 g = abs(fract(px / cell + 0.5) - 0.5) * cell;
			float fine = 1.0 - smoothstep(0.5 * widen, 0.5 * widen + 1.0, min(g.x, g.y));
			vec2 g4 = abs(fract(px / (cell * 4.0) + 0.5) - 0.5) * cell * 4.0;
			float major = 1.0 - smoothstep(widen, widen + 1.0, min(g4.x, g4.y));
			float lattice = max(fine * 0.5, major);
			pat += tone(order_tint.rgb) * (lattice * 1.3 + 0.18) * order_amt * k;
		}

		// CHAOS: domain-warped contour lines drifting with `flow`, warm haze,
		// and a grain that never changes over time (no flicker).
		if (chaos_amt > 0.001) {
			vec2 q = px / 170.0;
			vec2 warp = vec2(e_vnoise(q + vec2(flow * 0.6, 1.7)), e_vnoise(q * 1.3 + vec2(5.2, -flow * 0.5))) - 0.5;
			q += warp * (0.5 + 1.8 * chaos_amt);
			float n = e_vnoise(q * 1.6 + vec2(-flow * 0.3, flow * 0.2));
			float bands = abs(fract(n * (3.0 + 5.0 * chaos_amt)) - 0.5);
			float edge = 0.035 * widen;
			float iso = 1.0 - smoothstep(edge, edge + 0.05, bands);
			float grain = e_hash(floor(px / 2.0)) - 0.5;
			vec3 warm = tone(chaos_tint.rgb);
			pat += warm * (iso * 1.1 + n * 0.35) * chaos_amt * k;
			pat += warm * grain * chaos_amt * 0.06 * strength;
		}

		// BALANCE: concentric rings around the middle that breathe slowly.
		if (calm_amt > 0.001) {
			vec2 c = px - rect_size * 0.5;
			float dist = length(c);
			float ring = abs(fract(dist / 72.0 - breath * 0.3) - 0.5);
			float edge = 0.03 * widen;
			float rings = 1.0 - smoothstep(edge, edge + 0.05, ring);
			rings *= 1.0 - smoothstep(0.15, 0.7, dist / max(max(rect_size.x, rect_size.y), 1.0));
			pat += tone(calm_tint.rgb) * (rings * 0.9 + 0.12) * calm_amt * k * (0.85 + 0.15 * breath);
		}

		// The patterns fade towards the edges, as the vignette did before.
		float v = length(UV - 0.5) * 1.4;
		col += pat * (1.0 - 0.5 * smoothstep(0.55, 1.0, v));
	}
	COLOR = vec4(col, 1.0);
}
