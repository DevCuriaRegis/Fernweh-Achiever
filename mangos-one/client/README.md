# Complete client delta

For an existing compatible server or to change the target, run this from the release root on Linux or Windows with Python 3.10 or newer. On Windows replace `python3` with `py -3` if needed.

```bash
python3 client/build.py --operator my-server-01 --realm "My Realm" --output Achiever.zip
```

The builder retrieves the celguar/Achiever snapshot at `e59ed06c2542786279ef65fa5dea9f05f0a5fe82`. To use an already downloaded GitHub ZIP or original unmodified checkout instead, append `--input PATH`. Git checkouts must preserve original line endings. Use `--target-only --output Target.lua` in place of the ZIP output to generate a new deployment file alone. Use a new destination. The builder refuses to overwrite files.

Choose an operator ID unique to the deployment and stable through normal restarts. Use the exact displayed realm name including spaces and case. Both are nonsecret. The target uses token mode, CHAT_MSG_ADDON and trace false. It accepts only an intact ACHI# payload in argument 1, empty string arguments 2 and 4 and WHISPER in argument 3. The deployment ID, endpoint, realm, locale and faction isolate definition caches. The character identity binds progress. Use a new deployment ID for incompatible timelines or re-used character IDs.

## Reconstruction

* upstream.sha256 pins all 6,388 input files. Only those paths enter the build. This includes the original 6,364 BLP files and three audio files. No previous downstream client is an input.
* changes.json modifies 15 upstream files. Each edit has a zero-based start line, number of lines to replace and original downstream additions. Apply in reverse order to LF-normalized lines and restore the indicated final newline style. This representation omits removed upstream text and context.
* new/ contains the complete Origin, Protocol and Sync Lua sources. result.sha256 pins those files and all 15 modified results. Target.lua.in produces the fourth new file. The ZIP builder verifies every entry after compression. Output contains one Achiever/ tree with 6,392 files.
* The original TOC attribution and IF6-R2 version string are retained for exact compatibility. The package VERSION identifies the ONE release. No extra MPQ, custom launcher, legacy addon or external Lua runtime is needed by the game.

## Installation and troubleshooting

Exit WoW fully. Back up the complete old addon, Target.lua, realmlist.wtf and account and per-character Achiever.lua and .bak files outside the client. Move the previous addon out of AddOns before extracting the generated ZIP. Check for exactly one Interface/AddOns/Achiever/Achiever.toc. Leave the native Time Manager intact.

The journal button is between Talents and Quest Log. Use `/ac` to open the journal, `/acbuttonmain` to toggle the micro-menu button, `/acsync` for status and `/acsync full` for an out-of-combat refresh after the cooldown. A warm login should reload character state without repeating earlier awards. If status stays off, check build 8606 and exact realm spelling. If incomplete, check server logs, locale revision and input integrity before forcing a full sync.

Diagnostics remain available for maintainers. Run `/acorigin clear`, `/acorigin on`, then inspect `/acorigin show` during a full sync. Verify server rows use the empty sender addon whisper. Ordinary and addon whispers from yourself or another character must be blocked. End with `/acorigin off` and `/acorigin clear`. Never accept a named, absent or ambiguous sender, combine split strings, or enable an additional event as a shortcut. On a different transport stop automatic sync by setting the private target mode to "off" while investigating. A request token correlates responses and is not proof of identity.
