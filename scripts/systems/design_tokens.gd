class_name DesignTokens

# Semantic color tokens for Switchyard. Every color referenced in UI,
# scene, or view code must pull from this file. No raw hex literals in
# consuming code; if a semantic is missing here, add it here first.
#
# The palette is derived from the voxel asset library's baked palette
# (GDD Sections 9.14.1 and 9.14.2). Changes to this file ripple through
# the whole game and should be treated as design direction, not tuning.

# Surfaces
const SURFACE_PRIMARY   := Color("#BEBCC1")  # page/background
const SURFACE_SECONDARY := Color("#8E8D8B")  # card/panel
const SURFACE_TERTIARY  := Color("#797A75")  # dividers, disabled
const SURFACE_INVERSE   := Color("#3D3B3E")  # dark panels, tooltips

# Text
const TEXT_PRIMARY      := Color("#030002")  # headings, key text
const TEXT_BODY         := Color("#3D3B3E")  # body text (softer)
const TEXT_SECONDARY    := Color("#5E6460")  # captions, hints
const TEXT_DISABLED     := Color("#797A75")
const TEXT_ON_DARK      := Color("#BEBCC1")  # text on dark surfaces

# Actions
const ACTION_PRIMARY    := Color("#00962F")  # GO, Play, Next Level
const ACTION_SECONDARY  := Color("#2F87C6")  # Options, alternate CTA
const ACTION_GOLD       := Color("#C29327")  # celebratory, achievement

# Feedback
const FEEDBACK_SUCCESS  := Color("#218731")  # completion states
const FEEDBACK_WARNING  := Color("#A15A3A")  # wrong destination, dead end
const FEEDBACK_DANGER   := Color("#6D363B")  # collision, critical

# Borders
const BORDER_LIGHT      := Color("#797A75")
const BORDER_DARK       := Color("#4D534F")

# Train colors (GDD Section 9.14.5, reconciled against the asset library).
const TRAIN_BLUE   := Color("#2F87C6")
const TRAIN_GREEN  := Color("#00962F")
const TRAIN_GOLD   := Color("#C29327")
const TRAIN_ORANGE := Color("#A96E34")
const TRAIN_RUST   := Color("#A15A3A")

# Convenience lookup for Simulation color identifiers.
const TRAIN_COLORS := {
	"blue":   TRAIN_BLUE,
	"green":  TRAIN_GREEN,
	"gold":   TRAIN_GOLD,
	"orange": TRAIN_ORANGE,
	"rust":   TRAIN_RUST,
}

static func train_color(name: String) -> Color:
	return TRAIN_COLORS.get(name, TEXT_PRIMARY)
