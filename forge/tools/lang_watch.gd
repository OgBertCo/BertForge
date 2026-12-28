class_name LangWatch
extends Node
## Runs along in --lang=strange (BERT-FORGE §13.12) and prints every text on the screen that nobody could translate, and every
## one that has no room for a longer one. Each is told once. Nothing drawn by hand (draw_string) is seen by it.

## Names of people and the like, which stay what they are: --names=Ann,Bob adds some.
var names: Array[String] = ["BERT-FORGE", "Player", "LB", "RB", "LT", "RT", "LS", "RS"]
var found := {}
var tight := {}
var quiet := false
var _t := 0.0


static func start(parent: Node) -> LangWatch:
	var w := LangWatch.new()
	w.name = "LangWatch"
	w.process_mode = Node.PROCESS_MODE_ALWAYS
	parent.add_child(w)
	return w


func _ready() -> void:
	names.append(OS.get_environment("USERNAME"))
	names.append_array(ArenaMatch.BOT_NAMES)
	names.append_array(Lang.languages().map(Lang.name_of))
	for n in str(Game.args.get("names", "")).split(",", false):
		names.append(n)


func _process(dt: float) -> void:
	_t -= dt
	if _t <= 0.0:
		_t = 0.4
		look(get_tree().root)


func look(n: Node) -> void:
	if n is CanvasItem and not (n as CanvasItem).visible or n is Node3D and not (n as Node3D).visible or n is Window and not (n as Window).visible:
		return
	for s in _texts(n):
		var left := LangTexts.untouched(s)
		for w in names:
			if w != "":
				left = left.replace(w, "")
		if LangTexts._readable(left) and not found.has(s):
			found[s] = str(n.get_path())
			if not quiet:
				print("NOT TRANSLATED  \"%s\"  in %s" % [s.replace("\n", "\\n"), _where(n)])
	if n is Prop:
		return                      # what's painted on a sign is part of the picture
	if n is Control and not _texts(n).is_empty():
		_room(n)
	for c in n.get_children(true):
		look(c)


static func _where(n: Node) -> String:
	var out := []
	while n and out.size() < 7:
		var s := n.get_script() as Script
		out.push_front(str(s.get_global_name()) if s and s.get_global_name() != &"" else str(n.name) if not str(n.name).begins_with("@") else n.get_class())
		n = n.get_parent()
	return "/".join(PackedStringArray(out))


static func _texts(n: Node) -> PackedStringArray:
	var out := PackedStringArray()
	if not n.can_auto_translate():
		return out
	if n is OptionButton:
		for i in (n as OptionButton).item_count:
			out.append(n.atr((n as OptionButton).get_item_text(i)))
	elif n is Label or n is BaseButton and n is Button or n is RichTextLabel or n is Label3D:
		out.append(n.atr(str(n.get("text"))))
	elif n is LineEdit:
		out.append(n.atr((n as LineEdit).placeholder_text))
	if n is Control and (n as Control).tooltip_text != "":
		out.append(n.atr((n as Control).tooltip_text))
	return PackedStringArray(Array(out).filter(func(s: String) -> bool: return s != ""))


## Sideways, that is: what's below the edge can be scrolled to.
func _room(c: Control) -> void:
	var r := c.get_global_rect()
	if not c.is_visible_in_tree() or r.size.x <= 0.0 or c.modulate.a < 0.05:
		return
	var most := c.get_viewport_rect()
	var p := c.get_parent()
	while p:
		if p is Control and ((p as Control).clip_contents or p is ScrollContainer):
			var pr := (p as Control).get_global_rect()
			most = Rect2(Vector2(maxf(most.position.x, pr.position.x), most.position.y), Vector2(minf(most.end.x, pr.end.x) - maxf(most.position.x, pr.position.x), most.size.y))
			if p is ScrollContainer and (p as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
				return
		p = p.get_parent()
	var cut := maxf(most.position.x - r.position.x, r.end.x - most.end.x)
	if cut > 2.0:
		var s := _texts(c)[0]
		if not tight.has(s):
			tight[s] = cut
			if not quiet:
				print("NO ROOM  %d px too wide: \"%s\"  in %s" % [cut, s.replace("\n", "\\n"), _where(c)])
