// aura_prism.gdshader: the landing page's Prism aura on an additive quad.
// The maths is in aura_prism.gdshaderinc (the page's function, unchanged) and
// aura_quad.gdshaderinc (how one quad joins the stage's tone curve and grain).
shader_type canvas_item;
render_mode blend_add, unshaded;

#include "landing_lib.gdshaderinc"
#include "aura_prism.gdshaderinc"
#define AURA auraPrism
#define KIND 3
#include "aura_quad.gdshaderinc"
