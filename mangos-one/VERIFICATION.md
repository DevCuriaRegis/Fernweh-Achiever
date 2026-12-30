# Verification report · v0.1.0-ONE-rc.1

30 December 2026 UTC. Linux x86-64, GCC 13, MariaDB 10.11, Python 3.12 and Lua 5.1.5. Release scope is parity with the tested IF6-R2 integration on TBC 8606. The interactive Windows observation and the automated checks have different evidence.

## Independent installation

The public checkout test retrieved mangosone/server, mangosone/database and their submodules directly from the upstream repositories at REVISIONS. Preparation and compilation ran as separate release commands. The extracted source installer resumed from that independently built workspace with RESUME=1. It fetched the achievement SQL and original addon, built the configured ZIP, initialized a fresh database and accounts, installed configurations and started the servers. The native game data input was a separate copy of an operator-provided enGB 8606 ONE bake. No prior addon ZIP, database, credentials, server executable, CMaNGOS installation or private configuration was consumed by that path.

A second build used independent checkouts from local Git mirrors. Both builds used the same 56 patched files, Release -O1 -DNDEBUG, SD3, PCH and the native transport. Eluna, bots and SOAP were off. Both compiled, installed and passed the queue fixture. Different build paths and timestamps can change binaries. Reproducibility covers the source archives, verified patched source and configured addon for identical inputs on the tested toolchain.

| Check | Result |
| --- | --- |
| Source | PASS. All patched file hashes and eight direct engine files matched. one.patch SHA-256 is `d4f2d91d0e0071a670d723ff68b36552d118e41eedbc1a3bb2b746e2116df658`. |
| Fresh database | PASS. Native auth 22.5.1, characters 22.8.1 and world 22.9.4. Four pinned input scripts produced six world and two character tables. |
| Existing database | PASS. Tested backup, migration and upgrade on disposable schemas. One upgrade retained one duel award and 113 progress records across two characters. Restored the backup on a separate instance. With achievement tables absent on the clone, migration preserved both native characters. A second install refused to overwrite. |
| Loading | PASS. Raw counts of 1,988 achievements, 7,975 criteria, 89 categories, 2,918 conditions, 103 rewards and 229 reward locales. TBC filtering loaded 68 categories, 1,105 achievements and 5,053 criteria. |
| Client build | PASS. Verified all 6,388 upstream entries. Fifteen modified files and three new modules matched pinned postimages. The generated target brought the total to 6,392. An independent comparison with the working addon found identical contents for all 6,391 non-target entries, including 6,364 BLP files and three audio files. The comparison was performed after reconstruction. |
| Input safety | PASS. Modified upstream input, invalid realm names and destination overwrite rejected. Unicode and quoted labels round-tripped through Lua. Two builds with identical inputs produced the same ZIP hash. |
| 8606 sessions | PASS. Mutual authentication, online realm listing, character creation, world entry, full/warm sync, normal logout and clean restart. No Warden incidents and no temporary GM privileges remained. |
| Faction comparison | PASS. All 6,091 Horde and 6,098 Alliance static messages including markers matched the expected enGB reference serialization byte for byte. Counts were 967 and 974 achievements respectively. |
| Earn and persist | PASS. Two ordinary players completed a duel. One AE for 1157, ACU for 3680, 10 points, one saved award. A separate progression fixture earned IDs 6, 704 and 1196, totaling 30 points. Partial counters reached 5/10 and 12/20. |
| Lifecycle | PASS. Blocked ordinary award edit, duplicate token suppression, cold transfer cancellation, switch to another character and isolated progress. Three post-restart normal logout sessions retained the expected state. |
| Client processing | PASS. 14 Lua files, eight XML files and 138 inline script bodies. 56 button geometry cases, dropdown isolation, combat deferral, invalid and duplicate rows, scope, incomplete transfers, warm cache and large-owner tests. Actual owner 347 had 422 criteria. Synthetic owner had 600. |
| Queue | PASS. Verified rejection at the backlog limit, partial drain, resumed admission and close. No sustained live slow-link load test. |

