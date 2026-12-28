class_name ShopUI
extends ModalPanel
## A shop menu from Registry.shops: each item can be used now or bought to carry (1 / 3).

var shop_id := ""
var _list: VBoxContainer
var _money: Label


static func open(id: String) -> void:
	var s := ShopUI.new()
	s.shop_id = id
	var root := ModalPanel.scene_root()
	if root:
		root.add_child(s)


func _build(root: Control) -> void:
	super(root)
	var shop: Dictionary = Registry.shops.get(shop_id, {"name": "Shop", "items": Registry.items.keys()})
	title(shop.get("name", "Shop"), UiKit.GOLD)
	if shop.has("line"):
		body.add_child(UiKit.label(shop.line, 15, UiKit.DIM))
	_money = UiKit.label("", 18, UiKit.GOLD)
	body.add_child(_money)
	_list = UiKit.vbox(4)
	body.add_child(_list)
	for id in shop.get("items", []):
		var it: Dictionary = Registry.item(id)
		if it.is_empty():
			continue
		var row := UiKit.hbox(8)
		var sw := ColorRect.new()
		sw.color = Color(it.get("color", "#9affb0"))
		sw.custom_minimum_size = Vector2(18, 18)
		row.add_child(sw)
		var nm := UiKit.label("%s  -  %d" % [Lang.t(it.get("name", id)), int(it.get("price", 0))], 17)
		nm.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		nm.tooltip_text = it.get("desc", "")
		nm.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(nm)
		var iid: String = id
		var price := int(it.get("price", 0))
		if not it.get("effects", {}).is_empty():
			row.add_child(UiKit.button("Use now", func() -> void:
				if Life.spend(price):
					Life.apply_item(iid)
					Story.emit_event("bought", {"item": iid, "shop": shop_id})
					_refresh()))
		for n in [1, 3]:
			var count: int = n
			row.add_child(UiKit.button(Lang.t("Buy %d", n), func() -> void:
				if Life.spend(price * count):
					Life.add_item(iid, count)
					Story.emit_event("bought", {"item": iid, "shop": shop_id})
					_refresh()))
		_list.add_child(row)
	body.add_child(UiKit.button(Lang.t("Leave  [%s]", Keys.label("pause")), close))
	_refresh()


func _refresh() -> void:
	_money.text = Lang.t("Money: %d", Life.money)
