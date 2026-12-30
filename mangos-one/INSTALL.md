# Installation · v0.1.0-ONE-rc.1

## Environment

Verified on Ubuntu 24.04 x86-64, Bash, GNU core utilities, Git, CMake 3.28, GCC 13 with C++17, Python 3.12 and MariaDB 10.11. The fresh manager uses Linux /proc. Use the packaged MariaDB client, dump and server utilities. The installer creates its own instance and does not configure a system database. Ubuntu package installation can start a system MariaDB service. Use a dedicated machine or an existing compatible toolchain.

Install dependencies once with appropriate OS privileges. Run everything else as a dedicated unprivileged account with a private home.

```bash
sudo apt-get update
sudo apt-get install -y ca-certificates git cmake build-essential libboost-dev \
  libmariadb-dev libmariadb-dev-compat libssl-dev zlib1g-dev \
  mariadb-server mariadb-client python3 lua5.1 gzip
```

See packages.txt and REVISIONS for tested versions. Lua 5.1 and luac5.1 are needed only for engineering tests. Allow about 20 GiB of free space in addition to any original client files, more for backups, and sufficient memory for compilation. The default build uses two jobs. Use JOBS=1 on smaller hosts. Use a short, absolute workspace path without special delimiters. The private socket path must fit within 100 bytes.

Provide an authorized TBC 2.4.3 build 8606 client and matching native ONE data. A previous ONE bake includes data.manifest, dbc/WorldMapOverlay.dbc, tiles, gomodels and mmaps. CMaNGOS map files are incompatible. With original client Data files instead, install.sh runs the pinned native extractor and generates a new bake locally. Preserve filename case. The enGB locale was verified.

Network access to github.com and codeload.github.com is required for automatic upstream retrieval. The operator chooses to obtain the pinned dependencies by invoking the installer. See [licenses](LICENSE.md). There is no dependency on a previous private release or a hosted synchronization service.

## Unpack

Verify the archive against its external SHA256SUMS, then extract one format. Run subsequent commands from the extracted directory. Use a different location for work and keep it private.

```bash
umask 077
sha256sum --ignore-missing -c SHA256SUMS
tar -xzf Achiever-ONE-v0.1.0-ONE-rc.1.tar.gz
cd Achiever-ONE-v0.1.0-ONE-rc.1
sha256sum --quiet -c SHA256SUMS
```

## Fresh realm

Replace the example operator ID, realm name and data path below. Use the root of the baked data or the client Data folder containing the locale directory. The workspace must not exist. Existing game data is read in place. Keep that path available after installation. The example builds, installs, imports, creates a normal account and starts the private realm.

```bash
work="$HOME/one-play"
bash install.sh "$work" example-one-01 "My Realm" /absolute/path/to/Data
cat "$work/local/login-PLAYERONE"
(cd "$work" && sha256sum -c binaries.sha256 Achiever.zip.sha256)
```

The login file is a secret. Keep it out of shell transcripts and issue reports. Override defaults by prefixing the command with environment assignments for JOBS, PLAYER_NAME, AUTH_PORT, WORLD_PORT or LOCALE. Defaults are 2, PLAYERONE, 3724, 8085 and enGB. Fresh mode binds both daemons to 127.0.0.1, advertises a loopback realm and uses a dedicated socket-only database under local/db. It removes the upstream sample accounts. Warden stays enabled. The installer creates no public listener, OS service or firewall rule.

Use these commands for subsequent operations. Run account when another normal player is needed. Use stop before shutting down and start after boot. Keep the account session active if your host terminates user processes at logout.

```bash
python3 server/manage.py "$work" account SECOND
python3 server/manage.py "$work" stop
python3 server/manage.py "$work" start
```

Check local/world-server.log for `Achiever ONE ready` with 68 categories, 1,105 definitions and 5,053 criteria. Check local/mangosd.log, local/realmd.log and local/mariadbd.log on failure. See [known diagnostics](RELEASE-NOTES.md). Configuration is under stage/etc. The world and login binaries are under stage/bin. Files in local/ may contain private state.

### Windows client

