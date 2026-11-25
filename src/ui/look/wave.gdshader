// wave.gdshader: the forward waves of the sample board, on ONE additive rect
// the size of the board field (SampleBoard). The maths is ShowcaseWave's
// (showcase_wave.gd: front_value(), soft_cap()); its constants come in as
// uniforms from there (u_shape, u_shape2, u_cap), so the two cannot drift
// apart. tests/unit/test_showcase_wave.gd checks that maths.
//
// u_wa[i] = (origin x, origin y, dir x, dir y) in cells; u_wb[i] = (t - the
// crest's start at the arrival, in seconds; the way to the edge L in cells;
// the operator kind 0-3; gain 0..1, 0 = slot unused); u_wc[i].x = that
// front's own speed in cells/s (0 = u_shape.x). The game's board
// (src/ui/look/wave_layer.gd, ReplayLightPlan) sends it, so a faster replay's
// crest still leads its particles. The loop has a fixed bound (WAVE_SLOTS =
// 8, as WebGL wants) and skips an unused slot at once.
//
// Texture (the operator's character), always FIXED IN SPACE, drifting at
// most 0.1 units a second: it only shapes the light the eased envelope
// brings; it never makes a pixel change fast. It multiplies the light by
// 0.4 .. 1.0. Kin sparks, Tide field lines along the way, Echo rings round
// the operator, Prism rays fanning out in its cyan and pink. No red.
shader_type canvas_item;
render_mode blend_add, unshaded;

#include "landing_lib.gdshaderinc"

uniform vec2 u_cells = vec2(5., 4.);
uniform vec4 u_wa[8];
uniform vec4 u_wb[8];
uniform vec4 u_wc[8];
// (speed cells/s, rise s, fall s, half width at the operator)
uniform vec4 u_shape = vec4(6., .65, .8, .34);
// (widen per cell, fade share, back, 0)
uniform vec4 u_shape2 = vec4(.09, .3, .45, 0.);
// (knee, cap)
uniform vec2 u_cap = vec2(.9, 1.2);
// Kin, Tide, Echo, Prism cyan, Prism pink
uniform vec4 u_colors[5];
uniform float u_time = 0.;
// linear light of one front's peak
uniform float u_gain = .2;

void fragment(){
  vec2 p = UV*u_cells;
  vec3 col = vec3(0.);
  float sum = 0.;
  for(int i=0;i<8;i++){
    vec4 b = u_wb[i];
    if(b.w <= 0.) continue;
    vec4 a = u_wa[i];
    vec2 rel = p - a.xy;
    vec2 dir = a.zw;
    float d = dot(rel, dir);
    float s = dot(rel, vec2(-dir.y, dir.x));
    float L = b.y;
    if(d <= -u_shape2.z || d >= L) continue;
    float hw = u_shape.w + u_shape2.x*max(d, 0.);
    float q = s/hw;
    float form = exp(-q*q)*smoothstep(-u_shape2.z, .1, d)*(1. - smoothstep(u_shape2.y*L, L, d));
    float speed = u_wc[i].x > 0. ? u_wc[i].x : u_shape.x;
    float tau = b.x - d/speed;
    float env = tau <= 0. ? smoothstep(-u_shape.y, 0., tau) : 1. - smoothstep(0., u_shape.z, tau);
    float v = form*env*b.w;
    if(v <= .0001) continue;
    int kind = int(b.z + .5);
    vec3 c = u_colors[min(kind, 3)].rgb;
    float tex = 1.;
    if(kind == 0){
      // Kin: sparks gathered along the way
      float n = vnoise(vec2(d*5. + u_time*.1, s*7.));
      float spark = smoothstep(.6, .92, n);
      tex = .45 + .55*spark;
      c = mix(c, vec3(1., .93, .78), spark*.6);
    } else if(kind == 1){
      // Tide: field lines along the way, gently wavering
      float ln = s*9. + .5*vnoise(vec2(d*1.1 - u_time*.1, s*2.));
      float f = fract(ln) - .5;
      tex = .4 + .6*exp(-f*f*40.);
    } else if(kind == 2){
      // Echo: rings round the operator
      float f = fract(length(rel)*2.2 - u_time*.1) - .5;
      tex = .4 + .6*exp(-f*f*30.);
    } else {
      // Prism: rays fanning out, cyan and pink in turn
      float cu = atan(s, max(d, 0.) + .35)*9. + 50.;
      float cf = fract(cu) - .5;
      tex = .4 + .6*exp(-cf*cf*18.);
      c = mix(u_colors[3].rgb, u_colors[4].rgb, mod(floor(cu), 2.));
    }
    col += c*v*tex;
    sum += v;
  }
  if(sum > u_cap.x){
    float room = u_cap.y - u_cap.x;
    col *= (u_cap.x + room*(1. - exp(-(sum - u_cap.x)/room)))/sum;
  }
  COLOR = vec4(col*u_gain, 1.);
}
