// aura_prism.gdshaderinc: the landing page's aura of this operator, ported from
// docs/landing/index.html 905-942, in the game's frame. p: pill units
// (origin = pill centre, 1 = half the pill's height, y UP), a: half width /
// half height of the pill, t: seconds. Returns linear light that the caller
// adds before the tone curve. Needs landing_lib.gdshaderinc.
//
// The game's frame (particles polish, spec 15.33): the page lays its fan
// and its beam ACROSS a standing pill (the page's light runs sideways past
// it); the board's pill lies ALONG its facing (its top end leads), so the
// page's sideways beam left the lit Prism a quarter turn from its facing.
// Here the frame is turned (q = (p.y, p.x)), so the white beam comes in from
// behind and a few short rays fan out of the leading end, the way the
// outputs go; the reach, the ray count (2.6 to a radian, not 5.2), the
// second set and the beam are cut back so the light stays on the pill's
// own cell and the next one, under the beads, and agrees with the board's
// Prism effect (ParticleSpawner EFFECT_SPLIT). LightTextures._prism() is
// the same function on the CPU (the Light level); keep the two together.

// PRISM [/]  split, shift: one white beam in, two colours of rays out
vec3 auraPrism(vec2 p, float a, float t){
  float d = sdPill(p, a);
  if(d > 3.0 || d < -.12) return vec3(0.);
  p = vec2(p.y, p.x);
  float dd = max(d, 0.);
  float fade = 1.-smoothstep(.8, 1.5, dd);
  vec3 cy = vec3(.30,.86,1.);
  vec3 pk = vec3(1.,.40,.72);
  vec3 wh = vec3(.94,.95,1.);
  float ang = atan(p.y, p.x);
  float fan = 1. - smoothstep(.45, .8, abs(ang));
  vec3 col = wh*exp(-dd*28.) + (pk*.5 + cy*.2 + wh*.2)*exp(-dd*4.5)*.3;
  col += mix(cy, pk, .5+.5*sin(ang*3. + t*.2))*exp(-dd*7.)*.3*fan;
  float cu = ang*2.6 + .25*sin(t*.17) + 100.;
  float ci = floor(cu);
  float cf = fract(cu) - .5;
  float h = hash11(ci + 11.);
  vec3 rc = mix(cy, pk, mod(ci, 2.));
  float len = .45 + .6*h;
  float shim = .78 + .22*sin(t*(.35+.5*h) + h*40.);
  float core = exp(-cf*cf*280.);
  float soft = exp(-cf*cf*28.);
  col += rc*(core*.6 + soft*.12)*fan*exp(-dd*1.7/len)*shim*smoothstep(0., .04, dd)*fade;
  col += wh*core*fan*exp(-dd*5.)*.3;
  float cu2 = ang*13. - .2*sin(t*.13) + 50.;
  float ci2 = floor(cu2);
  float cf2 = fract(cu2) - .5;
  float h3 = hash11(ci2 + 71.);
  col += mix(cy, pk, mod(ci2, 2.))*exp(-cf2*cf2*40.)*fan*exp(-dd*(2.2+2.5*h3))*.08*fade;
  vec2 b = normalize(vec2(-1., .2));
  float alongB = dot(p, b);
  float perp = dot(p, vec2(-b.y, b.x));
  float inb = smoothstep(0., .3, alongB)*(1.-smoothstep(.9, 1.5, alongB));
  float pulse = .75 + .25*sin(alongB*8. + t*1.6);
  col += wh*(exp(-perp*perp*260.)*.5*pulse + exp(-perp*perp*26.)*.08)*inb;
  return col;
}
