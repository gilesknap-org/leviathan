class_name CameraShot extends Marker3D
# One camera position in a Cutscene. The camera looks along -Z, or at `look_target`.

## Seconds to glide here from the previous shot.
@export var travel := 3.0
## Seconds to stay before the next shot starts.
@export var hold := 1.0
## Jump here instead of gliding.
@export var cut := false
@export_range(15.0, 100.0) var fov := 55.0
@export var look_target: Node3D
## ease() curve: negative is in-out, 1 is linear.
@export var easing := -1.8
