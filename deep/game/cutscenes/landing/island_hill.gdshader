shader_type spatial;
// The hill behind the landing, which goes up into the cloud.
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx, ambient_light_disabled, fog_disabled, shadows_disabled;
#define HILL
const bool far_mass = true;
#include "island_stone.gdshaderinc"
