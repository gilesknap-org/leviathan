shader_type spatial;
// The island as it is in the game. Solid: a shader that can fade writes no depth, and its houses would show through each other.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, ambient_light_disabled, fog_disabled, shadows_disabled;
const bool far_mass = false;
#include "island_stone.gdshaderinc"
