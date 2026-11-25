// stage_main.gdshaderinc: the landing page's stage (docs/landing/index.html
// 944-1008) as a Godot canvas_item fragment. One opaque full-window pass:
// ground, each lit pill's tint wash, the floor reflection, the glow, the
// vignette, the tone curve, the grain that steps 14 times a second.
//
// Kept from the page: every formula and constant, in the page's own space
// (window pixels, y UP), so the lines read like the source.
// Changed, and why:
//   - gl_FragCoord -> FRAGCOORD with y turned up (Godot's y points down).
//   - uPill[4] -> u_pill[8] with u_kind[] (the page's pill index is its kind).
//   - With STAGE_AURAS defined the auras are summed here, before the tone
//     curve, exactly as on the page (stage_exact.gdshader). Without it each
//     aura is its own additive quad (aura_quad.gdshaderinc).
//   - u_wash scales the page's constant ".012" full-screen tint so that
//     several operators lit at once tint the screen no more than one does.
//   - u_reflect scales the floor reflection: 0 at the Light level, and it
//     moves between 0 and 1 over the game's light times when a setting
//     changes, so the reflection is never cut in one frame.
//   - u_violet: NOT on the page's stage. The game's violet stage glow, in the
//     form of the page's face glow (index.html 992-999). w = 0 is the page,
//     and the showcase's default.
//   - uFace / uBands (the page's face) are kept as u_face / u_bands; z <= 1
//     switches the term off, as on the page.

uniform vec2 u_res = vec2(1280., 720.);
uniform float u_time = 7.3;
uniform float u_grain = 0.;
uniform vec4 u_pill[8];
uniform float u_act[8];
uniform float u_refw[8];
uniform int u_kind[8];
uniform vec4 u_calm[2];
uniform float u_floor = 0.;
uniform vec4 u_face = vec4(0.);
uniform vec3 u_bands = vec3(0.);
uniform float u_wash = 1.;
uniform float u_reflect = 1.;
uniform vec4 u_violet = vec4(0.);

void fragment(){
  vec2 fc = vec2(FRAGCOORD.x, u_res.y - FRAGCOORD.y);
  vec2 uv = fc/u_res;
  vec3 col = vec3(.010,.010,.014);
  vec3 glow = vec3(0.);
  vec3 flo = vec3(0.);
  // text keeps a calm dark backing: the auras dim inside these soft ellipses
  float calm = 1.;
  for(int c=0;c<2;c++){
    vec4 cr = u_calm[c];
    if(cr.z > 1.){
      vec2 ce = (fc - cr.xy)/cr.zw;
      calm *= mix(.05, 1., smoothstep(.8, 2.2, length(ce*vec2(.8,1.))));
    }
  }
  for(int i=0;i<8;i++){
    vec4 pl = u_pill[i];
    if(pl.w < 1.) continue;
    float act = u_act[i];
    vec2 p = (fc - pl.xy)/pl.w;
    float a = pl.z/pl.w;
    vec3 tint = tintOf(u_kind[i], p);
    float dep = (u_floor - fc.y)/pl.w;
    if(act > .002){
      float R = length(p*vec2(.5,.75));
      col += tint*act*(.12*exp(-R*.8) + .012*u_wash);
#ifdef STAGE_AURAS
      if(R < 4.){
        vec3 au;
        if(u_kind[i]==0) au = auraKin(p, a, u_time);
        else if(u_kind[i]==1) au = auraTide(p, a, u_time);
        else if(u_kind[i]==2) au = auraEcho(p, a, u_time);
        else au = auraPrism(p, a, u_time);
        glow += au*act*calm*(1.-smoothstep(-.9, .02, dep));
      }
#endif
    }
    if(u_reflect > 0. && dep > -1.2 && dep < 3.4){
      float w = u_refw[i];
      float below = smoothstep(0., .30, dep);
      float dpos = max(dep, 0.);
      float sd = sdPill(vec2(p.x, dep-1.), a);
      float b = .16 + .36*dpos;
      float cover = 1.-smoothstep(-b, b, sd);
      vec3 r = tint*(.05 + .62*act)*cover*exp(-dpos*1.15)*below*w;
      r += tint*act*w*.20*exp(-length(vec2(p.x*.5, dep*1.2))*1.5)*below;
      r += tint*act*.09*exp(-dep*dep*9.)*exp(-abs(p.x)*.28)*calm;
      flo += r*u_reflect;
    }
  }
  if(u_face.z > 1.){
    vec2 fp = (fc - u_face.xy)/u_face.z;
    float fr = dot(fp, fp);
    if(fr < 9.){
      vec3 fcol = mix(vec3(.14,.58,1.)*(.55+u_bands.y), vec3(1.,.56,.16)*(.55+u_bands.x), smoothstep(-.8, .8, fp.x));
      col += fcol*exp(-fr*1.05)*(.05 + .07*u_face.w);
    }
  }
  if(u_violet.z > 1.){
    vec2 vp = (fc - u_violet.xy)/u_violet.z;
    float vr = dot(vp, vp);
    if(vr < 9.) col += vec3(.486,.329,.910)*exp(-vr*1.05)*u_violet.w;
  }
  col += flo + glow;
  float vg = length((uv-.5)*vec2(1.15,1.));
  col *= 1. - .32*smoothstep(.35, .95, vg);
  col = 1. - exp(-col*1.3);
  vec2 gp = fc + u_grain*vec2(37.,17.);
  float g = hash21(gp) + hash21(gp.yx*1.31 + 19.7) - 1.;
  col += g*(.026 + .045*dot(col, vec3(.3,.5,.2)));
  COLOR = vec4(max(col, 0.), 1.);
}
