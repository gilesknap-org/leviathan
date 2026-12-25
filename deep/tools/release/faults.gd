extends SceneTree
# What no healthy picture has: glaring white with black in it (a colour that is not a number, spread by the glow), magenta (a shader
# or picture that is missing), or black all over. tour.gd asks for every level. To try it on pictures:
#   run.sh headless --script <this file> -- a.png b.png ...

func _init() -> void:
	for path in OS.get_cmdline_user_args():
		var said := of(Image.load_from_file(path))
		print("FAULT " if said else "fine  ", path.get_file(), "  ", said)
	quit()

## "" when all is well. Judged in blocks of 16 x 16, by every second pixel each way.
static func of(picture: Image) -> String:
	if not picture or picture.is_empty():
		return "no picture"
	var im := picture.duplicate() as Image
	im.convert(Image.FORMAT_RGB8)
	var bytes := im.get_data()
	var across := im.get_width() / 16
	var down := im.get_height() / 16
	var light := PackedInt32Array()
	var whites := PackedInt32Array()
	var mixed := 0
	var magenta := 0
	var black := 0
	for by in down:
		for bx in across:
			var w := 0
			var k := 0
			var m := 0
			var sum := 0
			for y in range(0, 16, 2):
				var at := ((by * 16 + y) * im.get_width() + bx * 16) * 3
				for x in 8:
					var r := bytes[at]
					var g := bytes[at + 1]
					var b := bytes[at + 2]
					at += 6
					sum += r + g + b
					if r >= 243 and g >= 230 and b >= 215: w += 1
					elif r <= 6 and g <= 6 and b <= 6: k += 1
					elif r > 200 and g < 60 and b > 200: m += 1
			light.append(sum / 192)
			if w >= 60: whites.append(light.size() - 1)
			mixed += int(w >= 10 and k >= 5 and w + k >= 38)
			magenta += int(m >= 32)
			black += int(k == 64)
	# Sun on water is as white, but fades; a blob stands next to the dark
	var blobs := 0
	for i in whites:
		var near := 255
		for y in range(maxi(i / across - 4, 0), mini(i / across + 5, down)):
			for x in range(maxi(i % across - 4, 0), mini(i % across + 5, across)):
				near = mini(near, light[y * across + x])
		blobs += int(near < 70)
	var said: PackedStringArray = []
	if mixed >= 2: said.append("white with black in it, %d blocks" % mixed)
	if blobs >= 3: said.append("white beside the dark, %d blocks" % blobs)
	if whites.size() > light.size() * 0.4: said.append("white nearly all over")
	if magenta >= 4: said.append("magenta, %d blocks" % magenta)
	if black > light.size() * 0.97: said.append("black all over")
	return ", ".join(said)
