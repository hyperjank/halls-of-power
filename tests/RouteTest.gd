extends Node

func _ready() -> void:
	print("ROUTE_TEST start")
	if Game.has_method("new_game"):
		Game.new_game()
	var base_owned: Array = ["rm101", "east_hall", "little_yard", "cafeteria", "art_room", "gym", "library", "computer_lab", "science_lab", "big_yard", "admin", "auditorium"]
	Game.state["owned"] = base_owned.duplicate()
	var av: Array = []
	for tid in GameData.territory_order:
		if str(GameData.territory(str(tid)).get("route_id", "")) != "" and Game.is_available(str(tid)):
			av.append(str(tid))
	print("ROUTE_OPEN ", av)
	Game.state["owned"].append("bus_loop")
	var av2: Array = []
	for tid in GameData.territory_order:
		if str(GameData.territory(str(tid)).get("route_id", "")) != "" and Game.is_available(str(tid)):
			av2.append(str(tid))
	print("ROUTE_AFTER_BUS ", av2)
	for rid in ["WATCH", "MAIN", "HOME"]:
		var fin: Dictionary = {}
		for tid in GameData.territory_order:
			var t: Dictionary = GameData.territory(str(tid))
			if str(t.get("route_id", "")) == rid and bool(t.get("route_final", false)):
				fin = t
		print("ROUTE_LANE ", rid, " name=", Game.route_name(rid), " final=", fin.get("id"), " boss=", fin.get("leader"), " layout=", fin.get("layout"), " progress=", Game.route_progress(rid))
	Game.state["owned"].append_array(["corner_store", "rec_center", "public_library"])
	Game.mark_route_clear("WATCH")
	print("ROUTE_CLEARED watch=", Game.route_complete("WATCH"), " main=", Game.route_complete("MAIN"), " home=", Game.route_complete("HOME"), " visited=", Game.route_visited("WATCH"), " log=", Game.recent_events(2))
	get_tree().quit()
