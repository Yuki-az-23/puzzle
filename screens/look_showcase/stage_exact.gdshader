// stage_exact.gdshader: the landing page's stage WITH the auras summed in the
// same pass, before the tone curve: the page's picture, to compare the quads
// against. Its cost grows with the lit operators over the whole window, so it
// is the reference, not the plan. The maths is in stage_main.gdshaderinc.
shader_type canvas_item;
render_mode unshaded;

#include "landing_lib.gdshaderinc"
#include "aura_kin.gdshaderinc"
#include "aura_tide.gdshaderinc"
#include "aura_echo.gdshaderinc"
#include "aura_prism.gdshaderinc"
#define STAGE_AURAS
#include "stage_main.gdshaderinc"
