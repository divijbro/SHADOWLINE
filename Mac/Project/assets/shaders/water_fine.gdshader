shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// Desktop Medium and up: refraction, and reflections of the shore read from the screen.
#define FINE
#include "res://assets/shaders/water.gdshaderinc"
