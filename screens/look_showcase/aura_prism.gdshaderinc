// aura_prism.gdshaderinc: the landing page's aura of this operator, ported from
// docs/landing/index.html 905-942. The function body is the page's, line for line.
// p: pill units (origin = pill centre, 1 = half the pill's height, y UP),
// a: half width / half height of the pill, t: seconds. Returns linear light
// that the caller adds before the tone curve. Needs landing_lib.gdshaderinc.

// PRISM [/]  split, shift: one white beam in, two colours of rays out
vec3 auraPrism(vec2 p, float a, float t){
  float d = sdPill(p, a);
  if(d > 3.0 || d < -.12) return vec3(0.);
  p.x = -p.x;
  float dd = max(d, 0.);
  float fade = 1.-smoothstep(1.7, 2.9, dd);
  vec3 cy = vec3(.30,.86,1.);
  vec3 pk = vec3(1.,.40,.72);
  vec3 wh = vec3(.94,.95,1.);
  float ang = atan(p.y, p.x);
  float fan = 1. - smoothstep(.95, 1.5, abs(ang));
  vec3 col = wh*exp(-dd*28.) + (pk*.5 + cy*.2 + wh*.2)*exp(-dd*4.5)*.3;
  col += mix(cy, pk, .5+.5*sin(ang*3. + t*.2))*exp(-dd*7.)*.4*fan;
  float cu = ang*5.2 + .25*sin(t*.17) + 100.;
  float ci = floor(cu);
  float cf = fract(cu) - .5;
  float h = hash11(ci + 11.);
  vec3 rc = mix(cy, pk, mod(ci, 2.));
  float len = .7 + 1.5*h;
  float shim = .78 + .22*sin(t*(.35+.5*h) + h*40.);
  float core = exp(-cf*cf*70.);
  float soft = exp(-cf*cf*7.);
  col += rc*(core*.95 + soft*.28)*fan*exp(-dd*1.7/len)*shim*smoothstep(0., .04, dd)*fade;
  col += wh*core*fan*exp(-dd*5.)*.5;
  float cu2 = ang*13. - .2*sin(t*.13) + 50.;
  float ci2 = floor(cu2);
  float cf2 = fract(cu2) - .5;
  float h3 = hash11(ci2 + 71.);
  col += mix(cy, pk, mod(ci2, 2.))*exp(-cf2*cf2*40.)*fan*exp(-dd*(2.2+2.5*h3))*.35;
  vec2 b = normalize(vec2(-1., .2));
  float alongB = dot(p, b);
  float perp = dot(p, vec2(-b.y, b.x));
  float inb = smoothstep(0., .3, alongB)*(1.-smoothstep(1.7, 2.8, alongB));
  float pulse = .75 + .25*sin(alongB*8. + t*1.6);
  col += wh*(exp(-perp*perp*260.)*.9*pulse + exp(-perp*perp*26.)*.16)*inb;
  return col;
}
