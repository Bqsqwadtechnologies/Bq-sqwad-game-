extends SceneTree
## ONE STORE LAYOUT: every hero store draws its items with the same BQStoreKit tile (same size, picture,
## name line, status line), and tapping a tile selects it with the thick border.
var failures := 0
func _check(ok: bool, what: String) -> void:
	if ok: print("PASS  ", what)
	else:
		failures += 1
		print("FAIL  ", what)
func _initialize() -> void: _run.call_deferred()

func _tiles(n: Node) -> Array:
	var out: Array = []
	for c in n.find_children("*", "Button", true, false):
		if c.has_meta("item_id") and not c.is_queued_for_deletion():
			out.append(c)
	return out

func _run() -> void:
	await process_frame
	var stores := {"EP": BQEPStore.new(), "ZIKING": BQZikingStore.new(), "STAR": BQStarStore.new(),
		"ELLA": BQEllaStore.new(), "HERO WEAPONS": BQHeroArsenalStore.new()}
	for k in stores:
		var st = stores[k]
		root.add_child(st)
		await process_frame
		if k == "ELLA": st.open("security")
		else: st.open()
		for i in 3: await process_frame
		var tiles := _tiles(st)
		_check(tiles.size() >= 2, "%s store: items drawn as shared tiles (%d)" % [k, tiles.size()])
		if tiles.is_empty():
			continue
		var same := true
		for t in tiles:
			if (t as Control).custom_minimum_size != BQStoreKit.TILE or t.get_node_or_null("Title") == null or t.get_node_or_null("Status") == null:
				same = false
		_check(same, "%s store: every tile is 150x150 with a name and status line" % k)
		var pick: Button = tiles[1]
		var pid := String(pick.get_meta("item_id"))
		pick.pressed.emit()
		for i in 2: await process_frame
		var now := _tiles(st)
		var sel := 0
		var right := false
		for t in now:
			if (t as Button).button_pressed:
				sel += 1
				right = String(t.get_meta("item_id")) == pid
		_check(sel == 1 and right, "%s store: tapping a tile selects just that one" % k)
		st.queue_free()
		await process_frame
	print("store_layout_test: %d failures" % failures)
	quit(1 if failures > 0 else 0)
