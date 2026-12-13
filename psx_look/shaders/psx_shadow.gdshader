shader_type spatial;
render_mode unshaded, blend_mul, depth_draw_never, cull_disabled, fog_disabled;

#define PSX_SHADOW
#define PSX_UNSHADED
#include "res://addons/psx_look/shaders/psx.gdshaderinc"
