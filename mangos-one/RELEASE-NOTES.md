# Release notes · v0.1.0-ONE-rc.1

30 December 2026 · Curia Regis · community release candidate

## What players receive

The locally generated addon retains the IF6-R2 journal, categories, points, progress, alerts, icons, artwork, audio, credits and the native micro-menu placement. It supports `/ac`, `/acsync`, full refresh, deferred updates during combat and criteria lists above 256. Login begins a token-based sync automatically. The Windows 8606 event was confirmed as CHAT_MSG_ADDON with a server-only empty-sender whisper shape. Sender, channel, payload position, deployment scope and transfer checks remain in force. No ordinary setup step depends on a diagnostic probe.

## What administrators receive

* The complete ONE integration is in one.patch. Native CMake builds the engine into the game library. It loads the TBC overlay DBC, definitions, scripts and character state. The native sources are mirrored in `server/engine` for direct inspection. The preserved IF5 source shows the CMaNGOS lineage. Do not install a second framework.
* ONE now drives character creation, checked loading, logout, saved progression, character dump records and hard deletion. A full character transaction clears achievement changes only after a checked commit. Live progress and notifications, login snapshots, invalidation and repeated-token protection use the native session and socket. Account-wide awards stay off.
* Hooks include quests, levels, exploration, combat, kills, loot, equipment, spells, skills, reputation, emotes, object use, travel, trade, mail, auctions, duels, group and battleground events. Ordinary synchronization and addon enablement are available under `.achievements`. Manual awards, removal and inspection commands require GM permissions.
* Cold definition delivery uses a shared default of eight messages and 2,048 bytes per update. The native transport checks a 16 KiB outstanding-byte limit before encoding background frames. Backpressure preserves the cursor. The server cancels obsolete sessions and expires stalled transfers. A valid warm cache skips static definitions but always receives a fresh character snapshot.
* The release replaces the earlier private-ZIP input with an automatic pinned upstream download, verified edit operations for 15 files, three new Lua modules and a generated Target.lua. Both server and client have complete installation paths from public dependencies.

## Compatibility boundaries

These are inherited constraints of the tested baseline.

* Two seasonal definitions refer to missing scripts, `achievement_pb_pilgrims_peril` and `achievement_pb_terokkar_turkey_time`. Conditions 6237, 6302 and 6313 refer to class 6, unavailable in 8606. Expect five related startup diagnostics. Treat affected seasonal criteria as unsupported. No race or class extensions were added.
* Reward definitions are read. The upstream disabled item, title and mail grants stay inactive. The achievement journal and earned points work independently of those grants.
* The native tree reports existing data and SD3 diagnostics. The builds emitted warnings for a log formatter in Log.cpp and a missing return in SD3 shadowmoon_valley.cpp. The final verification realm had no SQL execution errors.
* Use the pinned database and source tree. MapUpdateThreads defaults to 0 in this integration. More than one map worker disables Achiever. The network worker count is independent. Startup, transport and acceptance coverage are described in [VERIFICATION.md](VERIFICATION.md).
* This RC supports the tested Linux server and Windows 8606 client combination. No promise is made for other patches, custom cores, bots, untested localizations or every individual achievement. Keep a rollback copy.
