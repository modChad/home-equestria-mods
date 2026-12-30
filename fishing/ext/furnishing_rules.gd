extends "res://world/housing/furnishing_rules.gd"
## Fishing: the aquarium and the derby trophy are home furniture that stand on the floor. The game's SURFACES table is a
## constant, so has() answers for the tank first; valid_loan() asks the game's own check about one
## of its floor goods, so a placed tank is saved under exactly the game's rules.
## Applied by the game (mod.json "extends"); stacks with other mods that extend the same script.
const FISHING_GOODS := ["food:aquarium", "food:derby-trophy"]
const FISHING_STAND_IN := "goods:bookshelf"

static func has(id: String) -> bool:
	return id in FISHING_GOODS or super(id)

static func valid_loan(loan: Dictionary) -> bool:
	if not str(loan.get("id", "")) in FISHING_GOODS: return super(loan)
	var asked := loan.duplicate()
	asked.id = FISHING_STAND_IN
	return super(asked)
