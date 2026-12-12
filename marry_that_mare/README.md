# Marry that Mare!

- **Version:** 1.1.1
- **Author:** modChad
- **Made for:** Home: Equestria 0.3.3.2-maredev
- **Works on:** desktop (VR attempted, not tested)
- **Needs:** the Kissing mod (bundled with the game) for the kiss at the wedding

Court her, propose properly, and marry her at the Ponyville Town Hall in front of your friends and her family. Every adult mare can be asked; one wife at a time.

## How it goes

1. **A letter from Rarity.** Once a mare is your Kindred Soul friend and you're Head Over Hooves in love, Rarity writes to say she makes engagement necklaces.
2. **The necklace.** Ask Rarity about a necklace. She offers two ways:
   - **Buy it outright (500 bits):** she lists her gems (sapphire, ruby, emerald, amethyst, topaz, diamond), you pick one, and she makes it from her own stock.
   - **Find your own (200 bits):** she lends you her gem shovel and gem map for free. Hold the shovel to see glints at the dig zones on the map (Rambling Rock Ridge is the richest) and click one to dig. A day or two after your first gem, a friend who's heard the rumour brings you a plain silver chain. Hand Rarity the gem (and the chain, shovel and map go back with it).
   - **Free for a Best Friend** (or closer): Rarity is the element of generosity.
   - Pay with the game's Pay option (inspect her). Collect it at the Boutique the next day, or ask her to bring it.
3. **The proposal.** Hold the heart necklace, face her (within about 4 m, chat box closed) and hold **Ctrl** for 2 seconds to kneel. Her answer is her own. If it's not now, you can ask again in a week. One partner only: if you're still with another mare, both of them want you to choose.
4. **Booking.** Bring your fiancée and ask Mayor Mare, Princess Celestia or Princess Luna to marry you (the princesses can't officiate their own wedding). The officiant picks the day and time; you can also suggest one ("Sunday at 2pm?"). A reminder letter comes the day before. Miss it and she's upset; you'll have to book again.
5. **The cake (optional).** Once the wedding is booked, Pinkie Pie will bring up baking your wedding cake. Ask her any time up to the day before: free for a Best Friend, otherwise 100 bits (Pay option). If nopony orders one, Pinkie still brings a cake when she's the bride or a guest.
6. **The wedding.** Be at the Town Hall on the day. Your eight closest friends and, for the Mane 6, the bride's family come; each guest says a few words before it starts. The officiant speaks, you say your vows (type or speak them), she says hers, then kiss her (K). A photo if you both want one, and a framed marriage certificate to hang at home. Walking out before the end is leaving her at the altar.
7. **Cutting the cake.** With a cake, the bride heads over to it after the certificate: stand by it and press **E** to cut it together. Your slice goes in your briefcase (you can eat it).
8. **The reception.** Three in-game hours: guests mingle, chat and help themselves to the cider kegs (they get tipsier as they go). Hand someone a full mug and she'll drink it. Pinkie hands out the cake if she's there; otherwise guests help themselves. The cake shrinks slice by slice.

Already engaged or married through the game's own system? The mod picks it up: an engaged mare asks about a necklace, and a wife suggests having a proper ceremony.

## Install

Put `marry-that-mare-v1.1.1.pck` in your mods folder (and remove any older copy).

## Known issues

- **Pathfinding in the Town Hall:** ponies can be slow to walk in, move about during the reception, and leave. Anypony stuck is moved to her place after a few seconds, and at the end guests leave two at a time to keep the door clear.
- **Frame rate** can drop in the Town Hall with all the guests inside.
- The photo choice uses on-screen buttons (mouse), so it isn't usable in VR yet.
- Saving and loading in the middle of the wedding restarts it with everyone already in place.
- Married life and divorce aren't in yet.

## Changes

- **1.1.1:** Bug fixes and stability improvements.
- **1.1.0:** Pinkie's wedding cake (order, cutting, slices at the reception). Hooks for other mods (below). Fix: talking about a wedding near an officiant after your own wedding no longer tries to book another one.
- **1.0.0:** first release.

## For modders

Other mods can add officiants, rings, their own proposals and ceremonies. Please extend Marry that Mare only through these hooks: if another mod changes this mod's own script files, the changed parts switch themselves off. Find the hooks at run time (after mods have loaded):

```gdscript
var mtm := get_tree().get_first_node_in_group("marry_that_mare_api")
if mtm == null: return   # Marry that Mare isn't installed
```

| Call | What it does |
| --- | --- |
| `add_officiant(id, name, can_marry)` | Adds an officiant. `can_marry(bride_id) -> bool` alone decides whom they may marry. Booking works as with Mayor Mare. |
| `add_ring(item_id, description, wear)` | Your item works like the heart necklace when kneeling with it. `description` goes into the mare's prompt ("a ring made from her shed shell"); `wear(mare)` puts it on her (called once each time she loads). |
| `set_proposal(bride_id, handler)` | Kneeling to her calls `handler(mare, item_id)` instead of the normal proposal. |
| `engage(bride_id, item_id = "")` | Your mod makes the engagement (she can propose to him). Pass your ring so she doesn't ask for a necklace. |
| `set_ceremony(bride_id, start)` | On the booked day, when the Town Hall wedding would start, `start(wedding)` is called instead (no cake or reception). Call `complete_marriage` when yours is done. |
| `complete_marriage(bride_id)` | Marks them married (the game's married stage too). Never undone by this mod; works with or without a booking. |
| `fiancee()`, `wife()`, `is_married()`, `wedding()` | Read the current state (`wedding()` is a copy). |
| Signals `engaged(bride_id)`, `booked(wedding)`, `married(bride_id)` | Fired by this mod's own steps and by the calls above. |

Example: a changeling officiant for changeling brides.

```gdscript
const CHANGELINGS := ["my_changeling_mare"]   # your changeling mares' ids
mtm.add_officiant("chrysalis", "Queen Chrysalis", func(bride: String) -> bool: return bride in CHANGELINGS)
```
