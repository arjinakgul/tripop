extends TestCase
## Guards the theme definitions. A typo in a palette would otherwise surface as
## an unreadable screen on a tester's phone.

## WCAG relative luminance.
static func _luminance(c: Color) -> float:
	var channels := [c.r, c.g, c.b]
	var linear: Array[float] = []
	for v in channels:
		linear.append(v / 12.92 if v <= 0.03928 else pow((v + 0.055) / 1.055, 2.4))
	return 0.2126 * linear[0] + 0.7152 * linear[1] + 0.0722 * linear[2]

static func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)

func test_every_theme_is_complete() -> void:
	var themes := GameTheme.all()
	ok(themes.size() >= 4, "the four advertised themes exist")
	for theme in themes:
		ok(theme.id != "", "theme has an id")
		ok(theme.display_name != "", "%s has a display name" % theme.id)
		eq(theme.boxes.size(), GameConfig.MAX_COLORS,
			"%s defines a colour for every box" % theme.id)
		eq(theme.orbs.size(), 4, "%s defines four background orbs" % theme.id)

func test_theme_ids_are_unique() -> void:
	var seen := {}
	for theme in GameTheme.all():
		ok(not seen.has(theme.id), "theme id %s is used once" % theme.id)
		seen[theme.id] = true

func test_the_default_theme_resolves() -> void:
	eq(GameTheme.by_id(GameTheme.DEFAULT_ID).id, GameTheme.DEFAULT_ID,
		"the default id maps to a real theme")
	eq(GameTheme.by_id("no-such-theme").id, GameTheme.DEFAULT_ID,
		"an unknown id falls back to the default rather than crashing")

func test_text_is_readable_on_every_theme() -> void:
	# 4.5:1 is the WCAG AA threshold for body text. These screens are read by
	# players in their fifties and up, so this is a floor, not a nicety.
	for theme in GameTheme.all():
		var on_panel := _contrast(theme.text, theme.panel)
		ok(on_panel >= 4.5, "%s: text on the modal panel is %.1f:1, need 4.5"
			% [theme.id, on_panel])
		var on_bg := _contrast(theme.text, theme.bg_top)
		ok(on_bg >= 4.5, "%s: text on the background is %.1f:1, need 4.5"
			% [theme.id, on_bg])

func test_boxes_stand_out_from_the_background() -> void:
	# Boxes are the playing pieces; if one melts into the board it is unplayable.
	for theme in GameTheme.all():
		for i in theme.boxes.size():
			var ratio := _contrast(theme.boxes[i], theme.bg_mid)
			ok(ratio >= 1.5, "%s: box colour %d is %.2f:1 against the board"
				% [theme.id, i, ratio])

func test_boxes_are_distinguishable_from_each_other() -> void:
	# Two colours a player cannot tell apart make matching a guess.
	for theme in GameTheme.all():
		for i in theme.boxes.size():
			for j in range(i + 1, theme.boxes.size()):
				var a: Color = theme.boxes[i]
				var b: Color = theme.boxes[j]
				var distance: float = absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)
				ok(distance > 0.25,
					"%s: box colours %d and %d are too close (%.2f)"
					% [theme.id, i, j, distance])

func test_light_themes_are_actually_light() -> void:
	for theme in GameTheme.all():
		var bg_is_light := _luminance(theme.bg_top) > 0.5
		eq(bg_is_light, theme.is_light,
			"%s: is_light=%s disagrees with its background" % [theme.id, theme.is_light])
		# The flag drives surface tinting, so text must sit on the other side.
		var text_is_light := _luminance(theme.text) > 0.5
		ok(text_is_light != theme.is_light,
			"%s: text and background are on the same side of the range" % theme.id)
