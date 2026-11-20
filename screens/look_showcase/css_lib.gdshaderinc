// css_lib.gdshaderinc: what the CSS-drawn widgets share (cta_fill, css_glow,
// chrome_thumb): shapes as signed distances in layout points (CSS px) and the
// edge of a CSS box-shadow.
//
// A box-shadow of blur B is the shape blurred by a Gaussian of deviation
// B / 2 (CSS Backgrounds 3). Across a straight edge that is exactly
// 0.5 - 0.5 erf(d / (sigma sqrt 2)), d = distance outside the shape; it is
// used here for every shape (a close copy at round ends: the true blur of a
// small shape is a little weaker at its centre, which is covered anyway).

// Abramowitz and Stegun 7.1.27, error under 0.0005
float css_erf(float x){
  float s = sign(x); x = abs(x);
  float a = 1. + x*(.278393 + x*(.230389 + x*(.000972 + x*.078108)));
  a *= a;
  return s*(1. - 1./(a*a));
}

// share of a shadow of deviation `sigma` at distance `d` outside its shape
float css_shadow(float d, float sigma){
  return .5 - .5*css_erf(d/(max(sigma, .001)*1.41421356));
}

// a box of half size `h` with corner radius `r` (r = min(h) is a capsule)
float css_box(vec2 q, vec2 h, float r){
  vec2 d = abs(q) - (h - r);
  return length(max(d, 0.)) + min(max(d.x, d.y), 0.) - r;
}

// coverage of the inside of a shape, one window pixel wide at its edge
float css_cover(float sd){
  float aw = .6*max(fwidth(sd), .0001);
  return 1. - smoothstep(-aw, aw, sd);
}
