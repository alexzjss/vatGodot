shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
// one particle of weather, drawn by shape: 0 dot 1 flake 2 leaf or petal 3 rain 4 puff of mist 5 paper 6 chip
#include "res://shaders/stage_mote.gdshaderinc"
