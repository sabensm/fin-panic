class_name UiBits
extends RefCounted
## The game's own buttons and pictures, on top of the kit's (Slip3Ui): bible UI-3.

const INK := Color("13324a")
const CREAM := Color("fff6e6")
const SAND := Color("f0e4d0")
const NAVY := Color("1f3f66")  ## the wardrobe (purple means sting)
const GREEN := Color("2fc97e")
const GOLD := Color("ffc52e")
const CORAL := Color("ff6b4a")


static func picture(px: float, id: StringName = &"") -> TextureRect:
	var t := TextureRect.new()
	t.texture = UiPics.pic(id) if id != &"" else null
	t.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	t.custom_minimum_size = Vector2(px, px)
	t.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return t


static func paint(b: Button, c: Color, ink := Color.WHITE, radius := 38, lip := 10) -> void:
	b.add_theme_stylebox_override("normal", Slip3Ui.box(c, radius, true, lip))
	b.add_theme_stylebox_override("hover", Slip3Ui.box(c, radius, true, lip))
	b.add_theme_stylebox_override("pressed", Slip3Ui.box(c.darkened(0.08), radius, false, 3))
	for st: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(st, ink)


## A square navy button with a picture, and a word under it if there's room for one. Its picture is the "pic" meta.
static func pic_button(px: Vector2, text := "") -> Button:
	var b := Slip3Ui.button("", NAVY, 26)
	paint(b, NAVY)
	b.custom_minimum_size = px
	b.size = px
	var v := Slip3Ui.vbox(0)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.offset_bottom = -10
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(v)
	var p := picture(px.y * (0.56 if text != "" else 0.72))
	v.add_child(p)
	if text != "":
		var l := Slip3Ui.label("", 26, Color.WHITE)
		l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		fit(l, text, 26, px.x - 12.0)
		v.add_child(l)
	b.set_meta("pic", p)
	return b


## What the wardrobe button shows: the thing they're saving for, or the hat they wear once they own everything.
static func wardrobe_pic() -> Texture2D:
	var want := Shop.saving_for()
	var on := Cosmetics.outfit()
	return UiPics.pic(want if want != &"" else on[&"suit"] if Cosmetics.hooded(on) else on.get(&"hat", &"hat_red"))


## Long languages: smaller first (never under 22), then a second line.
static func fit(l: Label, text: String, fs: int, room: float) -> void:
	var f := l.label_settings.font
	while fs > 23 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	l.label_settings.font_size = fs
	var wide := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wide else TextServer.AUTOWRAP_OFF
	l.custom_minimum_size.x = room if wide else 0.0
	l.text = text


## The same for a button's one line of (translated) text.
static func fit_button(b: Button, text: String, fs: int, room: float) -> void:
	b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	var f := Faces.button(fs)
	b.add_theme_font_override("font", f)
	while fs > 22 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
		fs -= 1
	b.add_theme_font_size_override("font_size", fs)
	b.text = text
