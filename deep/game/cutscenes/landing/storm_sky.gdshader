shader_type spatial;
// A dome of low cloud. Solid, and nearer than the level, which would else be seen three kilometres off behind the boat; also so that the drops on the glass find it behind them, and drawn like anything else, so the light it casts is not worked out again with every flash.
render_mode unshaded, cull_disabled, shadows_disabled, fog_disabled;
#include "storm_air.gdshaderinc"
uniform sampler2D noise : filter_linear_mipmap, repeat_enable;
varying vec3 world;
void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}
#include "storm_cloud.gdshaderinc"
void fragment() { ALBEDO = sky_seen(normalize(world - CAMERA_POSITION_WORLD)); }
