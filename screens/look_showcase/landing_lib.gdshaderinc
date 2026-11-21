// landing_lib.gdshaderinc: the helpers of the landing page's shaders, ported
// from docs/landing/index.html. Same functions, same constants. Changed only
// where Godot's shading language asks for it (noted per function).
// Include it once per shader, before any aura or stage include.

// index.html 720
float hash11(float p){ p = fract(p*.1031); p *= p+33.33; p *= p+p; return fract(p); }
// index.html 721
float hash21(vec2 p){ vec3 p3 = fract(vec3(p.xyx)*.1031); p3 += dot(p3, p3.yzx+33.33); return fract((p3.x+p3.y)*p3.z); }
// index.html 723-726
float vnoise(vec2 p){
  vec2 i = floor(p); vec2 f = fract(p); f = f*f*(3.-2.*f);
  return mix(mix(hash21(i), hash21(i+vec2(1.,0.)), f.x), mix(hash21(i+vec2(0.,1.)), hash21(i+vec2(1.,1.)), f.x), f.y);
}

// index.html 777: a vertical capsule in pill units (half height 1, radius a)
float sdPill(vec2 p, float a){ p = abs(p); return length(vec2(p.x, max(p.y-(1.-a), 0.))) - a; }

// index.html 779-784: Kin, Tide, Echo, Prism
vec3 tintOf(int i, vec2 p){
  if(i==0) return vec3(1.,.47,.22);
  if(i==1) return vec3(.06,.86,.62);
  if(i==2) return vec3(.42,.47,1.);
  return mix(vec3(1.,.36,.68), vec3(.26,.80,1.), smoothstep(-.4, 1.9, -p.x));
}
