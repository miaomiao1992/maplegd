## The slash commands as /help lists them, and the ones the client runs itself. The server's commands run on the
## server ([ServerCommands]).
class_name ChatCommands
extends RefCounted

## Every command for /help: [name, usage, what it does, GM only].
const COMMANDS: Array[Array] = [
	["help", "/help", "Lists the commands.", false],
	["find", "/find <name>", "Finds an online player's map and channel.", false],
	["trade", "/trade <name>, /tr <name>", "Requests a trade with the specified character.", false],
	["uptime", "/uptime", "Shows how long the server has been up.", true],
	["online", "/online", "Lists the online players of the world.", true],
	["mesos", "/mesos <name> <amount>", "Gives mesos (negative takes them).", true],
	["mp", "/mp <name> <amount>", "Gives Maple Points.", true],
	["citizenship", "/citizenship <name> <amount>", "Gives citizenship contribution points.", true],
	["toggleexp", "/toggleexp", "Turns all your EXP gain off or on.", true],
	["buffme", "/buffme", "Gives you the party buffs and the GM's Blessings.", true],
	["goto", "/goto [place]", "Teleports to a place (no place: a list to pick from).", true],
	["killall", "/killall", "Kills every mob on the map (the kills are yours).", true],
	["loot", "/loot", "Picks up every drop on the map.", true],
	["cleardrops", "/cleardrops", "Makes every drop on the map expire.", true],
	["heal", "/heal", "Fully recovers your HP and MP.", true],
	["notice", "/notice <text>", "Shows a scrolling notice to everyone (no text clears it).", true],
	["getacc", "/getacc <name>", "Shows a player's account name.", true],
	["saveall", "/saveall", "Saves every online character and account.", true],
	["shutdown", "/shutdown", "Saves everything, closes every client and stops the server.", true],
	["forceshutdown", "/forceshutdown", "Stops the server at once, saving nothing.", true],
	["setgm", "/setgm <account>", "Makes an account a GM.", true],
	["addchannels", "/addchannels <count>", "Adds channels to this world.", true],
]
## The commands the client runs itself (Field._run_command, WhisperClient): listed for /help only.
const CLIENT_COMMANDS: Array[String] = ["help", "find", "trade", "tr"]
