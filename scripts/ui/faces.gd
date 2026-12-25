class_name Faces
extends RefCounted
## The game's three typefaces, one job each. Slanted means something just happened (or: press me), upright means information.
##   shout()  Shrikhand: CHOMP!, Perfect!, big buttons
##   head()   Caprasimo: the distance, headings, prices
##   text()   Nunito Black: goals, tips, anything small

const SHOUT := "res://assets/fonts/shrikhand.ttf"
const HEAD := "res://assets/fonts/caprasimo.ttf"


## The kit asks for its font by weight: labels from 44 up use 800, smaller ones 700, buttons 900. Call once, before any UI is built.
static func install() -> void:
	Slip3Ui._fonts[700] = text()
	Slip3Ui._fonts[800] = head()
	Slip3Ui._fonts[900] = shout()


static func shout() -> Font:
	return load(SHOUT)


static func head() -> Font:
	return load(HEAD)


static func text() -> Font:
	return load(str(GameServices.UI_FONTS[0]))


## Slanted letters blur together below about 40, so small buttons use the text face.
static func button(size: int) -> Font:
	return shout() if size >= 40 else text()


static func set_on(l: Label, f: Font) -> Label:
	l.label_settings.font = f
	return l
