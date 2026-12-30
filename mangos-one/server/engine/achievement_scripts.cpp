#include "AchievementScriptMgr.h"

#include "BattleGround/BattleGroundAB.h"
#include "BattleGround/BattleGroundAV.h"
#include "BattleGround/BattleGroundWS.h"
#include "Player.h"

namespace cmangos_module
{
    class achievement_resilient_victory: public AchievementCriteriaScript
    {
    public:
        achievement_resilient_victory() : AchievementCriteriaScript("achievement_resilient_victory") { }

        bool OnCheck(Player* source, Unit* /*target*/, uint32 /*criteria_id*/) override
        {
            BattleGround* bg = source->GetBattleGround();
            if (bg)
            {
                if (bg->GetTypeID() == BATTLEGROUND_AB)
                {
                    const PvpTeamIndex team = BattleGround::GetTeamIndexByTeamId(source->GetTeam());
                    if (team != TEAM_INDEX_NEUTRAL)
                    {
                        const uint32 teamScore = bg->AchievementScore(source->GetTeam());
                        const uint32 otherTeamScore = bg->AchievementScore(BattleGround::GetOtherTeam(source->GetTeam()));
                        return teamScore > (otherTeamScore + 500);
                    }
                }
            }

            return false;
        }
    };

    class achievement_bg_control_all_nodes : public AchievementCriteriaScript
    {
    public:
        achievement_bg_control_all_nodes() : AchievementCriteriaScript("achievement_bg_control_all_nodes") { }

        bool OnCheck(Player* source, Unit* /*target*/, uint32 /*criteria_id*/) override
        {
            BattleGround* bg = source->GetBattleGround();
            if (bg)
            {
                if (bg->GetTypeID() == BATTLEGROUND_AB)
                {
                    const PvpTeamIndex team = BattleGround::GetTeamIndexByTeamId(source->GetTeam());
                    return static_cast<BattleGroundAB*>(bg)->ControlsAllBases(team);
                }

                // TO DO: Add other bg types
                // ...
            }

            return false;
        }
    };

    class achievement_save_the_day : public AchievementCriteriaScript
    {
    public:
        achievement_save_the_day() : AchievementCriteriaScript("achievement_save_the_day") { }

        bool OnCheck(Player* source, Unit* target, uint32 /*criteria_id*/) override
        {
            if (!target)
                return false;

            if (Player const* player = target->ToPlayer())
            {
                BattleGround* bg = source->GetBattleGround();
                return bg && bg->GetTypeID() == BATTLEGROUND_WS && bg->IsActiveEvent(WS_EVENT_FLAG_A, BattleGround::GetTeamIndexByTeamId(player->GetTeam()));
            }

            return false;
        }
    };

    class achievement_arena_by_type : public AchievementCriteriaScript
    {
    public:
        achievement_arena_by_type(char const* name, uint8 arenaType) : AchievementCriteriaScript(name), arenaType(arenaType) {}

        bool OnCheck(Player* source, Unit* /*target*/, uint32 /*criteria_id*/) override
        {
    #if ACHIEVER_EXPANSION == 1
            return source->InArena() && source->GetBattleGround()->GetArenaType() == arenaType;
    #else
            return false;
    #endif
        }

    private:
        const uint8 arenaType;
    };

    class achievement_sickly_gazelle : public AchievementCriteriaScript
    {
    public:
        achievement_sickly_gazelle() : AchievementCriteriaScript("achievement_sickly_gazelle") { }

        bool OnCheck(Player* /*source*/, Unit* target, uint32 /*criteria_id*/) override
        {
            if (!target)
                return false;

            if (Player* victim = target->ToPlayer())
            {
                if (victim->IsMounted())
                {
                    return true;
                }
            }

            return false;
        }
    };

    class achievement_everything_counts : public AchievementCriteriaScript
    {
    public:
        achievement_everything_counts() : AchievementCriteriaScript("achievement_everything_counts") { }

        bool OnCheck(Player* source, Unit* /*target*/, uint32 /*criteria_id*/) override
        {
            BattleGround* bg = source->GetBattleGround();
            if (bg)
            {
                if (bg->GetTypeID() == BATTLEGROUND_AV)
                {
                    const PvpTeamIndex team = BattleGround::GetTeamIndexByTeamId(source->GetTeam());
                    if (team != TEAM_INDEX_NEUTRAL)
                    {
                        return static_cast<BattleGroundAV*>(bg)->ControlsMines(team);
                    }
                }
            }

            return false;
        }
    };

    class achievement_bg_av_perfection : public AchievementCriteriaScript
    {
    public:
        achievement_bg_av_perfection() : AchievementCriteriaScript("achievement_bg_av_perfection") { }

        bool OnCheck(Player* source, Unit* /*target*/, uint32 /*criteria_id*/) override
        {
            BattleGround* bg = source->GetBattleGround();
            if (bg)
            {
                if (bg->GetTypeID() == BATTLEGROUND_AV)
                {
                    const PvpTeamIndex team = BattleGround::GetTeamIndexByTeamId(source->GetTeam());
                    if (team != TEAM_INDEX_NEUTRAL)
                    {
                        return static_cast<BattleGroundAV*>(bg)->HasPerfectVictory(team);
                    }
                }
            }

            return false;
        }
    };

    class achievement_killed_exp_or_honor_target : public AchievementCriteriaScript
    {
    public:
        achievement_killed_exp_or_honor_target() : AchievementCriteriaScript("achievement_killed_exp_or_honor_target") { }

        bool OnCheck(Player* player, Unit* target, uint32 /*criteria_id*/) override
        {
            return target && player->isHonorOrXPTarget(target);
        }
    };

    void AddSC_achievement_scripts()
    {
        new achievement_resilient_victory();
        new achievement_bg_control_all_nodes();
        new achievement_save_the_day();
        new achievement_sickly_gazelle();
        new achievement_everything_counts();
        new achievement_bg_av_perfection();
    #if ACHIEVER_EXPANSION == 1
        new achievement_arena_by_type("achievement_arena_2v2_check", ARENA_TYPE_2v2);
        new achievement_arena_by_type("achievement_arena_3v3_check", ARENA_TYPE_3v3);
        new achievement_arena_by_type("achievement_arena_5v5_check", ARENA_TYPE_5v5);
    #endif
        new achievement_killed_exp_or_honor_target();
    }
}