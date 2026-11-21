// stage.gdshader: the landing page's stage without the auras (each aura is
// its own quad, see aura_*.gdshader). The maths is in stage_main.gdshaderinc.
shader_type canvas_item;
render_mode unshaded;

#include "landing_lib.gdshaderinc"
#include "stage_main.gdshaderinc"
