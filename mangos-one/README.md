# Achiever for MaNGOS ONE · v0.1.0-ONE-rc.1

Native TBC 2.4.3 build 8606 achievement server and IF6-R2 journal, prepared for Antz and the MaNGOS community. This source release builds the server, loads the pinned definitions and produces a complete, realm-specific **Achiever.zip** for local use. No earlier Curia Regis kit, addon, server binary or database is needed.

## Quick start

Use a dedicated non-root Linux account after installing the [dependencies](INSTALL.md). From the extracted release directory run the following with your own deployment identifier, exact realm name and path to either a native ONE data bake or an authorized enGB client's Data directory. The workspace must be new.

```bash
sha256sum --quiet -c SHA256SUMS
bash install.sh "$HOME/one-play" my-server-01 "My Realm" /path/to/Data
```

The default fresh realm listens on loopback. The installer creates a private database, runtime configurations and an ordinary account, then starts both daemons. Look in `$HOME/one-play/local/login-PLAYERONE` for your private login. With the client closed, extract **the generated Achiever.zip** into Interface/AddOns. Use the realm connection in [INSTALL.md](INSTALL.md). The addon starts a token sync automatically. Open the journal with `/ac` and see status with `/acsync`.

For an **existing realm**, follow [the existing installation instructions](INSTALL.md#existing-one-installation). The fresh installer creates an independent realm.

## Contents

| Path | Purpose |
| --- | --- |
| one.patch, server/engine | Complete 56-file patch and all eight native engine source files |
| reference-IF5 | Prior modified engine for comparison only |
| prepare.sh, install.sh, server/ | Fetch, pin, patch, compile, install, configure, back up and run |
| sql/ | Empty table definitions, verified local dataset generation and migration |
| client/ | All original UI and sync modifications, target generator and ZIP builder |
| tests/ | Native, Lua, transport, input integrity and acceptance tests |
| REVISIONS, packages.txt, SHA256SUMS | Exact dependencies and package integrity |
| [RELEASE-NOTES.md](RELEASE-NOTES.md), [VERIFICATION.md](VERIFICATION.md) | Behavior, verification boundaries and known limitations |
| [LICENSE.md](LICENSE.md), licenses/ | Source licensing, separate dependencies and credits |

The public archives contain source and installers. The operator's machine retrieves the pinned addon files, icons, artwork, sounds and SQL inputs, verifies them and integrates the changes locally. Read [source terms](LICENSE.md) before distributing any derived files.
