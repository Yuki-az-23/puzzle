# Porting map: docs/landing/index.html -> the Godot look showcase

Source: `docs/landing/index.html` (2123 lines). Line numbers below are of that file.
Code blocks are cut from the file by line range, unchanged. Read fully: CSS 4-407, markup
408-628, GLSL 711-1009, WebGL plumbing and drawStage 1165-1345, the frame loop and events
1936-2123. Only skimmed (not needed for the showcase): the face shader FACE_FS 1018-1163,
its 2D fallback 1346-1460, the 2D "world" canvas 1463-1935 (with the sound code).

## 0. The page in one picture

| Layer (z) | What | Where |
|---|---|---|
| 0 | `<canvas id="stage">`, fixed, full viewport, opaque WebGL1. ONE fragment shader draws: ground tint, per-pill tint wash, the active pill's aura, the floor reflection, the face glow, vignette, tone curve, grain | CSS 75, GLSL 765-1008 |
| 1 | The pills themselves: HTML `<button class="pill">`, drawn by CSS only (black glass idle, gradient fill when `.on`). **The pill is NOT in the shader.** The shader only knows each pill's rectangle | CSS 201-251, markup 459-510 |
| 59 | `.vig`: a CSS radial vignette (second vignette, on top of the shader's own) | CSS 82-85 |
| 60 | `.grain`: fixed SVG noise tile, 220 px, opacity 0.42 (second grain, static, on top of the shader's stepping grain) | CSS 78-81 |
| 61 | `.text` sections and footer: long text is ABOVE grain and vignette | CSS 87-88 |

There is no violet glow term in the stage shader. Violet on the page is `--chaos` (#b9a0ff)
and the CSS radial `rgba(124, 84, 232, 0.22)` of `.world::before` (line 323). The stage's
only free-standing glow is the face glow (uFace, blue to amber, lines 992-999). If the
showcase wants a "violet glow", it has to be a new term in the page's language (same form
as the face glow: `col += c*exp(-r2*1.05)*(.05+.07*k)`); say so in the showcase legend.

## 1. GLSL, copied exactly

### 1.1 Precision header (711-717)
```glsl
  var PREC = `
#ifdef GL_FRAGMENT_PRECISION_HIGH
precision highp float;
#else
precision mediump float;
#endif
`;
```

### 1.2 LIB helpers: hash11, hash21, hash22, vnoise, sdRBox (719-728)

```glsl
float hash11(float p){ p = fract(p*.1031); p *= p+33.33; p *= p+p; return fract(p); }
float hash21(vec2 p){ vec3 p3 = fract(vec3(p.xyx)*.1031); p3 += dot(p3, p3.yzx+33.33); return fract((p3.x+p3.y)*p3.z); }
vec2 hash22(vec2 p){ vec3 p3 = fract(vec3(p.xyx)*vec3(.1031,.1030,.0973)); p3 += dot(p3, p3.yzx+33.33); return fract((p3.xx+p3.yz)*p3.zy); }
float vnoise(vec2 p){
  vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.-2.*f);
  return mix(mix(hash21(i), hash21(i+vec2(1.,0.)), f.x), mix(hash21(i+vec2(0.,1.)), hash21(i+vec2(1.,1.)), f.x), f.y);
}
float sdRBox(vec2 p, vec2 b, float r){ vec2 q = abs(p)-b+r; return length(max(q,0.)) + min(max(q.x,q.y),0.) - r; }
```

Notes: the hashes are the sine-free "hash without sine" forms, so they are stable across
GPUs at highp. `hash22` and `sdRBox` are used only by the face shader and `dashLayer`
(733-761, the face's dash field; not used by the stage). The stage needs hash11, hash21,
vnoise and sdPill only.

### 1.3 Stage uniforms (765-775)
```glsl
uniform vec2 uRes;
uniform float uTime;
uniform float uGrain;
uniform vec4 uPill[4];
uniform float uAct[4];
uniform float uRefW[4];
uniform vec4 uCalm[2];
uniform float uFloor;
uniform vec4 uFace;
uniform vec3 uBands;
```

### 1.4 sdPill and tintOf (777-784)

```glsl
float sdPill(vec2 p, float a){ p = abs(p); return length(vec2(p.x, max(p.y-(1.-a), 0.))) - a; }

vec3 tintOf(int i, vec2 p){
  if(i==0) return vec3(1.,.47,.22);
  if(i==1) return vec3(.06,.86,.62);
  if(i==2) return vec3(.42,.47,1.);
  return mix(vec3(1.,.36,.68), vec3(.26,.80,1.), smoothstep(-.4, 1.9, -p.x));
}
```

`sdPill(p, a)`: a vertical capsule in pill units: half height 1, radius (= half width) `a`.
`tintOf`: Kin (1, .47, .22), Tide (.06, .86, .62), Echo (.42, .47, 1), Prism = pink
(1, .36, .68) to cyan (.26, .80, 1) mixed by `smoothstep(-.4, 1.9, -p.x)` (pink on the
right, cyan far left).

### 1.5 auraKin (786-826)
```glsl
/* KIN [+]  merge, gather: drops and streams pulled together into the pill */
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
```

### 1.6 auraTide (828-861)

```glsl
/* TIDE [-]  refine, clear: water drawing back along streamlines that wrap the pill */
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
```

### 1.7 auraEcho (863-903)

```glsl
/* ECHO [*]  split, copy: rings and ghost copies rippling outward */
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
```

### 1.8 auraPrism (905-942)

```glsl
/* PRISM [/]  split, shift: one white beam in, two colours of rays out */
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
```

Aura facts:
- Signature `(vec2 p, float a, float t)`: `p` in pill units (origin = pill centre, 1 = half
  the pill's HEIGHT, **y up**), `a` = halfWidth / halfHeight (0.625 on the page, see 3),
  `t` = seconds.
- Early out: nothing inside the pill deeper than d < -0.12, nothing beyond d > 2.8 (Kin),
  2.6 (Tide, Echo), 3.0 (Prism). So an aura reaches about 3 half-heights (1.5 pill
  heights) past the pill edge. A quad that holds any aura: half size (a + 3.0, 1 + 3.0)
  pill units; a 4 x 4 half-size square is safe.
- Loops are small and constant: Kin 2, Tide 2, Echo 3 x 2 (6 sdPill), Prism none.
  Per pixel: Kin 4 vnoise + atan + cos/sin; Tide 2 vnoise + log; Echo 1 vnoise + 6 ghost
  pills; Prism atan + a few exp. Echo and Kin are the dear ones.
- Direction matters (y up): Tide's `psi` uses p.y; Echo's ghosts drift to both sides and
  slightly down (`-.12*ph`), pivot at the pill's bottom (`q.y += 1.`), `lift` brighter
  upward; Prism flips x (`p.x = -p.x`), fans its rays to the page's LEFT and the white
  beam comes in from the page's right, slightly from below (`b = normalize(-1, .2)` in
  flipped space). Port with p.y pointing up or the pictures come out upside down.
- The aura's output is linear light that is ADDED before the tone curve (see main).

### 1.9 Stage main() (944-1008)
```glsl
void main(){
  vec2 fc = gl_FragCoord.xy;
  vec2 uv = fc/uRes;
  vec3 col = vec3(.010,.010,.014);
  vec3 glow = vec3(0.);
  vec3 flo = vec3(0.);
  /* text keeps a calm dark backing: the auras dim inside these soft ellipses */
  float calm = 1.;
  for(int c=0;c<2;c++){
    vec4 cr = uCalm[c];
    if(cr.z > 1.){
      vec2 ce = (fc - cr.xy)/cr.zw;
      calm *= mix(.05, 1., smoothstep(.8, 2.2, length(ce*vec2(.8,1.))));
    }
  }
  for(int i=0;i<4;i++){
    vec4 pl = uPill[i];
    if(pl.w < 1.) continue;
    float act = uAct[i];
    vec2 p = (fc - pl.xy)/pl.w;
    float a = pl.z/pl.w;
    vec3 tint = tintOf(i, p);
    float dep = (uFloor - fc.y)/pl.w;
    if(act > .002){
      float R = length(p*vec2(.5,.75));
      col += tint*act*(.12*exp(-R*.8) + .012);
      if(R < 4.){
        vec3 au;
        if(i==0) au = auraKin(p, a, uTime);
        else if(i==1) au = auraTide(p, a, uTime);
        else if(i==2) au = auraEcho(p, a, uTime);
        else au = auraPrism(p, a, uTime);
        glow += au*act*calm*(1.-smoothstep(-.9, .02, dep));
      }
    }
    if(dep > -1.2 && dep < 3.4){
      float w = uRefW[i];
      float below = smoothstep(0., .30, dep);
      float dpos = max(dep, 0.);
      float sd = sdPill(vec2(p.x, dep-1.), a);
      float b = .16 + .36*dpos;
      float cover = 1.-smoothstep(-b, b, sd);
      vec3 r = tint*(.05 + .62*act)*cover*exp(-dpos*1.15)*below*w;
      r += tint*act*w*.20*exp(-length(vec2(p.x*.5, dep*1.2))*1.5)*below;
      r += tint*act*.09*exp(-dep*dep*9.)*exp(-abs(p.x)*.28)*calm;
      flo += r;
    }
  }
  if(uFace.z > 1.){
    vec2 fp = (fc - uFace.xy)/uFace.z;
    float fr = dot(fp, fp);
    if(fr < 9.){
      vec3 fcol = mix(vec3(.14,.58,1.)*(.55+uBands.y), vec3(1.,.56,.16)*(.55+uBands.x), smoothstep(-.8, .8, fp.x));
      col += fcol*exp(-fr*1.05)*(.05 + .07*uFace.w);
    }
  }
  col += flo + glow;
  float vg = length((uv-.5)*vec2(1.15,1.));
  col *= 1. - .32*smoothstep(.35, .95, vg);
  col = 1. - exp(-col*1.3);
  vec2 gp = fc + uGrain*vec2(37.,17.);
  float g = hash21(gp) + hash21(gp.yx*1.31 + 19.7) - 1.;
  col += g*(.026 + .045*dot(col, vec3(.3,.5,.2)));
  gl_FragColor = vec4(max(col, 0.), 1.);
}
```

main(), step by step (fc = gl_FragCoord.xy, canvas pixels, origin bottom left, y up):
1. Ground: `col = vec3(.010, .010, .014)` (near black, a touch blue).
2. `calm` (952-958): up to 2 soft ellipses (uCalm = centre x, y, half w, half h; used when
   half w > 1) where the aura is dimmed to 5 %: `mix(.05, 1., smoothstep(.8, 2.2,
   length(ce*vec2(.8, 1.))))`. On the page: the rule text and the section heading.
   In the game: behind any text that sits near an operator (HUD labels, banner).
3. Per pill i (959-991), skipped when uPill[i].w < 1:
   - `p = (fc - centre)/halfH`, `a = halfW/halfH`, `tint = tintOf(i, p)`,
     `dep = (uFloor - fc.y)/halfH` (0 at the floor line, positive BELOW it).
   - If `act > .002`: tint wash `col += tint*act*(.12*exp(-R*.8) + .012)` with
     `R = length(p*vec2(.5, .75))` (note the constant `.012`: the whole screen takes a
     1.2 % tint of the active operator); and when `R < 4.` the aura:
     `glow += aura*act*calm*(1. - smoothstep(-.9, .02, dep))`: the aura fades out over the
     0.9 half-heights above the floor line and is gone below it.
   - Floor reflection, when `-1.2 < dep < 3.4`, weight `w = uRefW[i]`:
     `below = smoothstep(0., .30, dep)`; a mirrored pill shape `sd = sdPill(vec2(p.x,
     dep - 1.), a)` (its centre one half-height under the floor line) with a blur that
     grows with depth `b = .16 + .36*dpos`, `cover = 1 - smoothstep(-b, b, sd)`;
     `r = tint*(.05 + .62*act)*cover*exp(-dpos*1.15)*below*w` (an idle pill still
     reflects at 5 %), plus a soft pool `tint*act*w*.20*exp(-length(vec2(p.x*.5,
     dep*1.2))*1.5)*below`, plus the horizon line `tint*act*.09*exp(-dep*dep*9.)*
     exp(-abs(p.x)*.28)*calm` (a thin lit line along the floor edge, not weighted by w).
4. Face glow (992-999): `fp = (fc - uFace.xy)/uFace.z`, colour from blue
   (.14, .58, 1)*(.55 + mid) to amber (1, .56, .16)*(.55 + low) across x,
   `col += fcol*exp(-dot(fp,fp)*1.05)*(.05 + .07*awake)`. Skipped when uFace.z <= 1.
5. `col += flo + glow`.
6. Vignette (1001-1002): `vg = length((uv - .5)*vec2(1.15, 1.))`,
   `col *= 1. - .32*smoothstep(.35, .95, vg)`.
7. Tone curve (1003): `col = 1. - exp(-col*1.3)`.
8. Grain (1004-1006), AFTER the tone curve: `gp = fc + uGrain*vec2(37., 17.)`,
   `g = hash21(gp) + hash21(gp.yx*1.31 + 19.7) - 1.` (triangular, -1..1, mean 0),
   `col += g*(.026 + .045*dot(col, vec3(.3, .5, .2)))`. Amplitude: 0.026 on black, at most
   0.071 on white. Per canvas pixel (device pixels, see 2).
9. `gl_FragColor = vec4(max(col, 0.), 1.)`. Opaque.

## 2. How the JavaScript feeds the shader

### 2.1 State and constants (1232-1254)
```js
  // which parts are on screen: only those are animated. near: the pills are
  // close enough for some of their light to show, so the stage follows a scroll
  var vis = { hero: true, ops: true, near: true, world: true };
  // the markup already has Kin active with its rule written; starting from it
  // means the live region is not written, and not spoken, on page load
  var act = [0, 0, 0, 0], activeIdx = 0;
  // the face's state; low / mid / high are the music's three bands, 0 to 1
  var snd = { on: false, awake: 0, open: 0, vol: 0.4, volE: 0.4, tC: 3.1, tA: 1.7, tS: 0.6, tW: 0, restart: 0, low: 0, mid: 0, high: 0, key: 0, sl: 1.3, sw: 1.15 };
  // what the sound hands to the picture: the analyser, the C / F crossfade
  // position (0 = C major, 1 = F major) and the stroke the noise colour asks for
  var music = { analyser: null, freq: null, rate: 48000, key: 0, sl: 1.3, sw: 1.15, lo: [0, 0, 0], hi: [0.2, 0.2, 0.2], raw: [0, 0, 0] };
  var raf = 0, last = 0, time = 0, stageDirty = true, faceDirty = true, worldDirty = true, faceShown = false, perfAcc = 0, perfN = 0;
  var booted = false;
  var STILL_T = 7.3;

  function ease(x) { return x * x * (3 - 2 * x); }
  function clamp(v, a, b) { return v < a ? a : (v > b ? b : v); }
  function clamp01(x) { return x < 0 ? 0 : (x > 1 ? 1 : x); }
  function approach(v, tgt, step) { return v < tgt ? Math.min(tgt, v + step) : Math.max(tgt, v - step); }
  function follow(v, tgt, dt, tau) { return v + (tgt - v) * (1 - Math.exp(-dt / tau)); }
  function dpr() { return Math.min(win.devicePixelRatio || 1, 2); }

  /* Both start after the first paint (bootGL) and finish when their shader
```

### 2.2 Canvas size (1287-1294): device pixels, dpr capped at 2, at most 2.3 M pixels, times quality q

```js
    var w = stageCv.clientWidth || win.innerWidth || 1, h = stageCv.clientHeight || win.innerHeight || 1;
    var s = dpr() * S.q, cap = 2.3e6;
    if (w * h * s * s > cap) { s = Math.sqrt(cap / (w * h)); }
    var W = Math.max(2, Math.round(w * s)), H = Math.max(2, Math.round(h * s));
    if (stageCv.width !== W || stageCv.height !== H) { stageCv.width = W; stageCv.height = H; }
    S.w = w; S.h = h;
  }
  function sizeFace() {
```

### 2.3 drawStage and rectTo (1304-1341)

```js
  function rectTo(buf, o, el, sx, sy, vh, pad) {
    var r = el.getBoundingClientRect();
    buf[o] = (r.left + r.width * 0.5) * sx;
    buf[o + 1] = (vh - (r.top + r.height * 0.5)) * sy;
    buf[o + 2] = (r.width * 0.5 + pad) * sx;
    buf[o + 3] = (r.height * 0.5 + pad) * sy;
    return r;
  }
  function drawStage(t, grain) {
    if (!S.ok) { return; }
    var gl = S.gl, U = S.U, i, r;
    sizeStage();
    var W = stageCv.width, H = stageCv.height, sx = W / S.w, sy = H / S.h, vh = S.h;
    gl.viewport(0, 0, W, H);
    var maxB = -1e9, bottoms = [];
    for (i = 0; i < 4; i += 1) {
      r = rectTo(pillBuf, i * 4, pills[i], sx, sy, vh, 0);
      bottoms[i] = r.bottom;
      if (r.bottom > maxB) { maxB = r.bottom; }
      actBuf[i] = ease(act[i]);
    }
    // only the lowest row of pills stands on the floor
    for (i = 0; i < 4; i += 1) { refBuf[i] = bottoms[i] > maxB - 8 ? 1 : 0.3; }
    rectTo(calmBuf, 0, ruleEl, sx, sy, vh, 6);
    rectTo(calmBuf, 4, opsHead, sx, sy, vh, 10);
    var fl = floorEl.getBoundingClientRect();
    var fa = faceEl.getBoundingClientRect();
    gl.uniform2f(U.uRes, W, H);
    gl.uniform1f(U.uTime, t);
    gl.uniform1f(U.uGrain, grain);
    gl.uniform4fv(U.uPill, pillBuf);
    gl.uniform1fv(U.uAct, actBuf);
    gl.uniform1fv(U.uRefW, refBuf);
    gl.uniform4fv(U.uCalm, calmBuf);
    gl.uniform1f(U.uFloor, (vh - (fl.top + 6)) * sy);
    gl.uniform4f(U.uFace, (fa.left + fa.width * 0.5) * sx, (vh - (fa.top + fa.height * 0.5)) * sy, fa.width * 0.5 * sx, ease(snd.awake));
    gl.uniform3f(U.uBands, snd.low, snd.mid, snd.high);
    gl.drawArrays(gl.TRIANGLES, 0, 3);
```

| Uniform | Type | Fed with | Units / range |
|---|---|---|---|
| uRes | vec2 | canvas width, height | canvas pixels |
| uTime | float | `time` (sum of dt, dt clamped to 0..0.05 s); `STILL_T = 7.3` under reduced motion | seconds |
| uGrain | float | `Math.floor(time * 14) % 251`; `0` under reduced motion | integer 0..250: the grain pattern changes 14 times a second by shifting the hash lookup by (37, 17) px per step |
| uPill[4] | vec4 | each pill's `getBoundingClientRect()`: (centre x, centre y, half width, half height), pad 0 | canvas pixels, **y up** (`vh - y`) |
| uAct[4] | float | `ease(act[i])`, ease = smoothstep `x*x*(3-2x)`; `act[i]` moves LINEARLY to 1 (active) or 0 at `dt / 0.8` per frame (1949-1956) | 0..1; 0.8 s both ways |
| uRefW[4] | float | 1 for pills of the lowest row (bottom within 8 px of the lowest), else 0.3 | reflection weight |
| uCalm[2] | vec4 | rects of the rule text (pad 6) and the section head (pad 10): centre, half sizes | canvas pixels, y up |
| uFloor | float | `(vh - (floor.top + 6)) * sy`: 6 CSS px under the top of the `.floor` element, which starts 10 px under the rule text | canvas pixels, y up |
| uFace | vec4 | face centre x, y, half width, `ease(snd.awake)` | pixels; w 0..1 |
| uBands | vec3 | low, mid, high of the music, 0..1 (only .x and .y are used by the stage) | 0..1 |

Geometry: fullscreen triangle `[-1,-1, 3,-1, -1,3]`, vertex shader
`attribute vec2 aPos;void main(){gl_Position=vec4(aPos,0.,1.);}` (1165). Context:
`alpha: false, antialias: false, depth: false` (1264). No blending: one opaque pass.

### 2.4 The frame loop (1942-2018), the parts the stage uses
```js
  function frame(nowMs) {
    raf = 0;
    var rawDt = last ? (nowMs - last) / 1000 : 0.016;
    last = nowMs;
    var dt = Math.min(Math.max(rawDt, 0), 0.05);
    // what is in the middle of a change: the pills' light (the stage draws
    // it) and the face (waking, blinking, the volume easing)
    var still = !!mqReduce.matches, stageMove = false, faceMove = false, i, tg;
    // the shaders are compiled after this first frame is on screen
    if (!booted) { booted = true; win.setTimeout(bootGL, 50); }

    for (i = 0; i < 4; i += 1) {
      tg = i === activeIdx ? 1 : 0;
      if (act[i] !== tg) { act[i] = approach(act[i], tg, dt / 0.8); stageMove = true; }
    }
```

```js
    // a part that changed off screen is marked dirty when it comes back.
    var faceLive = !still && vis.hero && snd.awake > 0;
    var stageLive = S.ok && !still && (vis.ops || faceLive);
    var worldLive = world.ok && !still && vis.world;
    var t = still ? STILL_T : time, shaders = 0;
    if (S.ok && (stageDirty || stageLive || (stageMove && vis.near) || (faceMove && vis.hero))) {
      drawStage(t, still ? 0 : Math.floor(time * 14) % 251);
      shaders += 1;
    }
    stageDirty = false;
    if (faceDirty || faceLive || (faceMove && vis.hero)) { drawFace(); if (F.ok) { shaders += 1; } }
    if (worldLive) { world.frame(dt, time); }
    else if (worldDirty && world.ok) { if (still) { world.still(); } else { world.frame(0, time); } }
    worldDirty = false;

    // Slow frames while a shader is drawn lower the quality of both shader
    // canvases, in steps down to half; the sizes follow at the next draw.
    // Frames where no shader ran say nothing about the shaders, so they are
    // not counted.
    if (!still && shaders && rawDt < 0.25) {
      perfAcc += rawDt; perfN += 1;
      if (perfN >= 40) {
        if (perfAcc / perfN > 0.04 && S.q > 0.5) { S.q = Math.max(0.5, S.q * 0.8); stageDirty = true; faceDirty = true; }
        perfAcc = 0; perfN = 0;
      }
    }

    if (!doc.hidden && (stageMove || faceMove || stageLive || faceLive || worldLive)) { raf = win.requestAnimationFrame(frame); }
    else { last = 0; }
```

- Exactly ONE pill is active at a time (`activeIdx`; hover, focus or click: 2036-2058).
  The showcase lights several at once: the shader already sums any number.
- `act` timing on the page: linear 0.8 s up AND down, then smoothstep. The game rule
  (`src/ui/stage_light.gd`: rise 0.5 s, fall 0.8 s, linear `level`) is what the showcase
  uses; feed the aura `ease(level)` or `level`, both obey the 0.5 s floor.
- Reduced motion on the page (`still`): `uTime` frozen at 7.3, `uGrain` 0 (grain stays,
  as a fixed pattern), no continuous redraw. The aura is still shown (frozen) and `act`
  still eases over 0.8 s. The showcase's rule is stricter (no aura at all): that is the
  task's choice, not the page's. CSS under reduced motion (402-406): no keyframe
  animations; pill and CTA transitions keep only colour and box-shadow (no transform).
- Adaptive quality (2005-2015): the mean frame time of 40 shader frames over 40 ms lowers
  `S.q` by x0.8 down to 0.5 (the canvas gets smaller; CSS stretches it). The grain gets
  coarser with it.
- Draw only when needed: nothing is drawn while the tab is hidden or the pills are far
  off screen.
- No WebGL (`html:not(.gl)`, 245-252): the active pill gets a CSS box-shadow glow instead:
  `0 0 5px 1px rgba(255,255,255,.9), 0 0 16px 3px rgba(c,.9), 0 0 46px 10px rgba(c,.5),
  0 0 110px 30px rgba(c,.26)`. This is the page's own "Light" look: a good model for the
  showcase's Light graphics level.

## 3. Pills: position, size, drawing

- Size (202, 214): width `--pw: clamp(148px, 14.5vw, 188px)`, height `pw * 1.6`,
  `border-radius: 999px` (a capsule). So halfW : halfH = 1 : 1.6, `a = 0.625`.
  Gap between pills `clamp(36px, 6.4vw, 92px)`. Under 820 px: 2 x 2, `pw = min(40vw,
  168px)`, row gap 56 px.
- The shader takes the rectangle as is: aura space is centred on the pill, scaled by its
  half height. The aura starts at the pill's edge (d = 0) with the hot rim
  (`exp(-dd*26..30)`), so the CSS pill and the shader rim meet exactly; the pill covers
  d < 0.
- `.pill.on` scales 1.02 (0.8 s). The rect read each frame includes the scale.
- In the game a cell is far smaller than a page pill (page halfH 118-150 CSS px). The
  aura scales with halfH; keep `a` = the game pill's own width / height ratio. A pill in
  a 64 px cell with halfH 26 px has an aura reach of about 78 px (over a cell). The hot
  rim `exp(-dd*26.)` is then under 1 px wide: expect to see the mid terms, not the rim.

### 3.1 The pill is HTML + CSS (201-244)
```css
.op-kin { --c: var(--kin-rgb); --idle: rgba(196, 52, 40, 0.44); --fill: var(--kin-fill); }
.op-tide { --c: var(--tide-rgb); --idle: rgba(16, 140, 104, 0.44); --fill: var(--tide-fill); }
.op-echo { --c: var(--echo-rgb); --idle: rgba(66, 66, 214, 0.46); --fill: var(--echo-fill); }
.op-prism { --c: var(--prism-rgb); --idle: rgba(196, 40, 124, 0.44); --fill: var(--prism-fill); }
/* the pill: black glass when idle, iridescent when active */
.pill {
  position: relative; z-index: 1; display: block; width: var(--pw); height: calc(var(--pw) * 1.6); margin: 0; padding: 0;
  border: 0; border-radius: 999px; overflow: hidden; font: inherit; color: #cfd4d8; cursor: pointer; touch-action: manipulation;
  background: radial-gradient(130% 58% at 50% 112%, var(--idle), rgba(0, 0, 0, 0) 72%), #020203;
  box-shadow: inset 0 0 0 1px rgba(255, 255, 255, 0.07), inset 0 1px 0 rgba(255, 255, 255, 0.12), 0 34px 60px -34px #000;
  transition: transform 0.8s cubic-bezier(0.2, 0.7, 0.2, 1), color 0.8s ease, box-shadow 0.8s ease;
}
.pill .fill { position: absolute; inset: 0; border-radius: inherit; opacity: 0; transition: opacity 0.85s ease; background: var(--fill); }
.pill .fill::after {
  content: ""; position: absolute; inset: 0; border-radius: inherit;
  box-shadow: inset 0 2px 3px rgba(255, 255, 255, 0.6), inset 0 0 0 1px rgba(255, 255, 255, 0.24),
    inset 14px 0 26px -18px rgba(255, 255, 255, 0.35), inset 0 -30px 44px -20px rgba(0, 0, 0, 0.42);
}
.pill.on { color: #fff; transform: scale(1.02); }
.pill.on .fill { opacity: 1; }
.pill > span:not(.fill), .pill > svg { position: absolute; left: 0; right: 0; text-align: center; }
.pill .sign { top: 8.5%; font: 500 11px/1 var(--mono); letter-spacing: 0.14em; color: var(--dim); transition: color 0.8s ease; }
.pill.on .sign { color: #0b0d10; }
.pill .ico {
  top: 31%; left: 32%; right: auto; width: 36%; height: auto; aspect-ratio: 1; fill: none; stroke: currentColor; stroke-width: 2.3;
  stroke-linecap: round; stroke-linejoin: round; filter: drop-shadow(0 1px 5px rgba(0, 0, 0, 0.45));
}
.pill .name { top: 69%; font-weight: 700; font-size: calc(var(--pw) * 0.152); line-height: 1; letter-spacing: -0.02em; text-shadow: 0 1px 14px rgba(0, 0, 0, 0.4); }
.pill .words { top: 81.5%; font: 500 11px/1 var(--mono); letter-spacing: 0.12em; text-transform: uppercase; color: #9aa1a6; transition: color 0.8s ease; }
.pill.on .words { color: rgba(255, 255, 255, 0.94); }
```

Reading it for a Godot `_draw()` or a small shader:
- Idle: fill `#020203`; a radial glow of the operator's `--idle` colour rising from below
  the bottom (ellipse 130 % x 58 % centred at 50 % / 112 %, to transparent at 72 %); a 1 px
  inner edge `rgba(255,255,255,.07)`, a 1 px top highlight `rgba(255,255,255,.12)`, a deep
  drop shadow `0 34px 60px -34px #000`. Text colour `#cfd4d8`.
- Active (`.on`): `.fill` fades in over 0.85 s: a vertical 5-stop gradient (light at the
  top to a deep shade at the bottom) plus two corner sheens (top left and top right
  radial, different hues); inner shadows: top highlight `inset 0 2px 3px
  rgba(255,255,255,.6)`, edge `inset 0 0 0 1px rgba(255,255,255,.24)`, a left sheen
  `inset 14px 0 26px -18px rgba(255,255,255,.35)`, a bottom shade `inset 0 -30px 44px
  -20px rgba(0,0,0,.42)`. Text `#fff`, sign `#0b0d10`.
- Fill gradients (45-48), top to bottom at 0 / 20 / 38 / 62 / 100 %:
  Kin `#ffb590 #fb7d55 #d9483a #a3262f #5e1022`, sheens `#cda2ff` (left) `#ffd96e` (right);
  Tide `#aaf6dc #4fd9ae #1f9f80 #0d6b58 #063f38`, sheens `#eaffc4`, `#93daff`;
  Echo `#ccd3ff #8f9bff #5b62e6 #3b2fae #1e1466`, sheens `#f3baff`, `#93eaff`;
  Prism `#ffc6e4 #ff7fc0 #e0408f #a31c6b #5a0f45`, sheens `#a4f2ff`, `#ffe28e`.
  Sheen shape: `radial-gradient(85% 40% at 20% 7%, C 0%, transparent 72%)` and
  `radial-gradient(80% 42% at 94% 20%, C 0%, transparent 72%)`.
- Idle glow colours: Kin `rgba(196,52,40,.44)`, Tide `rgba(16,140,104,.44)`,
  Echo `rgba(66,66,214,.46)`, Prism `rgba(196,40,124,.44)`.
- Inside, top to bottom: sign `[ + ]` at 8.5 % (mono 500 11 px, spacing .14em, `--dim`),
  icon at 31 % (36 % of the width, stroke 2.3 of a 64 viewBox, round caps, drop shadow
  `0 1px 5px rgba(0,0,0,.45)`), name at 69 % (700, `pw * 0.152`, spacing -.02em), words at
  81.5 % (mono 500 11 px, .12em, uppercase, `#9aa1a6`).
- Icon paths (64 x 64, stroke only): markup 462-502.
- Focus (240-244): white 3 px outline, offset 6 px, with a 12 px ring of `--bg` under it.

## 4. Visual language (CSS)

### 4.1 Custom properties (12-54)
```css
:root {
  color-scheme: dark;
  --bg: #040405;
  --ink: #f1f3f1;
  --mute: #b8bfc3;
  --dim: #8f979c;
  --guilt: #6fdcea;
  --grief: #f3b65c;
  --order: #d6ae72;
  --chaos: #b9a0ff;
  --solus: #fff4e0;
  --bad: #ffb4a6;
  --focus: #ffffff;
  --guilt-soft: #8be6f1;
  --grief-soft: #f6c379;
  --order-soft: #e0bb82;
  --chaos-soft: #c6b2ff;
  --kin-ink: #ffb8a2;
  --tide-ink: #93f1d2;
  --echo-ink: #bdc5ff;
  --prism-ink: #ffb4da;
  --cta-ink: #06090b;
  --bg-rgb: 4, 4, 5;
  --ink-rgb: 241, 243, 241;
  --guilt-rgb: 111, 220, 234;
  --grief-rgb: 243, 182, 92;
  --order-rgb: 214, 174, 114;
  --chaos-rgb: 185, 160, 255;
  --solus-rgb: 255, 244, 224;
  --kin-rgb: 255, 112, 72;
  --tide-rgb: 40, 226, 170;
  --echo-rgb: 124, 138, 255;
  --prism-rgb: 255, 96, 176;
  --kin-fill: radial-gradient(85% 40% at 20% 7%, #cda2ff 0%, rgba(205, 162, 255, 0) 72%), radial-gradient(80% 42% at 94% 20%, #ffd96e 0%, rgba(255, 217, 110, 0) 72%), linear-gradient(180deg, #ffb590 0%, #fb7d55 20%, #d9483a 38%, #a3262f 62%, #5e1022 100%);
  --tide-fill: radial-gradient(85% 40% at 20% 7%, #eaffc4 0%, rgba(234, 255, 196, 0) 72%), radial-gradient(80% 42% at 94% 20%, #93daff 0%, rgba(147, 218, 255, 0) 72%), linear-gradient(180deg, #aaf6dc 0%, #4fd9ae 20%, #1f9f80 38%, #0d6b58 62%, #063f38 100%);
  --echo-fill: radial-gradient(85% 40% at 20% 7%, #f3baff 0%, rgba(243, 186, 255, 0) 72%), radial-gradient(80% 42% at 94% 20%, #93eaff 0%, rgba(147, 234, 255, 0) 72%), linear-gradient(180deg, #ccd3ff 0%, #8f9bff 20%, #5b62e6 38%, #3b2fae 62%, #1e1466 100%);
  --prism-fill: radial-gradient(85% 40% at 20% 7%, #a4f2ff 0%, rgba(164, 242, 255, 0) 72%), radial-gradient(80% 42% at 94% 20%, #ffe28e 0%, rgba(255, 226, 142, 0) 72%), linear-gradient(180deg, #ffc6e4 0%, #ff7fc0 20%, #e0408f 38%, #a31c6b 62%, #5a0f45 100%);
  --font: "Space Grotesk", system-ui, -apple-system, "Segoe UI", sans-serif;
  --mono: "JetBrains Mono", ui-monospace, "SF Mono", Menlo, monospace;
  --gut-l: max(16px, env(safe-area-inset-left, 0px));
  --gut-r: max(16px, env(safe-area-inset-right, 0px));
  --tap: 44px;
}
```

Roles: `--bg` ground; `--ink` text; `--mute` secondary text; `--dim` labels;
`--guilt` cyan / `--grief` amber (the two currents; `-soft` forms for text);
`--order` bronze (Basis / Frost), `--chaos` violet (Overlord / Storm); `--solus` warm
white (the middle, the diamond); `--bad` error text (a soft salmon `#ffb4a6`: the page's
only "red", used for text, never for a flash); `--focus` white; `*-ink` the operator
colours for text on dark; `*-rgb` the operator light colours for glows;
`--cta-ink` dark text on the bright CTA; `--tap` 44 px.

### 4.2 Type
- Fonts (3, 49-50): Space Grotesk 400 / 500 / 700 for text, JetBrains Mono 400 / 500 for
  labels. The game bundles both (`assets/fonts`, `UiStyle.font(weight)`,
  `UiStyle.mono_font(weight)`).
- Body (58): 17 px / 1.5, `--ink`, antialiased.
- `.eyebrow` (66): mono 500 12 px / 1.4, letter-spacing 0.22em, UPPERCASE, `--dim`.
- h1 (180-185): `clamp(46px, 8.6vw, 96px)`, line-height 0.95, 700, letter-spacing
  -0.035em, filled with `linear-gradient(180deg, #ffffff 0%, #eef2f4 46%, #a3afb9 100%)`
  (white to cool grey, top to bottom).
- `.sub` (186): mono 500 12 px, 0.2em, uppercase, `--mute`.
- `.lede` (187): 17-19 px, `--mute`.
- h2 (206): `clamp(28px, 4vw, 44px)`, line-height 1.08, 700, -0.02em.
- `.rule-name` (260): mono 500 12 px, 0.2em, uppercase, the operator's `*-ink` colour.
  `.rule-text` (264): 18-22 px / 1.4, `--ink`.
- Small mono lines: `.legend` 500 12 px 0.1em uppercase `--mute` (173-177); `#rest-now`
  400 12 px 0.06em `--dim`; tooltip `.tip` 500 11 px 0.16em uppercase on
  `rgba(bg, .92)`, radius 999 (127-132); footer 400 12 px 0.14em uppercase `--dim`.
- Numbers in lists (283): mono 500 13 px, 0.08em, `--guilt`.
- Letter spacing rule: mono labels are always uppercase with wide spacing (0.1-0.22em);
  headings are tight (-0.02 to -0.035em); body is 0.

### 4.3 Shapes, lines, spacing
- Everything round: pills and buttons `border-radius: 99px / 999px`; thin tracks radius
  2-3 px; no chamfers, no boxes with corners (the game's Synth Console chamfer is NOT in
  this language).
- Lines: 1 px `rgba(ink, 0.14)` row separators (280); 2 px tracks; list dash 14 x 2 px
  `--grief` (285).
- Quiet button (304-309): height 44, padding 0 20, radius 99, border 1 px
  `rgba(ink, .55)`, fill `rgba(bg, .6)`, text `--ink` 500 16 px; hover: border `--guilt`,
  glow `0 0 22px rgba(guilt, .22)`, over 0.6 s.
- CTA (370-385): height 56, padding 0 28, radius 99, 700 17 px, dark text `--cta-ink`;
  fill `linear-gradient(100deg, #8fe6f2, #f6e9cc 52%, #f6bd6a)` with two corner sheens
  (`#d2f8ff` top left, `#ffb55a` bottom right); shadows `inset 0 0 0 1px
  rgba(255,255,255,.45)`, `inset 0 -10px 18px -10px rgba(120,60,0,.35)`, glow
  `0 0 22px rgba(guilt,.22)`, `0 0 60px rgba(grief,.16)`; hover / focus over 0.7 s: lift
  1 px, glows to `.42` / `.32`. Arrow icon 18 px, stroke 2.2.
- Focus (64): `outline: 3px solid #fff; outline-offset: 4px`.
- Gauge (286-299): a 2 px track with `linear-gradient(90deg, order 0%, order 24%,
  guilt 36%, solus 50%, grief 64%, chaos 76%, chaos 100%)`; the middle band 30 %..70 %,
  18 px high, radius 99, `linear-gradient(90deg, rgba(guilt,.22), rgba(solus,.2),
  rgba(grief,.22))` with glow `0 0 26px rgba(solus,.24)`; the mark a 12 px square turned
  45 degrees (a diamond), `--solus`, glow `0 0 12px 2px rgba(solus,.6)`; labels mono 500
  12 px 0.14em uppercase: Basis `--order-soft`, Equilibrium `--ink`, Overlord
  `--chaos-soft`. The `.poles` line (344-358) is the same idea.
- Slider (the "mouth", 143-162): 3 px track `rgba(ink,.24)`, filled part
  `linear-gradient(90deg, guilt, grief)`; thumb 18 px circle, chrome
  `radial-gradient(circle at 35% 30%, #fff, #bcc3cf 45%, #4d5362)`, ring `0 0 0 1px
  rgba(255,255,255,.55)`, glow `0 0 12px rgba(255,255,255,.3)`. A model for the switch.
- Breathing ring (135-141): `0 0 0 1px rgba(guilt,.6), 0 0 20px rgba(guilt,.35)`,
  opacity 0.14 <-> 0.72 over 3.8 s ease-in-out; static 0.5 under reduced motion.
- Calm backing behind text (166-169): a soft dark ellipse
  `radial-gradient(closest-side, rgba(bg,.9), rgba(bg,.72) 62%, rgba(bg,0))`.
- Spacing: fluid `clamp()` everywhere; gutters 16 px; section padding 56-128 px; row
  padding 15 px; gaps 8-14 px inside components; min target 44 px.
- Transitions: 0.5-0.85 s ease for light and colour (pill 0.8 s, fill 0.85 s, button
  0.6-0.7 s, tooltip 0.5 s); the only short one is the rule text swap (0.28 s opacity).
  "Nothing flashes: every glow eases over 0.5 s or more" (line 11).

### 4.4 The fixed grain layer `.grain` (78-81)
```css
.grain {
  position: fixed; inset: 0; z-index: 60; pointer-events: none; opacity: 0.42; background-size: 220px 220px;
  background-image: url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='220' height='220'%3E%3Cfilter id='a' x='0' y='0' width='100%25' height='100%25'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='.85' numOctaves='2' stitchTiles='stitch'/%3E%3CfeColorMatrix values='0 0 0 0 1 0 0 0 0 1 0 0 0 0 1 1.7 0 0 0 -.78'/%3E%3C/filter%3E%3Cfilter id='b' x='0' y='0' width='100%25' height='100%25'%3E%3CfeTurbulence type='fractalNoise' baseFrequency='.8' numOctaves='2' seed='5' stitchTiles='stitch'/%3E%3CfeColorMatrix values='0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -2 0 0 0 .92'/%3E%3C/filter%3E%3Crect width='220' height='220' filter='url(%23a)'/%3E%3Crect width='220' height='220' filter='url(%23b)'/%3E%3C/svg%3E");
}
```

Decoded SVG: a 220 x 220 tile (repeats; `stitchTiles='stitch'` makes it seamless), two
rects, each through its own filter:
- Filter a (light specks): `feTurbulence type=fractalNoise baseFrequency=.85 numOctaves=2`
  (seed 0), then `feColorMatrix` `0 0 0 0 1 / 0 0 0 0 1 / 0 0 0 0 1 / 1.7 0 0 0 -.78`:
  RGB = white, alpha = `1.7*n - 0.78` clamped to 0..1 (n = the noise's red channel).
- Filter b (dark specks): `fractalNoise baseFrequency=.8 numOctaves=2 seed=5`, matrix
  `0 0 0 0 0 / ... / -2 0 0 0 .92`: RGB = black, alpha = `0.92 - 2*n` clamped.
- The layer: `opacity: 0.42`, `background-size: 220px 220px`, fixed, never animated,
  z 60 (above the vignette, below long text), normal blending.
- CPU remake: a 220 x 220 RGBA image. Per pixel take two independent noise values n_a,
  n_b: two octaves of gradient (Perlin) noise at 0.85 and 1.7 cycles per pixel (0.8 and
  1.6 for b), octave weights 1 and 1/2, mapped `(sum + 1)/2`; it is close to per-pixel
  noise centred on 0.5 with a narrow spread. Composite white with alpha
  `clamp(1.7*n_a - .78)` then black with alpha `clamp(.92 - 2*n_b)`, tile it at 1:1 over
  the window, modulate alpha by 0.42. Light specks start at n_a > 0.459, dark ones at
  n_b < 0.46. My estimate, NOT measured: with n near 0.5 +/- 0.1 a light speck adds about
  0.03 white on average and up to about 0.10. Compare the first build with a screenshot
  of the page before trusting it, and never exceed it (safety: grain stays as low as the
  page's). A plain value-noise or white-noise source with the same two alpha ramps is an
  honest substitute; wrap it so the tile is seamless.

### 4.5 The CSS vignette `.vig` (82-85)
`radial-gradient(120% 95% at 50% 45%, rgba(0,0,0,0) 58%, rgba(0,0,0,0.42) 100%)`: an
ellipse with radii 1.2 x width and 0.95 x height, centred at (50 %, 45 %); clear up to
58 % of the radius, then linear to 42 % black at the ellipse edge (the corners are
beyond 100 % only on tall windows). It lies over the shader's own vignette (a second,
separate one). In a canvas_item shader:
`e = length((UV - vec2(.5,.45)) / vec2(1.2,.95)); a = .42*clamp((e - .58)/.42, 0., 1.)`.

## 5. GLSL ES (WebGL1) -> Godot 4.6 canvas_item shader: what matters here

1. **Coordinates.** `gl_FragCoord.xy` is in canvas pixels with y UP from the bottom left.
   Godot's `FRAGCOORD.xy` is in viewport pixels with y DOWN from the top left; `UV` is
   0..1 over the node's rect, y down; `SCREEN_UV` 0..1 over the viewport, y down. Every
   y in the page's maths is up. For a fullscreen stage: `vec2 fc = vec2(FRAGCOORD.x,
   res.y - FRAGCOORD.y)` and pass centres and the floor as y-up values, or keep y down
   and write `p = vec2(fc.x - c.x, c.y - fc.y)/halfH`, `dep = (fc.y - floor_y)/halfH`.
   For a per-operator quad: `p = (UV - .5)*2.*half_extent; p.y = -p.y;`.
2. **Resolution.** There is no `uRes` built in: pass the size as a uniform, or use
   `1.0/SCREEN_PIXEL_SIZE`. With the project's content scaling (`content_scale_size`,
   canvas_items stretch) FRAGCOORD is in real window pixels while node positions are in
   content units: convert positions with the viewport's final transform (or do the maths
   in UV / content units and use FRAGCOORD only for the grain).
3. **Output.** `gl_FragColor = ...` becomes `COLOR = ...` in `void fragment()`. COLOR
   starts as vertex colour x texture; overwrite it. There is no `main()`.
4. **Time.** `TIME` exists but cannot be frozen, stepped or set to 7.3: use a `uniform
   float u_time` fed from the script (so reduced motion, pause and the stress test
   control it), and `uniform float u_grain` = `floor(t*14) % 251`, 0 when still.
5. **Uniforms.** `uniform vec4 u_pill[4];` arrays are allowed (set with a
   PackedVector4Array / Array through `set_shader_parameter`; fixed size in the shader).
   Uniform names: Godot convention is snake_case; `hint_range` optional. Colours passed
   as `vec3`/`vec4` WITHOUT `source_color` stay raw numbers (the page's constants are
   display-space values; do not let Godot convert them: Compatibility does no sRGB
   conversion for 2D anyway, but `source_color` uniforms are converted).
6. **Precision.** No `precision` line; drop PREC. Godot's Compatibility renderer uses
   highp float in fragment shaders where the device has it. The hashes need it: at
   mediump `hash21(fc)` with fc in the thousands bands and repeats. Keep the grain hash
   input small if in doubt (`mod(fc, 1024.)` changes the pattern only at the seam).
7. **Loops and branches.** Constant-bound `for` loops, `continue`, early `return` and
   `if` are all fine in Godot's shader language (it compiles to GLSL ES 3.0 on the web).
   The page's WebGL1 limit (constant loop bounds, no dynamic array index except by the
   loop variable) is kept as written. `int` to `float` needs `float(k)` (already so).
   `(s==0) ? -1. : 1.` is fine. `mod(ci, 2.)`, `atan(y, x)` are the same.
8. **Functions.** Helper functions go at file level, before `fragment()`. A parameter
   that is written to (`p` in sdPill, `p.x = -p.x` in auraPrism) is fine: parameters are
   `in` copies. Name clashes: do not name anything `fract`, `step`, `fade` is fine;
   avoid the built-in names `COLOR`, `UV`, `TIME`, `PI`, `TAU`, `E`.
9. **Blend modes.** The page is ONE opaque pass: all light is summed, then vignette, then
   tone curve `1 - exp(-1.3*x)`, then grain. Two ways to port:
   - (a) Exact: one fullscreen `ColorRect` shader with uniform arrays (pill rect, type,
     act) and a fixed maximum loop (the page's is 4). Same picture as the page; the cost
     per pixel grows with the number of LIT pills (unlit ones skip at `act > .002`,
     far ones at `R < 4.` and the aura's own early return). 48 lit auras need a 48-long
     loop: possible, heavy.
   - (b) Scalable: the stage (ground, tint, floor, reflections, vignette, tone, grain)
     fullscreen, and each aura on its own quad with `render_mode blend_add`. The sum then
     happens AFTER the stage's tone curve, so it is not the page's maths: apply the curve
     per quad (`1 - exp(-1.3*aura*act)`) to stay close on a near-black ground; overlaps
     of several auras add linearly and can clip to white where the page would roll off.
     The grain's `.045*luma` term also misses the aura light. Say which one the showcase
     uses; a switch between (a) and (b) would show the owner the difference and the cost.
   Either way the grain must be the LAST thing drawn over the board (a top fullscreen
   layer), or auras drawn later sit on top of it with no grain.
   `render_mode unshaded;` is not needed for canvas_item unless lights are used;
   `blend_add` expects premultiplied-style output: write `COLOR = vec4(rgb, 1.)` for an
   additive quad (alpha multiplies rgb in blend_add) and fade with rgb.
10. **Reading the screen.** Do not use `SCREEN_TEXTURE` / `hint_screen_texture` for the
    tone curve or the grain (a full screen copy; the project's Dark Stage rule forbids
    it). Additive / alpha layers only: grain as `col = vec3(.5 + g)`-style overlay is not
    possible without it, so draw the grain as two passes or as one alpha quad: positive g
    as white with alpha g*amp, negative g as black with alpha -g*amp (the `.grain` layer
    does exactly this).
11. **Pixel density.** The page's canvas is in device pixels (dpr up to 2, at most
    2.3 M pixels, scaled down by q under load). The grain is one hash per canvas pixel.
    In Godot the grain per FRAGCOORD pixel matches at q = 1; a 4K window has finer grain
    than the page would draw (the page caps at 2.3 M pixels).
12. **Textures.** The page's stage uses none. The CPU grain tile: `texture(TEXTURE, uv)`
    with `repeat_enable` (`texture_repeat = TEXTURE_REPEAT_ENABLED` on the node) and
    `texture_filter = NEAREST`, drawn 1:1 in window pixels.

## 6. Things for the builder to decide or watch

- Safety: the page's rule is line 11 (every glow eases over 0.5 s or more). The shader
  itself has inner motion (Kin's drops, Echo's rings `t*.30`, Prism's beam pulse
  `sin(alongB*8. + t*1.6)`, about 0.25 Hz, amplitude 25 % of a thin line): slow, local,
  never full screen. The stepping grain is the only 14 Hz element, amplitude 0.026
  (2.6 % of full scale) on black: keep it at or under that, and freeze it (`u_grain = 0`)
  under reduced motion as the page does.
- The constant `.012*tint*act` term tints the whole screen slightly when an operator is
  lit; with several operators lit at once (the stress test at 48) it sums to a visible
  full-screen change. Scale it down by the count, or leave it out of the stress case, so
  no full-screen light change happens.
- The refused-move red is not on the page. The page's nearest colours: `--bad` #ffb4a6
  (text) and Kin's light (255, 112, 72). Kin is orange-red and the Amplitude particle is
  red too: make the refusal a cell EDGE in a red that is neither (and a shape, not a dot).
- The page has no HUD, switch or tray: build them from 4.3 (quiet button, CTA, gauge,
  slider thumb, mono labels, 1 px `rgba(ink,.14)` lines, radius 99).
