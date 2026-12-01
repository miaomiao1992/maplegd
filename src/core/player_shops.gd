## Personal shops' shared rules and wire values (social.md "Personal shops"): the shop states, the listings each
## permit allows, and the most per bundle and the highest total price. The shops themselves live on the server
## ([ServerPlayerShops]).
class_name PlayerShops
extends RefCounted

const SETUP: int = 1
const OPEN: int = 2
## Listings per permit (social.md 1): Regular 12, the seasonal ones 18, Special 24.
const PERMIT_LISTINGS: Dictionary[int, int] = {
	5140000: 12,
	5140001: 18,
	5140002: 18,
	5140003: 18,
	5140004: 18,
	5140005: 24,
}
const MAX_PER_BUNDLE: int = 9999
const MAX_TOTAL_PRICE: int = 499_999_999_999
