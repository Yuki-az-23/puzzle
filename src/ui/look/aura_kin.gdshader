// aura_kin.gdshader: the landing page's Kin aura on an additive quad.
// The maths is in aura_kin.gdshaderinc (the page's function, unchanged) and
// aura_quad.gdshaderinc (how one quad joins the stage's tone curve and grain).
shader_type canvas_item;
render_mode blend_add, unshaded;

#include "landing_lib.gdshaderinc"
#include "aura_kin.gdshaderinc"
#define AURA auraKin
#define KIND 0
#include "aura_quad.gdshaderinc"
