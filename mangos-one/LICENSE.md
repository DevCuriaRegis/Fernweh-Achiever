# Source permissions and attribution

This release contains separately licensed components. Keep the licenses, this notice and the original attributions with the relevant code.

* Curia Regis licenses its original client changes, standalone installation and packaging utilities and original test fixtures in this distribution under the [MIT license](licenses/MIT). This applies only to the original contributions. The client delta contains line operations and new code. Inherited lines, files, templates, game assets and data retain their separate rights.
* The native ONE engine and integration build on MaNGOS ONE and the CMaNGOS achievement module. Curia Regis contributes its original server integration changes under GNU GPL version 3. See [ONE license](licenses/ONE-GPLv3) and [module license](licenses/module-GPLv3). Keep upstream notices, including the MaNGOS GPL-2.0-or-later header in [the original module build file](licenses/original-CMakeLists.txt). SQL structure comes from the pinned module. Preserve its terms. The original module source as modified for IF5 is retained for comparison under reference-IF5. ONE uses only the native implementation in one.patch.
* Credit MaNGOS ONE, MaNGOS, ScriptDev3, CMaNGOS and contributors. The module's README credits the earlier tsaah implementation. Credit Flekz, David, David Parra, celguar and other module contributors. Credit TsAah (TsAah[THoF]) for the Achiever UI and celguar, David Parra, Kirill and all upstream addon contributors. The reconstructed TOC retains TsAah's credit. Fernweh / Curia Regis supplied the integration and downstream fixes. Prepared for Antz and the MaNGOS community.

## Separate upstream inputs

[Celguar's response on 28 December 2026](https://github.com/celguar/Achiever/issues/8#issuecomment-8164849325) favors a delta against an operator-supplied copy with attribution and a separate license on the original changes. Celguar explicitly limits the response to his own rights. There is no blanket grant from all contributors.

Running the installer requests pinned inputs on the operator's machine. Use authorized sources. The upstream UI and helper code, artwork, sound files, game datasets, client files, extracted data and resulting configured addon are local installation inputs or products. Keep them out of public source releases unless separate rights are established. The installer verifies and integrates all of them required by the addon. The ONE server still requires the administrator's own compatible TBC game data.

World of Warcraft and related names are trademarks of their respective owners. This independent community project has no affiliation with or endorsement by Blizzard Entertainment. No rights in third-party work are granted by the MIT license above.
