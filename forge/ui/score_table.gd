class_name ScoreTable
extends HBoxContainer
## Who did how well in a match (BERT-FORGE §16.3). The columns line up in every language, and when there are many players
## a second block stands beside the first, and a third and a fourth, so that fifty of them can be seen at once.

const LONG := 17                   # players in a block, while there's room for another one
const BLOCKS := 4
const NAME := 24                   # letters of a name, and then dots

var _told := []


func _init() -> void:
	add_theme_constant_override("separation", 18)
	alignment = BoxContainer.ALIGNMENT_CENTER
	auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED          # it's told what to say, and names stay names


## `rows`: the heading, then one for each player, the best first. Numbers stand on the right. `mine`: which one is
## the player's own (1 is the first after the heading), to stand out.
func tell(rows: Array, mine := 0, letters := 17) -> void:
	if rows == _told:
		return
	_told = rows.duplicate(true)
	for c in get_children():
		remove_child(c)
		c.queue_free()
	var n := rows.size() - 1
	var blocks := clampi(ceili(float(n) / LONG), 1, BLOCKS)
	var each := ceili(float(n) / blocks)
	for b in blocks:
		if b > 0:
			add_child(VSeparator.new())
		var g := GridContainer.new()
		g.columns = (rows[0] as Array).size()
		g.add_theme_constant_override("h_separation", 16)
		g.add_theme_constant_override("v_separation", 3)
		g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		add_child(g)
		_row(g, rows, 0, UiKit.DIM, letters)
		for i in range(1 + b * each, mini(1 + (b + 1) * each, n + 1)):
			_row(g, rows, i, UiKit.GOLD if i == mine else UiKit.TEXT, letters)


func _row(g: GridContainer, rows: Array, i: int, color: Color, letters: int) -> void:
	for k in g.columns:
		var what: Variant = rows[i][k]
		var s := str(what)
		var l := UiKit.label(s if s.length() <= NAME else s.left(NAME - 1) + "...", letters, color)
		if rows.size() > 1 and rows[1][k] is int:
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		g.add_child(l)
