// Included in cmangos_module. Commands and PumpSync run on the world thread.
// Never hold player pointers or iterators into mutable progress across updates.
void AchievementsModule::IndexDefinitions()
{
    auto sortedKeys = [](const auto& source, auto& out)
    {
        out.clear();
        out.reserve(source.size());
        for (const auto& entry : source)
            out.push_back(entry.first);
        std::sort(out.begin(), out.end());
    };
    sortedKeys(m_achievementCategories, categoryIds);
    sortedKeys(m_achievementCriterias, criterionIds);
    sortedKeys(m_achievements, allIds);
    if (categoryIds.empty() || criterionIds.empty() || allIds.empty())
    {
        validDefinitions = false;
        sLog.outError("Achiever missing static definitions, synchronization disabled");
    }
    for (auto& ids : factionIds)
        ids.clear();
    for (uint32 id : allIds)
    {
        const auto& definition = m_achievements.at(id);
        auto faction = definition.requiredFaction;
        if (definition.refAchievement && !GetAchievementCriteriaByAchievement(definition.refAchievement))
            sLog.outError("Achiever AC %u references missing or empty owner %u", id, definition.refAchievement);
        for (int side = 0; side < 2; ++side)
            if (faction == ACHIEVEMENT_FACTION_ANY || faction == side)
                factionIds[side].push_back(id);
    }
}

void AchievementsModule::FinishSync(uint32 id, const char* reason)
{
    auto it = jobs.find(id);
    if (it == jobs.end())
        return;
    const auto& j = it->second;
    if (GetConfig()->syncDiagnostics)
    {
        auto ms = std::chrono::duration_cast<std::chrono::milliseconds>(Clock::now() - j.start);
        sLog.outString("Achiever sync %s stage=%u id=%u deferred=%zu revision=%u locale=%u expectedStatic=%zu dynamicSeen=%zu "
            "serialized=%zu queued=%zu rejected=%zu maxText=%zu wireBytes=%zu durationMs=%llu",
            reason, unsigned(j.stage), j.record, j.deferred, j.revision, j.locale, j.expected, j.progress + j.completions,
            j.serialized, j.queued, j.rejected, j.longest, j.bytes,
            static_cast<unsigned long long>(ms.count()));
    }
    jobs.erase(it);
}

void AchievementsModule::StartSync(Player* player, uint32 version, uint32 token, Stage only)
{
    if (!player || !GetConfig()->enabled || !GetConfig()->sendAddon || !player->GetSession() ||
        !validDefinitions || (token && GetConfig()->syncRevision > 134217727))
        return;
#ifdef ENABLE_PLAYERBOTS
    if (!player->isRealPlayer())
        return;
#endif
    auto socket = player->GetSession()->BackgroundSocket();
    const uint32 id = player->GetObjectGuid().GetCounter();
    auto it = m_playerMgrs.find(id);
    if (!socket || socket->IsClosed() || player->GetSession()->GetPlayer() != player ||
        it == m_playerMgrs.end() || it->second.GetPlayer() != player)
        return;
    auto& mgr = it->second;
    auto now = Clock::now();
    if (mgr.lastSyncSocket.lock() == socket)
    {
        // Legacy requests have no transfer ID. Never rewind one in flight.
        if ((!token && (jobs.count(id) || mgr.lastSyncToken)) || (token && token == mgr.lastSyncToken) ||
            now - mgr.lastSyncStart < std::chrono::seconds(3))
            return;
    }
    FinishSync(id, "superseded");
    mgr.lastSyncSocket = socket;
    mgr.lastSyncStart = now;
    mgr.lastSyncToken = token;

    auto& j = jobs[id];
    j.socket = socket;
    j.token = token;
    j.side = player->GetTeam() == HORDE ? 0 : 1;
    j.locale = GetPlayerLocale(player->GetSession());
    // Positive signed 31-bit cache key, including the effective DBC language.
    j.revision = token ? 16u * GetConfig()->syncRevision + j.locale : GetCurrentVersion();
    j.full = version != j.revision;
    if (only != Begin)
    {
        j.stage = only;
        j.stop = Stage(only + 1);
    }
    else
    {
        mgr.EnableAddon(version); // keep ACU and AE live throughout the transfer
        if (!token)
            j.stage = j.full ? Categories : Progress;
    }
    if (j.full)
    {
        if (only == Begin || only == Categories) j.expected += categoryIds.size();
        if (only == Begin || only == Achievements) j.expected += factionIds[j.side].size();
        if (only == Begin || only == Criteria) j.expected += criterionIds.size();
    }
}

