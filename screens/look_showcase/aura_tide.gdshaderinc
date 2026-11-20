// aura_tide.gdshaderinc: the landing page's aura of this operator, ported from
// docs/landing/index.html 828-861. The function body is the page's, line for line.
// p: pill units (origin = pill centre, 1 = half the pill's height, y UP),
// a: half width / half height of the pill, t: seconds. Returns linear light
// that the caller adds before the tone curve. Needs landing_lib.gdshaderinc.

// TIDE [-]  refine, clear: water drawing back along streamlines that wrap the pill
vec3 auraTide(vec2 p, float a, float t){
  float d = sdPill(p, a);
  if(d > 2.6 || d < -.12) return vec3(0.);
  float dd = max(d, 0.);
  vec3 teal = vec3(.06,.82,.60);
  vec3 foam = vec3(.72,1.,.92);
  float u = 1.+dd/.5;
  float k = 1./(u*u);
  float psi = p.y*(1.-k) + .30*log(u);
  float phi = p.x*(1.+k);
  vec3 col = foam*exp(-dd*30.)*.75 + teal*exp(-dd*5.)*.5;
  float de = max(sdPill(vec2(p.x*.70, p.y), a), 0.);
  float env = exp(-de*2.3)*(1.-smoothstep(1.4, 2.5, dd));
  float acc = 0.;
  float accS = 0.;
  for(int j=0;j<2;j++){
    float fj = float(j);
    float N = 7. + fj*8.;
    float ln = psi*N + .45*vnoise(vec2(phi*.9 + t*.12, psi*2. + fj*5.)) + fj*.37;
    float li = floor(ln);
    float lf = fract(ln) - .5;
    float h = hash11(li + 40. + fj*91.);
    float s = fract(phi*(.45+.4*h) + t*(.16+.22*h) + h*13.);
    float dash = smoothstep(0., .10, s)*(1.-smoothstep(.35, .85, s));
    float soft = exp(-lf*lf*14.);
    float thin = exp(-lf*lf*mix(170., 40., k));
    accS += soft*(.35+.65*dash)*(.6-.25*fj);
    acc += thin*dash*(.4+.6*h)*(1.-.35*fj);
  }
  col += teal*accS*env*.45;
  col += foam*acc*env*1.25;
  return col;
}
