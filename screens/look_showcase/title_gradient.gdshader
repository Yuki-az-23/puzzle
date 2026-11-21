// title_gradient.gdshader: the landing page's h1 fill on a Label
// (docs/landing/index.html 180-185): linear-gradient(180deg, #ffffff 0%,
// #eef2f4 46%, #a3afb9 100%) over the h1's own box, which is one line of
// line-height .95em plus padding-bottom .14em: 1.09em high (u_height).
// The page's line box is shorter than the font's content area (ascent .984 +
// descent .292 = 1.276em), so its half-leading is negative and the baseline
// sits .821em under the box's top. A Label puts its baseline at the font's
// ascent under its own top, so the box starts u_top below the Label's top
// (u_top = ascent - .821em; the owner works it out from the font).
shader_type canvas_item;

uniform float u_top = 0.;
uniform float u_height = 50.;
uniform float u_on = 1.;
varying float v_y;

void vertex(){
  v_y = VERTEX.y;
}

void fragment(){
  float t = clamp((v_y - u_top)/u_height, 0., 1.);
  vec3 mid = vec3(.933,.949,.957);
  vec3 c = t < .46 ? mix(vec3(1.), mid, t/.46) : mix(mid, vec3(.639,.686,.725), (t-.46)/.54);
  COLOR.rgb *= mix(vec3(1.), c, u_on);
}
