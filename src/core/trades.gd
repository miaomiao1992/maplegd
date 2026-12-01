## Trades' shared rules (social.md "Trade"): the most mesos one side may offer. The trades themselves live on
## the server ([ServerTrades]).
class_name Trades
extends RefCounted

## The most mesos one side may offer (social.md "Trade" 5).
const MESO_OFFER_CAP: int = 499_999_999_999
