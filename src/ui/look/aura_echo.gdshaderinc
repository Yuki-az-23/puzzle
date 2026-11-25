// aura_echo.gdshaderinc: the landing page's aura of this operator, ported from
// docs/landing/index.html 863-903. The function body is the page's, line for line.
// p: pill units (origin = pill centre, 1 = half the pill's height, y UP),
// a: half width / half height of the pill, t: seconds. Returns linear light
// that the caller adds before the tone curve. Needs landing_lib.gdshaderinc.

// ECHO [*]  split, copy: rings and ghost copies rippling outward
vec3 auraEcho(vec2 p, float a, float t){
  float d = sdPill(p, a);
  if(d > 2.6 || d < -.12) return vec3(0.);
  float dd = max(d, 0.);
  float fade = 1.-smoothstep(1.5, 2.5, dd);
  vec3 deep = vec3(.40,.44,1.);
  vec3 pale = vec3(.84,.86,1.);
  float dust = .62 + .76*vnoise(p*52.);
  vec3 col = pale*exp(-dd*28.) + deep*exp(-dd*4.)*.5;
  float f = fract(dd*2.4 - t*.30);
  float ring = exp(-f*46.) + exp(-(1.-f)*6.5)*.8;
  col += (deep*.7 + pale*.3)*ring*exp(-dd*1.35)*.8*dust*smoothstep(0., .05, dd)*fade;
  for(int j=0;j<3;j++){
    float ph = fract(t*.085 + float(j)/3.);
    float al = sin(ph*3.14159);
    al *= al;
    float off = (.35 + 1.55*ph)*a*2.;
    float sc = 1. - .22*ph;
    float tilt = .42*ph;
    for(int s=0;s<2;s++){
      float sg = (s==0) ? -1. : 1.;
      vec2 q = p - vec2(sg*off, -.12*ph);
      float th = -sg*tilt;
      float ca = cos(th);
      float sn = sin(th);
      q.y += 1.;
      q = vec2(ca*q.x + sn*q.y, -sn*q.x + ca*q.y);
      q.y -= 1.;
      float dg = sdPill(q/sc, a)*sc;
      float inside = 1.-smoothstep(-.015, .015, dg);
      float shell = exp(min(dg, 0.)*7.);
      float lift = .65 + .5*smoothstep(-1., 1., q.y);
      float fill = inside*(.03 + .36*shell)*lift;
      float rimG = exp(-abs(dg)*42.);
      float halo = (1.-inside)*exp(-max(dg, 0.)*9.)*.10;
      col += (deep*fill*dust*1.1 + pale*rimG*.5 + deep*halo)*al*(1.-.45*ph);
    }
  }
  return col;
}
