class_name Theme_
extends RefCounted
## Shared fonts. Loaded once and handed out, so no screen re-loads the face.

static var _bold: FontFile
static var _regular: FontFile

static func bold() -> FontFile:
	if _bold == null:
		_bold = load("res://assets/fonts/Outfit-Bold.ttf")
	return _bold

static func regular() -> FontFile:
	if _regular == null:
		_regular = load("res://assets/fonts/Outfit-Regular.ttf")
	return _regular
