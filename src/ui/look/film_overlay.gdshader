// film_overlay.gdshader: the landing page's two fixed layers over the stage,
// in one quad: the CSS vignette ".vig" (docs/landing/index.html 82-85) and
// over it the film grain ".grain" (78-81: a 220 px tile at opacity 0.42 that
// never moves). The tile is made on the CPU (film_grain.gd), premultiplied,
// at one texel per window pixel: u_tile_px is its side (220 times the
// display's scale), so a speck is one pixel on any display, as in a browser.
//
// On the page these two layers lie over the stage, the title, the pills and
// the call-to-action button, and under reading text (index.html 78-88). The
// showcase's node order does the same: Stage, Board, Under, this, Ui.
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

uniform sampler2D u_tile : repeat_enable, filter_nearest;
uniform vec2 u_res = vec2(1280., 720.);
// the tile's side in texels = window pixels (220 CSS px)
uniform float u_tile_px = 220.;
uniform float u_grain_on = 1.;
uniform float u_vig_on = 1.;
// The page's values by default; the title screen gives its mock's own
// (FilmLayer.use_title_film(): a quieter grain, vignette 75% 75% at the
// centre, 55% -> 0.55).
uniform float u_grain_k = .42;
uniform vec2 u_vig_at = vec2(.5, .45);
uniform vec2 u_vig_radii = vec2(1.2, .95);
uniform float u_vig_from = .58;
uniform float u_vig_max = .42;

void fragment(){
  vec4 g = texture(u_tile, FRAGCOORD.xy/u_tile_px)*u_grain_k*u_grain_on;
  // radial-gradient(120% 95% at 50% 45%, rgba(0,0,0,0) 58%, rgba(0,0,0,0.42) 100%)
  vec2 uv = FRAGCOORD.xy/u_res;
  float e = length((uv - u_vig_at)/u_vig_radii);
  float av = u_vig_max*clamp((e - u_vig_from)/(1. - u_vig_from), 0., 1.)*u_vig_on;
  COLOR = vec4(g.rgb, 1. - (1.-av)*(1.-g.a));
}
