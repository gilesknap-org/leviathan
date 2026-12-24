class_name UpgradeData extends Resource
# One bench upgrade. `multiply` and `add` change WeaponData fields by name; `effect` switches on
# behaviour that the weapon code knows about.

@export var id := &""
@export var title := ""
@export_multiline var text := ""
## Amber.
@export var cost := 3
@export var multiply := {}
@export var add := {}
@export var effect := &""
