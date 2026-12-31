extends "res://scripts/menu.gd"
var f := 0
func _ready() -> void:
	Save.gold = 9000
	Save.hdata().free = 5
	Save.items.append({"type": "armadura", "r": 2, "lvl": 12})
	Save.items.append({"type": "martillo", "r": 3, "lvl": 31})
	Save.last_run = {"points": 2, "lv_to": 3}
	super._ready()
func _process(delta: float) -> void:
	super._process(delta)
	f += 1
	if f == 3: _goto("gear"); sel_item = 2; _fill_gear()
	if f == 5: _goto("hero"); _fill_hero()
	if f == 7: Save.spend_point("hp"); _fill_hero()
	if f == 9: _goto("shop")
	if f == 11: _buy_chest("wood")
	if f == 12: _close_overlay()
	if f == 13: _close_overlay(); _buy_chest("silver")
	if f == 15: _close_overlay(); _buy_chest("gold")
	if f == 17: _close_overlay(); _goto("home"); Save.complete_trial("mage"); Save.complete_trial("mage"); _buy_pack("wood"); _close_overlay(); _goto("home")
	if f == 18: _press_play()
	if f == 19: _popup_settings()
	if f == 20: Save.tips["intro"] = true; _open_map()
	if f == 26:
		overlay._tap(0)
		overlay._tap(3)
		overlay._fill_panel()
	if f == 60: _close_overlay(); _open_goals("daily")
	if f == 62:
		for tb in ["daily", "ach", "login"]:
			overlay.tab = tb
			overlay.fill()
		overlay.show_reward(Save.goal.claim_login())
	if f == 64: overlay.close_pop(); _close_page(); Save.eggs = 3; _open_pets()
	if f == 66: overlay._hatch()
	if f == 68: overlay.close_pop(); overlay.sel = Save.pet; overlay.fill(); Save.pet_up(Save.pet)
	if f == 70: _close_page(); _popup_sets()
	if f == 72: _close_overlay(); _goto("gear")
	if f == 75: print("MENU OK items=", Save.items.size(), " gold=", Save.gold, " pity=", Save.pity); get_tree().quit()
