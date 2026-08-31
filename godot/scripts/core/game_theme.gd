class_name GameTheme
extends RefCounted
## A complete colour scheme. Everything the game draws reads its colours from
## here rather than hard-coding them, so a theme swap needs no other changes.
##
## `is_light` is not decoration: on a light scheme the recessed surfaces have to
## tint toward black instead of white, and text has to invert. Anything that
## picks a colour by alpha over "white" would wash out otherwise.

var id: String
var display_name: String
var is_light: bool

## Background gradient and the drifting orbs behind it.
var bg_top: Color
var bg_mid: Color
var orbs: Array[Color]

## The five box colours, in BoxColorId order.
var boxes: Array[Color]

## Primary action colour.
var accent: Color

## Text, brightest to faintest.
var text: Color
var text_dim: Color
var text_faint: Color

## Modal card.
var panel: Color

## Recessed fills (columns, badges, toggle rows) and their outlines. `surface`
## is composited at low alpha, so it is white-ish on dark themes and black-ish
## on light ones.
var surface: Color
var outline: Color

## Tint mixed into the frosted backdrop behind a modal.
var scrim: Color

func _init(data: Dictionary) -> void:
	id = data["id"]
	display_name = data["display_name"]
	is_light = data.get("is_light", false)
	bg_top = data["bg_top"]
	bg_mid = data["bg_mid"]
	orbs = data["orbs"]
	boxes = data["boxes"]
	accent = data["accent"]
	text = data["text"]
	text_dim = data["text_dim"]
	text_faint = data["text_faint"]
	panel = data["panel"]
	surface = data["surface"]
	outline = data["outline"]
	scrim = data["scrim"]

## Text at an arbitrary strength, so callers never blend toward a fixed white.
func ink(alpha: float) -> Color:
	return Color(text.r, text.g, text.b, alpha)

func surface_at(alpha: float) -> Color:
	return Color(surface.r, surface.g, surface.b, alpha)

func outline_at(alpha: float) -> Color:
	return Color(outline.r, outline.g, outline.b, alpha)

# =============================================================================

const DEFAULT_ID := "midnight"

## Ordered as they appear in the settings picker.
static func all() -> Array[GameTheme]:
	return [
		GameTheme.new({
			"id": "midnight",
			"display_name": "Gece",
			"bg_top": Color("#0f0f23"), "bg_mid": Color("#1a1a3e"),
			"orbs": [Color("#3B82F6"), Color("#EF4444"), Color("#F59E0B"), Color("#8B5CF6")] as Array[Color],
			"boxes": [Color("#3B82F6"), Color("#EF4444"), Color("#F59E0B"),
				Color("#22C55E"), Color("#8B5CF6")] as Array[Color],
			"accent": Color("#3B82F6"),
			"text": Color("#FFFFFF"),
			"text_dim": Color("#FFFFFF"),
			"text_faint": Color("#FFFFFF"),
			"panel": Color("#1E1E43"),
			"surface": Color("#FFFFFF"),
			"outline": Color("#FFFFFF"),
			"scrim": Color("#05050F"),
		}),
		GameTheme.new({
			"id": "dark",
			"display_name": "Koyu",
			# True black, so it costs nothing on an OLED panel.
			"bg_top": Color("#000000"), "bg_mid": Color("#0d0d10"),
			"orbs": [Color("#4B9BFF"), Color("#FF5A5A"), Color("#FFB020"), Color("#A78BFA")] as Array[Color],
			"boxes": [Color("#4B9BFF"), Color("#FF5A5A"), Color("#FFB020"),
				Color("#34D77A"), Color("#A78BFA")] as Array[Color],
			"accent": Color("#4B9BFF"),
			"text": Color("#FFFFFF"),
			"text_dim": Color("#FFFFFF"),
			"text_faint": Color("#FFFFFF"),
			"panel": Color("#141418"),
			"surface": Color("#FFFFFF"),
			"outline": Color("#FFFFFF"),
			"scrim": Color("#000000"),
		}),
		GameTheme.new({
			"id": "light",
			"display_name": "Açık",
			"is_light": true,
			"bg_top": Color("#F7F9FD"), "bg_mid": Color("#E4E9F5"),
			"orbs": [Color("#2563EB"), Color("#DC2626"), Color("#D97706"), Color("#7C3AED")] as Array[Color],
			# Deepened from the dark scheme: the midnight blues and ambers do not
			# hold their edges against a near-white background.
			"boxes": [Color("#2563EB"), Color("#DC2626"), Color("#D97706"),
				Color("#16A34A"), Color("#7C3AED")] as Array[Color],
			"accent": Color("#2563EB"),
			"text": Color("#15182A"),
			"text_dim": Color("#15182A"),
			"text_faint": Color("#15182A"),
			"panel": Color("#FFFFFF"),
			"surface": Color("#15182A"),
			"outline": Color("#15182A"),
			"scrim": Color("#DCE2F0"),
		}),
		GameTheme.new({
			"id": "pastel",
			"display_name": "Pastel",
			"is_light": true,
			"bg_top": Color("#FBF6F2"), "bg_mid": Color("#EDE3F0"),
			"orbs": [Color("#8FB3EF"), Color("#F0A0A8"), Color("#F3CB8A"), Color("#BFA8E6")] as Array[Color],
			# Softened, but kept saturated enough to stay legible — this game's
			# players skew older and washed-out boxes would be a real cost.
			"boxes": [Color("#5E8FDA"), Color("#E07A82"), Color("#DFA23F"),
				Color("#5FB283"), Color("#9B7FD4")] as Array[Color],
			"accent": Color("#6E93D6"),
			"text": Color("#3B3450"),
			"text_dim": Color("#3B3450"),
			"text_faint": Color("#3B3450"),
			"panel": Color("#FFFCFA"),
			"surface": Color("#3B3450"),
			"outline": Color("#3B3450"),
			"scrim": Color("#E7DCE8"),
		}),
	]

static func by_id(theme_id: String) -> GameTheme:
	for theme in all():
		if theme.id == theme_id:
			return theme
	return all()[0]
