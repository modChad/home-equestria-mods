extends "res://mods/dance_mod/main.gd"
## modChad patch 1.0.0 for Dance Mod 2.1.1 (Anon). The author's pack is unchanged: this extends its
## main.gd (mod.json "patches" and "extends", world/modding/mod_loader.gd) and loads only with
## exactly 2.1.1, in the same way as the game's pegasus_ride_v2_patch.
## - Typing: 2.1.1 polls Input.is_key_pressed(KEY_Y) every physics tick, so the game's typing guard
##   (world/ui/typing_guard.gd, which only empties the InputMap) can't stop it: a "y" typed in the
##   chat started or stopped a dance, and a held one opened the dance picker. While the guard says a
##   text field has the keyboard, the press counts as used (_consumed), so letting go of Y does
##   nothing and a key still down when the field lets go is not a fresh press.

const TYPING_GUARD := preload("res://world/ui/typing_guard.gd")


func _check_input(delta: float) -> void:
	if TYPING_GUARD.active():
		_consumed = true
		return
	super(delta)
