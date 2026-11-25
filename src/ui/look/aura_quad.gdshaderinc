// aura_quad.gdshaderinc: draws ONE operator's aura on its own additive quad.
// The including shader defines AURA (the aura function) and KIND (0 Kin,
// 1 Tide, 2 Echo, 3 Prism) and has render_mode blend_add.
//
// The page draws everything in one pass: light is summed, then the vignette,
// then the tone curve 1 - exp(-1.3 x), then the grain (index.html 944-1008).
// A quad drawn after the stage cannot sum before the curve, so it adds the
// exact DIFFERENCE the aura makes after the curve:
//   tone(under + glow) - tone(under) = exp(-1.3 v under) * (1 - exp(-1.3 v glow))
// where `under` is the stage light of this pixel from the ground and from
// this pill's own tint wash (other pills' wash is left out: at most a few
// thousandths). The grain's luma term is linear, so the quad adds its share.
//
// The quad is centred on the pill and is 2 * u_half pill units in size. Every
// aura returns 0 beyond d = 3.0, so nothing is cut at the quad's edge.
//
// u_calm[2]: the page's calm backings (index.html 950-957, fed from 1327-
// 1328): soft ellipses round text, in window pixels with y up (centre, half
// size); inside them an aura dims to 5 %, so its light never passes behind
// the words. z <= 1 switches one off.

uniform float u_time = 7.3;
uniform float u_grain = 0.;
uniform float u_a = .625;
uniform vec2 u_half = vec2(3.7, 4.1);
uniform float u_res_y = 720.;
uniform float u_wash = 1.;
uniform vec4 u_calm[2];
// eased light level 0..1 of this operator
instance uniform float act = 0.;
// how far the floor line is under the pill centre, in pill units
instance uniform float floor_dep = 100.;
// the world's down in this quad's p (y up): (0, -1) for an upright quad;
// a quad turned with its pill (the game's board) gives its own, so the
// floor fade stays under the board whichever way the pill faces
instance uniform vec2 down_dir = vec2(0., -1.);

void fragment(){
  vec2 p = (UV - .5)*2.*u_half;
  p.y = -p.y;
  vec3 col = vec3(0.);
  float R = length(p*vec2(.5,.75));
  // index.html 962-971
  if(act > .002 && R < 4.){
    vec2 fc = vec2(FRAGCOORD.x, u_res_y - FRAGCOORD.y);
    // index.html 951-958
    float calm = 1.;
    for(int c=0;c<2;c++){
      vec4 cr = u_calm[c];
      if(cr.z > 1.){
        vec2 ce = (fc - cr.xy)/cr.zw;
        calm *= mix(.05, 1., smoothstep(.8, 2.2, length(ce*vec2(.8,1.))));
      }
    }
    float dep = dot(p, down_dir) - floor_dep;
    vec3 au = AURA(p, u_a, u_time);
    vec3 glow = au*act*calm*(1.-smoothstep(-.9, .02, dep));
    // index.html 1001-1003, for this pixel of the screen
    float vg = length((SCREEN_UV-.5)*vec2(1.15,1.));
    float v = 1. - .32*smoothstep(.35, .95, vg);
    // index.html 947, 966
    vec3 under = vec3(.010,.010,.014) + tintOf(KIND, p)*act*(.12*exp(-R*.8) + .012*u_wash);
    vec3 lit = exp(-under*v*1.3)*(1. - exp(-glow*v*1.3));
    // index.html 1004-1006
    vec2 gp = fc + u_grain*vec2(37.,17.);
    float g = hash21(gp) + hash21(gp.yx*1.31 + 19.7) - 1.;
    col = lit + g*.045*dot(lit, vec3(.3,.5,.2));
  }
  COLOR = vec4(max(col, 0.), 1.);
}