Transfer the locally generated Achiever.zip and its checksum to a private folder on the Windows computer. Substitute your own SSH account, host and workspace. No manual origin probe is required.

```powershell
scp user@server:one-play/Achiever.zip .
scp user@server:one-play/Achiever.zip.sha256 .
$expected = (Get-Content .\Achiever.zip.sha256).Split(' ')[0]
if ((Get-FileHash .\Achiever.zip -Algorithm SHA256).Hash -ne $expected) { throw 'Hash mismatch' }
```

Close the game, preserve the prior addon and settings, and move the old Achiever folder out of AddOns. Set the path below to the test client root. Extract the generated ZIP without merging.

```powershell
$game = 'C:\Games\TBC'
if (Test-Path "$game\Interface\AddOns\Achiever") { throw 'Move the previous addon first' }
Expand-Archive -LiteralPath .\Achiever.zip -DestinationPath "$game\Interface\AddOns"
Test-Path "$game\Interface\AddOns\Achiever\Achiever.toc"
```

For the default fresh realm, open the following SSH tunnel from Windows and leave it connected. Change the server-side ports if set during install. The client connects to the world port advertised by the realm, so its local forwarding port must match.

```powershell
ssh -o ExitOnForwardFailure=yes -L 127.0.0.1:3724:127.0.0.1:3724 -L 127.0.0.1:8085:127.0.0.1:8085 user@server
```

Use `set realmlist 127.0.0.1` in the separate client's realmlist.wtf, launch Wow.exe directly and log in with the generated player. For an existing network realm, keep its normal connection settings. Open `/ac`, check `/acsync` and try a quest or duel. Read [client details](client/README.md) for reinstall, target generation or troubleshooting.

## Existing ONE installation

Supported baseline is mangosone/server `00afcf6f36f669e07659d767eb02a62415690a47` with SD3 `4d83b8a5355881e67762aba19a1e12d80f085557` and mangosone/database `157610b7bf32d8174fc857778cb6ba188854becf`. Database versions are auth 22.5.1, characters 22.8.1 and world 22.9.4. Confirm your deployment matches. Rehearse on a clone. A different fork, custom core, bot deployment or existing unrelated achievement schema needs a separate integration review.

1. Prepare a **new** build workspace while the original realm is still operational. Use the existing exact realm name. This command does not connect to existing databases.

   ```bash
   work="$HOME/one-next"
   bash prepare.sh "$work" example-one-01 "My Realm"
   ```

2. Identify the existing prefix containing bin/mangosd, bin/realmd, etc/mangosd.conf and etc/realmd.conf. Use a private, mode 0600 MariaDB [client] option file for the same instance as all three schemas. The maintenance account must be able to read the schemas, flush/lock for a coordinated dump including routines, triggers and events, and create and populate the new tables. For example, with a local socket-authenticated maintenance user the option file can contain the following.

   ```ini
   [client]
   protocol=SOCKET
   socket=/run/mysqld/mysqld.sock
   user=maintenance
   ```

   For TCP set protocol=TCP, host and port matching the existing ONE configurations and supply private credentials in this file. Never put passwords in the release or command line. The existing installer expects the native five-part connection strings and a single database instance. For split databases coordinate backups independently, use the manual migration steps below on an isolated clone and verify your own deployment topology.

3. Stop all application writers and both daemons. Leave the database server available. Keep an independent backup. Confirm no online characters remain. Then run the following with your actual paths.

   ```bash
   python3 server/existing.py "$work" /absolute/current/prefix /private/admin.cnf --stopped
   ```

   The installer checks revisions, realm name, data file, schema state and the prepared binaries. It backs up all three schemas together, the old binaries and configuration in `$work/before-achiever`. A fresh migration creates six world tables and two InnoDB character tables. An already compatible installation retains the tables and all progress. A partial installation or unexpected schema or dataset stops the automatic upgrade. The old prefix stays intact.

