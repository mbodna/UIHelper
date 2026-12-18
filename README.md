# UIHelper

World of Warcraft (WoW Forever / Classic-style client) UI quality-of-life addon. Works with the stock UI and EllesmereUI.

## Features
- Flash inactive chat tabs when a message arrives (10 styles, colour, speed, per-tab selection)
- Whisper ping sound (selectable sound list and volume)
- Per-specialization equipment loadouts, equipped when you Activate a spec
- Auction House tab manager (wraps extra tabs onto a second row)
- Combat target list: live, movable window of enemies currently engaged with you or your group, each with a health bar and your threat %; entries drop off as soon as they die or leave combat; click a row to target that enemy. Click-to-target uses secure buttons, so it is bound only out of combat: enemies that join mid-fight appear in the list but are not clickable until combat ends, and rows already bound keep working. Unclickable rows are blocked so a click can never target the wrong mob. If the list is first opened in combat it opens when combat ends
- Minimap button

## Install
Copy this folder to `World of Warcraft\_forever_\Interface\AddOns\UIHelper` and `/reload`.

## Commands
`/uih` or `/ctf` opens settings. Also: `test`, `minimap`, `ping [on|off|test]`, `targets [show|hide|clear|print]`.
