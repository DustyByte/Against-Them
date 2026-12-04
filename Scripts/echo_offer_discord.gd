extends EchoOffer

## Join the Discord server for MetaProgression.DISCORD_ECHOES_REWARD Echoes,
## once. Opening the invite is all it takes (joining can't be checked from
## the game). Afterwards the button still opens the invite.

@onready var _reward: Label = $Offer/Info/Reward
@onready var _status: Label = $Status
@onready var _button: Panel = $DiscordButton
@onready var _label: Label = $DiscordButton/Label


func _ready() -> void:
	_reward.text = tr("+%d ECHOES") % MetaProgression.DISCORD_ECHOES_REWARD
	card.connect_tap(_button, _join)
	_refresh()


## Opens the invite; the first time, pays the reward too (it flies in while
## the player is still on the card, or as they come back to the game).
func _join() -> void:
	var home: Node = card.home()
	OS.shell_open(home.DISCORD_LINK)
	var reward: int = MetaProgression.claim_discord_reward()
	if reward > 0:
		home.collect_echoes(_reward.get_global_rect().get_center(), reward)
		card.pulse_owned()
		_refresh()


func _refresh() -> void:
	var claimed: bool = MetaProgression.discord_reward_claimed
	_status.text = "REWARD CLAIMED" if claimed else "ONE-TIME REWARD"
	_label.text = "OPEN DISCORD" if claimed else "JOIN DISCORD"
	_reward.modulate.a = 0.45 if claimed else 1.0
