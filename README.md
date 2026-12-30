# Fernweh-Achiever

**Achievement systems for MaNGOS ONE and CMaNGOS-TBC.** A Curia Regis community project for TBC 2.4.3 (build 8606).

## Editions

| Edition | Status |
| --- | --- |
| **MaNGOS ONE** | v0.1.0-ONE-rc.1 community source distribution prepared and independently tested; Windows notification and extended stability acceptance remain outstanding. |
| **CMaNGOS-TBC** | Working in the private Fernweh realm; complete independent community installer not yet released. |
| MaNGOS ZERO / TWO | Not implemented or supported. |

Each edition has its **own** core patch and installation procedure. Do not apply the ONE patch to a CMaNGOS-TBC server or vice versa.

## MaNGOS ONE (release candidate)

The ONE source distribution provides a native server patch, achievement engine source, upstream-aware preparation and build scripts, database installation/migration, client addon reconstruction, a configurable `Target.lua` template, backup/rollback instructions, pinned revisions, source licensing and automated tests.

**Client defaults:** `mode = "token"`, `origin = "CHAT_MSG_ADDON"`, `trace = false`. The installer configures the operator ID and realm for the destination.

The installer downloads and verifies pinned, operator-supplied upstream dependencies and reconstructs the full Achiever addon locally, including its artwork and audio. The source release does **not** redistribute inherited addon media, copyrighted game client data, private server state or credentials. See the edition's INSTALL.md and LICENSE.md for details.

**Requirements:** Ubuntu 24.04 x86-64 tested, compatible native MaNGOS ONE revision and database, authorized TBC 2.4.3 build 8606 enGB data, Python 3.12, MariaDB 10.11 and the dependencies documented in the release.

The initial candidate is an **experimental prerelease**, not a promise of compatibility with other client builds, locales, custom cores or production realm layouts. An independent disposable Linux installation, reconstruction and functional tests passed. Remaining Windows acceptance includes live popup/audio observation on the generated addon and extended gameplay stability.

## Community and acknowledgments

Credits to MaNGOS ONE, MaNGOS, CMaNGOS, ScriptDev3, Flekz, TsAah, celguar, David Parra and other upstream contributors. Our own downstream components have licenses distinct from upstream code and assets. Read the edition-specific attribution notices before redistribution.

For upstream Achiever source permissions, see [celguar/Achiever issue #8](https://github.com/celguar/Achiever/issues/8). The maintainer recommends publishing a delta against a pinned source, rather than distributing inherited code and media without their respective permissions.

**Curia Regis** · Knowledge. Creation. Preservation.