// The legacy grammar has no escaping. Preserve UTF-8 and all numeric fields.
// Normalize only reserved separators and controls. Reject an unrepresentable
// record before publishing a section marker, never emit a truncated prefix.
static std::string SyncText(const std::string& raw, bool& bad)
{
    if (raw.empty())
        return "_";
    if (raw.size() > 16384 || !utf8::is_valid(raw.begin(), raw.end()))
    {
        bad = true;
        return "_";
    }
    std::string out;
    auto pos = raw.begin();
    while (pos != raw.end())
    {
        auto first = pos;
        auto cp = utf8::next(pos, raw.end());
        if (cp < 32 || (cp >= 127 && cp <= 159) || cp == 0x2028 || cp == 0x2029)
            out += ' ';
        else if (cp == '#') out += "＃";
        else if (cp == ';') out += "；";
        else out.append(first, pos);
    }
    return out;
}

std::string AchievementsModule::SyncRow(Sync& j, bool& marker, bool& invalid)
{
    using std::to_string;
    const auto& ids = factionIds[j.side];
    const size_t n = j.cursor;
    auto text = [&](const std::string& value) { return SyncText(value, invalid); };
    auto section = [&](const char* name)
    {
        marker = true;
        return std::string("ACHI#") + name + "#" + to_string(j.revision);
    };
    auto tail = [&](size_t count) { return ";" + to_string(n + 1) + ";" + to_string(count); };
    j.record = 0;
    switch (j.stage)
    {
        case Begin:
            marker = true;
            return "ACHI#BEGIN#" + to_string(j.token) + ";" + to_string(j.revision) + ";" +
                to_string(j.full) + ";" + to_string(categoryIds.size()) + ";" +
                to_string(ids.size()) + ";" + to_string(criterionIds.size());
        case Categories:
        {
            if (n == categoryIds.size()) return section("CAV");
            const auto& a = m_achievementCategories.at(categoryIds[n]);
            j.record = categoryIds[n];
            return "ACHI#CA#" + to_string(a.ID) + ";" + to_string(a.parentCategory) + ";" +
                text(a.GetName(j.locale)) + ";" + to_string(a.sortOrder) + tail(categoryIds.size());
        }
        case Achievements:
        {
            if (n == ids.size()) return section("ACV");
            const auto& a = m_achievements.at(ids[n]);
            j.record = ids[n];
            return "ACHI#AC#" + to_string(a.ID) + ";" + to_string(a.requiredFaction) + ";" +
                to_string(a.parentAchievement) + ";" + text(a.GetName(j.locale)) + ";" +
                text(a.GetDescription(j.locale)) + ";" + to_string(a.categoryId) + ";" +
                to_string(a.points) + ";" + to_string(a.OrderInCategory) + ";" + to_string(a.flags) +
                ";" + to_string(a.icon) + ";" + text(a.GetTitleReward(j.locale)) + ";" +
                to_string(a.count) + ";" + to_string(a.refAchievement) + tail(ids.size());
        }
        case Criteria:
        {
            if (n == criterionIds.size()) return section("CRV");
            const auto& c = m_achievementCriterias.at(criterionIds[n]);
            j.record = criterionIds[n];
            const auto& x = c.additionalRequirements;
            return "ACHI#CR#" + to_string(c.ID) + ";" + to_string(c.referredAchievement) + ";" +
                to_string(c.requiredType) + ";" + to_string(c.raw.field3) + ";" + to_string(c.raw.count) +
                ";" + to_string(x[0].additionalRequirement_type) + ";" + to_string(x[0].additionalRequirement_value) +
                ";" + to_string(x[1].additionalRequirement_type) + ";" + to_string(x[1].additionalRequirement_value) +
                ";" + text(c.GetName(j.locale)) + ";" + to_string(c.flags) + ";" + to_string(c.timedType) +
                ";" + to_string(c.timerStartEvent) + ";" + to_string(c.timeLimit) + ";" +
                to_string(c.showOrder) + tail(criterionIds.size());
        }
        case Progress:
        {
            if (n == criterionIds.size()) { marker = true; return {}; }
            const uint32 id = j.record = criterionIds[n];
            const auto& c = m_achievementCriterias.at(id);
            auto p = j.counters.find(id);
            if (p != j.counters.end())
            {
                if (c.timeLimit && p->second.date + c.timeLimit < j.captured)
                    return {};
                return "ACHI#CH_CR#" + to_string(id) + ";" + to_string(p->second.counter) +
                    ";" + to_string(uint32(p->second.date));
            }
            // Token CH_CR is actual progress only. An earned AC cannot prove
            // the exact quantity. Legacy clients expect a display threshold.
            auto owner = j.legacyOwners.find(c.referredAchievement);
            if (owner == j.legacyOwners.end() || c.timeLimit)
                return {};
            return "ACHI#CH_CR#" + to_string(id) + ";" + to_string(std::max(1u, c.raw.count)) +
                ";" + to_string(uint32(owner->second));
        }
        case Completions:
        {
            if (n == allIds.size()) { marker = true; return {}; }
            j.record = allIds[n];
            auto p = j.earned.find(j.record);
            if (p == j.earned.end())
                return {};
            return "ACHI#CH_AC#" + to_string(p->first) + ";" + to_string(uint32(p->second.date));
        }
        case End:
            marker = true;
            if (j.token)
                return "ACHI#END#" + to_string(j.token) + ";" + to_string(j.revision) +
                    ";" + to_string(j.progress) + ";" + to_string(j.completions);
            return {};
        default: invalid = true; return {};
    }
}

