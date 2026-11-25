// stage_exact.gdshader: the landing page's stage WITH the auras summed in the
// same pass, before the tone curve: the page's picture, to compare the quads
// against. Its cost grows with the lit operators over the whole window, so it
// is the reference, not the plan. The maths is in stage_main.gdshaderinc.
shader_type canvas_item;
render_mode unshaded;

#include "res://src/ui/look/landing_lib.gdshaderinc"
#include "res://src/ui/look/aura_kin.gdshaderinc"
#include "res://src/ui/look/aura_tide.gdshaderinc"
#include "res://src/ui/look/aura_echo.gdshaderinc"
#include "res://src/ui/look/aura_prism.gdshaderinc"
#define STAGE_AURAS
#include "res://src/ui/look/stage_main.gdshaderinc"
