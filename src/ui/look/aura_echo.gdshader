// aura_echo.gdshader: the landing page's Echo aura on an additive quad.
// The maths is in aura_echo.gdshaderinc (the page's function, unchanged) and
// aura_quad.gdshaderinc (how one quad joins the stage's tone curve and grain).
shader_type canvas_item;
render_mode blend_add, unshaded;

#include "landing_lib.gdshaderinc"
#include "aura_echo.gdshaderinc"
#define AURA auraEcho
#define KIND 2
#include "aura_quad.gdshaderinc"
