class_name SpawnPoint extends Marker3D
# Where an EncounterZone may bring something in. A plain Marker3D works too.

## Comma-separated enemy ids allowed here. Empty allows all.
@export var kinds := ""
## Stick to this surface: +Y of the marker is the surface normal. For skitters on walls and ceilings.
@export var on_surface := false
## Heard just before anything appears.
@export var cue := &"spawn_scrape"
@export var enabled := true

func allows(id: StringName) -> bool:
	return enabled and (kinds.is_empty() or String(id) in kinds.replace(" ", "").split(","))
