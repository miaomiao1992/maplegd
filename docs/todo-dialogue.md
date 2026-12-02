# Missing dialogue

Classic World runs its NPC, quest and portal scripts **on its server**, so their text is not in the client
files that the converter reads. Everything else in the clone can be recovered from the client; this cannot.
Where a line is not known, the clone shows a stand-in from an older open-source server behind a red
**[TODO_DIALOG]** tag, so it is obvious in play that the words are not CW's.

**Current count: 174 stand-in lines across 54 script files** (scanned 2026-12-01). Of the 166 tracked
scripts, 21 are done, 5 partly done and 140 still show stand-ins.

`todo-dialogue.xlsx` beside this file is the live tracker, one row per NPC, quest script, portal and item,
and it is the source of truth. Refresh it with `python -I tools/refresh_todo_dialogue.py` after landing
dialogue. The prose below is the 2026-10-28 analysis: the structure still holds, but it names scripts that
have since been completed - trust the spreadsheet for what is left.

## Contributing the real lines

**This is the easiest way to help, and it does not need any Godot or GDScript knowledge.** If you have
Classic World's actual dialogue - from playing it, from a recording, or from a transcript - a pull request
replacing a stand-in is very welcome.

1. Find the script in `todo-dialogue.xlsx` (or search the code for `TODO_DIALOG`). Every stand-in goes
   through `NpcScript.todo(line)` in `src/server/npc_script.gd`.
2. Replace the stand-in text with CW's, and drop the `todo()` wrapper so the tag stops showing.
3. Say in the pull request where the lines came from - a recording, a screenshot, your own play. Accuracy is
   the whole point of the project, so a line nobody can vouch for is worse than an honest stand-in.
4. Keep the exact wording, punctuation and line breaks, including the `#b` / `#k` color codes and the
   carriage-return line breaks where CW has them.

Transcribing a long conversation is easier from a recording: `tools/extract_dialog_frames.py` pulls one
image per dialog page out of a screen capture.

## How TODO dialogue shows up

| Marker | What the player sees | Where it comes from |
|---|---|---|
| `TODO_DIALOG` | A red **[TODO_DIALOG]** tag before a stand-in line | `NpcScript.todo(line)` (`server/npc_script.gd`), used by NPC, quest, portal and item scripts |
| `TODO_QUEST_SCRIPT` | "[TODO_QUEST_SCRIPT] q…" and nothing happens | `server/todo_quest_script.gd`, for a quest script named in the data with no file |
| `TODO_PORTAL` | "[TODO_PORTAL] pt_…" as the portal's refusal | `server/server_portals.gd`, for a script portal with no file |

CW runs these scripts on its server, so their text isn't in the client files. The stand-ins come from:

- **OpenMG v12**: Nexon's own early scripts, translated from Portuguese. This is the closest match.
- **v40b**: Development v40 Beta Edition, an OdinMS-based server.
- **KiniroMS / argonms**: used for the Kerning City party quest.
- **String**: the NPC's own `d0` / `d1` line from String.wz.
- **Placeholder**: invented text, used where no older server has the script.

## Totals (2026-10-28 analysis; see the spreadsheet for today's)

- **246** `todo()` stand-in lines in 72 script files, now 174 in 54. These are code call sites; menu texts count once.
- **90 NPCs**, **30 quest scripts**, **6 portal scripts** and **23 items** show TODO-tagged text. The Selective
  5-slot Coupon now only does so for a full tab.
- **12 quest scripts** and **3 portal scripts** have no file, so they show the TODO_QUEST_SCRIPT / TODO_PORTAL
  fallback. Every one of the 12 quests is a skipped event and can't start, so in practice only the 3 portals can
  show this text.
- **1 client note** (Cash Shop). It isn't shown to players.

## Shared scripts (one fix covers many NPCs)

Transcribing CW's lines here fixes every NPC that extends the script.

| Script | Stand-in lines | Used by | Source |
|---|---|---|---|
| `HousingNpcScript` | 7 | Tommy 230 / Jack 426 (estate agents), Bianca 231 / Scarlett 427 (registrars), Doorbells 236 / 432, Mailboxes 237 / 433 | Placeholder |
| `CitizenClerkScript` | 6 | Arthur 229 (Henesys), Roxy 425 (Kerning City): menu, refusals, the welcome line | Placeholder |
| `RegularCab` | 6 | Regular Cabs 200, 301, 400, 500, 600, plus Phil 101 (3 of his own) | OpenMG v12; Sleepywood 600's destinations and fares are guesses |
| `SecondJobAdvance` | 6 | Quests 20003e, 20103e, 20203e, 20303e (2nd-job advancement) | v40b |
| `SecondJobTest` | 5 | Quests 20x02s / f / e for all four classes (12 scripts) | v40b |
| `BeautySalonScript` | 4 | Denma 213, Dr. Feeble 214, Natalie 215, Brittany 216, Ms. Tan 217, Don Giovanni 413, Andre 414 | v40b |
| `SubwayChest` | 4 | Treasure Chests 420, 421, 422 (Line 3 Construction Site) | OpenMG v12 |
| `DeepForestFlower` | 4 | Flower piles 611, 612, 613 (Deep Forest of Patience) | OpenMG v12 |
| `FirstJobInstructor` | 2 | Athena Pierce 221, Grendel 313, Dark Lord 411, Dances with Balrog 511 (6-7 lines each of their own) | v40b |
| `SecondJobTestGuide` | 1 | Job Instructors 800003-800006 inside the 2nd-job test maps | Placeholder |
| `NpcStringTalk` | 1 | 21 NPCs that only talk (see below) | String |
| `JournalPortal` | 1 | pt_600005, 600006, 600007, 600009, 600010 (Marks We Leave Behind) | Placeholder |