void AchievementsModule::PumpSync()
{
    const auto* cfg = GetConfig();
    bool capturedThisUpdate = false;
    size_t packets = cfg->syncMessages, budget = cfg->syncBytes;
    // Separate budgets for sparse snapshot lookups and admission attempts.
    size_t scans = 512, attempts = packets, visits = std::min<size_t>(jobs.size(), 32);
    while (visits-- && scans && attempts && packets && budget && !jobs.empty())
    {
        auto it = jobs.upper_bound(lastServed);
        if (it == jobs.end()) it = jobs.begin();
        const uint32 id = lastServed = it->first;
        auto& j = it->second;
        auto socket = j.socket.lock();
        auto found = m_playerMgrs.find(id);
        Player* player = found == m_playerMgrs.end() ? nullptr : found->second.GetPlayer();
        if (!cfg->enabled || !cfg->sendAddon || !socket || socket->IsClosed() || !player || !player->GetSession() ||
            player->GetSession()->BackgroundSocket() != socket || player->GetSession()->GetPlayer() != player)
        {
            FinishSync(id, "inactive-session");
            continue;
        }
        if (j.locale != GetPlayerLocale(player->GetSession()) ||
            j.side != (player->GetTeam() == HORDE ? 0u : 1u) ||
            (j.token && (cfg->syncRevision > 134217727 || j.revision != 16u * cfg->syncRevision + j.locale)))
        {
            FinishSync(id, "scope-changed");
            continue;
        }
        if (Clock::now() - j.advanced > std::chrono::seconds(90))
        {
            FinishSync(id, "stalled");
            continue;
        }

        size_t slice = std::min<size_t>(256, scans);
        const char* finish = nullptr;
        while (slice-- && attempts && packets && budget)
        {
            if (!j.frozen && (j.stage == Progress || j.stage == Completions))
            {
                // One sparse character copy per world tick. The world update
                // runs after map updates. No manager iterators survive a tick.
                if (capturedThisUpdate)
                    break;
                capturedThisUpdate = j.frozen = true;
                j.captured = time(nullptr);
                j.counters = found->second.m_criteriaProgress;
                j.earned = found->second.m_completedAchievements;
                if (!j.token)
                {
                    for (const auto& entry : j.earned)
                    {
                        if (!std::binary_search(factionIds[j.side].begin(), factionIds[j.side].end(), entry.first))
                            continue;
                        const auto& ac = m_achievements.at(entry.first);
                        const uint32 owner = ac.refAchievement ? ac.refAchievement : ac.ID;
                        auto list = GetAchievementCriteriaByAchievement(owner);
                        if (!list || list->empty() || (ac.flags & (ACHIEVEMENT_FLAG_SUMM | ACHIEVEMENT_FLAG_COUNTER)) ||
                            (ac.count && ac.count != list->size()))
                            continue;
                        auto& date = j.legacyOwners[owner];
                        date = std::max(date, entry.second.date);
                    }
                }
            }
            --scans;
            bool marker = false, invalid = false;
            auto row = SyncRow(j, marker, invalid);
            if (invalid)
            {
                ++j.rejected;
                finish = "unrepresentable-text";
                break;
            }
            if (!row.empty())
            {
                --attempts;
                if (!j.counted)
                {
                    ++j.serialized;
                    j.longest = std::max(j.longest, row.size());
                    j.counted = true;
                }
                WorldPacket packet;
#if ACHIEVER_EXPANSION == 0
                ChatHandler::BuildChatPacket(packet, CHAT_MSG_SYSTEM, row.c_str(), LANG_UNIVERSAL);
#else
                ChatHandler::BuildChatPacket(packet, CHAT_MSG_WHISPER, row.c_str(), LANG_ADDON);
#endif
                const size_t bytes = packet.size() + 4; // packed ServerPktHeader
                if (bytes > cfg->syncBytes)
                {
                    ++j.rejected;
                    finish = "record-over-budget";
                    break;
                }
                if (bytes > budget)
                {
                    // Return here first next tick so a large valid record cannot starve.
                    lastServed = id ? id - 1 : UINT32_MAX;
                    return;
                }
                if (!socket->TryBackgroundPacket(packet))
                {
                    ++j.deferred;
                    break; // retry the identical frozen row
                }
                --packets;
                budget -= bytes;
                ++j.queued;
                j.bytes += bytes;
                if (j.stage == Progress) ++j.progress;
                if (j.stage == Completions) ++j.completions;
            }
            j.counted = false;
            j.advanced = Clock::now();
            if (marker)
            {
                j.cursor = 0;
                j.stage = (j.stage == Begin && !j.full) ? Progress : Stage(j.stage + 1);
                if (j.stage == j.stop)
                {
                    finish = "queued";
                    break;
                }
            }
            else
                ++j.cursor;
        }
        if (finish)
            FinishSync(id, finish);
    }
}
