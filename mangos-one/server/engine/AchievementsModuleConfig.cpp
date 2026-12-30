#include "AchievementsModuleConfig.h"
#include <algorithm>

namespace cmangos_module
{
    AchievementsModuleConfig::AchievementsModuleConfig()
    : enabled(false)
    , sendMessage(false)
    , sendAddon(false)
    , sendVisual(false)
    , randomBots(false)
    , randomBotsRealmFirst(false)
    , accountAchievements(false)
    , effectId(0)
    {

    }

    bool AchievementsModuleConfig::OnLoad()
    {
        enabled = sConfig.GetBoolDefault("Achievements.Enable", false);
        sendMessage = sConfig.GetBoolDefault("Achievements.SendMessage", false);
        sendAddon = sConfig.GetBoolDefault("Achievements.SendAddon", false);
        sendVisual = sConfig.GetBoolDefault("Achievements.SendVisual", false);
        randomBots = sConfig.GetBoolDefault("Achievements.RandomBots", false);
        randomBotsRealmFirst = sConfig.GetBoolDefault("Achievements.RandomBotsRealmFirst", false);
        accountAchievements = false;
        effectId = sConfig.GetIntDefault("Achievements.EffectId", 0);
        syncMessages = std::clamp<int>(sConfig.GetIntDefault("Achievements.SyncMessages", 8), 1, 32);
        syncBytes = std::clamp<int>(sConfig.GetIntDefault("Achievements.SyncBytes", 2048), 512, 16384);
        syncRevision = std::max<int>(1, sConfig.GetIntDefault("Achievements.SyncRevision", 1));
        syncDiagnostics = sConfig.GetBoolDefault("Achievements.SyncDiagnostics", false);
        return true;
    }
}