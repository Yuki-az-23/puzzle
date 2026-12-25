// glass_pill.gdshader: the landing page's pill. On the page it is an HTML
// button drawn by CSS (docs/landing/index.html 201-244), not a shader; this
// is that CSS as one fragment: black glass with the operator's glow rising
// from below when idle, the five-stop fill with two corner sheens when lit.
// The gradients are the CSS ones. The inset box-shadows are the CSS ones too
// (css_lib's Gaussian edge, sigma = blur / 2): an inset shadow is the shadow
// of everything outside a "hole", the pill moved by the offset and shrunk by
// the spread (a negative spread grows it), and it is painted inside the pill
// only. As in CSS the first shadow listed is on top.
//
// The quad is the pill's rectangle grown by u_pad on each side. One material
// per operator (its colours); `lit` and `half_size` per pill, so a board pill
// and a small tray pill share the maths. All lengths are layout points (CSS
// px): the CSS 1 px rings and the 2 px 3 px top light stay that thin on a
// pill of any size; only the two wide inset shades follow the pill's width
// (in the page pill's proportion, 186 px wide at a 1280 px page).
shader_type canvas_item;
render_mode unshaded;

#include "css_lib.gdshaderinc"

// the quad's padding and the pill's half size, in layout points
uniform float u_pad = 2.;
instance uniform vec2 half_size = vec2(27., 43.);
// linear-gradient(180deg, 0%, 20%, 38%, 62%, 100%)
uniform vec4 u_stops[5];
// radial-gradient(85% 40% at 20% 7%) and (80% 42% at 94% 20%), to clear at 72%
uniform vec4 u_sheen_a;
uniform vec4 u_sheen_b;
// radial-gradient(130% 58% at 50% 112%, idle, clear 72%)
uniform vec4 u_idle;
// the idle pill's rim in the operator's own colour (PillColors.rim()); its
// width: a share of the half length, its least, its most
uniform vec4 u_rim;
uniform vec3 u_rim_width = vec3(.116, 1.25, 2.5);
// high contrast: a flat fill and a white edge
uniform float u_hc = 0.;
uniform vec4 u_flat;
instance uniform float lit = 0.;

float capsule(vec2 q, vec2 h){
  return length(vec2(q.x, max(abs(q.y) - (h.y - h.x), 0.))) - h.x;
}

// The share of an inset box-shadow at `q` (already moved by the shadow's
// offset) of a capsule of half size `h`: spread `spread`, deviation `sigma`
// (0: a sharp edge, one window pixel wide).
float inset(vec2 q, vec2 h, float spread, float sigma){
  vec2 hh = max(h - spread, vec2(0.));
  float hole = capsule(q, hh);
  if(sigma <= 0.) return 1. - css_cover(hole);
  return 1. - css_shadow(hole, sigma);
}

void fragment(){
  vec2 h = half_size;
  vec2 q = (UV - .5)*2.*(h + u_pad);
  float sd = capsule(q, h);
  vec2 u = q/(2.*h) + .5;
  float w = h.x;
  // idle: #020203 and the glow from below
  vec3 idle = vec3(.008,.008,.012);
  float ei = length(vec2((u.x - .5)/1.3, (u.y - 1.12)/.58));
  idle = mix(idle, u_idle.rgb, u_idle.a*clamp(1. - ei/.72, 0., 1.));
  // box-shadow: inset 0 0 0 1px rgba(255,255,255,.07), inset 0 1px 0
  // rgba(255,255,255,.12): painted last to first
  idle = mix(idle, vec3(1.), .12*inset(q - vec2(0., 1.), h, 0., 0.));
  idle = mix(idle, vec3(1.), .07*inset(q, h, 1., 0.));
  // the rim, over both: a placed piece keeps the colour of its tile
  float rim = clamp(h.y*u_rim_width.x, u_rim_width.y, u_rim_width.z);
  idle = mix(idle, u_rim.rgb, inset(q, h, rim, 0.));
  // lit: the fill
  float y = u.y;
  vec3 fill = y < .20 ? mix(u_stops[0].rgb, u_stops[1].rgb, y/.20)
    : y < .38 ? mix(u_stops[1].rgb, u_stops[2].rgb, (y - .20)/.18)
    : y < .62 ? mix(u_stops[2].rgb, u_stops[3].rgb, (y - .38)/.24)
    : mix(u_stops[3].rgb, u_stops[4].rgb, (y - .62)/.38);
  float eb = length(vec2((u.x - .94)/.80, (u.y - .20)/.42));
  fill = mix(fill, u_sheen_b.rgb, clamp(1. - eb/.72, 0., 1.));
  float ea = length(vec2((u.x - .20)/.85, (u.y - .07)/.40));
  fill = mix(fill, u_sheen_a.rgb, clamp(1. - ea/.72, 0., 1.));
  // .fill::after box-shadow, painted last to first. The two wide shades are
  // in the page pill's proportion: k = this pill's width / the page's
  // (--pw at a 1280 px wide page: 14.5vw = 186 px); the thin ones are CSS px.
  float k = 2.*w/186.;
  // inset 0 -30px 44px -20px rgba(0,0,0,.42)
  fill = mix(fill, vec3(0.), .42*inset(q - vec2(0., -30.)*k, h, -20.*k, 22.*k));
  // inset 14px 0 26px -18px rgba(255,255,255,.35)
  fill = mix(fill, vec3(1.), .35*inset(q - vec2(14., 0.)*k, h, -18.*k, 13.*k));
  // inset 0 0 0 1px rgba(255,255,255,.24)
  fill = mix(fill, vec3(1.), .24*inset(q, h, 1., 0.));
  // inset 0 2px 3px rgba(255,255,255,.6)
  fill = mix(fill, vec3(1.), .6*inset(q - vec2(0., 2.), h, 0., 1.5));
  vec3 col = mix(idle, fill, lit);
  if(u_hc > .5){
    col = mix(u_flat.rgb*.55, u_flat.rgb, lit);
    col = mix(col, vec3(1.), smoothstep(-2.5, -1.5, sd));
  }
  // the edge: 0.6 of a window pixel each way (1.2 points on a 1x screen)
  float aw = .6*max(fwidth(sd), .0001);
  COLOR = vec4(col, 1. - smoothstep(-aw, aw, sd));
}
