// aura_tide.gdshader: the landing page's Tide aura on an additive quad.
// The maths is in aura_tide.gdshaderinc (the page's function, unchanged) and
// aura_quad.gdshaderinc (how one quad joins the stage's tone curve and grain).
shader_type canvas_item;
render_mode blend_add, unshaded;

#include "landing_lib.gdshaderinc"
#include "aura_tide.gdshaderinc"
#define AURA auraTide
#define KIND 1
#include "aura_quad.gdshaderinc"
