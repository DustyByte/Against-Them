extends EchoOffer

## Create an account for MetaProgression.ACCOUNT_ECHOES_REWARD Echoes, once.
## Without an account the button opens account setup; with one, it claims the
## reward (players who already had an account can claim it too).

const CLAIM_COLOR := Color(1.0, 0.9, 0.6, 1)   # gold, like an achievement's CLAIM
const LABEL_COLOR := Color(0.96, 0.97, 1, 1)

@onready var _reward: Label = $Offer/Info/Reward
@onready var _status: Label = $Status
@onready var _button: Panel = $AccountButton
@onready var _label: Label = $AccountButton/Label


func _ready() -> void:
	_reward.text = tr("+%d ECHOES") % MetaProgression.ACCOUNT_ECHOES_REWARD
	card.connect_tap(_button, _on_pressed)
	PlayerProfile.changed.connect(_refresh)   # an account was just made, or switched
	MetaProgression.echoes_changed.connect(_refresh.unbind(1))   # e.g. a cloud save came in
	_refresh()


func _on_pressed() -> void:
	if not PlayerProfile.claimed:
		card.home().open_account_setup()   # opens above this card
		return
	var reward: int = MetaProgression.claim_account_reward()
	if reward > 0:
		card.home().collect_echoes(_reward.get_global_rect().get_center(), reward)
		card.pulse_owned()
		_refresh()


func _refresh() -> void:
	var taken: bool = MetaProgression.account_reward_claimed
	var has_account: bool = PlayerProfile.claimed
	if taken:
		_status.text = "REWARD CLAIMED"
		_label.text = "ACCOUNT READY"
	elif has_account:
		_status.text = "ACCOUNT READY"
		_label.text = "CLAIM"
	else:
		_status.text = "ONE-TIME REWARD"
		_label.text = "CREATE ACCOUNT"
	_label.add_theme_color_override(&"font_color", CLAIM_COLOR if has_account and not taken else LABEL_COLOR)
	_button.modulate.a = 0.4 if taken else 1.0
	_reward.modulate.a = 0.45 if taken else 1.0
