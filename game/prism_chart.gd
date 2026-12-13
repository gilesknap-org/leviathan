extends Control

const Prism = preload("res://prism.gd")
var state: Prism
var other: int
var last := []
const GOLD := Color("ffd083")
const SEA := Color("80f2da")
const MILK := Color("efffff")

func refresh() -> void:
	visible = state.stage < 3
	var key := [state.stage,state.cell[other],state.eggs[0],state.eggs[1]]
	if key != last:
		last = key
		queue_redraw()

func write(s: String, p: Vector2, color: Color, size_px := 14, width := 28) -> void:
	draw_string(ThemeDB.fallback_font,p,s,HORIZONTAL_ALIGNMENT_CENTER,width,size_px,color)

func _draw() -> void:
	if not visible:
		return
	var ink := GOLD if other == 0 else SEA
	draw_rect(Rect2(0,0,214,268),Color("041823e6"))
	draw_rect(Rect2(0,0,214,2),ink)
	write(["HUMAN","ROBOT"][other]+"   /   YOUR PARTNER",Vector2(0,23),ink,14,214)
	for i in 5:
		write(Prism.LETTERS[i],Vector2(40+i*32,46),MILK)
		write(str(i+1),Vector2(10,70+i*30),MILK)
	for id in 25:
		var p := Vector2(40+id%5*32,51+floori(id/5.0)*30)
		var sym := state.symbol(other,id)
		var reef := sym == "#"
		var color := Color("0a2332") if reef else Color("275364")
		var mark := ""
		match sym:
			"#": mark = "×"
			"G": mark = "" if state.allowed(other,id) else "G"
			"1","2": mark = "I".repeat(int(sym)) if int(sym)>state.eggs[other] else ""
			"E": mark = "*"
		draw_rect(Rect2(p,Vector2(28,26)),color)
		if id == state.cell[other]:
			draw_circle(p+Vector2(14,13),9,ink)
			draw_circle(p+Vector2(14,13),4,Color("163444"))
		elif mark != "":
			write(mark,p+Vector2(0,19),Color("799196") if reef else GOLD,17)
	write("×  reef      *  exit      G  gate",Vector2(0,219),MILK,14,214)
	write("I  first egg     II  second egg",Vector2(0,239),MILK,14,214)
	write("Call out their next square",Vector2(0,259),ink,14,214)
