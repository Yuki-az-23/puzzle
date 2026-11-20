// title_gradient.gdshader: the landing page's h1 fill on a Label
// (docs/landing/index.html 180-185): linear-gradient(180deg, #ffffff 0%,
// #eef2f4 46%, #a3afb9 100%) from the top of the text to its bottom.
shader_type canvas_item;

uniform float u_height = 60.;
uniform float u_on = 1.;
varying float v_y;

void vertex(){
  v_y = VERTEX.y;
}

void fragment(){
  float t = clamp(v_y/u_height, 0., 1.);
  vec3 mid = vec3(.933,.949,.957);
  vec3 c = t < .46 ? mix(vec3(1.), mid, t/.46) : mix(mid, vec3(.639,.686,.725), (t-.46)/.54);
  COLOR.rgb *= mix(vec3(1.), c, u_on);
}
