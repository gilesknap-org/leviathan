class_name Quality
# World quality tiers: 0 Low, 1 Medium, 2 High, 3 Ultra. Switch at run time with Quality.set_tier().
# Settings owns the player's choice and the Environment switches; this adds what is specific to the world.

const LOW := 0
const MEDIUM := 1
const HIGH := 2
const ULTRA := 3

# shadows: lamps that may cast shadows at once. fog: volumetric grid. particles: share of the full amount.
# The uneven widths of the mist's grid are on purpose. The engine fits the grid to the shape of the picture and rounds down; from 64, 96 or
# 128 the result lay on the edge, so that a change of resolution made it 99 instead of 100 high. The mist was then thrown away: one
# picture with a white sky, and seconds until it had grown back. tests/test_smooth.gd checks these for all usual screens.
const TIERS: Array[Dictionary] = [
	{shadows = 2, shadow_range = 14.0, fog = Vector2i(46, 32), particles = 0.35, lod = 3.0, scatter = 0.6, probes = false},
	{shadows = 5, shadow_range = 20.0, fog = Vector2i(67, 48), particles = 0.6, lod = 2.0, scatter = 0.8, probes = true},
	{shadows = 9, shadow_range = 28.0, fog = Vector2i(97, 64), particles = 1.0, lod = 1.2, scatter = 1.0, probes = true},
	{shadows = 16, shadow_range = 40.0, fog = Vector2i(129, 96), particles = 1.0, lod = 0.8, scatter = 1.3, probes = true},
]

static var tier := HIGH

static func get_value(key: String) -> Variant:
	return TIERS[tier][key]

## Changes the tier for everything. Goes through the Settings autoload when there is one.
static func set_tier(next: int, tree: SceneTree) -> void:
	tier = clampi(next, LOW, ULTRA)
	var settings := tree.root.get_node_or_null("Settings")
	if settings and int(settings.values.quality) != tier:
		settings.put(&"quality", tier)
	refresh(tree)

## Re-reads the tier from Settings and applies the world's share of it.
static func refresh(tree: SceneTree) -> void:
	var settings := tree.root.get_node_or_null("Settings")
	if settings:
		tier = clampi(int(settings.values.quality), LOW, ULTRA)
	var t: Dictionary = TIERS[tier]
	tree.root.mesh_lod_threshold = t.lod
	tree.root.use_occlusion_culling = true
	RenderingServer.environment_set_volumetric_fog_volume_size(t.fog.x, t.fog.y)
	RenderingServer.environment_set_volumetric_fog_filter_active(true)
	RenderingServer.environment_set_ssao_quality([RenderingServer.ENV_SSAO_QUALITY_VERY_LOW, RenderingServer.ENV_SSAO_QUALITY_LOW, RenderingServer.ENV_SSAO_QUALITY_MEDIUM, RenderingServer.ENV_SSAO_QUALITY_HIGH][tier], true, 0.5, 2, 50, 300)
	RenderingServer.environment_set_ssil_quality(RenderingServer.ENV_SSIL_QUALITY_LOW if tier < ULTRA else RenderingServer.ENV_SSIL_QUALITY_MEDIUM, true, 0.5, 4, 50, 300)
	RenderingServer.environment_set_sdfgi_ray_count(RenderingServer.ENV_SDFGI_RAY_COUNT_16 if tier < ULTRA else RenderingServer.ENV_SDFGI_RAY_COUNT_32)
	RenderingServer.environment_set_sdfgi_frames_to_converge(RenderingServer.ENV_SDFGI_CONVERGE_IN_25_FRAMES if tier < ULTRA else RenderingServer.ENV_SDFGI_CONVERGE_IN_20_FRAMES)
	RenderingServer.environment_set_sdfgi_frames_to_update_light(RenderingServer.ENV_SDFGI_UPDATE_LIGHT_IN_4_FRAMES)
	# Bounced light is soft: read at half the resolution nobody sees the difference, and at 4K it is the dearest thing in the frame
	RenderingServer.gi_set_use_half_resolution(true)
	RenderingServer.sub_surface_scattering_set_quality(RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_LOW if tier < HIGH else RenderingServer.SUB_SURFACE_SCATTERING_QUALITY_MEDIUM)
	tree.call_group(&"world_quality", &"quality_changed")