### NPCs that only show their String line (`NpcStringTalk`)

These NPCs say their String.wz `d0` line, or `d1` once their quest is done, behind a TODO tag:

- **Maple Island:** Peter 6, Robin 8, Bari 14, Pio 18
- **Lith Harbor:** Jane 103
- **Henesys:** Vicious 208, Anne 224, Bowman Job Instructor 227
- **Ellinia:** Estelle 300, Francois 303, Arwen the Fairy 304, Magician Job Instructor 319, Ronnie 320
- **Kerning City:** JM From tha Streetz 401, Thief Job Instructor 424, Mr. Pickall 900015
- **Perion:** Mr. Thunder 503, Silas Irons 504, Warrior Job Instructor 514
- **Sleepywood:** Chrishrama 602, Eurek the Alchemist 605

## NPCs with their own stand-in lines

| Area | NPC | Lines | Source / note |
|---|---|---|---|
| Maple Island | Shanks 15 (ship to Victoria) | 6 | OpenMG v12 |
| Maple Island | Rain 19 | 1 | OpenMG v12 |
| Lith Harbor | Phil 101 (cab) | 3 + 6 shared | OpenMG v12 |
| Lith Harbor / Ellinia | VIP Cab 104 / 302 | 4 | OpenMG v12 (302 reuses 104's script) |
| Lith Harbor | Mr. Goldstein 111 (buddy list) | 6 | OpenMG v12 |
| Lith Harbor | Pason 112 (Florina Beach) | 4 | OpenMG v12 |
| Lith Harbor | Paul 900010 (event assistant) | 1 | OpenMG v12 |
| Florina Beach | Pison 801 | 3 | OpenMG v12 |
| Henesys | Cloy 219 (pet master) | 3 | OpenMG v12 |
| Henesys | Athena Pierce 221 | 6 + 2 shared | v40b |
| Henesys | Trainer Bartos 222 / Trainer Frod 223 (Pet-Walking Road) | 5 / 5 | OpenMG v12 |
| Henesys | Casey 228 (minigames) | 1 | OpenMG v12 |
| Ellinia | Shane 306, Louis 314 (Forest of Patience) | 6 / 2 | OpenMG v12 |
| Ellinia | Grendel the Really Old 313 | 7 + 2 shared | v40b plus a stand-in for the Beginner's Wand |
| Ellinia | A pile of flowers 315 / A pile of herbs 316 | 5 / 5 | OpenMG v12 |
| Ellinia | Mar the Fairy 317 | 2 | OpenMG v12 |
| Ellinia Station | Joel 322 / Cherry 323 | 1 / 1 | Placeholder: Orbis isn't in CW, so nothing is sold or boarded |
| Ellinia Station | Purin 324 | 2 | OpenMG v12 |
| Kerning City | Dark Lord 411 | 6 + 2 shared | v40b |
| Kerning City | Jake 417 / The Ticket Gate 418 / Exit 419 (subway) | 6 / 3 / 1 | OpenMG v12 |
| Kerning City | Chun Ji 900014 | 1 | OpenMG v12 |
| Kerning City PQ | Lakelis 800000 / Cloto 800001 / Nella 800002 | 4 / **19** / 3 | KiniroMS via argonms; Cloto has the most stand-in lines of any script |
| Perion | Dances with Balrog 511 | 6 + 2 shared | v40b |
| Perion | Mike 513 | 1 | OpenMG v12 |
| Sleepywood | Hotel Receptionist 606 | 5 | OpenMG v12 |
| Sleepywood | Mysterious Statue 609 / Crumbling Statue 610 | 4 / 2 | OpenMG v12 |
| Free Market | Fredrick 800008 | 1 | Placeholder (the clone mails shop leftovers from him) |

## Quest scripts

| Quest | Script | Lines | Source / note |
|---|---|---|---|
| Roger's Apple (1002) | q1002s / q1002e | 8 / 4 | OpenMG v12 |
| A rainbow snail shell that makes wishes come true!? (10130) | q10130e / q10130f | 2 / 1 | Placeholder (new in CW; your call, 2026-10) |
| Test of Qualification (20x02, four classes) | q20x02s / f / e | 5 shared | v40b (`SecondJobTest`) |
| Proof of Qualification (20x03, four classes) | q20x03e | 6 shared | v40b (`SecondJobAdvance`) |
| A New Adventure Awaits (500008) | q500008s / e | 2 / 1 | Placeholder; **held back** |
| The Marks We Leave Behind (600004) | q600004s | 3 | Placeholder; beta accounts only |
| The Fourth Mark (600008) | q600008e | 2 | Placeholder; beta accounts only |

The held-back quests can't be started right now, so players don't see their stand-ins yet.

## Portal scripts

| Portal | Lines | Note |
|---|---|---|
| pt_10002071_down (bizarre cave, Tree Tunnel north of Ellinia) | 3 | Placeholder; only used by Beyond the Unknown (held back) |
| pt_600005, 600006, 600007, 600009, 600010 (journal portals) | 1 each | Placeholder "page found" line; beta accounts only |

## Items

Script items run `ScriptItemScript` with `ScriptItemTable`'s rules. Of its 80 items, 21 show TODO-tagged text.
The 54 gift boxes, 4 random boxes and the Storage Room 5-slot Coupon show no dialogue, only untagged notices.

| Item | Kind | Stand-in text |
|---|---|---|
| Selective 5-slot Coupon (5680001) | Tab expansion | Only "That tab can't be expanded any further." (a full tab). The menu, confirmation and result are CW's own since da79727. |
| Leaf Points (1,000 / 5,000 / 10,000 / 50,000 / 100,000) Exchange Coupons (2430004-2430008) | Maple Points | "You've received %s Maple Points." |
| MapleStory Fest 2026 Special Hat Exchange Box, Bronze / Silver (2430014, 2430015) | Choose | "Please choose an item." / "Please choose another item. (%d left)" |
| Frieren Clothes, Fern's Clothes, Stark's Clothes / Shoes / Gloves Selector Coupons (2430029, 2430033, 2430035-2430037) | Choose | Same as above |
| Avatar Gift Box (2430062) | Choose | Same as above |
| Adventurer's Journal and Pages 2-6 (2430047-2430052) | Journal | Each page's quest hint, or the faded-ink line once the trail is done (CW's page text is server-side) |
| Thief's Note (2430059) | Read | "The writing on the note is too smudged to read." |
| Aurora Stamps (double-click; `AuroraStampShopScript`) | Shop | The shop greeting / menu and "Here you go! Thank you for your stamps." |
| Water of Life (5180000; `WaterOfLifeScript`) | Pet revive | "Which pet would you like to pour the Water of Life on?", the no-pet refusal and the success line. It still asks with a plain menu; CW uses the pet-pick dialog, which the clone now has (PetPickDialog, 1b1a57b). |

Not tagged but worth a check: the Storage Room 5-slot Coupon's "Your Storage Room slots have already been expanded."
and "You've increased your Storage Room slots." are untagged, and so is the gift boxes' "Please check if your
inventory is full." It isn't noted whether these are CW's own lines.

## Other scripts

| Script | Lines | Covers |
|---|---|---|
| `HousingExpansionScript` | 3 | Registrar slot expansions. The priced texts are live; the free steps' wording, "can't afford" and "fully expanded" are stand-ins. |

## Missing scripts (fallback text)

**Portals that show "[TODO_PORTAL]"** (these can show the fallback in normal play):

| Map | Portal | Script |
|---|---|---|
| Ellinia (10002000) | in03, type 8 | pt_10002000_in03 |
| Excavation Site \<Camp\> (10004133) | pt00, type 7 | s4hitman (looks like a 4th-job leftover) |
| Sleepy Dungeon V (10005054) | down00, type 8 | pt_10005054_down |

**Quest scripts that would show "[TODO_QUEST_SCRIPT]"**: q500005s/e, q500006s, q500009s/e, q500010s/e, q500011s/e,
q600000s, q600002s/e. All of them are skipped `[Event]` quests that can't start, so players never reach them.

## Client side

- `field/cash_shop_client.gd:46`: CW's refusal text for entering the Cash Shop with unspent AP isn't pinned yet.
  It's a code note, not a tagged line.

## Suggested order

1. **The 3 TODO_PORTAL portals.** They're the only fallbacks players can hit now. Decide what each should do, even
   if it's "nothing".
2. **The shared scripts** (housing, clerks, cabs, beauty salons, job instructors, 2nd-job test). One transcription
   fixes 2-12 NPCs each.
3. **Cloto 800001** (19 lines) and the rest of the KPQ trio, since the party quest is played often.
4. **The 21 String-only NPCs.** Their lines are probably close already, since they are CW's own String text. The
   real scripts may say more.
5. **Held-back and beta content** (Arwen chain, journal) last, when that content opens.
