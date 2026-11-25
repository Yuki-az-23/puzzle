// chrome_thumb.gdshader: the landing page's slider thumb (docs/landing/
// index.html 151-155), the model for the showcase's switch:
//   background: radial-gradient(circle at 35% 30%, #fff, #bcc3cf 45%, #4d5362);
//   box-shadow: 0 0 0 1px rgba(255,255,255,.55), 0 0 12px rgba(255,255,255,.3);
// The gradient is the CSS one: its circle ends at the farthest corner of the
// thumb's square. Nothing here moves or changes.
//
// The quad is the thumb's square grown by u_pad on each side. Layout points.
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

#include "res://src/ui/look/css_lib.gdshaderinc"

uniform float u_r = 9.;
uniform float u_pad = 14.;
// 0..1: the glow's eased gate (a setting change never cuts it in a frame)
uniform float u_glow = 1.;

void fragment(){
  vec2 q = (UV - .5)*2.*(u_r + u_pad);
  float sd = length(q) - u_r;
  // centre at 35% 30% of the square; radius to the corner at 100% 100%
  vec2 c = vec2(-.3, -.4)*u_r;
  float t = clamp(length(q - c)/(length(vec2(1.3, 1.4))*u_r), 0., 1.);
  vec3 mid = vec3(.737,.765,.812);
  vec3 col = t < .45 ? mix(vec3(1.), mid, t/.45) : mix(mid, vec3(.302,.325,.384), (t - .45)/.55);
  float inside = css_cover(sd);
  // the 1 px ring over the 12 px glow, both white, outside the thumb
  float ring = .55*css_cover(sd - 1.);
  float soft = .3*u_glow*css_shadow(sd, 6.);
  float out_a = ring + soft*(1. - ring);
  COLOR = vec4(col*inside + vec3(out_a)*(1. - inside), inside + out_a*(1. - inside));
}
