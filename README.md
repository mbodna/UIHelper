# UIHelper

World of Warcraft (WoW Forever / Classic-style client) UI quality-of-life addon. Works with the stock UI and EllesmereUI.

## Features
- Flash inactive chat tabs when a message arrives (10 styles, colour, speed, per-tab selection)
- Whisper ping sound (selectable sound list and volume)
- Per-specialization equipment loadouts, equipped when you Activate a spec
- Auction House tab manager (wraps extra tabs onto a second row)
- Combat target list: live, movable window of enemies currently engaged with you or your group, each with a health bar and your threat %; entries drop off as soon as they die or leave combat. Click a row to target that enemy (works in combat; see limitations below)
- Minimap button

## Install
Copy this folder to `World of Warcraft\_forever_\Interface\AddOns\UIHelper` and `/reload`.

## Commands
`/uih` or `/ctf` opens settings. Also: `test`, `minimap`, `ping [on|off|test]`, `targets [show|hide|clear|print]`.

### Combat target list limitations

- Clicking uses secure buttons bound to unit tokens (target, focus, nameplates, boss, group members' targets), so targeting works in combat. Enemies seen only via the mouseover token are not listed because they cannot be targeted by token.
- Each visible nameplate's current target ("nameplateNtarget") is also scanned, so an enemy targeting another enemy is listed too.
- Nameplate-based rows need the enemy's nameplate to be visible; an enemy whose nameplate disappears (out of range or camera) drops off the list.
- If the list is first shown during combat, it appears when combat ends (secure frames cannot be created in combat).
