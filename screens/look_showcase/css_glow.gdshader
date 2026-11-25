// css_glow.gdshader: one outer CSS box-shadow, "0 0 <blur> <spread> <colour>",
// of a rounded box or of a square turned 45 degrees. Used for the landing
// page's still glows: the gauge band (index.html 293: 0 0 26px, solus at
// 0.24) and the gauge mark (295: 0 0 12px 2px, solus at 0.6). As in CSS the
// shadow is not drawn under the shape itself. Nothing here moves; u_glow
// (0..1) is the owner's eased gate for a setting change.
//
// The quad is the shape's rectangle (for the turned square: the square
// before it is turned) grown by u_pad on each side. Lengths are layout points.
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

#include "res://src/ui/look/css_lib.gdshaderinc"

uniform vec2 u_half = vec2(40., 9.);
uniform float u_radius = 9.;
uniform float u_pad = 30.;
uniform float u_blur = 26.;
uniform float u_spread = 0.;
uniform float u_turned = 0.;
uniform vec4 u_color : source_color = vec4(1.);
// 0..1: the owner eases it, so the glow never shows or goes in one frame
uniform float u_glow = 1.;

void fragment(){
  vec2 q = (UV - .5)*2.*(u_half + u_pad);
  if(u_turned > .5) q = vec2(q.x + q.y, q.y - q.x)*.70710678;
  float sd = css_box(q, u_half, u_radius);
  float a = u_glow*u_color.a*css_shadow(sd - u_spread, u_blur*.5)*(1. - css_cover(sd));
  COLOR = vec4(u_color.rgb*a, a);
}
