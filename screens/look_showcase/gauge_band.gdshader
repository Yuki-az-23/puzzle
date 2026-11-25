// gauge_band.gdshader: the landing page's gauge band ".g-band" (docs/landing/
// index.html 290-294): a capsule (border-radius 99px) filled with ONE
// linear-gradient(90deg, rgba(guilt,.22), rgba(solus,.2), rgba(grief,.22))
// across its whole width, ends included. Its glow is css_glow.gdshader.
// Nothing here moves. The quad is the band's rectangle; layout points.
shader_type canvas_item;
render_mode blend_premul_alpha, unshaded;

#include "res://src/ui/look/css_lib.gdshaderinc"

uniform vec2 u_half = vec2(40., 9.);

void fragment(){
  vec2 q = (UV - .5)*2.*u_half;
  float sd = css_box(q, u_half, min(u_half.x, u_half.y));
  float t = UV.x;
  vec4 guilt = vec4(.435,.863,.918,.22);
  vec4 solus = vec4(1.,.957,.878,.20);
  vec4 grief = vec4(.953,.714,.361,.22);
  // CSS interpolates gradient stops in premultiplied space
  vec4 a = vec4(guilt.rgb*guilt.a, guilt.a);
  vec4 b = vec4(solus.rgb*solus.a, solus.a);
  vec4 c = vec4(grief.rgb*grief.a, grief.a);
  vec4 col = t < .5 ? mix(a, b, t*2.) : mix(b, c, (t - .5)*2.);
  COLOR = col*css_cover(sd);
}
