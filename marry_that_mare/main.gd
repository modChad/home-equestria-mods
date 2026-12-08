extends Node
## Marry that Mare! (steps 1-6: gems, the chain, Rarity's necklace, the proposal, booking, the wedding, and Pinkie's cake). Entry point.
const C := preload("res://mods/marry_that_mare/common.gd")
const DIG := preload("res://mods/marry_that_mare/dig.gd")
const TALK := preload("res://mods/marry_that_mare/talk.gd")
const CHAIN := preload("res://mods/marry_that_mare/chain.gd")
const ORDER := preload("res://mods/marry_that_mare/order.gd")
const PROPOSAL := preload("res://mods/marry_that_mare/proposal.gd")
const BOOKING := preload("res://mods/marry_that_mare/booking.gd")
const CEREMONY := preload("res://mods/marry_that_mare/ceremony.gd")
const CAKE := preload("res://mods/marry_that_mare/cake.gd")
const API := preload("res://mods/marry_that_mare/api.gd")
const SETTINGS_UI := preload("res://mods/marry_that_mare/settings_ui.gd")
const DEBUG := false   ## test tools on the Settings page (true for test builds only)
var dig: Node
var talk: Node
var chain: Node
var order: Node
var proposal: Node
var booking: Node
var ceremony: Node
var cake: Node
var api: Node   ## hooks for other mods: group "marry_that_mare_api" (api.gd)
var _ui: RefCounted

func _ready() -> void:
	dig = DIG.new(); dig.name = "Dig"; add_child(dig)
	chain = CHAIN.new(); chain.name = "Chain"; chain.dig = dig; add_child(chain)
	order = ORDER.new(); order.name = "Order"; order.dig = dig; add_child(order)
	proposal = PROPOSAL.new(); proposal.name = "Proposal"; proposal.dig = dig; add_child(proposal)
	booking = BOOKING.new(); booking.name = "Booking"; booking.dig = dig; add_child(booking)
	ceremony = CEREMONY.new(); ceremony.name = "Ceremony"; ceremony.dig = dig; ceremony.booking = booking; add_child(ceremony)
	booking.ceremony = ceremony
	cake = CAKE.new(); cake.name = "Cake"; cake.dig = dig; cake.booking = booking; cake.ceremony = ceremony; add_child(cake)
	ceremony.cake = cake
	api = API.new(); api.name = "API"; api.proposal = proposal; api.booking = booking; api.ceremony = ceremony; add_child(api)
	talk = TALK.new(); talk.name = "Talk"; talk.dig = dig; talk.chain = chain; talk.order = order; add_child(talk)
	order.talk = talk; talk.proposal = proposal
	C.test_tools = DEBUG
	if DEBUG:
		_ui = SETTINGS_UI.new(self)
		Mods.on_node("res://world/ui/settings_page.gd", _ui.attach)
	print("[marry_that_mare] loaded")

func _exit_tree() -> void:
	if _ui != null: _ui.detach_all()
