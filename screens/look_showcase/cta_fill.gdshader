// cta_fill.gdshader: the landing page's call-to-action button ".cta"
// (docs/landing/index.html 370-379) as one fragment. On the page it is CSS:
//   background:
//     radial-gradient(120% 150% at 10% 0%, #d2f8ff 0%, rgba(210,248,255,0) 56%),
//     radial-gradient(120% 170% at 100% 100%, #ffb55a 0%, rgba(255,181,90,0) 60%),
//     linear-gradient(100deg, #8fe6f2, #f6e9cc 52%, #f6bd6a);
//   box-shadow: inset 0 0 0 1px rgba(255,255,255,.45),
//     inset 0 -10px 18px -10px rgba(120,60,0,.35),
//     0 0 22px rgba(guilt,.22), 0 0 60px rgba(grief,.16);
// The gradients are the CSS ones (the 100deg line with its CSS length, the
// two ellipses with their own radii and ends). The shadows use css_lib's
// edge. The resting state only: the page's hover glow is left out (a glow
// that appears with the pointer would be a light that rises in no time).
// Nothing here moves.
//
// The quad is the button's rectangle grown by u_pad on each side (room for
// the 60 px glow). Lengths are layout points.
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

#include "res://src/ui/look/css_lib.gdshaderinc"

uniform vec2 u_half = vec2(80., 28.);
uniform float u_pad = 64.;
// high contrast: a flat white capsule, no glow
uniform float u_hc = 0.;
// 0..1: the glows' eased gate (a setting change never cuts them in a frame)
uniform float u_glow = 1.;

void fragment(){
  vec2 q = (UV - .5)*2.*(u_half + u_pad);
  float r = min(u_half.x, u_half.y);
  float sd = css_box(q, u_half, r);
  vec2 box = 2.*u_half;
  vec2 p = q + u_half;
  // linear-gradient(100deg): the line runs along (sin, -cos) of the angle
  // and is |W sin| + |H cos| long
  vec2 dir = vec2(.98480775, .17364818);
  float len = box.x*dir.x + box.y*dir.y;
  float t = clamp(dot(q, dir)/len + .5, 0., 1.);
  vec3 c0 = vec3(.561,.902,.949);
  vec3 c1 = vec3(.965,.914,.800);
  vec3 c2 = vec3(.965,.741,.416);
  vec3 col = t < .52 ? mix(c0, c1, t/.52) : mix(c1, c2, (t - .52)/.48);
  // radial-gradient(120% 170% at 100% 100%, #ffb55a, clear at 60%)
  float eb = length((p - box)/(box*vec2(1.2, 1.7)));
  col = mix(col, vec3(1.,.710,.353), clamp(1. - eb/.60, 0., 1.));
  // radial-gradient(120% 150% at 10% 0%, #d2f8ff, clear at 56%), on top
  float ea = length((p - box*vec2(.1, 0.))/(box*vec2(1.2, 1.5)));
  col = mix(col, vec3(.824,.973,1.), clamp(1. - ea/.56, 0., 1.));
  // inset 0 -10px 18px -10px rgba(120,60,0,.35): the shadow of everything
  // outside the box grown by 10 and moved up by 10
  float hole = css_box(q - vec2(0., -10.), u_half + 10., r + 10.);
  col = mix(col, vec3(.471,.235,0.), .35*(1. - css_shadow(hole, 9.)));
  // inset 0 0 0 1px rgba(255,255,255,.45)
  col = mix(col, vec3(1.), .45*css_cover(-sd - 1.));
  float inside = css_cover(sd);
  // 0 0 60px rgba(grief,.16) under 0 0 22px rgba(guilt,.22), outside only
  float a2 = .16*u_glow*css_shadow(sd, 30.);
  float a1 = .22*u_glow*css_shadow(sd, 11.);
  vec3 grief = vec3(.953,.714,.361);
  vec3 guilt = vec3(.435,.863,.918);
  vec3 glow = guilt*a1 + grief*a2*(1. - a1);
  float glow_a = a1 + a2*(1. - a1);
  if(u_hc > .5){
    col = vec3(1.);
    glow = vec3(0.);
    glow_a = 0.;
  }
  COLOR = vec4(col*inside + glow*(1. - inside), inside + glow_a*(1. - inside));
}
