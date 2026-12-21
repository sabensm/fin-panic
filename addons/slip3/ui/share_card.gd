class_name Slip3ShareCard
extends RefCounted
## Share a result as a picture: draw a card once in a throwaway SubViewport, save it as a PNG, open the iOS share
## sheet with the text and the App Store link (Slip3Native.share; the link rides on the text and the sheet's header,
## so Messages shows it once). Desktop debug opens the PNG instead. The game builds the card's content; basic_card()
## is a starting point (a big number, a line, the game's name).
##
##   var card := Slip3ShareCard.basic_card("12,345", "YARDS", "I hit it this far. Beat it?")
##   var path := await Slip3ShareCard.render(self, card)
##   var done: bool = await Slip3ShareCard.share(path, "I hit it 12,345 yards!", APP_STORE_URL)

const SIZE := Vector2i(1080, 1350)  ## 4:5, what Instagram and Messages crop least
const PATH := "user://share_card.png"


## Draws `content` (a Control laid out for `size`) once and saves it. Returns the absolute path, "" on failure.
## `host` is any node in the tree (it carries the viewport for the one frame). Takes about two frames.
## with_3d: the content holds a SubViewportContainer / 3D (a posed character); leave false for 2D only (cheaper).
static func render(host: Node, content: Control, size := SIZE, path := PATH, with_3d := false) -> String:
	var vp := SubViewport.new()
	vp.size = size
	vp.transparent_bg = false
	vp.disable_3d = not with_3d
	vp.render_target_update_mode = SubViewport.UPDATE_ONCE
	vp.gui_disable_input = true
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vp.add_child(content)
	host.add_child(vp)
	# Two frames for containers to lay out, then wait for the draw that used them.
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	var img := vp.get_texture().get_image()
	vp.queue_free()
	if img == null or img.is_empty():
		push_error("Slip3ShareCard: nothing drawn")
		return ""
	if img.save_png(path) != OK:
		push_error("Slip3ShareCard: could not save %s" % path)
		return ""
	return ProjectSettings.globalize_path(path)


## Opens the share sheet. Returns true when the player finished a share (false: cancelled or no sheet).
static func share(abs_path: String, text: String, url := "", title := "") -> bool:
	Analytics.track(&"share_tapped")
	var native := Slip3.native()
	if native == null:
		if OS.is_debug_build() and not abs_path.is_empty():
			OS.shell_open(abs_path)
		return false
	native.call("share", text, abs_path, url, title)
	var res: Array = await Signal(native, "share_finished")
	var ok := bool(res[0]) if res.size() > 0 else false
	Analytics.track(&"share_finished", {"completed": ok, "activity": str(res[1]) if res.size() > 1 else ""})
	return ok


## A plain brag card: game colours, a big number, a line under it, a challenge, the game's name at the foot.
## Use it as is for a first version, or build your own Control (a vista picture, the player's character).
static func basic_card(big: String, under: String, challenge: String, bg := Color(-1, -1, -1)) -> Control:
	var root := ColorRect.new()
	root.color = Slip3Ui.color("ink") if bg.r < 0.0 else bg
	var v := Slip3Ui.vbox(24)
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	root.add_child(v)
	var white := Slip3Ui.color("white")
	v.add_child(Slip3Ui.label(big, 220, Slip3Ui.color("accent")))
	v.add_child(Slip3Ui.label(under, 72, white))
	v.add_child(Slip3Ui.spacer(60))
	v.add_child(Slip3Ui.label(challenge, 54, white))
	v.add_child(Slip3Ui.spacer(140))
	v.add_child(Slip3Ui.label(str(ProjectSettings.get_setting("application/config/name", "")), 64, white))
	v.add_child(Slip3Ui.label("FREE ON THE APP STORE", 36, Slip3Ui.color("muted")))
	return root
