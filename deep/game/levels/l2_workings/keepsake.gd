class_name Keepsake extends Interactable
# Something of somebody's, for the shelf in the Kettle.

@export var flag := &""
## Name of the mesh in the level's geometry that goes with it.
@export var shown := ""

func _ready() -> void:
	super()
	once = true
	if Game.flag(flag):
		_gone.call_deferred()
	elif Coop.guest:
		Game.flag_changed.connect(func(id: StringName, _v: Variant) -> void:
			if id == flag:
				(Game.level.hud as Hud).notice("The Kettle will want that")
				_gone())

func use(player: Player) -> void:
	super(player)
	Game.set_flag(flag)
	Sfx.play(&"pickup_amber", global_position)
	(Game.level.hud as Hud).notice("The Kettle will want that")
	_gone()

func _gone() -> void:
	enabled = false
	var mesh := Game.level.find_child(shown, true, false) as Node3D
	if mesh:
		mesh.hide()
