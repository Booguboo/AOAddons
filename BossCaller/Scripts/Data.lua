-- BossCaller: raid zones, turns and boss tree, plus placeholder notifications.

local Data = {}

local function Boss(id, titleKey)
    return { id = id, kind = "boss", titleKey = titleKey }
end

local function Group(id, titleKey, children)
    return { id = id, kind = "group", titleKey = titleKey, children = children }
end

Data.tree = {
    Group("sadrok", "sectionSadrok", {
        Boss("sadrok_brichka", "bossBrichka"),
        Boss("sadrok_vdova", "bossVdova"),
        Boss("sadrok_bartosh", "bossBartosh"),
        Boss("sadrok_grigory", "bossGrigory"),
    }),
    Group("citadel", "sectionCitadel", {
        Boss("citadel_mobs", "bossMobs"),
        Boss("citadel_khedus", "bossKhedus"),
        Boss("citadel_avior", "bossAvior"),
        Boss("citadel_mirakh", "bossMirakh"),
        Boss("citadel_iranokh", "bossIranokh"),
    }),
    Group("observatory", "sectionObservatory", {
        Group("obs_turn1", "turn1", {
            Boss("obs_t1_dead_king", "bossDeadKing"),
            Boss("obs_t1_bloody_eye", "bossBloodyEye"),
            Boss("obs_t1_nihil", "bossNihil"),
            Boss("obs_t1_talos", "bossTalos"),
        }),
        Group("obs_turn2", "turn2", {
            Boss("obs_t2_mech_bogatyr", "bossMechBogatyr"),
            Boss("obs_t2_khykhdun", "bossKhykhdun"),
            Boss("obs_t2_kanaan", "bossKanaan"),
            Boss("obs_t2_evrial", "bossEvrial"),
        }),
        Group("obs_turn3", "turn3", {
            Boss("obs_t3_at_zako", "bossAtZako"),
            Boss("obs_t3_great_dragon", "bossGreatDragon"),
            Boss("obs_t3_armand", "bossArmand"),
            Boss("obs_t3_kayradzh", "bossKayradzh"),
        }),
        Group("obs_turn4", "turn4", {
            Boss("obs_t4_smeyana", "bossSmeyana"),
            Boss("obs_t4_tep", "bossTep"),
            Boss("obs_t4_conclave", "bossConclave"),
            Boss("obs_t4_iero", "bossIero"),
        }),
        Group("obs_turn5", "turn5", {
            Boss("obs_t5_kopyto", "bossKopyto"),
            Boss("obs_t5_prophet", "bossProphet"),
            Boss("obs_t5_skitalets", "bossSkitalets"),
            Boss("obs_t5_kosmos", "bossKosmos"),
        }),
    }),
}

Data.notifications = {
    { id = "sound1", titleKey = "sound1", sound = "Tick" },
    { id = "sound2", titleKey = "sound2", sound = "Def" },
    { id = "sound3", titleKey = "sound3", sound = "Kick" },
}

Data.bosses = {}

local function Collect(nodes)
    for _, node in ipairs(nodes or {}) do
        if node.kind == "boss" then
            Data.bosses[node.id] = node
        end
        if node.children then
            Collect(node.children)
        end
    end
end

Collect(Data.tree)

function Data.GetBoss(id)
    return Data.bosses[id]
end

function Data.GetMechanics(bossId)
    local fightBosses = BCFightBosses
    if fightBosses and fightBosses.GetMechanics then
        return fightBosses.GetMechanics(bossId)
    end
    return nil
end

Global("BCData", Data)
