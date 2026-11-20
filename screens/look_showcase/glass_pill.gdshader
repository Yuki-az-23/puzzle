// glass_pill.gdshader: the landing page's pill. On the page it is an HTML
// button drawn by CSS (docs/landing/index.html 201-244), not a shader; this
// is that CSS as one fragment: black glass with the operator's glow rising
// from below when idle, the five-stop fill with two corner sheens when lit.
// The gradients are the CSS ones. The inset shadows (top light, left sheen,
// bottom shade) are close copies scaled to the pill, not exact box-shadows.
//
// The quad is the pill's rectangle grown by u_pad on each side. One material
// per operator (its colours); `lit` and `half_size` per pill, so a board pill
// and a small tray pill share the maths. All lengths are layout points (CSS
// px): the CSS 1 px rings and the 2 px 3 px top light stay that thin on a
// pill of any size; only the two wide inset shades follow the pill's width,
// as the page's pill width does.
shader_type canvas_item;
render_mode unshaded;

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
// high contrast: a flat fill and a white edge
uniform float u_hc = 0.;
uniform vec4 u_flat;
instance uniform float lit = 0.;

float capsule(vec2 q, vec2 h){
  return length(vec2(q.x, max(abs(q.y) - (h.y - h.x), 0.))) - h.x;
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
  // inset 0 0 0 1px rgba(255,255,255,.07), inset 0 1px 0 rgba(255,255,255,.12)
  idle = mix(idle, vec3(1.), .07*smoothstep(-1.5, -.5, sd));
  idle = mix(idle, vec3(1.), .12*smoothstep(-.5, .5, capsule(q - vec2(0., 1.), h)));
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
  float inner = -sd;
  // inset 0 -30px 44px -20px rgba(0,0,0,.42): the bottom shade
  fill *= 1. - .42*smoothstep(.1, .9, u.y)*(1. - smoothstep(0., .55*w, inner));
  // inset 14px 0 26px -18px rgba(255,255,255,.35): the left sheen
  fill = mix(fill, vec3(1.), .35*smoothstep(.1, -.7, q.x/w)*(1. - smoothstep(0., .3*w, inner)));
  // inset 0 2px 3px rgba(255,255,255,.6), inset 0 0 0 1px rgba(255,255,255,.24)
  fill = mix(fill, vec3(1.), .6*smoothstep(-2.5, .5, capsule(q - vec2(0., 1.5), h))*step(q.y, 0.));
  fill = mix(fill, vec3(1.), .24*smoothstep(-1.5, -.5, sd));
  vec3 col = mix(idle, fill, lit);
  if(u_hc > .5){
    col = mix(u_flat.rgb*.55, u_flat.rgb, lit);
    col = mix(col, vec3(1.), smoothstep(-2.5, -1.5, sd));
  }
  // the edge: 0.6 of a window pixel each way (1.2 points on a 1x screen)
  float aw = .6*max(fwidth(sd), .0001);
  COLOR = vec4(col, 1. - smoothstep(-aw, aw, sd));
}
