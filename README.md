# UIHelper

World of Warcraft (WoW Forever / Classic-style client) UI quality-of-life addon. Works with the stock UI and EllesmereUI.

## Features
- Flash inactive chat tabs when a message arrives (10 styles, colour, speed, per-tab selection)
- Whisper ping sound (selectable sound list and volume)
- Per-specialization equipment loadouts, equipped when you Activate a spec
- Auction House tab manager (wraps extra tabs onto a second row)
- Combat target list: live, movable window of enemies currently engaged with you or your group, each with a health bar and your threat %; entries drop off as soon as they die or leave combat; click a row to target that enemy. The addon keeps a live map of hostile nameplate unit tokens and, out of combat, binds the rows' secure buttons to them, so clicking works in combat. Limits: it needs enemy nameplates enabled (V) and in range; only the first 10 hostile plates are bound; enemies whose nameplate appears after combat starts, or that have no nameplate, are listed but not clickable until combat ends
- Enemy nameplate range: optional slider in settings (20-100 yards) that sets the nameplateMaxDistance CVar, reapplied on login and zoning; changes made in combat apply when combat ends, and the client may clamp the value
- Minimap button

## Install
Copy this folder to `World of Warcraft\_forever_\Interface\AddOns\UIHelper` and `/reload`.

## Commands
`/uih` or `/ctf` opens settings. Also: `test`, `minimap`, `ping [on|off|test]`, `targets [show|hide|clear|print]`.
