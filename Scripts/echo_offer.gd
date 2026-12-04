class_name EchoOffer
extends VBoxContainer

## One way to gather Echoes: a column in the Echoes card's scrolling row
## (echoes_ad_card.gd lists them in OFFERS). The card sets `card` before
## adding it and gives every column the same width.

var card: Node   # the Echoes card (echoes_ad_card.gd)


## True while the card must stay open (e.g. an ad is showing or paying out).
func is_busy() -> bool:
	return false