4. Review the new stage/etc configuration, data, log and PID paths and your service identity. The generated world configuration serializes map updates and applies the included Achiever defaults. Retain any auxiliary files required by your deployment. Reconcile prior deployment-specific options. Runtime users need SELECT, INSERT, UPDATE and DELETE on their respective schemas. Native GameEventMgr runs TRUNCATE at restart. The character user also needs DROP on the single game_event_status table. This is handled in fresh mode.
5. Point the existing service definitions at the two matching new executables and their absolute configuration paths. Use stage/bin as the working directory. Alternatively run the two commands below in separate sessions with work set. Do not run old and new writers together.

   ```bash
   (cd "$work/stage/bin" && ./realmd -c "$work/stage/etc/realmd.conf")
   (cd "$work/stage/bin" && ./mangosd -c "$work/stage/etc/mangosd.conf")
   ```

6. Verify the loaded definitions, realm listing, login and saved progress. Install the generated Achiever.zip on the matching realm. Confirm the player's prior inventory, position and achievements after a normal logout, login and controlled server restart.

## Individual build and migration tools

Use these steps when managing builds and backups separately. The normal installer already performs them. Use only an empty new workspace. To use local mirrors for server preparation, append the two paths to initialized server and database checkouts after the workspace argument. The script creates independent clones at the exact pins. To patch a separate clean pinned checkout with initialized submodules directly, use `bash server/patch.sh /path/to/clean/server` once.

```bash
work="$HOME/one-build"
bash server/prepare.sh "$work"
JOBS=2 bash server/build.sh "$work"
bash sql/fetch.sh "$work/definitions"
python3 sql/render.py "$work/definitions/sql/install" "$work/sql"
(cd "$work/sql" && sha256sum -c /absolute/release/sql/rendered.sha256)
python3 client/build.py --operator example-one-01 --realm "My Realm" --output "$work/Achiever.zip"
```

For plain ONE schemas with the same database endpoint, after stopping writers and backing up, run `bash sql/apply.sh /private/admin.cnf WORLD_DB CHARACTER_DB "$work/definitions/sql/install"` with actual schema names. The SQL builder removes destructive table drops and verifies the four inputs. The installer checks versions, storage and absence of prior tables before creation. Avoid executing both the schema-only reference files and the installer. DDL and MyISAM updates are not transactional as a group. Restore from a complete backup on failure. Use realm.conf.example to replace configuration keys and append mangosd.conf.inc within [MangosdConf]. Ensure MapUpdateThreads is 0. Account-wide achievements are disabled.

## Upgrade, backups and rollback

* Retain the deployment identifier for a routine upgrade of the same realm. Preserve both character tables. Test against a clone first. Keep `Achievements.SyncRevision` stable at 1 for this pinned dataset. If definitions or filtering change in a future release, increment the revision and verify caches. Use a new operator identifier for a restored timeline.
* On a fresh managed realm, log off, run `python3 server/manage.py "$work" stop` and take a private cold backup of the full workspace and any external data. Keep the absolute paths and MariaDB version consistent during restoration. Verify checksums and test a restore in isolation. Client backups must include addon, Target.lua, matching account and character saved variables and realmlist.wtf.
* For a prior installation, verify `(cd "$work/before-achiever" && sha256sum -c SHA256SUMS)`. Keep updated backups before rollback. Stop the new services, restore the original service paths and matching private configuration. To suspend only the feature, keep the patched server, set Achievements.Enable to 0 in its config, disable the addon and restart.
* A full database rollback loses newer writes. Restore the coordinated dump into **a separate empty instance** with appropriate grants using `gzip -dc "$work/before-achiever/schemas.sql.gz" | mariadb --defaults-file=/private/restore.cnf`. Verify all versions, row counts, permissions and character identity before switching services. Never import the dump into a live realm. Unpatched ONE ignores the added tables and does not clean them on deletion. Reconcile character GUIDs before returning to the port.
* If a full save fails, investigate SQL logs and retry after correcting the cause while the character remains loaded. Reconnection recovers the last committed snapshot. The port does not journal unsaved gameplay.
* Build interruption before installation can be resumed with `RESUME=1` on the same prepare or install command after verifying the workspace. Use only after server preparation completed and before local/ was created. On incomplete import keep the failed workspace for diagnosis and start from a new directory. For an initialized realm use manage.py start instead of rerunning the installer.
