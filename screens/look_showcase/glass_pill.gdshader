// glass_pill.gdshader: the landing page's pill. On the page it is an HTML
// button drawn by CSS (docs/landing/index.html 201-244), not a shader; this
// is that CSS as one fragment: black glass with the operator's glow rising
// from below when idle, the five-stop fill with two corner sheens when lit.
// The gradients are the CSS ones. The inset shadows (top light, left sheen,
// bottom shade) are close copies scaled to the pill, not exact box-shadows.
//
// The quad is the pill's rectangle grown by u_pad on each side. One material
// per operator (its colours), `lit` per pill.
shader_type canvas_item;
render_mode unshaded;

// the pill's half size and the quad's padding, in the quad's own units
uniform vec2 u_half = vec2(27., 43.);
uniform float u_pad = 2.;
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

float capsule(vec2 q){
  return length(vec2(q.x, max(abs(q.y) - (u_half.y - u_half.x), 0.))) - u_half.x;
}

void fragment(){
  vec2 q = (UV - .5)*2.*(u_half + u_pad);
  float sd = capsule(q);
  vec2 u = q/(2.*u_half) + .5;
  float w = u_half.x;
  // idle: #020203 and the glow from below
  vec3 idle = vec3(.008,.008,.012);
  float ei = length(vec2((u.x - .5)/1.3, (u.y - 1.12)/.58));
  idle = mix(idle, u_idle.rgb, u_idle.a*clamp(1. - ei/.72, 0., 1.));
  // inset 0 0 0 1px rgba(255,255,255,.07), inset 0 1px 0 rgba(255,255,255,.12)
  idle = mix(idle, vec3(1.), .07*smoothstep(-1.5, -.5, sd));
  idle = mix(idle, vec3(1.), .12*smoothstep(-.5, .5, capsule(q - vec2(0., 1.))));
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
  fill = mix(fill, vec3(1.), .6*smoothstep(-2.5, .5, capsule(q - vec2(0., 1.5)))*step(q.y, 0.));
  fill = mix(fill, vec3(1.), .24*smoothstep(-1.5, -.5, sd));
  vec3 col = mix(idle, fill, lit);
  if(u_hc > .5){
    col = mix(u_flat.rgb*.55, u_flat.rgb, lit);
    col = mix(col, vec3(1.), smoothstep(-2.5, -1.5, sd));
  }
  COLOR = vec4(col, 1. - smoothstep(-.6, .6, sd));
}