## Origin and notification evidence

The owner tested the journal on Windows TBC 2.4.3 build 8606 and reported the full synchronization event as CHAT_MSG_ADDON with matching server shapes and blocked player probes. This observation sets the installer default. Ordinary users need no diagnostic setup.

On the independent realm, normal and addon whispers from self and peer had nonzero sender GUIDs. Server rows used whisper type 7, addon language and zero sender and target GUIDs. The connection fixture validated the wire shape of the achievement traffic. Native packets establish the sender fields. The Windows report establishes the mapping to the Lua event.

The test then delivered a 6,160-message cold and live duel capture to the generated addon's actual event handler with the confirmed argument shape. The test used the real configuration, protocol, cache, API, icon table and earned-alert code. Wrong event, self, peer, missing sender, wrong channel, nonempty body and split message controls failed to publish state, reset the client or trigger alerts. The correct event produced one Duel-icious popup request with icon, 10 points and one AchievementEarned.mp3 playback request. Repeated AE and a 60-message warm replay produced no extra alert. Another 6,158-message capture showed 30 points, 12/20 progress and no replay alert.

The frame and audio functions were simulated. **Outstanding Windows acceptance** includes visible popup and animation, actual sound playback, live ACU and AE event shapes on a fresh generated installation, layout after scale and combat changes, multi-character relog, reload during transfer and extended stability. Use two new human warriors, accept a duel, wait for the countdown to finish and have one forfeit. The winner should see and hear one award. Verify the 10 points and no repeat on relog. Do not conflate the confirmed full-sync event with a separately observed Windows notification.

## Test commands

From the extracted source, with the dependencies in INSTALL.md, the following exercises automatic download, repeatability and invalid inputs.

```bash
python3 tests/client.py
```

For live automation use **only a newly installed disposable fresh realm** with zero characters, running on loopback. The suite creates permanent test characters and accounts, temporarily grants a synthetic account GM access, enables instant logout for the short synthetic sessions and restarts the realm. It removes privileges and restores the normal configuration before the final persistence checks. Never aim these fixtures at a shared realm. Warden stays enabled. Native protocol fixtures do not implement Windows integrity responses.

```bash
work="$HOME/one-qa"
AUTH_PORT=13725 WORLD_PORT=18086 bash install.sh "$work" example-qa "Example QA" /path/to/baked-data
python3 tests/acceptance.py --disposable "$work"
```

For a second faction test run the following on the same disposable realm after the suite.

```bash
p=$PWD
python3 server/manage.py "$work" account TESTORC
export TEST_AUTH_PORT=13725 TEST_WORLD_PORT=18086 TEST_REALM="Example QA"
export TEST_DISPOSABLE=yes TEST_HORDE=TESTORC ACHIEVER_SQL="$work/definitions/sql/install"
(cd "$work/local" && python3 "$p/tests/native/horde.py" && python3 "$p/tests/compare.py" horde.rows duel-cold.rows)
python3 server/manage.py "$work" stop
```

The native captures and logs contain local data. Keep them private. The optional historical IF5 comparison in tests/replay.py runs only when ACHIEVER_IF5 is supplied. The acceptance suite explicitly clears that variable. Its inherited R1 label denotes the criteria-list repair included in R2.

## Limits and previous evidence

Earlier engineering tests of this same server patch checked rollback and retry after a scoped database insert failure, hard deletion cleanup, a quest reward, one humanoid kill, loot and GM removal. Those particular cases were not all repeated in this release pass. No raw game archive extraction, power-loss simulation, exhaustive individual achievement validation, simultaneous duplicate-session stress, external network deployment or alternate-locale qualification was performed here. See [known baseline diagnostics](RELEASE-NOTES.md).

## Rebuild the distribution

From an unmodified extracted tree run `python3 release.py /path/to/new-output-directory`. The packager processes only manifest-listed inputs, verifies them, sorts file names and fixes archive metadata. It writes both complete source formats and SHA256SUMS. The release was packaged twice and compared byte for byte on the same Python and zlib toolchain. Both extracted trees were checked against the source manifest.
