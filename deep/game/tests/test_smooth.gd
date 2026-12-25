extends Node
# What keeps the picture smooth, as far as it can be tried without a screen: the first start's choice, the frame limit that stands aside for
# vertical sync, and the judgement of automatic resolution. Frame times themselves need the card.

var bad: Array[String] = []

func run() -> Array[String]:
	_cards()
	_limits()
	_judgement()
	_mist()
	return bad

func _want(ok: bool, what: String) -> void:
	if not ok:
		bad.append(what)

func _cards() -> void:
	const HD := 1920 * 1080
	const UHD := 3840 * 2160
	for c: Array in [
		["NVIDIA GeForce RTX 3090", false, UHD, 2], ["NVIDIA GeForce RTX 3090", false, 2560 * 1440, 3], ["NVIDIA GeForce RTX 4090", false, UHD, 2],
		["NVIDIA GeForce RTX 5090", false, UHD, 3], ["NVIDIA GeForce RTX 3060", false, HD, 2], ["NVIDIA GeForce RTX 3060", false, UHD, 1],
		["NVIDIA GeForce RTX 4070 Laptop GPU", false, HD, 2], ["NVIDIA GeForce GTX 1060 6GB", false, HD, 1], ["AMD Radeon RX 6800 XT (RADV NAVI21)", false, UHD, 2],
		["AMD Radeon RX 9070 XT", false, UHD, 2], ["Intel(R) UHD Graphics 770", true, HD, 0], ["AMD Radeon Graphics (RADV RENOIR)", true, UHD, 0],
		["Something new", false, HD, 2],
	]:
		var got := (Settings as Object).call(&"tier_for", c[0], c[1], c[2], 32_000_000_000) as int
		_want(got == c[3], "%s with %.1f million dots starts on %d, not %d" % [c[0], c[2] / 1e6, got, c[3]])
	_want((Settings as Object).call(&"tier_for", "NVIDIA GeForce RTX 3090", false, HD, 6_000_000_000) == 1, "little memory does not hold the quality down")

func _limits() -> void:
	for c: Array in [[60, 59.997, true], [60, 60.0, true], [120, 60.0, true], [60, 144.0, false], [0, 60.0, false], [144, 143.9, true], [60, -1.0, false]]:
		_want(bool((Settings as Object).call(&"limits_nothing", c[0], c[1])) == c[2], "a limit of %d on a screen of %.3f Hz" % [c[0], c[1]])

## A card for which a full picture takes `full` milliseconds; what automatic resolution makes of it in `seconds`.
func _play(auto: AutoResolution, full: float, seconds: int) -> Dictionary:
	var changes := 0
	var late := 0
	for i in seconds:
		var was := auto.step
		var busy: float = full * AutoResolution.SHARE[auto.step]
		late += int(busy > 16.67)
		auto.judge(busy, 16.67)
		changes += int(auto.step != was)
	return {changes = changes, late = late, step = auto.step}

func _judgement() -> void:
	var auto := AutoResolution.new()
	var easy := _play(auto, 11.0, 300)
	_want(easy.step == 0 and easy.changes == 0, "a card with time to spare was given less than full size: %s" % easy)
	var hard := _play(auto, 20.0, 300)
	_want(hard.step in [1, 2] and hard.late <= 12 and hard.changes <= 7, "a view a fifth too heavy: %s" % hard)
	var back := _play(auto, 11.0, 300)
	_want(back.step == 0, "full size did not come back: %s" % back)
	var hopeless := _play(auto, 60.0, 60)
	_want(hopeless.step == AutoResolution.STEPS.size() - 1 and hopeless.changes <= 2, "a card far too slow: %s" % hopeless)
	# One slow second, such as a door opening on a hall, is not worth a change
	auto.free()
	auto = AutoResolution.new()
	auto.judge(16.5, 16.67)
	auto.judge(10.0, 16.67)
	auto.judge(16.5, 16.67)
	_want(auto.step == 0, "one full second changed the resolution")
	Story.in_cutscene = true
	_play(auto, 60.0, 10)
	Story.in_cutscene = false
	_want(auto.step == 0, "the resolution changed in the middle of a scene")
	auto.free()

## The engine throws the mist away when its grid changes, and the grid is fitted to the picture's shape in whole dots. So no step may change
## it. The sums are the engine's own (render_forward_clustered.cpp, _update_volumetric_fog), rounding and all.
func _mist() -> void:
	var scales: Array[float] = AutoResolution.STEPS.duplicate()
	for percent in range(50, 101, 5):
		scales.append(percent / 100.0)
	for tier in Quality.TIERS.size():
		for screen: Vector2i in [
			Vector2i(1280, 720), Vector2i(1366, 768), Vector2i(1600, 900), Vector2i(1920, 1080), Vector2i(2560, 1440), Vector2i(3840, 2160),
			Vector2i(5120, 2880), Vector2i(1280, 800), Vector2i(1440, 900), Vector2i(1680, 1050), Vector2i(1920, 1200), Vector2i(2560, 1600),
			Vector2i(2880, 1800), Vector2i(3840, 2400), Vector2i(2560, 1080), Vector2i(3440, 1440), Vector2i(3840, 1600), Vector2i(5120, 1440),
			Vector2i(2256, 1504), Vector2i(3000, 2000), Vector2i(1024, 768),
		]:
			var made := {}
			for scale in scales:
				made[_grid(Vector2i(int(screen.x * scale), int(screen.y * scale)), Quality.TIERS[tier].fog.x)] = scale
			_want(made.size() == 1, "quality %d on %dx%d: the mist is thrown away when the resolution changes, %s" % [tier, screen.x, screen.y, made])

func _grid(picture: Vector2i, size: int) -> Vector2i:
	# Packed, for the engine reckons this in 32 bits
	var ratio := PackedFloat32Array([float(picture.x) / float((picture.x + picture.y) / 2)])
	var fitted := PackedFloat32Array([size * ratio[0], size / ratio[0]])
	return Vector2i(int(fitted[0]), int(fitted[1]))
