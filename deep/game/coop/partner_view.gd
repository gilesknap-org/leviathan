class_name CoopPartnerView extends PlayerView
# Which way the other player is looking. Nobody sees through it here, so it does nothing by itself.

var body: CoopPartner

func _init() -> void:
	process_mode = Node.PROCESS_MODE_DISABLED

func forward() -> Vector3:
	return Basis.from_euler(Vector3(pitch, yaw, 0)) * Vector3.FORWARD

func aim_origin() -> Vector3:
	return body.eye_position()

func set_facing(yaw_: float, pitch_ := 0.0) -> void:
	yaw = yaw_
	pitch = pitch_

func add_trauma(_amount: float) -> void:
	pass

func kick(_up: float, _side: float) -> void:
	pass
