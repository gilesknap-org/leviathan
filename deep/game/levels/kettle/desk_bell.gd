class_name DeskBell extends Interactable
# Mr Lamb's bell. He is one metre away. He attends to it anyway.

var _again := 0.0

func _ready() -> void:
	super()
	verb = "Ring for attention"

func _process(delta: float) -> void:
	_again -= delta

func coop_told(_what: StringName, _value: Variant) -> void:
	HouseSound.play(&"desk_bell", self)

func _use(_player: Player) -> void:
	Coop.tell(self, &"ring")
	if _again > 0.0 or Chat.busy():
		return
	_again = 6.0
	var lamb := People.find(get_tree(), &"lamb")
	if lamb:
		lamb.wave()
