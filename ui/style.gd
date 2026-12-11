## The look: dark and light palettes, the font and shared drawing helpers.
## Owns every colour in the project; views ask for a role by name and never hold a literal.
## Must not know about Game, Main or any view.
## To extend: a new role is one line in each palette; a new theme is a third palette plus a
## branch in sync(); a new shared drawing helper is a static function taking the CanvasItem.
class_name Style

const _DARK: Dictionary = {
	&"bg": Color("#0f1115"), &"cell": Color("#181b21"), &"line": Color("#2a2f38"),
	&"bold": Color("#5b6472"), &"given": Color("#e8eaed"), &"entry": Color("#a78bfa"),
	&"note": Color("#8b93a1"), &"select": Color("#a78bfa", 0.35), &"same": Color("#a78bfa", 0.18),
	&"peer": Color(1, 1, 1, 0.04), &"conflict": Color("#ff6b6b"), &"key": Color("#1d2128"),
	&"key_down": Color("#2a2f38"), &"text": Color("#e8eaed"), &"dim": Color("#6b7280"),
}
const _LIGHT: Dictionary = {
	&"bg": Color("#f6f5f2"), &"cell": Color("#ffffff"), &"line": Color("#d9d6cf"),
	&"bold": Color("#3a3a3a"), &"given": Color("#1c1c1e"), &"entry": Color("#6d4fd6"),
	&"note": Color("#7a7f87"), &"select": Color("#6d4fd6", 0.25), &"same": Color("#6d4fd6", 0.14),
	&"peer": Color(0, 0, 0, 0.04), &"conflict": Color("#d93025"), &"key": Color("#ffffff"),
	&"key_down": Color("#e9e6df"), &"text": Color("#1c1c1e"), &"dim": Color("#9a9a9a"),
}

static var _palette: Dictionary = _DARK

## Re-reads the system's dark/light setting; Main.refresh() calls it before views draw.
static func sync() -> void:
	var dark: bool = bool(JavaScriptBridge.eval("matchMedia('(prefers-color-scheme: dark)').matches")) if OS.has_feature("web") else DisplayServer.is_dark_mode()
	_palette = _DARK if dark else _LIGHT

## The colour of a role in the current palette.
static func color(role: StringName) -> Color:
	return _palette[role]

## The width of a string in pixels.
static func width(s: String, px: float) -> float:
	return ThemeDB.fallback_font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(px)).x

## Draws a string centred on a point, centred vertically by font ascent and descent so digits do not jump.
static func text(item: CanvasItem, center: Vector2, s: String, px: float, c: Color) -> void:
	var font := ThemeDB.fallback_font
	var size := roundi(px)
	var base := center + Vector2(-width(s, px) / 2, (font.get_ascent(size) - font.get_descent(size)) / 2)
	item.draw_string(font, base, s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)

## Draws an anti-aliased rounded rectangle, optionally with an inner border.
static func box(item: CanvasItem, r: Rect2, c: Color, radius: float, border: Color = Color.TRANSPARENT, border_px: float = 0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = c
	sb.border_color = border
	sb.set_corner_radius_all(roundi(radius))
	sb.set_border_width_all(ceili(border_px))
	item.draw_style_box(sb, r)
