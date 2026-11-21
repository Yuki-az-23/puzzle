// aura_kin.gdshaderinc: the landing page's aura of this operator, ported from
// docs/landing/index.html 786-826. The function body is the page's, line for line.
// p: pill units (origin = pill centre, 1 = half the pill's height, y UP),
// a: half width / half height of the pill, t: seconds. Returns linear light
// that the caller adds before the tone curve. Needs landing_lib.gdshaderinc.

// KIN [+]  merge, gather: drops and streams pulled together into the pill
vec3 auraKin(vec2 p, float a, float t){
  float d = sdPill(p, a);
  if(d > 2.8 || d < -.12) return vec3(0.);
  float dd = max(d, 0.);
  float fade = 1.-smoothstep(1.5, 2.7, dd);
  vec3 gold = vec3(1.,.52,.22);
  vec3 hot = vec3(1.,.90,.72);
  float ang = atan(p.y, p.x);
  vec2 cs = vec2(cos(ang), sin(ang));
  float r1 = vnoise(cs*3.6 + vec2(t*.06, 0.));
  float r2 = vnoise(cs*11. + vec2(0., -t*.09));
  float rays = r1*r1*r1*1.5 + r2*r2*r2*r2*1.2;
  vec3 col = hot*exp(-dd*26.)*1.1 + gold*exp(-dd*4.2)*.5;
  col += gold*rays*exp(-dd*1.3)*.6*fade;
  float fr = vnoise(cs*16. + vec2(t*.3, -t*.2));
  float fr2 = vnoise(cs*41. + vec2(-t*.4, t*.25));
  col += mix(gold, hot, .45)*exp(-dd*(7.+20.*fr))*.55 + hot*exp(-dd*(14.+40.*fr2))*.35;
  float sa = ang + .45*dd;
  float rad = length(p) + .15;
  float acc = 0.;
  for(int k=0;k<2;k++){
    float fk = float(k);
    float N = 22. + fk*16.;
    float cu = fract(sa/6.28318 + .5 + fk*.37)*N;
    float ci = floor(cu);
    float cf = fract(cu) - .5;
    float h = hash11(ci + fk*57.);
    float h2 = hash11(ci*1.73 + 9.1 + fk*13.);
    float fq = .55 + .6*h2;
    float x = fract(dd*fq + t*(.16+.2*h) + h*7.);
    float wAbs = cf*(6.28318/N)*rad;
    float line = exp(-wAbs*wAbs*(700.+500.*fk));
    float tail = exp(-x*4.5)*smoothstep(0., .03, x);
    float hx = (x-.035)/fq;
    float drop = exp(-(hx*hx + wAbs*wAbs)*1500.);
    acc += (tail*line*.8 + drop*1.6)*step(.22, h)*exp(-dd*.95);
  }
  col += (gold*.7 + hot*.5)*acc*fade;
  return col;
}
