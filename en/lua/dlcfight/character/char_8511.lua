--v12
local Base = require("Common/XFightBase")
--#region 三状态时缓（内置；无需额外工具文件）
-- 每个怪物保留完整实现；共享 Base 上的私有仲裁器，避免多个时缓来源互相提前恢复。
-- raw 字段不进入 Base 的实例方法表；也不修改任何公共 Lua 源文件。
local function CreateThreeStateTimeStop()
    -- 8510 超算时缓租约。只仲裁本工具的来源，不覆盖读取不到的外部演出所有权。
    local ThreeStateTimeStop = {}
    local groupsByLevel = setmetatable({}, { __mode = "k" })
    -- Active leases at the same current level share one group across script-host changes.
    local groupsByLevelId = {}
    local fallbackWarningByLevelId = {}
    local nextLeaseId = 0

    local function logWarning(message)
        local logger = rawget(_G, "XLog")
        if logger and logger.Warning then
            logger.Warning("[ThreeStateTimeStop] " .. tostring(message))
        end
    end

    local function resolveGroup(proxy)
        local okId, levelId = pcall(function() return proxy:GetCurrentLevelId() end)
        levelId = okId and tonumber(levelId) or 0
        local scriptTypes = rawget(_G, "EScriptType")
        local hosts = {}
        local group
        if scriptTypes then
            for _, scriptType in ipairs({ scriptTypes.LevelPresent, scriptTypes.LevelLogic }) do
                local okLevel, level = pcall(function()
                    return proxy:GetLevelScriptObject(scriptType, levelId)
                end)
                if okLevel and level ~= nil then
                    local okProxy, hostProxy = pcall(function() return level._proxy end)
                    if okProxy and hostProxy ~= nil then
                        hosts[#hosts + 1] = { level = level, proxy = hostProxy }
                        group = group or groupsByLevel[level]
                    end
                end
            end
        end

        -- First reuse any known host alias, then the same level's active group. This
        -- also covers Logic->Present, Present->Logic and temporary host absence.
        group = group or groupsByLevelId[levelId]
        if not group then
            group = { levelId = levelId, levelAliases = {}, leases = {}, ownedWhiteList = {} }
        end
        groupsByLevelId[levelId] = group
        for _, host in ipairs(hosts) do
            groupsByLevel[host.level] = group
            group.levelAliases[host.level] = true
        end
        if hosts[1] then
            group.hostProxy = hosts[1].proxy
            return group, group.hostProxy
        end

        -- No Lua level host: each owner keeps its own recovery timer. Terminate
        -- must release that owner's lease if the engine has already cleared timers.
        group.hostProxy = nil
        if not fallbackWarningByLevelId[levelId] then
            fallbackWarningByLevelId[levelId] = true
            logWarning("no level-script host at level " .. tostring(levelId)
                .. "; use per-Npc timers plus Terminate lease release")
        end
        return group, proxy
    end

    local function discardEmptyGroup(group)
        if next(group.leases) ~= nil then return end
        -- Remove every alias, not just the most recently selected host. The same
        -- levelId can then be reused by a later fight without retaining an old group.
        for level in pairs(group.levelAliases) do
            if groupsByLevel[level] == group then groupsByLevel[level] = nil end
        end
        if groupsByLevelId[group.levelId] == group then groupsByLevelId[group.levelId] = nil end
    end

    local function applyGroup(group, fallbackProxy)
        if next(group.leases) == nil and not group.applied then
            discardEmptyGroup(group)
            return true
        end
        local proxy = group.hostProxy or fallbackProxy
        local affected = {}
        local owners = {}
        local scale = 1
        for _, lease in pairs(group.leases) do
            proxy = group.hostProxy or lease.requestProxy
            scale = math.min(scale, lease.scale)
            owners[lease.ownerNpcUUID] = true
            for npcUUID in pairs(lease.affectedNpcMap) do affected[npcUUID] = true end
        end
        if proxy == nil then return false end
        for npcUUID in pairs(owners) do affected[npcUUID] = nil end

        local whiteList = {}
        local whiteMap = {}
        if next(group.leases) ~= nil then
            local okList, npcList = pcall(function() return proxy:GetNpcList() end)
            if not okList or npcList == nil then return false end
            for _, npcUUID in pairs(npcList) do
                npcUUID = tonumber(npcUUID) or 0
                if npcUUID ~= 0 and not affected[npcUUID] then
                    whiteMap[npcUUID] = true
                    whiteList[#whiteList + 1] = npcUUID
                end
            end
            -- 即使 NPC 枚举暂时未包含施法者，也保证每个活跃来源排除自己。
            for npcUUID in pairs(owners) do
                if not whiteMap[npcUUID] then
                    whiteMap[npcUUID] = true
                    whiteList[#whiteList + 1] = npcUUID
                end
            end
        end

        -- 只移除本工具上一次加的白名单项，不扫描并清除未知的白名单。
        for npcUUID in pairs(group.ownedWhiteList) do
            if not whiteMap[npcUUID] then
                pcall(function() proxy:SetFightPerformTimeScaleInfluence(1, npcUUID) end)
            end
        end
        local ok = pcall(function()
            proxy:SetFightPerformTimeScale(scale, 0, 0, false, whiteList)
        end)
        if not ok then return false end
        group.applied = true
        group.ownedWhiteList = whiteMap
        discardEmptyGroup(group)
        return true
    end

    ---@param proxy XDlcCSharpFuncs
    ---@param ownerNpcUUID number
    ---@param affectedNpcMap table<number, boolean>
    ---@param duration number
    ---@param scale number
    ---@return table|nil lease
    ---@return string|nil error
    function ThreeStateTimeStop.Acquire(proxy, ownerNpcUUID, affectedNpcMap, duration, scale)
        ownerNpcUUID = tonumber(ownerNpcUUID) or 0
        duration = tonumber(duration) or 0
        scale = tonumber(scale) or 1
        if ownerNpcUUID == 0 or duration <= 0 or scale <= 0 or scale > 1 then
            return nil, "invalid time-stop lease arguments"
        end
        local affected = {}
        for npcUUID, enabled in pairs(affectedNpcMap or {}) do
            npcUUID = tonumber(npcUUID) or 0
            if enabled and npcUUID ~= 0 and npcUUID ~= ownerNpcUUID then affected[npcUUID] = true end
        end
        if next(affected) == nil then return nil, "no affected Npc" end

        local group, timerProxy = resolveGroup(proxy)
        nextLeaseId = nextLeaseId + 1
        local lease = {
            id = nextLeaseId, group = group, requestProxy = proxy, timerProxy = timerProxy,
            ownerNpcUUID = ownerNpcUUID, affectedNpcMap = affected, scale = scale, active = true,
        }
        group.leases[lease.id] = lease
        local okTimer, timerId = pcall(function()
            return timerProxy:AddTimerTask(duration, function()
                ThreeStateTimeStop.Release(lease, true)
            end)
        end)
        timerId = tonumber(timerId) or 0
        if not okTimer or timerId <= 0 then
            group.leases[lease.id] = nil
            lease.active = false
            discardEmptyGroup(group)
            return nil, "recovery timer creation failed"
        end
        lease.timerId = timerId
        if not applyGroup(group, proxy) then
            ThreeStateTimeStop.Release(lease)
            return nil, "time-stop application failed"
        end
        return lease
    end

    ---@param lease table|nil
    ---@param timerElapsed boolean|nil
    function ThreeStateTimeStop.Release(lease, timerElapsed)
        if not lease or not lease.active then return end
        lease.active = false
        local group = lease.group
        group.leases[lease.id] = nil
        if not timerElapsed and lease.timerId and lease.timerId > 0 then
            pcall(function() lease.timerProxy:RemoveTimerTask(lease.timerId) end)
        end
        if not applyGroup(group, lease.requestProxy) then
            logWarning("failed to rebuild time-stop after release " .. tostring(lease.id))
        end
    end

    return ThreeStateTimeStop
end

local ThreeStateTimeStop = rawget(Base, "__ThreeStateTimeStop")
if ThreeStateTimeStop == nil then
    -- 兼容已有活跃租约的旧版热更新：只读已加载缓存，不 require 或读取工具文件。
    local cachedTimeStop = rawget(package.loaded, "Tools/ThreeStateTimeStop")
    if type(cachedTimeStop) == "table"
        and type(cachedTimeStop.Acquire) == "function"
        and type(cachedTimeStop.Release) == "function" then
        ThreeStateTimeStop = cachedTimeStop
    else
        ThreeStateTimeStop = CreateThreeStateTimeStop()
    end
    rawset(Base, "__ThreeStateTimeStop", ThreeStateTimeStop)
end
--#endregion
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
-- 闪避横移使用的向量类型；客户端走 Unity，服务端走 HaruMath。
-- 坐标使用API手册的Lua表结构 {x, y, z}，不引用Unity数学类型。

---@class XChar8511 : FightBase
---@field _armorBreakLaunchBuffer table
---@field _armorBreakLaunchPending table|false
---@field _armorBreakBuffNotified boolean 当前7000212是否已通知指挥官
---@field _guardPlayerLockUUID number
---@field _guardPlayerLockEnd number
---@field _guardPlayerDodgeLockEnd number
-- 8510（神经元）怪物脚本。
-- 战斗逻辑沿用 9903 那一套（仇恨 / 拼刀弹刀 / 破韧 / 连段护盾 / 反击计数），
-- 这里只按 Char_8020.lua 的组织方式做重排与注释补全，行为与旧版保持一致。
-- 生命周期改为重写 ScriptInit(isGainControl)：引擎 __BaseInit 会先调用 InitEventCallBackRegister，
-- 再调用 ScriptInit，所以事件注册里不要依赖下面这些运行变量。
local XChar8511 = XDlcScriptManager.RegCharScript(8511, "XChar8511", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local NpcCounterSuccessBroadcast = EWorldEvent.NpcCounterSuccessBroadcast
local Npc = ELuaEventTarget.Npc
local Haru20ParrySuccess = EFightLuaEvent.Haru20ParrySuccess
local IsClient = XMain.IsClient
local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local StatusSyncFight = CS.StatusSyncFight
local Error = XLog.Error
local max = math.max
local ENpcOperationKey = ENpcOperationKey
local tostring = tostring
local tonumber = tonumber
local ipairs = ipairs
local format = string.format

--#region 技能CD结构表（自动从状态树“主动行为 -> 技能”抽取，方便打开 Lua 直接查看）
-- 字段顺序：技能序号 / 技能类型 / 状态树技能节点名 / 技能ID / StateGuid / CD
-- 说明：cd 是手填默认 CD；8500999 测试 Buff 只覆盖运行时 CD，不改这里的手填值。
local SKILL_CD_TEST_BUFF_ID = 8500999
local SKILL_CD_TEST_DISABLED_CD = 999
local SKILL_CD_TEST_POLL_INTERVAL = 0.1
-- 每只怪物首次初始化时独立随机等待；只限制Lua CD/攻击Note，不直接控制动作或状态树。
local SKILL_CD_STARTUP_DELAY_MIN = 1
local SKILL_CD_STARTUP_DELAY_MAX = 5
-- 技能 CD / BattleCD 由 Lua 通过 NPC Note Int 驱动：1=可用，0=冷却/禁止。
-- 状态树只读取这些 Note，不再读取同名状态树内部 Bool 黑板。
local SKILL_CD_ATTACK_COMMAND_NOTE_KEY = 851099001
local SKILL_CD_MANAGED_TYPES = {
    ["近距离技能"] = true,
    ["远距离技能"] = true,
    ["必杀"] = true,
}
local SKILL_CD_ALL_NOTE_KEYS = {
    [851099101] = true,
    [851099102] = true,
    [851099103] = true,
    [851099104] = true,
    [851099105] = true,
    [851099106] = true,
}
local SUPER_HARD_SKILL_CD_BUFF_ID = 8500601
local SUPER_HARD_SKILL_CD_CHECK_DURATION = 1.0
local SPECIAL_MODE_DUMMY_BUFF_ID = 8500602
local SPECIAL_MODE_ROTATE_SKILL_BUFF_ID = 8500603
local SPECIAL_MODE_THREE_STATE_BUFF_ID = 8500604
local SPECIAL_MODE_NORMAL = 1
local SPECIAL_MODE_DUMMY = 2
local SPECIAL_MODE_ROTATE_SKILL = 3
local SPECIAL_MODE_THREE_STATE = 4
local SPECIAL_MODE_ROTATE_SKILL_CD = 99.0
local SPECIAL_MODE_ROTATE_BATTLE_CD = 6.0
local SPECIAL_MODE_ROTATE_WAIT_TIMEOUT = 1.0
local NORMAL_SKILL_CD_CONFIG = {

    [1] = { skillType = "近距离技能", stateName = "普攻", actionId = 8510002, stateGuid = 851100035, BattleCD = 11.0, switchName = "近战1", noteKey = 851099101, skillcd = 18.0, skillStrength = 1},
    [2] = { skillType = "近距离技能", stateName = "三连", actionId = 8510004, stateGuid = 851100036, BattleCD = 11.0, switchName = "近战2", noteKey = 851099102, skillcd = 11.0, skillStrength = 1},
    [3] = { skillType = "远距离技能", stateName = "飞天攻击", actionId = 8510003, stateGuid = 851100038, BattleCD = 11.0, switchName = "远程1", noteKey = 851099103, skillcd = 23.0, skillStrength = 0},
    [4] = { skillType = "远距离技能", stateName = "远程攻击", actionId = 8510001, stateGuid = 851100041, BattleCD = 11.0, switchName = "远程2", noteKey = 851099104, skillcd = 13.0, skillStrength = 1},
    [5] = { skillType = "远距离技能", stateName = "强化远程攻击", actionId = 8510005, stateGuid = 851100037, BattleCD = 11.0, switchName = "远程3", noteKey = 851099105, skillcd = 13.0, skillStrength = 0},
    [6] = { skillType = "必杀", stateName = "吼叫", actionId = 8510006, stateGuid = 851100043, BattleCD = 13.0, switchName = "必杀1", noteKey = 851099106, skillcd = 1002.0, skillStrength = 0},
}
local SUPER_HARD_SKILL_CD_CONFIG = {

    [1] = { skillType = "近距离技能", stateName = "普攻", actionId = 8510002, stateGuid = 851100035, BattleCD = 11.0, switchName = "近战1", noteKey = 851099101, skillcd = 38.0, skillStrength = 1},
    [2] = { skillType = "近距离技能", stateName = "三连", actionId = 8510004, stateGuid = 851100036, BattleCD = 11.0, switchName = "近战2", noteKey = 851099102, skillcd = 31.0, skillStrength = 1},
    [3] = { skillType = "远距离技能", stateName = "飞天攻击", actionId = 8510003, stateGuid = 851100038, BattleCD = 11.0, switchName = "远程1", noteKey = 851099103, skillcd = 23.0, skillStrength = 0},
    [4] = { skillType = "远距离技能", stateName = "远程攻击", actionId = 8510001, stateGuid = 851100041, BattleCD = 11.0, switchName = "远程2", noteKey = 851099104, skillcd = 33.0, skillStrength = 1},
    [5] = { skillType = "远距离技能", stateName = "强化远程攻击", actionId = 8510005, stateGuid = 851100037, BattleCD = 11.0, switchName = "远程3", noteKey = 851099105, skillcd = 13.0, skillStrength = 0},
    [6] = { skillType = "必杀", stateName = "吼叫", actionId = 8510006, stateGuid = 851100043, BattleCD = 13.0, switchName = "必杀1", noteKey = 851099106, skillcd = 1002.0, skillStrength = 0},
}

--#endregion

--#region 配置常量

-- 本脚本五份防护Flag的持久所有权账本。怪物NpcNote随BehaviorComponent序列化。
-- 只记本模块自己的份额，不读取或归零NPC总计数；旧版本无此账本时不能推断所有权。
local THREE_STATE_OWNED_FLAG_NOTE_KEY = 851099900
local THREE_STATE_OWNED_FLAG_ENTRIES = {
    { key = "guard_armor", bit = 1, flag = ENpcFlag.SuperArmor50 },
    { key = "guard_immune", bit = 2, flag = ENpcFlag.ImmuneDamage },
    { key = "dodge_armor", bit = 4, flag = ENpcFlag.SuperArmor50 },
    { key = "dodge_immune", bit = 8, flag = ENpcFlag.ImmuneDamage },
    { key = "armor_armor", bit = 16, flag = ENpcFlag.SuperArmor50 },
    { key = "guard_hit_immune", bit = 32, flag = ENpcFlag.Invincible },
}
-- ---------- 动作 / 技能 ----------
-- 连段主技能动作，护盾保护（NpcChangeProtector）逻辑挂在它上面。
local COMBO_SKILL_ACTION_ID = 8510001
-- 目标选取技能动作：释放结束后给本次目标补 SKILL_TARGET_MAGIC_ID。
local TARGET_MAGIC_SKILL_ACTION_ID = 8510006
-- 目标标记 Magic（挂在玩家身上，供选目标 / 仇恨表现使用）。
local SKILL_TARGET_MAGIC_ID = 8500349

-- ---------- 连段护盾 ----------
-- 连段过程中护盾被打掉时施加的标记 Magic。
local SHIELD_BREAK_MAGIC_ID = 8500338

-- ---------- 破韧 ----------
-- 破韧扣减通道 Magic：收到它即视为一次破韧扣减。
local BREAK_GAUGE_DEDUCT_MAGIC_ID = 8500334
-- 默认破韧扣减量（重拼刀走这个值）。
local BREAK_GAUGE_DEDUCT_VALUE = 937
-- 轻拼刀 / 被弹刀时的较小破韧扣减量。
local LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_VALUE = 450
-- 破韧后给攻击者 / 自己的通用标记 Magic（8500310，全组共用的顿帧表现）。
local BROKEN_ATTACKER_MAGIC_ID = 8500310
local BROKEN_SELF_MAGIC_ID = 8500310

-- ---------- 破韧：与 8025 对齐的通用破韧标记（通用表 MagicA / BuffA，全组共用） ----------
-- 破韧通知：Magic 100052100 = SetNpcPoiseBreakAtkTarget，给角色侧通告当前"可破韧追击"的目标。
local NORMAL_BREAK_NOTIFY_MAGIC_ID = 1000521
-- 破韧标记：该 buff 没有配 Magic，仅作"破韧中"的标记使用。
local NORMAL_BREAK_STATE_MARK_MAGIC_ID = 1000523
-- 通用瘫痪：Magic 100052400 = SetNpcParalysis 1|Stun|0|0|0，让怪物进入 Stun 瘫痪。
-- 注意该 buff 的 Duration = -1（不会自然过期），进入/退出必须显式施加与移除。
local NORMAL_BREAK_PARALYSIS_MAGIC_ID = 1000524

-- ---------- 弹刀 / 拼刀（通用模块接管开关）----------
-- ★ 本脚本旧的弹刀/拼刀判定逻辑开关：
--   false = 暂不执行本文件的旧弹刀/拼刀分支；普通弹刀待接入自身处理。
--   true  = 沿用本文件内的旧逻辑（一键回滚用，旧代码全部保留在下面对应分支里）
local ENABLE_LUA_PARRY = false
-- 模块接管期间的对照日志（排查用，平时关）
local ENABLE_PARRY_LOG = false
-- 普通技能弹刀不再挂载独立 Buff 主控；后续接入自身事件处理。

-- 拼刀主控模块 Buff Id（Buff_8500209.lua：拼刀轻/重标记 + 削韧）
local WRESTLE_MODULE_BUFF_ID = 8500209

-- ---------- 拼刀 / 弹刀 ----------
-- 弹刀反馈用的发射器与子弹模板。
local COUNTER_MISSILE_LAUNCH_ID = 8500126
local COUNTER_MISSILE_ID = 8500210
-- 轻拼刀 / 被弹刀时给双方施加的 Magic 列表。
local LIGHT_COUNTER_MAGIC_IDS = {
    8500329,
    8500306,
}
-- 重拼刀时给双方施加的 Magic 列表。
local HEAVY_COUNTER_SHARED_MAGIC_IDS = {
    8500306,
}

-- ---------- 仇恨 ----------
-- 选中最近玩家时使用的仇恨比例 / 仇恨值。
local DEFAULT_THREAT_RATIO = 100
local DEFAULT_THREAT_VALUE = 1000
-- 仇恨目标兜底重试间隔（当前实验：主流程里已暂停轮询）。
local THREAT_TARGET_RETRY_INTERVAL = 0.5
-- 开场上给每个玩家增加的初始仇恨值。
local INITIAL_PLAYER_THREAT_VALUE = 1
-- 仇恨来源 Magic：身上有它才刷新“仇恨目标 Magic”。
local THREAT_TRIGGER_SOURCE_MAGIC_ID = 105257
-- 仇恨目标 Magic：给当前最高仇恨目标施加。
local THREAT_TARGET_MAGIC_ID = 8500349

-- ---------- 反击计数 ----------
-- 反击计数初值 / 触发阈值 / 每次受击增量 / 无受击归零间隔。
local COUNTER_INITIAL_VALUE = 0
local COUNTER_VALUE_THRESHOLD = 100
local COUNTER_VALUE_PER_HIT = 10
local COUNTER_VALUE_RESET_INTERVAL = 1.2
-- 计数满时触发的 Magic。
local COUNTER_TRIGGER_MAGIC_ID = 8500348

-- ---------- 其他一次性表现 ----------
-- FullChain 结算结束时施加的 Magic。
local FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID = 8500351
-- 出生动作期间播放一次的表现 Magic。
local BORN_EFFECT_MAGIC_ID = 8500344

-- 8510临时死亡表现：从NpcDie（死亡动画已开始）计时，跟随NPC自身时缓。
local DEATH_PROTOTYPE_DELAY = 1                 -- 死亡动画开始后第1秒开始渐隐并施加死亡效果Buff
local DEATH_PROTOTYPE_FADE_DURATION = 1.0         -- 渐隐持续1秒：死亡后第2秒完全消失
local DEATH_PROTOTYPE_EFFECT_BUFF_ID = 8500527 -- 矮小型怪物死亡效果Buff；由Buff表控制挂点、尺寸和寿命。

-- 三状态准备回到攻击节点的通行标记。
-- 格挡/闪避/霸体开始攻击或收尾时施加，供状态树退出三状态并跳转到 0035。
local THREE_STATE_ATTACK_READY_BUFF_ID = 8500010

-- 格挡接管：红球进入状态2后，由本 Lua 运行格挡流程。
local GUARD_TAKEOVER_BUFF_ID = 8500000 -- Buff：红球激活后由 Char 自己施加的格挡接管标记
local GUARD_START_ACTION_ID = 8500000 -- 动作：格挡起手
local GUARD_RED_ACTION_ID = 8500004 -- 动作：红光阶段
local GUARD_PARRY_ACTION_ID = 8500003 -- 动作：窗口命中后的弹刀 Blockparry；注意同号 Buff 8500003 是身体描边特效
local GUARD_BLOCK_BUFF_ID = 8500001 -- Buff：格挡特殊状态
local GUARD_BODY_EFFECT_BUFF_ID = 8500003 -- Buff：格挡身体特效
local GUARD_RED_LIGHT_BUFF_ID = 8500015 -- Buff：红光提示特效
local GUARD_ATTACK_READY_BUFF_ID = 8500010 -- Buff：开始攻击 / 跳出格挡标记
local COMMANDER_PT_REWARD_MAGIC_ID = 7000095 -- 1级效果：打断/三状态死亡3次，普通死亡1次。
local GUARD_SUPER_ARMOR_FLAG = ENpcFlag.SuperArmor50 -- NpcState：霸体50
local GUARD_IMMUNE_DAMAGE_FLAG = ENpcFlag.ImmuneDamage -- NpcState：免疫伤害
local GUARD_RED_ATTACK_DETECT_MISSILE_ID = 8500001 -- 子弹：格挡护盾亮起后挂在自己身上的红攻检测子弹
local GUARD_RED_ATTACK_DETECT_MISSILE_LAUNCH_ID = 8500001 -- 发射器：与检测子弹同号
local GUARD_RED_ATTACK_TAG = EGameplayTag.Missile_Haru2_Commander_RedAttack -- Tag：红攻检测
local GUARD_RED_ATTACK_BREAK_MAGIC_ID = 7100145 -- 红球攻击打出格挡：攻击方对自己施加的效果
local GUARD_DURATION = 8.0
local GUARD_RED_DELAY = 0.4
local GUARD_WINDOW_DURATION = 2.0
local GUARD_PARRY_ACTION_FALLBACK_DURATION = 0.7
-- 现有指挥官动作7000087绑定Attack98，允许闪避打断；不再发送无接收端的专用事件。
-- 对玩家NPC计数，8510和8511重叠弹刀只在最后一份释放后解除本来源的锁。
-- 同号Note分属不同NPC：玩家的Int记录持有数量，怪物的Float记录本宿主的闪避解锁时间。
-- 玩家Int Note 851099905～907保存闪避组动作原优先级，851099908标记本次已临时提升；两种怪物共用，最后一份总锁归还时恢复。
-- DodgeActionIds为闪避打断清单；下方数字索引仍仅列非闪避锁键，ipairs遍历不会锁住该字段。
-- 数字索引仅列非闪避锁键；命名字段保存本轮共用配置，ipairs锁键遍历不读取它们。
-- 玩家Int Note 851099905～907保存闪避组原优先级，851099908标记临时提升，最后一份总锁结束后恢复。
local GUARD_PLAYER_LOCK_KEYS = {
    ParryActionId = 7000087,
    LockDuration = 1.5,
    DodgeLockDuration = 0.8,
    LockCountNoteKey = 851099901,
    LockTargetNoteKey = 851099902,
    LockEndNoteKey = 851099903,
    DodgeLockNoteKey = 851099904,
    GuardHitImmuneFlag = ENpcFlag.Invincible,
    GuardRedTriggerMissileId = 8500212,
    ArmorBreakMissileId = 700007301,
    ArmorBreakBuffId = 7000212,
    ArmorBreakCommanderBuffId = 7000213,
    ArmorBreakHitConfigId = 700000302,
    ArmorHitMoveDirection = { x = 0, y = 0 },
    RedBreakEffectName = "FxTongyonBreakRuodianRed",
    BlueBreakEffectName = "FxTongyonBreakRuodianblue",
    YellowBreakEffectName = "FxTongyonBreakRuodianJinse",
    DodgeActionIds = { 7000061, 7000042, 7000063 },
    ENpcOperationKey.Attack, ENpcOperationKey.Jump, ENpcOperationKey.ExSkill, ENpcOperationKey.Red, ENpcOperationKey.Yellow, ENpcOperationKey.Blue, ENpcOperationKey.Focus,
    ENpcOperationKey.Item1, ENpcOperationKey.Item2, ENpcOperationKey.Item3, ENpcOperationKey.Item4, ENpcOperationKey.Interact, ENpcOperationKey.Spear,
    ENpcOperationKey.Ball1, ENpcOperationKey.Ball2, ENpcOperationKey.Ball3, ENpcOperationKey.Ball4, ENpcOperationKey.Ball5, ENpcOperationKey.Ball6,
    ENpcOperationKey.Ball7, ENpcOperationKey.Ball8, ENpcOperationKey.Ball9, ENpcOperationKey.Ball10, ENpcOperationKey.Ball11, ENpcOperationKey.Ball12,
    ENpcOperationKey.MoveForward, ENpcOperationKey.MoveBack, ENpcOperationKey.MoveLeft, ENpcOperationKey.MoveRight, ENpcOperationKey.Move, ENpcOperationKey.SwitchSprint, ENpcOperationKey.SwitchWalk,
    ENpcOperationKey.SwitchNpc1, ENpcOperationKey.SwitchNpc2, ENpcOperationKey.SwitchNpc3, ENpcOperationKey.SwitchNpc4, ENpcOperationKey.SwitchNpc5, ENpcOperationKey.SwitchNpc6,
    ENpcOperationKey.ComboAttack, ENpcOperationKey.Haru2BreakPursuitStartSkill, ENpcOperationKey.Haru2PowerTimeStartSkill, ENpcOperationKey.SpecialSkill1, ENpcOperationKey.PartLockRoulette,
}
local GUARD_ARM_DELAY = 0.5
-- 护盾首次创建失败后，每0.2秒补试一次，最多重试1秒；窗口开启或退出立即取消。
local GUARD_SHIELD_RETRY_INTERVAL = 0.2
local GUARD_SHIELD_RETRY_DURATION = 1.0
local GUARD_HIT_REDUCE_TIME = 1.0
local GUARD_HIT_CD = 0.1
local GUARD_RED_STATE_WAIT = 1
local GUARD_RED_STATE_START = 2
local GUARD_RED_STATE_BATTLE = 3
local GUARD_RED_STATE_SKILL = 4
local BALL_COLOR_RED = 1
local BALL_STATE_INACTIVE = 1
local BALL_STATE_ACTIVE = 2
local BALL_STATE_GRAY = 4
local SIGNAL_BALL_BUFF_SYNC_INTERVAL = 1.0
local BALL_SLOT_MAX_COUNT = 6

-- 闪避接管：蓝球进入状态2后，由本 Lua 运行闪避流程。
local DODGE_TAKEOVER_BUFF_ID = 8500030 -- Buff：蓝球激活后由 Char 自己施加 / 或外部施加的闪避接管标记
local DODGE_START_ACTION_ID = 8500030 -- 动作：闪避起手
local DODGE_LOOP_ACTION_ID = 8500031 -- 动作：闪避循环
local DODGE_LOOP_FORCE_DELAY = 1.5 -- 闪避模块开始 1.5 秒后强制接续循环动作 8500031
local DODGE_BLUE_ACTION_ID = 8500034 -- 动作：蓝光阶段
local DODGE_COUNTER_ACTION_ID = 8500033 -- 动作：蓝光窗口内受击后的闪避反击；注意同号 Buff 8500033 是身体特效
local DODGE_BODY_EFFECT_BUFF_ID = 8500033 -- Buff：闪避身体特效
local DODGE_BLUE_LIGHT_BUFF_ID = 8500046 -- Buff：蓝光提示特效
local DODGE_WINDOW_MARK_BUFF_ID = 8500010 -- Buff：蓝光后窗口标记
local DODGE_TIME_STOP_SCALE = 0.1 -- 闪避窗口成功后的主动时缓倍率
local DODGE_TIME_STOP_DURATION = 1.5 -- 闪避窗口成功后的主动时缓持续时间
local DODGE_BLUE_ATTACK_DETECT_MISSILE_ID = 8500002 -- 子弹：闪避 0.5s 后挂在自己身上的蓝攻检测子弹
local DODGE_BLUE_ATTACK_DETECT_MISSILE_LAUNCH_ID = 8500001 -- 发射器：8500 通用自身挂点发射器；8500002 当前没有同号发射器
local DODGE_BLUE_ATTACK_TAG = EGameplayTag.Missile_Haru2_Commander_BlueAttack -- Tag：蓝攻检测
local DODGE_BLUE_ATTACK_MAGIC_BY_MISSILE_ID = {
    [700001001] = 7100146,
    [700001002] = 7100147,
}
local DODGE_SUPER_ARMOR_FLAG = ENpcFlag.SuperArmor50 -- NpcState：闪避期间霸体
local DODGE_IMMUNE_DAMAGE_FLAG = ENpcFlag.ImmuneDamage -- NpcState：闪避期间无敌
local DODGE_DURATION = 8.0
local DODGE_BLUE_DELAY = 0.4
local DODGE_WINDOW_DURATION = 2.0
local DODGE_WINDOW_ACTION_FALLBACK_DURATION = 1.0
local DODGE_ARM_DELAY = 0.5
local DODGE_HIT_REDUCE_TIME = 1.0
local DODGE_HIT_CD = 0.25
local DODGE_DASH_DISTANCE = 3.0
-- 超算反击落点：目标自身朝向的左侧1.5米，局部-X为左侧。
local DODGE_COUNTER_LEFT_DISTANCE = 1.5
local DODGE_TIME_STOP_RANGE = 15.0
local BALL_COLOR_BLUE = 2

-- ---------- 霸体接管 ----------
local ARMOR_TAKEOVER_BUFF_ID = 8500060 -- Buff：黄球激活后由 Char 自己施加 / 或外部施加的霸体接管标记
local ARMOR_START_ACTION_ID = 8500060 -- 动作：霸体起手
local ARMOR_LOOP_ACTION_ID = 8500061 -- 动作：霸体循环
local ARMOR_LOOP_BUFF_ID = 8500061 -- Buff：霸体循环状态
local ARMOR_BODY_EFFECT_BUFF_ID = 8500063 -- Buff：霸体身体特效
local ARMOR_STATE_BUFF_ID = 8500064 -- Buff：霸体状态
local ARMOR_MODEL_SCALE_BUFF_ID = 8500067 -- Buff：霸体流程开始时模型放大
local ARMOR_WINDOW_MARK_BUFF_ID = 8500010 -- Buff：霸体结束后交给状态树使用技能
local GUARD_EXIT_CLEANUP_BUFF_ID = 8500011 -- Buff：格挡退出；状态树投放后 Lua 清理 RedTime
local DODGE_EXIT_CLEANUP_BUFF_ID = 8500012 -- Buff：闪避退出；状态树投放后 Lua 清理 BlueTime
local ARMOR_EXIT_CLEANUP_BUFF_ID = 8500013 -- Buff：霸体退出；状态树投放后 Lua 清理 YellowTime
local ARMOR_SUPER_ARMOR_FLAG = ENpcFlag.SuperArmor50 -- NpcState：霸体50，由 Char 直接添加/移除，避免 Buff 链路误清
local ARMOR_READY_DELAY = 1.5 -- 8500060 起手后 1.5 秒强制切 8500061
local ARMOR_ATTACK_READY_DELAY = 2.0 -- 进入霸体状态后 2 秒投放 8500010
local ARMOR_HIT_CD = 0.1
-- 指挥官精防黄光通知弹命中后打破霸体，仅8510先接入。

local BALL_COLOR_YELLOW = 3

--#region 三状态效果Buff（矮小型怪物）
-- 这里只映射护盾、受击、破碎效果；三状态身体描边Buff保持原逻辑。
-- 挂点、跟随、位置、旋转、缩放及寿命由对应Buff配置负责。
-- 每次触发先移除同Kind旧实例，再施加同号AddBuff Magic，保证重建而非叠层。
local THREE_STATE_FX_CONFIG = {
    guard_shield = { owner = BALL_COLOR_RED, buffId = 8500521 }, -- 格挡护盾
    guard_hit = { owner = BALL_COLOR_RED, buffId = 8500522 }, -- 格挡盾牌受击
    guard_break = { owner = BALL_COLOR_RED, buffId = 8500523 }, -- 格挡护盾破碎
    dodge_hit_large = { owner = BALL_COLOR_BLUE, buffId = 8500524 }, -- 闪避受击大
    dodge_hit_small = { owner = BALL_COLOR_BLUE, buffId = 8500525 }, -- 闪避受击小
    armor_hit = { owner = BALL_COLOR_YELLOW, buffId = 8500526 }, -- 霸体受击
}
--#endregion

local SIGNAL_BALL_BUFF_RULES = {
    { BuffId = 8500611, Colors = { BALL_COLOR_RED, BALL_COLOR_BLUE, BALL_COLOR_YELLOW } },
    { BuffId = 8500612, Colors = { BALL_COLOR_RED, BALL_COLOR_BLUE } },
    { BuffId = 8500613, Colors = { BALL_COLOR_BLUE, BALL_COLOR_YELLOW } },
    { BuffId = 8500614, Colors = { BALL_COLOR_RED, BALL_COLOR_YELLOW } },
    { BuffId = GUARD_TAKEOVER_BUFF_ID, Colors = { BALL_COLOR_RED } },
    { BuffId = DODGE_TAKEOVER_BUFF_ID, Colors = { BALL_COLOR_BLUE } },
    { BuffId = ARMOR_TAKEOVER_BUFF_ID, Colors = { BALL_COLOR_YELLOW } },
    { BuffId = 8500621, Colors = { BALL_COLOR_RED } },
    { BuffId = 8500622, Colors = { BALL_COLOR_BLUE } },
    { BuffId = 8500623, Colors = { BALL_COLOR_YELLOW } },
}
local SIGNAL_BALL_GRAY_BUFF_ID = 8500624






-- 破韧事件快照：专门给“Npc破韧前 / Npc恢复韧性后”查状态树跳转用。
-- 打印当前动作、韧性状态、韧性值、破韧标记与瘫痪 Buff，方便确认事件触发时机。
local function BuildBreakEventSnapshot(self, eventName, launcherUUID, targetUUID, magicId)
    local currentActionText = "nil"
    local okAction, hasCurrentAction, currentActionId = pcall(function()
        return self._proxy:TryGetCurrentAction(self._uuid)
    end)
    if okAction and hasCurrentAction then
        currentActionText = tostring(currentActionId)
    elseif not okAction then
        currentActionText = "query_failed"
    end

    local breakGaugeText = "query_failed"
    local okGauge, currentBreakGauge, maxBreakGauge = pcall(function()
        return self._proxy:GetNpcBreakGauge(self._uuid)
    end)
    if okGauge then
        breakGaugeText = tostring(currentBreakGauge) .. "/" .. tostring(maxBreakGauge)
    end

    local breakStateText = "query_failed"
    local okState, breakState = pcall(function()
        return self._proxy:GetNpcBreakState(self._uuid)
    end)
    if okState then
        breakStateText = tostring(breakState)
    end

    local inBrokenText = "query_failed"
    local okInBroken, inBroken = pcall(function()
        return self._proxy:GetNpcInBrokenState(self._uuid)
    end)
    if okInBroken then
        inBrokenText = tostring(inBroken)
    end

    local inBreakText = "query_failed"
    local okInBreak, inBreak = pcall(function()
        return self._proxy:GetNpcInBreakState(self._uuid)
    end)
    if okInBreak then
        inBreakText = tostring(inBreak)
    end

    local markCountText = "query_failed"
    local okMarkCount, markCount = pcall(function()
        return self._proxy:GetBuffCountByKind(self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID)
    end)
    if okMarkCount then
        markCountText = tostring(markCount)
    end

    local paralysisCountText = "query_failed"
    local okParalysisCount, paralysisCount = pcall(function()
        return self._proxy:GetBuffCountByKind(self._uuid, NORMAL_BREAK_PARALYSIS_MAGIC_ID)
    end)
    if okParalysisCount then
        paralysisCountText = tostring(paralysisCount)
    end

    return eventName
        .. "; self=" .. tostring(self._uuid)
        .. "; launcher=" .. tostring(launcherUUID)
        .. "; target=" .. tostring(targetUUID)
        .. "; magic=" .. tostring(magicId)
        .. "; action=" .. currentActionText
        .. "; breakGauge=" .. breakGaugeText
        .. "; breakState=" .. breakStateText
        .. "; inBroken=" .. inBrokenText
        .. "; inBreak=" .. inBreakText
        .. "; buff1000523=" .. markCountText
        .. "; buff1000524=" .. paralysisCountText
end


--#endregion

--#region 主流程：生命周期 / 事件入口 / 每帧

---@param proxy XDlcCSharpFuncs
function XChar8511:Ctor(proxy)
    Base.Ctor(self, proxy)
    -- 构造期就把运行字段准备好，避免后续任何入口读到 nil。
    self:InitRuntimeValue()
end

-- 初始化入口：引擎 entry 是基类 Init() -> _BaseInit()（内部已调用 InitEventCallBackRegister）-> ScriptInit(false)。
-- 注意 GainControl() 也会再走一次 ScriptInit(true)，因此这里的逻辑要能重复执行。
---@param isGainControl boolean 是否由玩家接管视角时触发
function XChar8511:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 初始化时开启自身1号部位配置组；组内需要关联弱点的Part和骨骼配置。
    -- 最后一个1为全部打开，0为全部关闭，2为按组内配置项的操作执行。
    self._proxy:PartConfigGroupOperateNpcOptimise(self._uuid, 1, 1)

    -- Lua重建时领回自己的未到期锁，不重复增加计数；旧版没有闪避Note时视为未持有闪避锁。
    if self._guardPlayerLockUUID == 0 then
        self._guardPlayerLockUUID = self._proxy:GetNpcNoteInt(self._uuid, GUARD_PLAYER_LOCK_KEYS.LockTargetNoteKey)
        self._guardPlayerLockEnd = self._proxy:GetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_KEYS.LockEndNoteKey)
        self._guardPlayerDodgeLockEnd = self._proxy:GetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey)
    end
    self:UpdateGuardPlayerLock()
    local ownedFlagsRestored = self:_RestoreThreeStateOwnedFlags()
    if isGainControl and ownedFlagsRestored then
        self:_ResetThreeStateLifecycleForRestart("control gained")
    end

    -- 弹刀 / 拼刀：挂载通用模块（幂等；仅在旧逻辑关闭时挂载）
    self:_MountParryModules()

    -- 仇恨实验：暂停开局选择最近玩家，改为给场上所有玩家各增加 1 点仇恨。
    -- self:_SetNearestPlayerAsThreatTarget()
    for _, npcUUID in pairs(self._proxy:GetPlayerNpcList()) do
        self:_AddInitialPlayerThreat(npcUUID)
    end

    self:_EnsureSkillCdNpcNotes()
    -- 等待期只关闭Note；重复ScriptInit不会重新随机或重启计时。
    if self:_UpdateSkillCdStartupDelay() then
        self:_TryEnableSuperHardSkillCd("ScriptInit")
        self:_RefreshSkillCdRuntimeByTestBuff(true)
        self:_RefreshSpecialMode("ScriptInit")
    end
end

-- 事件注册入口：_BaseInit() 内调用，早于 ScriptInit，因此这里不要依赖运行变量。
function XChar8511:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    -- 连段护盾：连段动作期间护盾值变化，用于判断护盾是否被打掉。
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeProtector)
    -- 破韧扣减是通过 Magic 通道触发的，需要在加 Buff 事件里识别。
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    -- 三状态普通技能结束由状态树用 8500011/8500012/8500013 覆盖清理 000/030/060/010；Lua 监听退出 Buff 添加后只做本状态清理。
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
    -- 破韧完成：给攻击者和自己补标记 Magic。
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    -- 破韧开始（对齐 8025）：进入破韧的瞬间施加"破韧通知 / 破韧标记 / 通用瘫痪"。
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenBefore)
    -- 韧性恢复开始 / 结束（对齐 8025）：分两步移除破韧期间的标记与瘫痪。
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
    -- 技能动作启动：记录实际Cast并给本次目标补目标标记 Magic。
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    -- 受击开始：驱动反击计数累加。
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
    -- 红蓝检测器使用真实子弹对撞；不使用NPC命中或旧拼刀代替。
    self._proxy:RegisterEvent(EWorldEvent.MissileEnterMissileTrigger)
    self._proxy:RegisterEvent(EWorldEvent.OnMissileColliderNpc)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    -- Lua任务由引擎向自身UUID派发。
    self._proxy:RegisterEventByTarget(EWorldEvent.StateTreeTask, self._uuid)
    -- FullChain 结算结束：施加一次性表现 Magic。
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    -- 死亡动画开始后计时；不从可能提前出现的Dying状态计时。
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    -- 在Dying/死亡清Buff之前记住奖励类别，避免三状态死亡被算成普通死亡。
    self._proxy:RegisterEvent(EWorldEvent.NpcGoingDie)
    -- 复活：给复活的玩家补初始仇恨。
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
    -- 弹刀 / 拼刀判定前：按 Tag 分流轻/重反馈，只监听挂在自己身上的这次判定。
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcBeforeTriggerCounter, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAfterTriggerCounter, self._uuid)
    -- 引擎确认弹刀成功后的全局广播：用于补发公共Lua弹刀成功事件。
    self._proxy:RegisterEvent(NpcCounterSuccessBroadcast)

    -- 开破韧条：放在事件注册阶段，保证首个事件到达前破韧系统已经启用。
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
    self:_UpdateCommanderPtHitListener()
end
-- 每帧逻辑：出生表现 / 反击计数归零 / 仇恨目标 Magic / 连段护盾状态。
---@param dt number @ delta time
function XChar8511:Update(dt)
    self:UpdateGuardPlayerLock()
    local okDead, dead = pcall(function() return self._proxy:IsNpcDead(self._uuid) end)
    if okDead and dead then
        self:ReleaseGuardPlayerLock()
        self._armorBreakLaunchPending = false
        self:_CaptureCommanderDeathReward()
        self:_ClearThreeStateFx()
        self:_FlushCommanderInterruptionRewards()
        -- 死亡表现先推进，避免既有三状态清理异常阻塞临时演出。
        self:_UpdateDeathPrototype()
        self._threeStateDead = true
        self._threeStateCyclePendingColor = nil
        self._threeStateStartupRetryColor = nil
        self:_RequestThreeStateTreeExit()
        if self:_IsThreeStateModuleRunning() then
            self:_FinishGuardTakeover("npc died")
            self:_FinishDodgeTakeover("npc died")
            self:_FinishArmorTakeover("npc died")
        end
        self:_RetryPendingThreeStateCleanup()
        return
    end
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self:_UpdateCommanderPtHitListener()
    self:_FlushCommanderInterruptionRewards()
    self:_RetryPendingThreeStateCleanup()
    self:_UpdateArmorBreakLaunch()
    self:_UpdateBornEffect()
    self:_UpdateCounterValue(dt)
    self:_UpdateThreatTargetMagic()
    -- 到期后才进入原CD读取/轮询/计时流程；等待不占用任何技能的正常CD。
    if self:_UpdateSkillCdStartupDelay() then
        self:_UpdateSkillCdTestBuff(dt)
        self:_UpdateSuperHardSkillCdCheck(dt)
        self:_UpdateSpecialMode()
        self:_UpdateSkillCdActionStart()
        self:_UpdateSkillCdNpcNoteTimers(dt)
    end
    self:_PublishThreeStateModeNotes()
    self:_PollThreeStateExitBuffs()
    self:_UpdateThreeStateStartupRetries()
    self:_UpdateSignalBallBuffRules(dt)

    self:_UpdateComboSkillState()


    -- 三状态通用模块只做“未激活球 -> Buff”准备；Red/Blue/Yellow 模块入口独立判断。
    self:_SyncThreeStateSignalBallsAndBuffs()
    self:_PublishThreeStateModeNotes()
    self:_TryEnterThreeStateModules()
    self:_UpdateThreeStateStartActions()
    -- 212只通知指挥官213，不在此处退出霸体；补查已有Buff并避免每帧重复施加。
    if self._proxy:CheckBuffByKind(self._uuid, GUARD_PLAYER_LOCK_KEYS.ArmorBreakBuffId) then
        self:TryNotifyCommanderByArmorBreakBuff()
    else
        self._armorBreakBuffNotified = false
    end
    self:_UpdateThreeStateBeHitCleanup()

    -- 格挡接管：仅红球激活触发；000/001由树播放，红光和弹刀由Lua强切。
    self:_UpdateGuardTakeover(dt)
    self:_UpdateThreeStateDetectMissileFollow()
    -- 闪避接管：仅蓝球激活触发；030由树播放，后续反馈和超算由Lua处理。
    self:_UpdateDodgeTakeover(dt)
    -- 霸体接管：仅黄球激活触发；Lua强切060/061，维持属性并等待013或被打出。
    self:_UpdateArmorTakeover(dt)
    -- 三状态期间如果真的进入受击主状态，说明被打穿/打断；按各状态规则清理残留。
    self:_UpdateThreeStateBeHitCleanup()

    -- 出生阶段可能暂时拿不到玩家/仇恨目标，这里每 0.5 秒补一次，避免状态树求值器拿到 uuid=0。
    self._threatTargetRetryTimer = self._threatTargetRetryTimer + dt
    if self._threatTargetRetryTimer >= THREAT_TARGET_RETRY_INTERVAL then
        self._threatTargetRetryTimer = 0
        self:_EnsureThreatTarget()
    end
end
-- 世界事件统一入口：基类已按 eventType 分发到各个 OnXxx 回调，这里保留给后续扩展。
---@param eventType number
---@param eventArgs userdata
function XChar8511:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

-- 脚本回收前的收尾：停移动、清战斗目标，避免残留目标影响下一轮。
function XChar8511:Terminate()
    self:ReleaseGuardPlayerLock()
    self._armorBreakLaunchPending = false
    self:_RestoreDummyMoveSpeed()
    self:_ClearThreeStateFx()
    self:_RemoveCommanderPtHitListener()
    -- 销毁不是死亡入口；仅结算销毁前已经确认的存活打断。
    self:_FlushCommanderInterruptionRewards(true)
    self._commanderInterruptionRewards = {}
    self._threeStateTerminated = true
    -- 取消尚未触发的死亡计时；已创建的公共特效由关卡管理，不在这里回收。
    self._deathPrototypeStartNpcTime = nil
    -- 效果Buff按状态清理；自然寿命及特效回收由Buff系统负责。
    self._threeStateCyclePendingColor = nil
    self._threeStateStartupRetryColor = nil
    self:_ReleaseDodgeTimeStopLease()
    -- 角色销毁时只回收子效果，不主动摘接管锁。
    self:_FinishGuardTakeover("Char terminated")
    self:_FinishDodgeTakeover("Char terminated")
    self:_FinishArmorTakeover("Char terminated")
    Base.Terminate(self)
    if self._uuid and self._uuid ~= 0 and self._proxy:CheckNpc(self._uuid) then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:RemoveFightTarget(self._uuid)
    end
end
--#endregion

--#region 初始化配置

-- 观察交互球是否处于指定状态。状态 1=未激活准备，状态 2=激活运行，状态 4=灰置。
---@param color number
---@param state number
---@return boolean
function XChar8511:_HasBallState(color, state)
    for ballIndex = 1, BALL_SLOT_MAX_COUNT do
        local ok, context = pcall(function()
            return self._proxy:GetBallSlotContext(ballIndex)
        end)
        if ok and context ~= nil
            and (tonumber(context.Color) or 0) == color
            and (tonumber(context.State) or 0) == state then
            return true
        end
    end
    return false
end

---@param color number
---@return boolean
function XChar8511:HasActiveSignalBall(color)
    return self:_HasBallState(color, BALL_STATE_ACTIVE)
end

---@param color number
---@return number
function XChar8511:FindSignalBallIndexByColor(color)
    for ballIndex = 1, BALL_SLOT_MAX_COUNT do
        local context = self._proxy:GetBallSlotContext(ballIndex)
        if context ~= nil and (tonumber(context.Color) or 0) == color then
            return tonumber(context.Index) or ballIndex
        end
    end
    return 0
end

---@param color number
---@return boolean
function XChar8511:_IsThreeStateModuleRunning()
    return self._guardActive == true or self._dodgeActive == true or self._armorActive == true
end

-- 退出时删除对应颜色的球并清理相关 Buff；不保留未激活的旧球。
---@param color number
function XChar8511:ClearSignalBallCycle(color)
    -- 删除会压缩球序号，倒序清理本色，保留其他颜色尚未进入的球。
    for ballIndex = BALL_SLOT_MAX_COUNT, 1, -1 do
        local context = self._proxy:GetBallSlotContext(ballIndex)
        if context ~= nil and (tonumber(context.Color) or 0) == color then
            self._proxy:DeleteBall(ballIndex)
        end
    end
    -- 消费本轮接管及补球来源，防止持续存在的 Buff 在下次同步中重新创建本色。
    for _, rule in ipairs(SIGNAL_BALL_BUFF_RULES) do
        for _, ruleColor in ipairs(rule.Colors) do
            if ruleColor == color then
                if self:_HasBuffByKindOrId(rule.BuffId) then
                    self._proxy:RemoveBuffByKindAndCount(self._uuid, rule.BuffId, 0)
                end
                break
            end
        end
    end
end

---@param color number
---@return boolean
function XChar8511:EnsureOneInactiveSignalBall(color)
    if not self:_CanPrepareSignalBall(color) or self:_HasBuffByKindOrId(SIGNAL_BALL_GRAY_BUFF_ID) then
        return false
    end
    -- 已进入状态的球保持激活，重复补球不能把它降为未激活。
    if self:HasActiveSignalBall(color) then
        return true
    end
    local index = self:FindSignalBallIndexByColor(color)
    if index == 0 then
        local result = self._proxy:AddBall(color, 1)
        if result <= 0 then
            XLog.Error("[8511][SignalBall] 创建未激活球失败；color=" .. tostring(color))
            return false
        end
        index = self:FindSignalBallIndexByColor(color)
    end
    if index == 0 or not self._proxy:SetBallSlotState(BALL_STATE_INACTIVE, index) then
        XLog.Error("[8511][SignalBall] 设置未激活球失败；color=" .. tostring(color) .. "；index=" .. tostring(index))
        return false
    end
    return true
end
function XChar8511:_SetAllSignalBallsGray()
    local changed = false
    for ballIndex = 1, BALL_SLOT_MAX_COUNT do
        local ok, context = pcall(function()
            return self._proxy:GetBallSlotContext(ballIndex)
        end)
        if ok and context ~= nil then
            local index = tonumber(context.Index) or ballIndex
            pcall(function()
                self._proxy:SetBallSlotState(BALL_STATE_GRAY, index)
            end)
            changed = true
        end
    end
    if IsDebug then
        Warning("[8511][SignalBall] set all signal balls gray; changed=" .. tostring(changed))
    end
end

---@param colors table
---@param reason string
function XChar8511:EnsureInactiveSignalBalls(colors, reason)
    if colors == nil then
        return
    end
    for _, color in ipairs(colors) do
        self:EnsureOneInactiveSignalBall(color)
    end
    if IsDebug then
        Warning("[8511][SignalBall] ensure inactive signal balls by " .. tostring(reason))
    end
end

---@param buffId number
---@param reason string
---@return boolean
function XChar8511:_ApplySignalBallBuffRule(buffId, reason)
    if buffId == SIGNAL_BALL_GRAY_BUFF_ID then
        if self:_IsSignalBallPreparationPaused() then return true end
        self:_SetAllSignalBallsGray()
        return true
    end

    for _, rule in ipairs(SIGNAL_BALL_BUFF_RULES) do
        if buffId == rule.BuffId then
            if self:_IsSignalBallPreparationPaused() then return true end
            self:EnsureInactiveSignalBalls(rule.Colors, reason .. " buff=" .. tostring(buffId))
            return true
        end
    end
    return false
end
---@param reason string
function XChar8511:_ApplySignalBallBuffRules(reason)
    if self:_IsSignalBallPreparationPaused() then return end
    if self:_HasBuffByKindOrId(SIGNAL_BALL_GRAY_BUFF_ID) then
        self:_SetAllSignalBallsGray()
        return
    end

    for _, rule in ipairs(SIGNAL_BALL_BUFF_RULES) do
        if self:_HasBuffByKindOrId(rule.BuffId) then
            self:EnsureInactiveSignalBalls(rule.Colors, reason .. " buff=" .. tostring(rule.BuffId))
        end
    end
end
---@param dt number
function XChar8511:_UpdateSignalBallBuffRules(dt)
    self._signalBallBuffSyncTimer = (self._signalBallBuffSyncTimer or 0) + dt
    if self._signalBallBuffSyncTimer < SIGNAL_BALL_BUFF_SYNC_INTERVAL then
        return
    end
    self._signalBallBuffSyncTimer = 0
    self:_ApplySignalBallBuffRules("poll")
end

---@param color number
---@param buffId number
function XChar8511:SyncInactiveSignalBallAndBuff(color, buffId)
    if not self:_CanPrepareSignalBall(color) or self:_HasBuffByKindOrId(SIGNAL_BALL_GRAY_BUFF_ID) then
        return
    end
    local index = self:FindSignalBallIndexByColor(color)
    if index == 0 then
        if not self:_HasBuffByKindOrId(buffId) or not self:EnsureOneInactiveSignalBall(color) then
            return
        end
        index = self:FindSignalBallIndexByColor(color)
    end
    local context = self._proxy:GetBallSlotContext(index)
    -- 只有未激活球准备三状态；激活球不重复准备，灰置球保持灰置。
    if context == nil or (tonumber(context.State) or 0) ~= BALL_STATE_INACTIVE then
        return
    end
    if not self:_HasBuffByKindOrId(buffId) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1, 0, 0)
    end
end


-- 三状态结束、准备回到攻击技能时施加的状态树通行标记。
---@param reason string
function XChar8511:_ApplyThreeStateAttackReadyBuff(reason)
    self._proxy:ApplyMagic(self._uuid, self._uuid, THREE_STATE_ATTACK_READY_BUFF_ID, 1)
    if IsDebug then
        Warning("[8511][SignalBall] apply attack-ready buff " .. tostring(THREE_STATE_ATTACK_READY_BUFF_ID) .. "; reason=" .. tostring(reason))
    end
end

-- 三状态通用模块：只负责“未激活球 -> 对应 Buff”的准备，不进入 Red/Blue/Yellow 模块。
function XChar8511:_SyncThreeStateSignalBallsAndBuffs()
    if self:_IsSignalBallPreparationPaused() then return end
    self:SyncInactiveSignalBallAndBuff(BALL_COLOR_RED, GUARD_TAKEOVER_BUFF_ID)
    self:SyncInactiveSignalBallAndBuff(BALL_COLOR_BLUE, DODGE_TAKEOVER_BUFF_ID)
    self:SyncInactiveSignalBallAndBuff(BALL_COLOR_YELLOW, ARMOR_TAKEOVER_BUFF_ID)
end
-- 三个状态模块入口：和通用同步模块分开，仅激活球开启状态。
function XChar8511:_TryEnterThreeStateModules()
    if self._threeStateTerminated or self._threeStateDead or self._specialModeTransitioning
        or self._threeStateTreeExitRequested or self:_IsThreeStateModuleRunning()
        or self._specialMode == SPECIAL_MODE_DUMMY or self._specialMode == SPECIAL_MODE_ROTATE_SKILL then return end
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        local allowed = self._specialMode ~= SPECIAL_MODE_THREE_STATE
            or (not self._threeStateCyclePendingColor and self._threeStateCycleColor == color)
        local _, exitId = self:_ThreeStateIdsByColor(color)
        if allowed and self:_CanPrepareSignalBall(color) and self:HasActiveSignalBall(color)
            and not self:_HasBuffByKindOrId(exitId) then
            if color == BALL_COLOR_RED then self:_EnterGuardTakeover()
            elseif color == BALL_COLOR_BLUE then self:_EnterDodgeTakeover()
            else self:_EnterArmorTakeover() end
            self:_UpdateThreeStateStartActions()
            return
        end
    end
end
-- 运行变量初始化：本脚本所有状态字段集中在这里，便于排查与重置。
function XChar8511:InitRuntimeValue()
    self._armorBreakBuffNotified = false
    -- 构造期只初始化Lua字段；此时HostActor/_uuid未就绪，不能读写NpcNote。
    self._threeStateOwnedFlags = {}
    self._threeStateOwnedFlagsRestored = false
    self._threeStateOwnedLedgerInvalid = false
    self._threeStateCleanupPending = {}
    self._threeStateRunEpoch = {}
    self._threeStatePendingStartEvidence = {}
    self._threeStateTreeEntrySerial = 0
    self._threeStateTreeActive = false
    self._threeStateTreeExitRequested = false
    self._threeStateTerminated = false
    self._threeStateDead = false
    self._threeStateStartupWaitElapsed = {}
    self._threeStateStartupRetryUntil = {}
    self._dodgeProtectionStarted = false
    self._threeStateStarted = {}
    self._threeStateFx = {} -- key -> 特效句柄、版本及回收期限，仅客户端持有。
    self._threeStateFxLastFailure = {} -- 相同错误只打印一次，避免战斗刷屏。
    self._commanderPtListenerUUID = 0 -- 指挥官本体UUID，不是当前手操角色。
    self._commanderRewardRunSerial = {}
    self._commanderRewardInterruptedRuns = {}
    self._commanderInterruptionRewards = {}
    self._commanderDeathRewardCount = nil
    self._commanderDeathRewardPaid = false
    self._threeStateActionRetries = {}
    self._threeStateDetectorRetries = {}
    self._guardDetectorRetired = true
    self._dodgeDetectorRetired = true
    self._dodgeTimeStopLease = nil
    -- 仇恨目标维护重试计时：出生后持续补最近/有效玩家仇恨，避免最高仇恨目标为空。
    self._threatTargetRetryTimer = 0
    -- 连段护盾：是否正在释放连段动作 / 本次连段是否出现过护盾。
    self._comboSkillCasting = false
    self._comboSkillHadProtector = false
    -- 出生表现是否已播放（保证只播一次）。
    self._bornEffectPlayed = false
    -- NpcDie记录起点；每次死亡仅创建一次独立特效。
    self._deathPrototypeStartNpcTime = nil
    self._deathPrototypeTriggered = false
    self._deathPrototypeFadeStarted = false -- 死亡渐隐状态。
    -- 反击计数：初值 / 当前值 / 阈值 / 归零计时。
    self._counterInitialValue = COUNTER_INITIAL_VALUE
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueThreshold = COUNTER_VALUE_THRESHOLD
    self._counterValueResetTimer = 0
    -- 仇恨目标 Magic 状态：是否处于激活窗口 / 本轮是否已施加。
    self._threatTargetMagicActive = false
    self._threatTargetMagicApplied = false
    -- 格挡接管：红球激活时初始化，流程结束后归零。
    self._guardActive = false
    self._guardStartTime = 0
    self._guardElapsed = 0
    self._guardState = 0
    self._guardStateElapsed = 0
    self._guardHitReduceTotal = 0
    self._guardLastHitTime = -9999
    self._guardRedStarted = false
    self._guardRedTime = 0
    self._guardWindowStarted = false
    self._guardWindowEnd = 0
    self._guardParryCasting = false
    self._guardParryActionStartTime = 0
    self._guardHitActionCasting = false
    self._guardShieldApplied = false
    self._guardShieldRetry = nil
    self._guardRegularHitEnabled = false
    self._guardParryListenEnabled = false
    self._guardRedAttackBreakEnabled = false
    self._guardRedSkillStarted = false
    self._guardRedAttackDetectMissileUUID = 0
    self._guardRedAttackDetectMissileActive = false
    -- 格挡弹刀命中玩家：本宿主分别记录其他操作和闪避锁的截止时间。
    self._guardPlayerLockUUID = 0
    self._guardPlayerLockEnd = 0
    self._guardPlayerDodgeLockEnd = 0
    -- 闪避接管：蓝球激活时初始化。
    self._armorBreakLaunchPending = false
    self._armorBreakLaunchBuffer = { Epoch = 0, RotationPos = { x = 0, y = 0, z = 0 }, Deadline = 0 }
    self._dodgeActive = false
    self._dodgeElapsed = 0
    self._dodgeHitReduceTotal = 0
    self._dodgeLastHitTime = -9999
    self._dodgeLoopActionSwitching = false
    self._dodgeBlueStarted = false
    self._dodgeBlueTime = 0
    self._dodgeWindowStarted = false
    self._dodgeWindowEnd = 0
    self._dodgeWindowActionCasting = false
    self._dodgeBlueAttackDetectMissileUUID = 0
    self._dodgeBlueAttackDetectMissileActive = false
    self._dodgeBlueAttackDetectMissileCreated = false
    self._dodgeSkillStarted = false
    self._dodgeRegularHitEnabled = false
    self._dodgeSuperHitListenEnabled = false
    self._dodgePendingWindowHit = nil
    self._dodgeUpdateSequence = 0
    -- 霸体接管的运行数据。
    self._armorActive = false
    self._armorElapsed = 0
    self._armorLastHitTime = -9999
    self._armorReady = false
    self._armorLoopActionForced = false
    self._armorAttackReadyApplied = false
    self._signalBallBuffSyncTimer = 0
    -- 技能CD结构 / 8500999 单技能测试 Buff。
    self:_ResetSkillCdRuntime()
end
-- 调试：启动 Char 内嵌状态树/动作追踪。ScriptInit 会重复调用，因此这里必须幂等。

--#endregion

--#region 技能CD结构 / 8500999 单技能测试 Buff

-- 重置技能 CD 运行时数据；原始结构表 SKILL_CD_CONFIG 不在运行时改写，方便手填 CD 后保留原值。
function XChar8511:_ResetSkillCdRuntime()
    self._skillCdRuntime = {}
    self._skillCdTestBuffLevel = nil
    self._skillCdTestBuffPollTimer = 0
    self._skillCdNoteTimers = {}
    self._skillCdBattleTimer = 0
    self._skillCdNpcNotesInitialized = false
    self._skillCdStartupReady = false -- 首次开放之前所有受管攻击Note强制为0。
    self._skillCdStartupDelay = nil -- 仅首次ScriptInit随机一次，不随模式/CD重建重置。
    self._skillCdStartupUnlockTime = nil
    self._skillCdDuplicateActionWarned = {}
    self._superHardSkillCdEnabled = false
    self._superHardSkillCdCheckTimer = 0
    self._specialMode = SPECIAL_MODE_NORMAL
    self._specialModeBuffOrder = {}
    self._specialModeRotateNextIndex = 1
    self._specialModeRotateUsedCount = 0
    self._specialModeRotateUsed = {}
    self._specialModeRotateOpenedIndex = 0
    self._specialModeRotateOpenElapsed = 0
    self._skillCdConfig = NORMAL_SKILL_CD_CONFIG
    self._specialModeEpoch = 0
    self._skillCdObservedActionId = nil
    self._skillCdObservedCastId = nil
    self._skillCdObservedEpoch = nil
    self._skillCdModeEntryActionId = nil
    self._skillCdModeEntryCastId = nil
    self._skillCdModeEntryEpoch = nil
    -- 首次等待结束后再由原Rebuild流程读取技能CD；构造时不填充运行CD。
end
-- 查询自身是否持有超难 CD Buff；出生后 8500601 可能晚一帧添加，所以不能只在 ScriptInit 检一次。
---@return boolean
function XChar8511:_HasSuperHardSkillCdBuff()
    local okStacks, stacks = pcall(function()
        return self._proxy:GetBuffStacks(self._uuid, SUPER_HARD_SKILL_CD_BUFF_ID)
    end)
    if okStacks and (tonumber(stacks) or 0) > 0 then
        return true
    end

    local okCount, count = pcall(function()
        return self._proxy:GetBuffCountByKind(self._uuid, SUPER_HARD_SKILL_CD_BUFF_ID)
    end)
    return okCount and (tonumber(count) or 0) > 0
end

---@param buffId number
---@return boolean
function XChar8511:_HasBuffByKindOrId(buffId)
    if buffId == nil then
        return false
    end

    local okStacks, stacks = pcall(function()
        return self._proxy:GetBuffStacks(self._uuid, buffId)
    end)
    if okStacks and (tonumber(stacks) or 0) > 0 then
        return true
    end

    local okCount, count = pcall(function()
        return self._proxy:GetBuffCountByKind(self._uuid, buffId)
    end)
    if okCount and (tonumber(count) or 0) > 0 then
        return true
    end

    local okCheck, hasBuff = pcall(function()
        return self._proxy:CheckBuffByKind(self._uuid, buffId)
    end)
    return okCheck and hasBuff == true
end

---@param mode number
---@return number
function XChar8511:_GetSpecialModeBuffId(mode)
    if mode == SPECIAL_MODE_DUMMY then
        return SPECIAL_MODE_DUMMY_BUFF_ID
    end
    if mode == SPECIAL_MODE_ROTATE_SKILL then
        return SPECIAL_MODE_ROTATE_SKILL_BUFF_ID
    end
    if mode == SPECIAL_MODE_THREE_STATE then
        return SPECIAL_MODE_THREE_STATE_BUFF_ID
    end
    return nil
end

---@param mode number
---@return string
function XChar8511:_GetSpecialModeName(mode)
    if mode == SPECIAL_MODE_DUMMY then
        return "木桩"
    end
    if mode == SPECIAL_MODE_ROTATE_SKILL then
        return "轮换技能"
    end
    if mode == SPECIAL_MODE_THREE_STATE then
        return "三状态战斗"
    end
    return "正常战斗"
end

---@param mode number
---@return boolean
function XChar8511:_HasSpecialModeBuff(mode)
    return self:_HasBuffByKindOrId(self:_GetSpecialModeBuffId(mode))
end

---@param mode number
---@param reason string|nil
function XChar8511:_PushSpecialModeByBuff(mode, reason)
    if mode == nil or mode == SPECIAL_MODE_NORMAL then
        return
    end
    self._specialModeBuffOrder = self._specialModeBuffOrder or {}
    for i = #self._specialModeBuffOrder, 1, -1 do
        if self._specialModeBuffOrder[i] == mode then
            table.remove(self._specialModeBuffOrder, i)
        end
    end
    self._specialModeBuffOrder[#self._specialModeBuffOrder + 1] = mode
    self:_RefreshSpecialMode(reason or "mode buff added")
end

---@param reason string|nil
function XChar8511:_RefreshSpecialMode(reason)
    if self._skillCdStartupReady ~= true then return end -- 初始随机等待期间不读取或改变运行CD。
    self._specialModeBuffOrder = self._specialModeBuffOrder or {}

    for i = #self._specialModeBuffOrder, 1, -1 do
        local mode = self._specialModeBuffOrder[i]
        if not self:_HasSpecialModeBuff(mode) then
            table.remove(self._specialModeBuffOrder, i)
        end
    end

    local newMode = SPECIAL_MODE_NORMAL
    if #self._specialModeBuffOrder > 0 then
        newMode = self._specialModeBuffOrder[#self._specialModeBuffOrder]
    else
        -- 如果脚本初始化时 Buff 已经在身上，没有添加事件顺序可读，就按 602/603/604 扫描，后扫到的覆盖。
        if self:_HasSpecialModeBuff(SPECIAL_MODE_DUMMY) then
            newMode = SPECIAL_MODE_DUMMY
            self._specialModeBuffOrder[#self._specialModeBuffOrder + 1] = SPECIAL_MODE_DUMMY
        end
        if self:_HasSpecialModeBuff(SPECIAL_MODE_ROTATE_SKILL) then
            newMode = SPECIAL_MODE_ROTATE_SKILL
            self._specialModeBuffOrder[#self._specialModeBuffOrder + 1] = SPECIAL_MODE_ROTATE_SKILL
        end
        if self:_HasSpecialModeBuff(SPECIAL_MODE_THREE_STATE) then
            newMode = SPECIAL_MODE_THREE_STATE
            self._specialModeBuffOrder[#self._specialModeBuffOrder + 1] = SPECIAL_MODE_THREE_STATE
        end
    end

    if newMode == self._specialMode then
        return
    end

    local oldMode = self._specialMode
    self._specialMode = newMode
    self:_OnSpecialModeChanged(oldMode, newMode, reason)
end

---@param oldMode number
---@param newMode number
---@param reason string|nil
function XChar8511:_OnSpecialModeChanged(oldMode, newMode, reason)
    if oldMode == SPECIAL_MODE_DUMMY and newMode ~= SPECIAL_MODE_DUMMY then
        self:_RestoreDummyMoveSpeed()
    end
    self:_PrepareSpecialModeTransition(oldMode, newMode)
    if IsDebug then
        Warning("[8511][SkillCd] 8510模式切换： " .. tostring(self:_GetSpecialModeName(oldMode)) .. " -> " .. tostring(self:_GetSpecialModeName(newMode)) .. " reason= " .. tostring(reason or "unknown"))
    end
    if newMode == SPECIAL_MODE_DUMMY then
        self:_EnterDummySpecialMode(reason)
    elseif newMode == SPECIAL_MODE_ROTATE_SKILL then
        self:_EnterRotateSkillSpecialMode(reason)
    elseif newMode == SPECIAL_MODE_THREE_STATE then
        self:_EnterThreeStateSpecialMode(reason)
    else
        self:_RestoreNormalSkillCdFromSpecialMode(reason)
    end
end
function XChar8511:_UpdateSpecialMode()
    self:_RefreshSpecialMode("poll")
    if self._specialMode == SPECIAL_MODE_THREE_STATE then self:_EnsureThreeStateSpecialMode() end
    self:_ApplyEffectiveSkillMask()
end
---@param reason string|nil
function XChar8511:_TryEnableSuperHardSkillCd(reason)
    if self._skillCdStartupReady ~= true then return end -- 初始随机等待期间不读取或改变运行CD。
    local enabled = self:_HasSuperHardSkillCdBuff()
    local desired = enabled and SUPER_HARD_SKILL_CD_CONFIG or NORMAL_SKILL_CD_CONFIG
    if self._superHardSkillCdEnabled == enabled and self._skillCdConfig == desired then return end
    self._superHardSkillCdEnabled = enabled
    self._skillCdConfig = desired
    self._skillCdTestBuffLevel = self:_QuerySkillCdTestBuffLevel()
    self:_RebuildSkillCdRuntime()

    -- 601只是本实例的CD档位；602/603/604继续使用各自的禁止/轮换/选色开关。
    local special = self._specialMode == SPECIAL_MODE_DUMMY
        or self._specialMode == SPECIAL_MODE_ROTATE_SKILL
        or self._specialMode == SPECIAL_MODE_THREE_STATE
    if not special then
        self._skillCdNoteTimers = {}
        self._skillCdBattleTimer = 0
        self._skillCdDuplicateActionWarned = {}
        if enabled and (tonumber(self._skillCdTestBuffLevel) or 0) <= 0 then
            -- 保留原601表行为：skillStrength=1进入时先冷却，其他技能立即可用。
            for index, config in ipairs(desired) do
                local cd = tonumber(config.skillcd) or 0
                if self:_IsSkillCdManagedConfig(config) and tonumber(config.skillStrength) == 1 and cd > 0 then
                    self._skillCdNoteTimers[index] = cd
                end
            end
        end
    end
    self:_ApplyEffectiveSkillMask()
    if IsDebug then
        Warning("[8511][SkillCd] " .. tostring(enabled and "启用超难技能CD：8500601" or "移除8500601：恢复普通技能CD") .. " reason= " .. tostring(reason or "unknown"))
    end
end
---@param dt number
function XChar8511:_UpdateSuperHardSkillCdCheck(dt)
    self._superHardSkillCdCheckTimer = (self._superHardSkillCdCheckTimer or 0) + dt
    if self._superHardSkillCdCheckTimer < SUPER_HARD_SKILL_CD_CHECK_DURATION then return end
    self._superHardSkillCdCheckTimer = 0
    self:_TryEnableSuperHardSkillCd("buff presence poll")
end
-- 查询 8500999 测试 Buff 层数。无 Buff / 查询失败时按 0 层处理。
---@return number
function XChar8511:_QuerySkillCdTestBuffLevel()
    local okStacks, stacks = pcall(function()
        return self._proxy:GetBuffStacks(self._uuid, SKILL_CD_TEST_BUFF_ID)
    end)
    if okStacks then
        return tonumber(stacks) or 0
    end

    local okCount, count = pcall(function()
        return self._proxy:GetBuffCountByKind(self._uuid, SKILL_CD_TEST_BUFF_ID)
    end)
    if okCount then
        return tonumber(count) or 0
    end

    return 0
end

-- 根据 8500999 层数刷新运行时 CD：层数 = 技能序号时，该技能 CD=0，其它技能 CD=999。
-- 例如 8500999 层数为 3：只放 3 号技能；移除 Buff 后恢复 SKILL_CD_CONFIG 里手填的 skillcd。
---@param force boolean|nil
function XChar8511:_RefreshSkillCdRuntimeByTestBuff(force)
    if self._skillCdStartupReady ~= true then return end -- 初始随机等待期间不读取或改变运行CD。
    local buffLevel = self:_QuerySkillCdTestBuffLevel()
    if not force and buffLevel == self._skillCdTestBuffLevel then return end
    self._skillCdTestBuffLevel = buffLevel
    self:_RebuildSkillCdRuntime()
    -- 既有单技能测试只清普通CD中其它技能的计时，不触碰603的99秒/6秒。
    if buffLevel > 0 and self._specialMode ~= SPECIAL_MODE_DUMMY
        and self._specialMode ~= SPECIAL_MODE_ROTATE_SKILL
        and self._specialMode ~= SPECIAL_MODE_THREE_STATE then
        for index, _ in ipairs(self:_GetSkillCdConfig()) do
            if index ~= buffLevel then self._skillCdNoteTimers[index] = nil end
        end
    end
    self:_ApplyEffectiveSkillMask()
    if buffLevel > 0 then
        if IsDebug then
            Warning("[8511][SkillCd] 8500999 层数变化：只开放技能序号 " .. tostring(buffLevel) .. " 其它技能运行时CD= " .. tostring(SKILL_CD_TEST_DISABLED_CD))
        end
    else
        if IsDebug then
            Warning("[8511][SkillCd] 8500999 不存在：恢复使用当前技能CD配置手填CD")
        end
    end
end
-- 低频检测 8500999 层数变化；只在层数变化时重算运行时 CD。
---@param dt number
function XChar8511:_UpdateSkillCdTestBuff(dt)
    self._skillCdTestBuffPollTimer = (self._skillCdTestBuffPollTimer or 0) + dt
    if self._skillCdTestBuffPollTimer < SKILL_CD_TEST_POLL_INTERVAL then
        return
    end
    self._skillCdTestBuffPollTimer = 0
    self:_RefreshSkillCdRuntimeByTestBuff(false)
end

-- 给后续状态树/技能选择器接入用：读取某个技能序号当前实际 CD。
---@param skillIndex number
---@return number
function XChar8511:_GetSkillRuntimeCd(skillIndex)
    local cd = self._skillCdRuntime and self._skillCdRuntime[skillIndex]
    if cd ~= nil then
        return cd
    end
    local config = self:_GetSkillCdConfig()[skillIndex]
    return config and (tonumber(config.skillcd) or 0) or 0
end
-- 判断这条技能是否接入 Lua CD/BattleCD 闭环；连招技能不在这里处理。
---@param config table
---@return boolean
function XChar8511:_IsSkillCdManagedConfig(config)
    return config ~= nil and SKILL_CD_MANAGED_TYPES[config.skillType] == true and config.noteKey ~= nil
end

-- 设置 NPC Note Int。这里用 1/0 明确赋值，不做 toggle，避免状态反相。
---@param key number
---@param value number
function XChar8511:_SetSkillCdNpcNote(key, value)
    -- 集中拦截事件/模式分支，确保等待期间任何入口都不能提前打开攻击。
    if self._skillCdStartupReady ~= true
        and (key == SKILL_CD_ATTACK_COMMAND_NOTE_KEY or SKILL_CD_ALL_NOTE_KEYS[key]) then
        value = 0
    end
    local ok = pcall(function()
        self._proxy:SetNpcNoteInt(self._uuid, key, value)
    end)
    if not ok then
        if IsDebug then
            Warning("[8511][SkillCd] 设置NPC Note失败 key= " .. tostring(key) .. "  value= " .. tostring(value))
        end
    end
end

---@param key number
---@return number
function XChar8511:_GetSkillCdNpcNote(key)
    if self._skillCdStartupReady ~= true then return 0 end
    local ok, value = pcall(function()
        return self._proxy:GetNpcNoteInt(self._uuid, key)
    end)
    if ok then
        return tonumber(value) or 0
    end
    return 0
end

-- 首次只写关闭值；CD初始化及有效开关计算延后到随机等待结束。
-- 每只怪物由正式代理随机接口独立取值，使用战斗时间计时，不访问Unity或引擎内部对象。
function XChar8511:_EnsureSkillCdNpcNotes()
    if self._skillCdNpcNotesInitialized then return end
    self:_SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, 0)
    for noteKey, _ in pairs(SKILL_CD_ALL_NOTE_KEYS) do self:_SetSkillCdNpcNote(noteKey, 0) end
    self._skillCdNpcNotesInitialized = true
    self._skillCdStartupDelay = self._proxy:RandomFloat(SKILL_CD_STARTUP_DELAY_MIN, SKILL_CD_STARTUP_DELAY_MAX)
    self._skillCdStartupUnlockTime = self._proxy:GetFightTime() + self._skillCdStartupDelay
    if IsDebug then
        Warning("[8511][SkillCd] 初始攻击等待： " .. tostring(format("%.2f", self._skillCdStartupDelay)) .. " 秒；攻击/CD Note=0")
    end
end

-- 返回true才允许调用原CD更新；到期只恢复Note控制，发起攻击仍由状态树决定。
function XChar8511:_UpdateSkillCdStartupDelay()
    if self._skillCdStartupReady == true then return true end
    if not self._skillCdNpcNotesInitialized or self._skillCdStartupUnlockTime == nil then return false end
    if self._proxy:GetFightTime() < self._skillCdStartupUnlockTime then return false end
    self._skillCdStartupReady = true
    -- 读取到期时的最新模式/测试Buff，避免等待期间缓存的配置失效。
    self:_TryEnableSuperHardSkillCd("startup delay elapsed")
    self:_RefreshSkillCdRuntimeByTestBuff(true)
    self:_RefreshSpecialMode("startup delay elapsed")
    self:_ApplyEffectiveSkillMask()
    if IsDebug then
        Warning("[8511][SkillCd] 初始攻击等待结束：恢复原Lua CD及状态树攻击开关")
    end
    return true
end

function XChar8511:_ApplyDummySkillMask()
    if not self._skillCdNpcNotesInitialized then
        return
    end
    for noteKey, _ in pairs(SKILL_CD_ALL_NOTE_KEYS) do
        self:_SetSkillCdNpcNote(noteKey, 0)
    end
    self:_SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, 0)
end


-- 木桩模式将走、跑、冲刺速度设为0米/秒，停止普通移动。
-- 只记录本模块施加的差值，退出时撤销它，不覆盖期间其他来源的属性变化。
function XChar8511:_ApplyDummyMoveSpeed()
    if self._dummyMoveSpeedDeltas ~= nil then return end -- 防止重复进入累加。
    if not self._proxy:CheckNpc(self._uuid) then return end
    local deltas = {}
    for _, attrib in ipairs({ ENpcAttrib.WalkSpeed, ENpcAttrib.RunSpeed, ENpcAttrib.SprintSpeed }) do
        local delta = 0 - self._proxy:GetNpcAttribValue(self._uuid, attrib)
        deltas[attrib] = delta
        if delta ~= 0 then self._proxy:AddNpcAttribAdditive(self._uuid, attrib, delta, 0) end
    end
    self._dummyMoveSpeedDeltas = deltas
end

function XChar8511:_RestoreDummyMoveSpeed()
    local deltas = self._dummyMoveSpeedDeltas
    self._dummyMoveSpeedDeltas = nil -- 移除/模式切换/销毁重复调用只还原一次。
    if deltas == nil or not self._proxy:CheckNpc(self._uuid) then return end
    for attrib, delta in pairs(deltas) do
        if delta ~= 0 then self._proxy:AddNpcAttribAdditive(self._uuid, attrib, -delta, 0) end
    end
end

function XChar8511:_EnterDummySpecialMode(reason)
    self:_ApplyDummyMoveSpeed()
    self._skillCdNoteTimers = {}
    self._skillCdBattleTimer = SPECIAL_MODE_ROTATE_SKILL_CD
    self:_ApplyDummySkillMask()
    if IsDebug then
        Warning("[8511][SkillCd] 进入木桩模式：全部 Lua CD 技能 Note=0；锁血 Buff 未配置 reason= " .. tostring(reason or "unknown"))
    end
end

function XChar8511:_ResetRotateSkillState()
    self._specialModeRotateNextIndex = 1
    self._specialModeRotateUsedCount = 0
    self._specialModeRotateUsed = {}
    self._specialModeRotateOpenedIndex = 0
    self._specialModeRotateOpenElapsed = 0
    self._skillCdNoteTimers = {}
    self._skillCdBattleTimer = 0
    self:_SnapshotSkillCdModeEntry()
end
function XChar8511:_GetManagedRotateSkillCount()
    local managedCount = 0
    for _, cdConfig in ipairs(self:_GetSkillCdConfig()) do
        if self:_IsSkillCdManagedConfig(cdConfig) then
            managedCount = managedCount + 1
        end
    end
    return managedCount
end
---@param skillIndex number
---@param reason string
function XChar8511:_MarkRotateSkillResolved(skillIndex, reason)
    local config = self:_GetSkillCdConfig()[skillIndex]
    if not self:_IsSkillCdManagedConfig(config) then
        return
    end

    self._specialModeRotateUsed = self._specialModeRotateUsed or {}
    if not self._specialModeRotateUsed[skillIndex] then
        self._specialModeRotateUsed[skillIndex] = true
        self._specialModeRotateUsedCount = (tonumber(self._specialModeRotateUsedCount) or 0) + 1
    end

    local managedCount = self:_GetManagedRotateSkillCount()
    if managedCount > 0 and (tonumber(self._specialModeRotateUsedCount) or 0) >= managedCount then
        self._specialModeRotateUsed = {}
        self._specialModeRotateUsedCount = 0
        self._skillCdNoteTimers = {}
        self._specialModeRotateNextIndex = 1
        self._specialModeRotateOpenedIndex = 0
        self._specialModeRotateOpenElapsed = 0
        if IsDebug then
            Warning("[8511][SkillCd] 轮换模式一轮结束：所有个人CD重置为0，下一轮从序号1开始 reason= " .. tostring(reason or "unknown"))
        end
        return
    end

    self._specialModeRotateNextIndex = skillIndex + 1
    if self._specialModeRotateNextIndex > #self:_GetSkillCdConfig() then
        self._specialModeRotateNextIndex = 1
    end
    self._specialModeRotateOpenedIndex = 0
    self._specialModeRotateOpenElapsed = 0
end
---@return number
function XChar8511:_FindNextRotateSkillIndex()
    local count = #self:_GetSkillCdConfig()
    if count <= 0 then
        return 0
    end

    local start = tonumber(self._specialModeRotateNextIndex) or 1
    if start < 1 or start > count then
        start = 1
    end

    for offset = 0, count - 1 do
        local index = ((start + offset - 1) % count) + 1
        if self:_IsSkillCdManagedConfig(self:_GetSkillCdConfig()[index]) and not self._specialModeRotateUsed[index] then
            return index
        end
    end

    self._specialModeRotateUsed = {}
    self._specialModeRotateUsedCount = 0
    return start
end
function XChar8511:_ApplyRotateSkillMask()
    if not self._skillCdNpcNotesInitialized then
        return
    end

    local nextIndex = self:_FindNextRotateSkillIndex()
    for noteKey, _ in pairs(SKILL_CD_ALL_NOTE_KEYS) do
        self:_SetSkillCdNpcNote(noteKey, 0)
    end

    if nextIndex ~= 0 and (self._skillCdBattleTimer or 0) <= 0 then
        local config = self:_GetSkillCdConfig()[nextIndex]
        if self:_IsSkillCdManagedConfig(config) then
            self:_SetSkillCdNpcNote(config.noteKey, 1)
            if self._specialModeRotateOpenedIndex ~= nextIndex then
                self._specialModeRotateOpenedIndex = nextIndex
                self._specialModeRotateOpenElapsed = 0
                if IsDebug then
                    Warning("[8511][SkillCd] 轮换模式开放技能：序号 " .. tostring(nextIndex) .. " " .. tostring(config.switchName or config.stateName))
                end
            end
        end
        self:_SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, 1)
    else
        self._specialModeRotateOpenedIndex = 0
        self._specialModeRotateOpenElapsed = 0
        self:_SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, 0)
    end
end
function XChar8511:_EnterRotateSkillSpecialMode(reason)
    self:_ResetRotateSkillState()
    self:_ApplyEffectiveSkillMask()
    if IsDebug then
        Warning("[8511][SkillCd] 进入轮换技能模式：按技能序号顺序开放，个人CD=99，公共CD=6 reason= " .. tostring(reason or "unknown"))
    end
end
function XChar8511:_EnterThreeStateSpecialMode(reason)
    self:_ResetRotateSkillState()
    self._threeStateCycleColor = BALL_COLOR_RED
    self._threeStateCyclePendingColor = BALL_COLOR_RED
    self._threeStateCycleStarted = false
    self._threeStateCycleRound = 0
    self:_RefreshSkillCdRuntimeByTestBuff(true)
    self:_EnsureThreeStateSpecialMode()
    if IsDebug then
        Warning("[8511][SkillCd] 进入三状态循环：红->蓝->黄 reason= " .. tostring(reason or "unknown"))
    end
end
function XChar8511:_RestoreNormalSkillCdFromSpecialMode(reason)
    self:_ResetRotateSkillState()
    self:_RefreshSkillCdRuntimeByTestBuff(true)
    if IsDebug then
        Warning("[8511][SkillCd] 退出特殊模式：恢复当前普通/超难/8500999 CD 控制 reason= " .. tostring(reason or "unknown"))
    end
end

function XChar8511:_EnsureThreeStateSpecialMode()
    if self:_HasPendingThreeStateCleanup() then return end
    if self._specialMode ~= SPECIAL_MODE_THREE_STATE or self._threeStateDead
        or self._threeStateTerminated or self._specialModeTransitioning then return end
    local color = self._threeStateCyclePendingColor
    if not color then self:_PublishThreeStateModeNotes(); return end
    if self:_IsThreeStateModuleRunning() or self._threeStateTreeActive
        or self._threeStateTreeExitRequested or self:_IsNpcInBeHitState() then return end
    -- 旧退出标记完全消失后再准备，避免011/012/013退出新的一轮。
    for c = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        local _, exitId = self:_ThreeStateIdsByColor(c)
        if self:_HasBuffByKindOrId(exitId) then return end
    end
    if self._proxy:GetFightTime() < (self._threeStateStartupRetryUntil[color] or 0) then return end
    self._threeStateCycleColor = color
    self._threeStateCyclePendingColor = nil
    self._threeStateCycleStarted = false
    if not self:_ApplyThreeStateCommand(self:_ThreeStateIdsByColor(color), "prepare cycle round") then
        self._threeStateCyclePendingColor = color
        self._threeStateStartupRetryUntil[color] = self._proxy:GetFightTime() + 0.25
        self:_PublishThreeStateModeNotes()
        return
    end
    self._threeStateCycleRound = (self._threeStateCycleRound or 0) + 1
    self:_PublishThreeStateModeNotes()
end
---@param buffId number
---@param reason string
function XChar8511:_ApplyThreeStateCommand(buffId, reason)
    if self._specialMode ~= SPECIAL_MODE_THREE_STATE then return false end
    local color = self._threeStateCycleColor
    if not color or self._threeStateCyclePendingColor or not self:_CanPrepareSignalBall(color) then return false end
    local expected = self:_ThreeStateIdsByColor(color)
    if buffId ~= expected or not self:EnsureOneInactiveSignalBall(color) then return false end
    if not self:_HasBuffByKindOrId(buffId) then
        local ok, err = pcall(function() self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1) end)
        if not ok then
            if IsDebug then
                Warning("[8511][SignalBall] prepare cycle buff failed color=" .. tostring(color) .. "; error=" .. tostring(err))
            end
            return false
        end
    end
    if IsDebug then
        Warning("[8511][SignalBall] prepare cycle color=" .. tostring(color) .. "; reason=" .. tostring(reason))
    end
    return self:_HasBuffByKindOrId(buffId)
end

-- 引擎 Flag 是引用计数；每个模块只释放自己取得的一份，重复清理不得再次扣减。
---@param ownerKey string
---@param flag number
---@param enabled boolean
function XChar8511:_PersistThreeStateOwnedFlags()
    local mask = 0
    for _, entry in ipairs(THREE_STATE_OWNED_FLAG_ENTRIES) do
        if self._threeStateOwnedFlags[entry.key] == true then mask = mask + entry.bit end
    end
    self._proxy:SetNpcNoteInt(self._uuid, THREE_STATE_OWNED_FLAG_NOTE_KEY, mask)
end

function XChar8511:_RestoreThreeStateOwnedFlags()
    if self._threeStateOwnedFlagsRestored then return true end
    local ok, mask = pcall(function()
        return self._proxy:GetNpcNoteInt(self._uuid, THREE_STATE_OWNED_FLAG_NOTE_KEY)
    end)
    if not ok or mask < 0 or mask > 31 then
        self._threeStateOwnedLedgerInvalid = true
        if IsDebug then
            Warning("[8511][SignalBall] invalid owned Flag ledger; refuse three-state startup without guessing ownership")
        end
        return false
    end
    local restored = {}
    for _, entry in ipairs(THREE_STATE_OWNED_FLAG_ENTRIES) do
        restored[entry.key] = math.floor(mask / entry.bit) % 2 == 1
    end
    -- 反序列化已恢复Flag总计数；这里只领回账本，不再Add第二份。
    self._threeStateOwnedFlags = restored
    self._threeStateOwnedFlagsRestored = true
    self._threeStateOwnedLedgerInvalid = false
    return true
end

function XChar8511:_SetThreeStateOwnedFlag(ownerKey, flag, enabled)
    self._threeStateOwnedFlags = self._threeStateOwnedFlags or {}
    local owned = self._threeStateOwnedFlags[ownerKey] == true
    if owned == enabled then
        -- 上次账本写入失败时，同值重试仍补写账本，不再次加/减Flag。
        self:_PersistThreeStateOwnedFlags()
        return
    end
    -- 引擎操作成功后才改所有权。Add/Remove抛错时原份额仍可重试清理。
    if enabled then
        self._proxy:AddNpcFlag(self._uuid, flag)
    else
        self._proxy:RemoveNpcFlag(self._uuid, flag)
    end
    self._threeStateOwnedFlags[ownerKey] = enabled
    self:_PersistThreeStateOwnedFlags()
end

function XChar8511:_ResetThreeStateLifecycleForRestart(reason)
    self:ReleaseGuardPlayerLock()
    self._armorBreakLaunchPending = false
    self:_ClearThreeStateFx()
    local previousTransitioning = self._specialModeTransitioning
    local previousCleaning = self._threeStateStateTreeCleaning
    self._specialModeTransitioning = true
    self._threeStateStateTreeCleaning = true
    local ok, failure = pcall(function()
    local owned = self._threeStateOwnedFlags or {}
    local red = self._guardActive or owned.guard_armor or owned.guard_immune or owned.guard_hit_immune
    local blue = self._dodgeActive or owned.dodge_armor or owned.dodge_immune
    local yellow = self._armorActive or owned.armor_armor
    local hadState = red or blue or yellow
    if hadState or self._threeStateTreeActive or self._specialMode == SPECIAL_MODE_THREE_STATE then
        self._specialModeEpoch = (self._specialModeEpoch or 0) + 1
    end
    -- 当前实例实际观察到树Entered才请求退出；不凭账本伪造_treeActive。
    if self._threeStateTreeActive then
        self:_RequestThreeStateTreeExit()
    else
        -- 已收到Exited或新反序列化实例不持有树活动标记时，旧请求不能永远挡入口。
        self._threeStateTreeExitRequested = false
        self:_PublishThreeStateModeNotes()
    end
    self:_ReleaseDodgeTimeStopLease()
    if red then
        self._guardActive = true
        self:_FinishGuardTakeover(reason)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_TAKEOVER_BUFF_ID, 0)
    end
    if blue then
        self._dodgeActive = true
        self:_FinishDodgeTakeover(reason)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_TAKEOVER_BUFF_ID, 0)
    end
    if yellow then
        self._armorActive = true
        self:_FinishArmorTakeover(reason)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, ARMOR_TAKEOVER_BUFF_ID, 0)
    end
    if hadState then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_ATTACK_READY_BUFF_ID, 0)
        self:_StopExitedThreeStateAction()
    end
    self._threeStateStartupRetryColor = nil
    self._threeStateStartupWaitElapsed = {}
    self._threeStateStartupRetryUntil = {}
    self._threeStateStarted = {}
    self._threeStateRunEpoch = {}
    self._threeStateActionRetries = {}
    self._threeStateDetectorRetries = {}
    self._threeStatePendingStartEvidence = {}
    self._threeStateCycleStarted = false
    if self._specialMode == SPECIAL_MODE_THREE_STATE then
        self._threeStateCyclePendingColor = self._threeStateCycleColor or BALL_COLOR_RED
    end
    end)
    self._specialModeTransitioning = previousTransitioning
    self._threeStateStateTreeCleaning = previousCleaning
    if not ok then error(failure) end
end

function XChar8511:CancelControl()
    -- C#随后会清空个人事件注册；先注销并清缓存，GainControl才能重新监听指挥官PT命中。
    self:_RemoveCommanderPtHitListener()
    -- 注销暂时失败也必须清缓存：本次CancelControl返回后Proxy会统一清掉所有注册。
    self._commanderPtListenerUUID = 0
    -- Proxy.CancelControl随后清Timer；先释放自己的租约，其他来源继续持有。
    self:_ResetThreeStateLifecycleForRestart("control cancelled")
    Base.CancelControl(self)
end

function XChar8511:_ClearThreeStateTakeoverBuffsForForcedState(reason)
    self:_UpdateThreeStateStartActions()
    self._threeStateForcedClearing = true
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        if self:_IsThreeStateColorRunning(color) and self._threeStateStarted[color] then
            self:_QueueCommanderInterruptionReward(color, reason)
            self:_ExitThreeStateColor(color, reason)
        end
    end
    self._threeStateForcedClearing = false
end
---@param reason string
function XChar8511:_ExitThreeStateByStateTreeCleanup(reason, exitBuffId)
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        local _, expected = self:_ThreeStateIdsByColor(color)
        if exitBuffId == expected then self:_ExitThreeStateColor(color, reason); return end
    end
end
-- 同一个 actionId 可能挂在多个状态树技能节点上；优先按 8500999 层数锁定，其次选当前 Note 仍可用的候选。
---@param actionId number
---@return number|nil
function XChar8511:_ResolveSkillCdIndexByAction(actionId)
    -- 603同号动作只归属当前真正开放的节点，不能被999层数或距离改判。
    if self._specialMode == SPECIAL_MODE_ROTATE_SKILL then
        local openedIndex = tonumber(self._specialModeRotateOpenedIndex) or 0
        local config = self:_GetSkillCdConfig()[openedIndex]
        if self:_IsSkillCdManagedConfig(config) and tonumber(config.actionId) == tonumber(actionId) then
            return openedIndex
        end
        return nil
    end
    local candidates = {}
    for index, config in ipairs(self:_GetSkillCdConfig()) do
        if self:_IsSkillCdManagedConfig(config) and tonumber(config.actionId) == tonumber(actionId) then
            candidates[#candidates + 1] = index
        end
    end
    if #candidates == 0 then
        return nil
    end
    if #candidates == 1 then
        return candidates[1]
    end
    -- 仅普通模式（含601档位）使用既有999/可用Note/距离的重号兜底。
    if self._specialMode ~= SPECIAL_MODE_NORMAL then return nil end

    local buffLevel = tonumber(self._skillCdTestBuffLevel) or 0
    if buffLevel > 0 then
        for _, index in ipairs(candidates) do
            if index == buffLevel then
                return index
            end
        end
    end

    local available = {}
    for _, index in ipairs(candidates) do
        local config = self:_GetSkillCdConfig()[index]
        if self:_GetSkillCdNpcNote(config.noteKey) ~= 0 then
            available[#available + 1] = index
        end
    end
    if #available == 1 then
        return available[1]
    end

    local targetId = 0
    local okTarget, target = pcall(function()
        return self._proxy:GetMaxThreatValueNpc(self._uuid)
    end)
    if okTarget then
        targetId = tonumber(target) or 0
    end
    local distance = nil
    if targetId ~= 0 then
        local okDistance, dist = pcall(function()
            return self._proxy:GetNpcDistance(self._uuid, targetId, true)
        end)
        if okDistance then
            distance = tonumber(dist)
        end
    end

    if distance ~= nil then
        local preferredType = distance >= 7 and "远距离技能" or "近距离技能"
        local pool = (#available > 0) and available or candidates
        for _, index in ipairs(pool) do
            if self:_GetSkillCdConfig()[index].skillType == preferredType then
                return index
            end
        end
    end

    if not self._skillCdDuplicateActionWarned[actionId] then
        self._skillCdDuplicateActionWarned[actionId] = true
        if IsDebug then
            Warning("[8511][SkillCd] 动作 " .. tostring(actionId) .. " 对应多个技能节点，未能完全区分，默认使用技能序号 " .. tostring(candidates[1]))
        end
    end
    return candidates[1]
end
---@param skillIndex number
function XChar8511:_StartSkillCdByIndex(skillIndex)
    if self._skillCdStartupReady ~= true then return end -- 初始随机等待期间不读取或改变运行CD。
    local config = self:_GetSkillCdConfig()[skillIndex]
    if not self:_IsSkillCdManagedConfig(config) then
        return
    end

    if self._specialMode == SPECIAL_MODE_DUMMY then
        self:_ApplyEffectiveSkillMask()
        if IsDebug then
            Warning("[8511][SkillCd] 木桩模式拦截技能CD：序号 " .. tostring(skillIndex) .. " " .. tostring(config.switchName or config.stateName))
        end
        return
    end

    if self._specialMode == SPECIAL_MODE_ROTATE_SKILL then
        self:_StartRotateSkillCdByIndex(skillIndex)
        return
    end

    if self._skillCdNoteTimers[skillIndex] ~= nil then
        return
    end

    local cd = self:_GetSkillRuntimeCd(skillIndex)
    local battleCD = tonumber(config.BattleCD) or 0

    if cd > 0 then
        self._skillCdNoteTimers[skillIndex] = cd
    end

    if battleCD > 0 then
        self._skillCdBattleTimer = battleCD
    else
        self._skillCdBattleTimer = 0
    end

    self:_ApplyEffectiveSkillMask()
    if IsDebug then
        Warning("[8511][SkillCd] 技能进入CD：序号 " .. tostring(skillIndex) .. " " .. tostring(config.switchName or config.stateName) .. " action= " .. tostring(config.actionId) .. " skillcd= " .. tostring(cd) .. " BattleCD= " .. tostring(battleCD))
    end
end
---@param skillIndex number
function XChar8511:_StartRotateSkillCdByIndex(skillIndex)
    if self._specialMode ~= SPECIAL_MODE_ROTATE_SKILL or self._specialModeTransitioning
        or self:_IsThreeStateModuleRunning() or (self._skillCdBattleTimer or 0) > 0 then return end
    local config = self:_GetSkillCdConfig()[skillIndex]
    if not self:_IsSkillCdManagedConfig(config) then return end
    local expectedIndex = self:_FindNextRotateSkillIndex()
    if skillIndex ~= expectedIndex or skillIndex ~= (tonumber(self._specialModeRotateOpenedIndex) or 0) then return end
    self._skillCdNoteTimers[skillIndex] = SPECIAL_MODE_ROTATE_SKILL_CD
    self._skillCdBattleTimer = SPECIAL_MODE_ROTATE_BATTLE_CD
    self:_MarkRotateSkillResolved(skillIndex, "action started")
    self:_ApplyEffectiveSkillMask()
    if IsDebug then
        Warning("[8511][SkillCd] 轮换模式技能进入CD：序号 " .. tostring(skillIndex) .. " " .. tostring(config.switchName or config.stateName) .. " action= " .. tostring(config.actionId) .. " skillcd= " .. tostring(SPECIAL_MODE_ROTATE_SKILL_CD) .. " BattleCD= "
            .. tostring(SPECIAL_MODE_ROTATE_BATTLE_CD))
    end
end
---@param dt number
function XChar8511:_UpdateRotateSkillWaitTimeout(dt)
    if self._specialMode ~= SPECIAL_MODE_ROTATE_SKILL then
        return
    end
    if (self._skillCdBattleTimer or 0) > 0 then
        return
    end

    local openedIndex = tonumber(self._specialModeRotateOpenedIndex) or 0
    if openedIndex == 0 then
        return
    end

    if self._specialModeTransitioning or self:_IsThreeStateModuleRunning() or not self:_IsRotateSkillIdle() then return end
    self._specialModeRotateOpenElapsed = (tonumber(self._specialModeRotateOpenElapsed) or 0) + dt
    if self._specialModeRotateOpenElapsed < SPECIAL_MODE_ROTATE_WAIT_TIMEOUT then
        return
    end

    local config = self:_GetSkillCdConfig()[openedIndex]
    if IsDebug then
        Warning("[8511][SkillCd] 轮换模式跳过技能：序号 " .. tostring(openedIndex) .. " " .. tostring(config and (config.switchName or config.stateName) or "") .. " 等待= " .. tostring(format("%.2f", self._specialModeRotateOpenElapsed)) .. " 未进入action，按状态树额外条件不满足处理")
    end
    self:_MarkRotateSkillResolved(openedIndex, "open timeout")
    self:_ApplyEffectiveSkillMask()
end
-- 轮询当前动作，只在动作ID发生变化且进入受管技能动作时启动 CD。不是每帧扫所有技能开关。
function XChar8511:_UpdateSkillCdActionStart()
    -- 正常入口是NpcCastActionAfter；同一CastId轮询兜底只接收未处理的新释放。
    if not self._skillCdNpcNotesInitialized or self._specialModeTransitioning then return end
    local ok, success, _, _, actionId = pcall(function()
        return self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    end)
    if ok and success then self:_OnSkillCdActionStarted(actionId, self._uuid) end
end
---@param dt number
function XChar8511:_UpdateSkillCdNpcNoteTimers(dt)
    if not self._skillCdNpcNotesInitialized then return end
    for index, remain in pairs(self._skillCdNoteTimers) do
        remain = (tonumber(remain) or 0) - dt
        if remain <= 0 then
            self._skillCdNoteTimers[index] = nil
        else
            self._skillCdNoteTimers[index] = remain
        end
    end
    if (self._skillCdBattleTimer or 0) > 0 then
        self._skillCdBattleTimer = math.max(0, self._skillCdBattleTimer - dt)
    end
    if self._specialMode == SPECIAL_MODE_ROTATE_SKILL then self:_UpdateRotateSkillWaitTimeout(dt) end
    self:_ApplyEffectiveSkillMask()
end
-- 给调试/后续接入用：返回完整技能结构表。
function XChar8511:_GetSkillCdConfig()
    return self._skillCdConfig
end
--#endregion

--#region 格挡接管（红球激活 -> 8500000 -> Char_8510）

-- 受击转向：格挡、闪避、霸体均优先立即朝攻击者转向，失败才退回平滑转向。
function XChar8511:_FaceAttackerImmediately(attackerUUID)
    if not attackerUUID or attackerUUID == 0 or not self._proxy:CheckNpc(attackerUUID) then return end
    local ok, pos = pcall(function() return self._proxy:GetNpcPosition(attackerUUID) end)
    local faced = ok and pos ~= nil and pcall(function() return self._proxy:LookAtPositionImmediately(self._uuid, pos) end)
    if not faced then pcall(function() return self._proxy:SetNpcFaceToNpc(self._uuid, attackerUUID) end) end
end

-- 格挡常规受击：面朝攻击者后，完整迁入旧逻辑的背向后退 0.5 米。
function XChar8511:_MoveGuardBackFromAttacker(attackerUUID)
    local okSelf, selfPos = pcall(function() return self._proxy:GetNpcPosition(self._uuid) end)
    local okAtk, atkPos = pcall(function() return self._proxy:GetNpcPosition(attackerUUID) end)
    if not okSelf or not okAtk or not selfPos or not atkPos then return end
    local dx, dz = selfPos.x - atkPos.x, selfPos.z - atkPos.z
    local length = math.sqrt(dx * dx + dz * dz)
    if length <= 0.05 then return end
    local target = { x = selfPos.x + dx / length * 0.5, y = selfPos.y, z = selfPos.z + dz / length * 0.5 }
    local moved = pcall(function() return self._proxy:SetNpcPosition(self._uuid, target, false) end)
    if moved then pcall(function() return self._proxy:TeleportResetNpcOnGround(self._uuid) end) end
    pcall(function() return self._proxy:NpcStopMove(self._uuid) end)
    pcall(function() return self._proxy:NpcMoveTo(self._uuid, target, ENpcMoveType.Sprint) end)
end

-- 红球由状态树置激活后开启RedTime，RedWait仅保留阶段命名。
function XChar8511:_EnterGuardTakeover()
    if not self:HasActiveSignalBall(BALL_COLOR_RED) then return end
    if self._guardActive then
        return
    end

    self._guardDetectorRetired = false
    self._guardActive = true
    self:_ResetThreeStateRun(BALL_COLOR_RED)
    self._guardStartTime = self._proxy:GetFightTime()
    self._guardElapsed = 0
    self._guardState = GUARD_RED_STATE_WAIT
    self._guardStateElapsed = 0
    self._guardHitReduceTotal = 0
    self._guardLastHitTime = -9999
    self._guardRedStarted = false
    self._guardRedTime = 0
    self._guardWindowStarted = false
    self._guardWindowEnd = 0
    self._guardParryCasting = false
    self._guardParryActionStartTime = 0
    self._guardHitActionCasting = false
    self._guardShieldApplied = false
    self._guardShieldRetry = nil
    self._guardRegularHitEnabled = false
    self._guardParryListenEnabled = false
    self._guardRedAttackBreakEnabled = false
    self._guardRedSkillStarted = false

    if IsDebug then
        Warning("[8511][GuardTakeover] RedTime entered: RedWait; red ball active")
    end
end

function XChar8511:_EnterGuardRedStart(reason)
    if not self._guardActive then
        return
    end

    self._guardState = GUARD_RED_STATE_START
    self._guardStateElapsed = 0
    self._guardElapsed = 0
    self._guardHitReduceTotal = 0
    self._guardLastHitTime = -9999
    self._guardShieldApplied = false
    self._guardShieldRetry = nil
    self._guardRegularHitEnabled = false
    self._guardParryListenEnabled = false
    self._guardRedAttackBreakEnabled = false
    self._guardWindowStarted = false
    self._guardParryCasting = false
    self._guardParryActionStartTime = 0

    -- RedStart 第一帧：身体特效、霸体、免伤。
    self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_BODY_EFFECT_BUFF_ID, 1)
    self:_SetThreeStateOwnedFlag("guard_armor", GUARD_SUPER_ARMOR_FLAG, true)
    self:_SetThreeStateOwnedFlag("guard_immune", GUARD_IMMUNE_DAMAGE_FLAG, true)
    self:_SetThreeStateOwnedFlag("guard_hit_immune", GUARD_PLAYER_LOCK_KEYS.GuardHitImmuneFlag, true)
    if IsDebug then
        Warning("[8511][GuardTakeover] RedStart: body effect applied; armorFlag=" .. tostring(self._proxy:CheckNpcFlag(self._uuid, GUARD_SUPER_ARMOR_FLAG)) .. "; immuneFlag=" .. tostring(self._proxy:CheckNpcFlag(self._uuid, GUARD_IMMUNE_DAMAGE_FLAG))
            .. "; reason=" .. tostring(reason))
    end
end

function XChar8511:_EnterGuardRedBattle(reason)
    if not self._guardActive then
        return
    end

    self._guardState = GUARD_RED_STATE_BATTLE
    self._guardStateElapsed = 0
    self._guardRedStarted = true
    self._guardRedTime = self._proxy:GetFightTime()
    self._guardWindowStarted = false
    self._guardWindowEnd = 0
    self._guardParryListenEnabled = false
    self._guardRegularHitEnabled = false
    self._guardRedActionStarted = self:_TryThreeStateAction("guard_red", GUARD_RED_ACTION_ID, nil, GUARD_EXIT_CLEANUP_BUFF_ID)
    self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_RED_LIGHT_BUFF_ID, 1)
    if IsDebug then
        Warning("[8511][GuardTakeover] RedBattle: red action/light started; reason=" .. tostring(reason))
    end
end

function XChar8511:_OpenGuardParryWindow(reason)
    if not self._guardActive or self._guardWindowStarted then
        return
    end

    self._guardWindowStarted = true
    self._guardShieldRetry = nil
    self._guardWindowEnd = self._proxy:GetFightTime() + GUARD_WINDOW_DURATION
    self._guardParryListenEnabled = true
    self._guardRegularHitEnabled = false
    -- 0.4s 后进入弹刀窗口：护盾消失，常规格挡受击表现关闭；霸体/免伤仍保留到成功或超时进入 RedSkill。
    self:_StopThreeStateFx("guard_shield")
    if IsDebug then
        Warning("[8511][GuardTakeover] RedBattle parry window opened: shield removed; keep super armor/immune; reason=" .. tostring(reason))
    end
end

function XChar8511:_EnterGuardRedSkill(reason)
    if not self._guardActive then
        return
    end

    self._guardState = GUARD_RED_STATE_SKILL
    self._guardStateElapsed = 0
    self._guardShieldRetry = nil
    self._guardParryListenEnabled = false
    self._guardRegularHitEnabled = false
    self._guardRedSkillStarted = true
    self:_StopThreeStateFx("guard_shield")
    self:_SetThreeStateOwnedFlag("guard_immune", GUARD_IMMUNE_DAMAGE_FLAG, false)
    self:_SetThreeStateOwnedFlag("guard_hit_immune", GUARD_PLAYER_LOCK_KEYS.GuardHitImmuneFlag, false)
    self._proxy:ApplyMagic(self._uuid, self._uuid, GUARD_ATTACK_READY_BUFF_ID, 1)
    if IsDebug then
        Warning("[8511][GuardTakeover] RedSkill: attack-ready 8500010 applied; immune removed; wait 8500011; reason=" .. tostring(reason))
    end
end

function XChar8511:_ClearGuardRuntimeEffects(reason, removeCommandBuffs)
    self:_ClearThreeStateFx(BALL_COLOR_RED)
    self:_DestroyGuardRedAttackDetectMissile("clear guard runtime: " .. tostring(reason))
    if removeCommandBuffs then
        self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_TAKEOVER_BUFF_ID, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_ATTACK_READY_BUFF_ID, 0)
    end
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_BLOCK_BUFF_ID, 0)
    self:_StopThreeStateFx("guard_shield")
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_BODY_EFFECT_BUFF_ID, 0)
    self:_StopThreeStateFx("guard_hit")
    self._proxy:RemoveBuffByKindAndCount(self._uuid, GUARD_RED_LIGHT_BUFF_ID, 0)
    self:_SetThreeStateOwnedFlag("guard_armor", GUARD_SUPER_ARMOR_FLAG, false)
    self:_SetThreeStateOwnedFlag("guard_immune", GUARD_IMMUNE_DAMAGE_FLAG, false)
    self:_SetThreeStateOwnedFlag("guard_hit_immune", GUARD_PLAYER_LOCK_KEYS.GuardHitImmuneFlag, false)
    if IsDebug then
        Warning("[8511][GuardTakeover] clear guard runtime effects: " .. tostring(reason))
    end
end


function XChar8511:_CreateGuardRedAttackDetectMissile()
    if self._guardRedAttackDetectMissileActive then
        return
    end

    local ok, success, missileUUID = pcall(function()
        return self._proxy:LaunchMissile(
            self._uuid,
            self._uuid,
            GUARD_RED_ATTACK_DETECT_MISSILE_LAUNCH_ID,
            GUARD_RED_ATTACK_DETECT_MISSILE_ID,
            1
        )
    end)

    if ok and success and missileUUID and missileUUID ~= 0 then
        self._guardRedAttackDetectMissileUUID = missileUUID
        self._guardRedAttackDetectMissileActive = true
        if IsDebug then
            Warning("[8511][GuardTakeover] red-attack detect missile created: " .. tostring(missileUUID))
        end
        return
    end

    self._guardRedAttackDetectMissileUUID = 0
    self._guardRedAttackDetectMissileActive = false
    if IsDebug then
        Warning("[8511][GuardTakeover] red-attack detect missile create failed; ok=" .. tostring(ok) .. ", success=" .. tostring(success) .. ", missile=" .. tostring(missileUUID))
    end
end

---@param reason string
function XChar8511:_DestroyGuardRedAttackDetectMissile(reason)
    self._guardDetectorRetired = true
    local missileUUID = self._guardRedAttackDetectMissileUUID or 0
    -- 先关闭监听并清 UUID，避免回收期间的同步回调重复触发破防/弹刀。
    self._guardRedAttackDetectMissileUUID = 0
    self._guardRedAttackDetectMissileActive = false
    if missileUUID ~= 0 then
        pcall(function()
            self._proxy:DestroyMissileByUUID(missileUUID)
        end)
    end

    -- 兜底清掉当前 NPC 身上同模板残留，避免 UUID 失效时检测子弹继续留场。
    pcall(function()
        self._proxy:RemoveCurrentNpcMissileByTemplateId(GUARD_RED_ATTACK_DETECT_MISSILE_ID)
    end)

    if IsDebug then
        Warning("[8511][GuardTakeover] red-attack detect missile destroyed: " .. tostring(reason))
    end
end

function XChar8511:_IsGuardRedAttackTag(tag)
    return GameplayTag.CSMatchAnyTag(tag, { GUARD_RED_ATTACK_TAG })
end


function XChar8511:_IsDodgeBlueAttackTag(tag)
    return GameplayTag.CSMatchAnyTag(tag, { DODGE_BLUE_ATTACK_TAG })
end


function XChar8511:_TryApplyMagicFromEnemyToSelf(enemyNpcUUID, magicId, reason)
    enemyNpcUUID = tonumber(enemyNpcUUID) or 0
    magicId = tonumber(magicId) or 0
    if enemyNpcUUID == 0 or enemyNpcUUID == self._uuid or magicId == 0 then
        return
    end

    local ok = pcall(function()
        self._proxy:ApplyMagic(enemyNpcUUID, self._uuid, magicId, 1)
    end)
    if not ok then
        if IsDebug then
            Warning("[8511][DodgeTakeover] apply enemy magic failed; enemy=" .. tostring(enemyNpcUUID) .. ", magic=" .. tostring(magicId) .. ", reason=" .. tostring(reason))
        end
    end
end

function XChar8511:_TryApplyDodgeBlueBreakMagic(enemyNpcUUID, enemyMissileTemplateId, reason)
    local magicId = DODGE_BLUE_ATTACK_MAGIC_BY_MISSILE_ID[tonumber(enemyMissileTemplateId) or 0]
    if magicId == nil then
        return false
    end

    self:_TryApplyMagicFromEnemyToSelf(enemyNpcUUID, magicId, reason)
    return true
end

---@param reason string
function XChar8511:_OnGuardRedAttackDetectTriggered(reason, enemyNpcUUID)
    if not self._guardActive or not self._guardRedAttackDetectMissileActive or not self._guardRedAttackBreakEnabled then
        return
    end

    self:_QueueCommanderInterruptionReward(BALL_COLOR_RED, "red-attack break")

    -- 红球破防第一时间回收 8500001，不等待退出 Buff 的添加/覆盖回调。
    self:_DestroyGuardRedAttackDetectMissile("red-attack break: " .. tostring(reason))
    self:_SetThreeStateOwnedFlag("guard_armor", GUARD_SUPER_ARMOR_FLAG, false)
    self:_SetThreeStateOwnedFlag("guard_immune", GUARD_IMMUNE_DAMAGE_FLAG, false)
    self:_SetThreeStateOwnedFlag("guard_hit_immune", GUARD_PLAYER_LOCK_KEYS.GuardHitImmuneFlag, false)
    self:_TryApplyMagicFromEnemyToSelf(enemyNpcUUID, GUARD_RED_ATTACK_BREAK_MAGIC_ID, reason)

    -- 红攻打穿：状态树清理 Buff 只覆盖 000/010，其余表现/霸体/免伤由 Lua 清。
    pcall(function() self._proxy:AddBuff(self._uuid, GUARD_EXIT_CLEANUP_BUFF_ID) end)
    self:_ClearGuardRuntimeEffects("red-attack detect triggered: " .. tostring(reason), false)
    self:_FinishGuardTakeover("red-attack detect triggered: " .. tostring(reason))
    -- 清理和011同步回调完成后再创建碎盾短效，避免出现后立刻被本次退出回收。
    self:_PlayThreeStateFx("guard_break")
end

function XChar8511:_CreateDodgeBlueAttackDetectMissile()
    if self._dodgeBlueAttackDetectMissileActive then
        return
    end

    local ok, success, missileUUID = pcall(function()
        return self._proxy:LaunchMissile(
            self._uuid,
            self._uuid,
            DODGE_BLUE_ATTACK_DETECT_MISSILE_LAUNCH_ID,
            DODGE_BLUE_ATTACK_DETECT_MISSILE_ID,
            1
        )
    end)

    if ok and success and missileUUID and missileUUID ~= 0 then
        self._dodgeBlueAttackDetectMissileUUID = missileUUID
        self._dodgeBlueAttackDetectMissileActive = true
        self._dodgeBlueAttackDetectMissileCreated = true
        if IsDebug then
            Warning("[8511][DodgeTakeover] blue-attack detect missile created: " .. tostring(missileUUID))
        end
        return
    end

    self._dodgeBlueAttackDetectMissileUUID = 0
    self._dodgeBlueAttackDetectMissileActive = false
    if IsDebug then
        Warning("[8511][DodgeTakeover] blue-attack detect missile create failed; ok=" .. tostring(ok) .. ", success=" .. tostring(success) .. ", missile=" .. tostring(missileUUID))
    end
end

---@param reason string
function XChar8511:_DestroyDodgeBlueAttackDetectMissile(reason)
    self._dodgeDetectorRetired = true
    local missileUUID = self._dodgeBlueAttackDetectMissileUUID or 0
    -- 先关闭监听并清 UUID，避免回收期间的同步回调再次触发蓝球破防。
    self._dodgeBlueAttackDetectMissileUUID = 0
    self._dodgeBlueAttackDetectMissileActive = false
    if missileUUID ~= 0 then
        pcall(function()
            self._proxy:DestroyMissileByUUID(missileUUID)
        end)
    end

    -- 兜底清当前 NPC 身上同模板残留。
    pcall(function()
        self._proxy:RemoveCurrentNpcMissileByTemplateId(DODGE_BLUE_ATTACK_DETECT_MISSILE_ID)
    end)

    if IsDebug then
        Warning("[8511][DodgeTakeover] blue-attack detect missile destroyed: " .. tostring(reason))
    end
end

function XChar8511:_UpdateDetectMissileFollow(missileUUID)
    if not missileUUID or missileUUID == 0 then
        return
    end

    local ok, position = pcall(function()
        return self._proxy:TransformPointByActor(self._uuid, { x = 0, y = 1.0, z = 0 })
    end)
    if not ok or position == nil then
        ok, position = pcall(function()
            return self._proxy:GetNpcPosition(self._uuid)
        end)
    end
    if not ok or position == nil then
        return
    end

    pcall(function()
        self._proxy:SetMissilePosition(missileUUID, position)
    end)
end

function XChar8511:_UpdateThreeStateDetectMissileFollow()
    if self._guardRedAttackDetectMissileActive then
        self:_UpdateDetectMissileFollow(self._guardRedAttackDetectMissileUUID)
    end

    if self._dodgeBlueAttackDetectMissileActive then
        self:_UpdateDetectMissileFollow(self._dodgeBlueAttackDetectMissileUUID)
    end
end

---@param reason string

---@param reason string
function XChar8511:_OnDodgeBlueAttackDetectTriggered(reason, enemyNpcUUID, enemyMissileTemplateId)
    if not self._dodgeActive or not self._dodgeBlueAttackDetectMissileActive then
        return
    end

    self:_QueueCommanderInterruptionReward(BALL_COLOR_BLUE, "blue-attack break")

    -- 蓝攻破防最高优先级：先卸自身防护并回收检测弹，让本次攻击可以生效。
    -- 此时保留Active/Started，供012公共退出记录本轮完成、通知状态树并停止旧动作。
    self:_ClearDodgePendingWindowHit()
    self:_DestroyDodgeBlueAttackDetectMissile("blue-attack break: " .. tostring(reason))
    self:_SetThreeStateOwnedFlag("dodge_armor", DODGE_SUPER_ARMOR_FLAG, false)
    self:_SetThreeStateOwnedFlag("dodge_immune", DODGE_IMMUNE_DAMAGE_FLAG, false)

    local exitReason = "blue-attack detect triggered: " .. tostring(reason)
    local ok, err = pcall(function()
        self._proxy:AddBuff(self._uuid, DODGE_EXIT_CLEANUP_BUFF_ID)
    end)
    if not ok then
        if IsDebug then
            Warning("[8511][DodgeTakeover] blue-attack exit buff apply failed: " .. tostring(err))
        end
    end
    -- 正常同步012回调已完成退出；漏派发时仍走同一个公共出口，重复调用保持幂等。
    self:_ExitThreeStateByStateTreeCleanup(exitReason, DODGE_EXIT_CLEANUP_BUFF_ID)

    -- 真实对撞已经拿到敌方模板，反馈只在防护与状态清理完成后给自身施加。
    if not self:_TryApplyDodgeBlueBreakMagic(enemyNpcUUID, enemyMissileTemplateId, reason) then
        if IsDebug then
            Warning("[8511][DodgeTakeover] blue-attack break has no feedback mapping; enemy=" .. tostring(enemyNpcUUID) .. ", missileTemplate=" .. tostring(enemyMissileTemplateId))
        end
    end

    -- 退出清理与012同步回调全部结束后再播放短时破防表现，避免同栈被清掉。
    self:_PlayThreeStateFx("dodge_hit_large")
end

function XChar8511:_IsNpcInBeHitState()
    -- 统一识别可将三状态打出的受击、抓取/处决和瘫痪主状态。
    -- 是否已经真实起手仍由 _ClearThreeStateTakeoverBuffsForForcedState 判断。
    local ok, result = pcall(function()
        return self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit)
            or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Caught)
            or self._proxy:CheckNpcAction(self._uuid, ENpcAction.Paralyzed)
    end)
    return ok and result == true
end

function XChar8511:_UpdateThreeStateBeHitCleanup()
    if self:_IsNpcInBeHitState() then
        self:_ClearThreeStateTakeoverBuffsForForcedState("npc entered forced interruption action")
    end
end


-- 格挡收尾：删除红球、消费本轮接管和补球 Buff，并释放 Lua 防护及检测；010 仍按原退出流程清理。
---@param reason string
function XChar8511:_FinishGuardTakeover(reason)
    if self._threeStateStarted then self._threeStateStarted[BALL_COLOR_RED] = false end
    self:ClearSignalBallCycle(BALL_COLOR_RED)
    -- 清理幂等：模式切换、退出 Buff、销毁都释放本模块取得的防护和检测子弹。
    self:_ClearGuardRuntimeEffects("guard finished: " .. tostring(reason), false)
    if not self._guardActive then
        return
    end

    self._guardActive = false
    self._guardState = 0
    self._guardStateElapsed = 0
    self._guardParryCasting = false
    self._guardParryActionStartTime = 0
    self._guardHitActionCasting = false
    self._guardWindowStarted = false
    self._guardWindowEnd = 0
    self._guardRegularHitEnabled = false
    self._guardParryListenEnabled = false
    self._guardRedAttackBreakEnabled = false
    self._guardRedSkillStarted = false
    self._guardShieldApplied = false
    self._guardShieldRetry = nil
    if IsDebug then
        Warning("[8511][GuardTakeover] takeover finished: " .. tostring(reason))
    end
end

-- 红光窗口内自己的 RedAttack 检测子弹撞到敌方非 RedAttack 子弹：弹刀成功。
---@param launcherUUID number
function XChar8511:_OnGuardParryCounterTriggered(launcherUUID, reason)
    if not self._guardActive or not self._guardParryListenEnabled or self._guardParryCasting then
        return
    end

    local now = self._proxy:GetFightTime()
    if now > self._guardWindowEnd then
        return
    end

    self._guardParryCasting = true
    self._guardParryActionStartTime = now
    self._guardParryListenEnabled = false
    -- 弹刀成功：强制打断当前 8500004 红光动作，再播放 8500003；击飞子弹由动作帧事件创建。
    self._guardParryTargetUUID = launcherUUID
    self._guardParryActionStarted = self:_TryThreeStateAction("guard_parry", GUARD_PARRY_ACTION_ID, launcherUUID, GUARD_EXIT_CLEANUP_BUFF_ID)
    if not self._guardParryActionStarted then
        self._guardParryActionStartTime = 0
        return
    end
    self:NotifyGuardParryCommander(launcherUUID)
    if IsDebug then
        Warning("[8511][GuardTakeover] 【格挡弹刀成功】attacker=" .. tostring(launcherUUID) .. "; monsterAction=" .. tostring(GUARD_PARRY_ACTION_ID))
    end
    if IsDebug then
        Warning("[8511][GuardTakeover] normal counter by missile; reason=" .. tostring(reason))
    end
end

-- 仅补播首次创建失败的护盾，不重开受击反馈、霸体、免伤或检测弹。
-- 红光提示开始后的前0.4秒仍可补播；可弹刀窗口开启后不再补。
function XChar8511:_RetryGuardShieldFx(now)
    local retry = self._guardShieldRetry
    if retry == nil then return end
    local shieldStage = self._guardState == GUARD_RED_STATE_START
        or (self._guardState == GUARD_RED_STATE_BATTLE and not self._guardWindowStarted)
    if not self._guardActive or not shieldStage or self._threeStateTerminated
        or self._threeStateDead or self._commanderDeathRewardCount ~= nil
        or self._threeStateFx.guard_shield ~= nil or now > retry.deadline then
        self._guardShieldRetry = nil
        return
    end
    if now < retry.nextTime then return end
    retry.nextTime = now + GUARD_SHIELD_RETRY_INTERVAL
    if self:_PlayThreeStateFx("guard_shield") then self._guardShieldRetry = nil end
end

-- 每帧推进 RedTime：RedWait -> RedStart -> RedBattle -> RedSkill。
---@param dt number
function XChar8511:_UpdateGuardTakeover(dt)
    if not self._guardActive then
        return
    end

    if self._guardState == GUARD_RED_STATE_WAIT then
        if self:_UpdateThreeStateStartupGate(BALL_COLOR_RED, dt) then
            self:_EnterGuardRedStart("real 8500000 startup confirmed")
        end
        return
    end

    self._guardElapsed = self._guardElapsed + dt
    self._guardStateElapsed = self._guardStateElapsed + dt
    local now = self._proxy:GetFightTime()
    self:_RetryGuardShieldFx(now)

    if self._guardState == GUARD_RED_STATE_START then
        if not self._guardShieldApplied and self._guardStateElapsed >= GUARD_ARM_DELAY then
            self._guardShieldApplied = true
            self._guardRegularHitEnabled = true
            self._guardRedAttackBreakEnabled = true
            local shieldCreated = self:_PlayThreeStateFx("guard_shield")
            if not shieldCreated and XMain.IsClient and self._guardActive
                and not self._threeStateDead and self._commanderDeathRewardCount == nil then
                self._guardShieldRetry = {
                    nextTime = now + GUARD_SHIELD_RETRY_INTERVAL,
                    deadline = now + GUARD_SHIELD_RETRY_DURATION,
                }
            end

            if IsDebug then
                Warning("[8511][GuardTakeover] RedStart 0.5s: shield created=" .. tostring(shieldCreated) .. "; red-attack detect missile armed")
            end
        end

        if self._guardStateElapsed >= GUARD_ARM_DELAY then self:_TryThreeStateDetector(BALL_COLOR_RED) end
        if not self._guardActive then return end
        local guardRealTime = GUARD_DURATION - self._guardHitReduceTotal
        if self._guardStateElapsed >= guardRealTime then
            self:_EnterGuardRedBattle("guard duration elapsed; realTime=" .. tostring(guardRealTime))
        end
        return
    end

    if self._guardState == GUARD_RED_STATE_BATTLE then
        self:_TryThreeStateDetector(BALL_COLOR_RED)
        if not self._guardActive then return end
        if not self._guardRedActionStarted then
            self._guardRedActionStarted = self:_TryThreeStateAction("guard_red", GUARD_RED_ACTION_ID, nil, GUARD_EXIT_CLEANUP_BUFF_ID)
            if not self._guardRedActionStarted then return end
            self._guardStateElapsed = 0
        end
        if not self._guardWindowStarted and self._guardStateElapsed >= GUARD_RED_DELAY then
            self:_OpenGuardParryWindow("red delay elapsed")
        end

        if self._guardWindowStarted and not self._guardParryCasting and now >= self._guardWindowEnd then
            self:_EnterGuardRedSkill("parry window timeout")
        end

        if self._guardParryCasting and not self._guardParryActionStarted then
            self._guardParryActionStarted = self:_TryThreeStateAction("guard_parry", GUARD_PARRY_ACTION_ID, self._guardParryTargetUUID, GUARD_EXIT_CLEANUP_BUFF_ID)
            if self._guardParryActionStarted then
                self._guardParryActionStartTime = now
                self:NotifyGuardParryCommander(self._guardParryTargetUUID)
            end
        end
        if self._guardParryCasting
            and self._guardParryActionStartTime > 0
            and now >= self._guardParryActionStartTime + GUARD_PARRY_ACTION_FALLBACK_DURATION then
            self._guardParryCasting = false
            self._guardParryActionStartTime = 0
            self:_EnterGuardRedSkill("parry success delay elapsed")
        end
        return
    end

    if self._guardState == GUARD_RED_STATE_SKILL then self:_TryThreeStateDetector(BALL_COLOR_RED) end
    -- RedSkill只等011或确认被打出；010主动回收后不得续建检测弹。
end
--#endregion

--#region 闪避接管（蓝球激活 -> 8500030 -> Char_8510）

function XChar8511:_ForceDodgeLoopAction(reason)
    if not self._dodgeProtectionStarted then return false end
    if self._dodgeLoopStarted or self._dodgeLoopActionSwitching then
        return true
    end

    self._dodgeLoopActionSwitching = true
    local started = self:_TryThreeStateAction("dodge_loop", DODGE_LOOP_ACTION_ID, nil, DODGE_EXIT_CLEANUP_BUFF_ID)
    self._dodgeLoopActionSwitching = false
    if started then
        self._dodgeLoopStarted = true
        if IsDebug then
            Warning("[8511][DodgeTakeover] force loop 8500031: " .. tostring(reason))
        end
        return true
    end

    if IsDebug then
        Warning("[8511][DodgeTakeover] force loop 8500031 failed: " .. tostring(reason))
    end
    return false
end
-- 【闪避进场】仅蓝球激活开启，030起手动作由状态树播放。
function XChar8511:_EnterDodgeTakeover()
    if not self:HasActiveSignalBall(BALL_COLOR_BLUE) then return end
    if self._dodgeActive then
        return
    end

    self._dodgeDetectorRetired = false
    self._dodgeActive = true
    self._dodgeProtectionStarted = false
    self:_ResetThreeStateRun(BALL_COLOR_BLUE)
    self._dodgeElapsed = 0
    self._dodgeHitReduceTotal = 0
    self._dodgeLastHitTime = -9999
    self._dodgeLoopActionSwitching = false
    self._dodgeBlueStarted = false
    self._dodgeBlueTime = 0
    self._dodgeLoopStarted = false
    self._dodgeWindowStarted = false
    self._dodgeWindowEnd = 0
    self._dodgeWindowActionCasting = false
    self._dodgeWindowActionStartTime = 0
    self._dodgeBlueAttackDetectMissileUUID = 0
    self._dodgeBlueAttackDetectMissileActive = false
    self._dodgeBlueAttackDetectMissileCreated = false
    self._dodgeSkillStarted = false
    self._dodgeRegularHitEnabled = false
    self._dodgeSuperHitListenEnabled = false
    self:_ClearDodgePendingWindowHit()
    self._dodgeUpdateSequence = 0

    -- 球激活由状态树控制，通用同步只负责未激活球与030配套。
    -- BlueWait只准备，不加防护或推进时长；真实030成功后由BlueStart开始原流程。
    -- 8500030 起手由状态树的“闪避”节点播放；这里不再重复 Cast，避免把状态树起手动作打成 abort。
    if IsDebug then
        Warning("[8511][DodgeTakeover] BlueWait entered by blue activation; wait real 8500030 startup")
    end
end
function XChar8511:_EnterDodgeBlueSkill(reason)
    self:_ClearDodgePendingWindowHit()
    if not self._dodgeActive or self._dodgeSkillStarted then
        return
    end

    self._dodgeSkillStarted = true
    self._dodgeRegularHitEnabled = false
    self._dodgeSuperHitListenEnabled = false
    self._dodgeWindowStarted = false
    self._dodgeWindowActionCasting = false
    self._dodgeWindowActionStartTime = 0
    self._dodgeWindowEnd = 0
    self:_SetThreeStateOwnedFlag("dodge_immune", DODGE_IMMUNE_DAMAGE_FLAG, false)
    self:_StopThreeStateFx("dodge_hit_small")
    self:_StopThreeStateFx("dodge_hit_large")
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BLUE_LIGHT_BUFF_ID, 0)
    self:_ApplyThreeStateAttackReadyBuff("dodge enter BlueSkill: " .. tostring(reason))
    if IsDebug then
        Warning("[8511][DodgeTakeover] enter BlueSkill; keep armor/body/BlueAttack detector, remove immune: " .. tostring(reason))
    end
end

-- 【闪避退出】只在 8500012、BlueAttack 打穿、被打出状态等最终退出时调用。
---@param reason string
function XChar8511:_FinishDodgeTakeover(reason)
    self._dodgeProtectionStarted = false
    if self._threeStateStarted then self._threeStateStarted[BALL_COLOR_BLUE] = false end
    self:_ReleaseDodgeTimeStopLease()
    self:_ClearDodgePendingWindowHit()
    -- 退出/销毁兜底：即使模块标记已关闭，也必须回收仍存在的检测子弹。
    self:_DestroyDodgeBlueAttackDetectMissile("dodge finished: " .. tostring(reason))
    self:ClearSignalBallCycle(BALL_COLOR_BLUE)
    self:_ClearThreeStateFx(BALL_COLOR_BLUE)
    if not self._dodgeActive then
        return
    end

    self._dodgeActive = false
    self._dodgeWindowStarted = false
    self._dodgeWindowActionCasting = false
    self._dodgeWindowActionStartTime = 0
    self._dodgeWindowEnd = 0
    self._dodgeSkillStarted = false
    self._dodgeRegularHitEnabled = false
    self._dodgeSuperHitListenEnabled = false

    -- Lua受击实例已按颜色清理；下面保留原动作状态、身体描边与提示Buff的清理。
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_LOOP_ACTION_ID, 0)
    self:_StopThreeStateFx("dodge_hit_small")
    self:_StopThreeStateFx("dodge_hit_large")
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BODY_EFFECT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BLUE_ACTION_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BLUE_LIGHT_BUFF_ID, 0)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_WINDOW_MARK_BUFF_ID, 0)
    self:_SetThreeStateOwnedFlag("dodge_armor", DODGE_SUPER_ARMOR_FLAG, false)
    self:_SetThreeStateOwnedFlag("dodge_immune", DODGE_IMMUNE_DAMAGE_FLAG, false)

    if IsDebug then
        Warning("[8511][DodgeTakeover] takeover finished: " .. tostring(reason))
    end
end
-- 【闪避步骤 4：普通受击】Lua重播dodge_hit_small/dodge_hit_large，并按自身朝向左侧横移3米。
---@param launcherUUID number
function XChar8511:_OnDodgeRegularHit(launcherUUID)
    if not self._dodgeRegularHitEnabled or self._dodgeSkillStarted or self._dodgeWindowStarted then
        return
    end

    local now = self._proxy:GetFightTime()
    if self._dodgeElapsed < DODGE_ARM_DELAY or now - self._dodgeLastHitTime < DODGE_HIT_CD then
        return
    end

    self._dodgeLastHitTime = now
    if self._dodgeElapsed < DODGE_LOOP_FORCE_DELAY and not self._dodgeLoopStarted then
        self:_ForceDodgeLoopAction("regular hit before " .. tostring(DODGE_LOOP_FORCE_DELAY) .. "s")
    end

    -- 不播放动作：移除旧效果Buff并重建小/大受击Buff，映射见THREE_STATE_FX_CONFIG。
    self:_PlayThreeStateFx("dodge_hit_small")
    self:_PlayThreeStateFx("dodge_hit_large")

    local okTarget, target = pcall(function()
        return self._proxy:TransformPointByActor(self._uuid, { x = -DODGE_DASH_DISTANCE, y = 0, z = 0 })
    end)
    local okPosition, position = pcall(function()
        return self._proxy:GetNpcPosition(self._uuid)
    end)
    if okTarget and okPosition and target ~= nil and position ~= nil then
        -- 位移：按怪物当前朝向换算出的左侧目标点闪现，随后贴地校正。
        local moved = pcall(function()
            self._proxy:SetNpcPosition(self._uuid, { x = target.x, y = position.y, z = target.z }, false)
        end)
        if moved then
            pcall(function()
                self._proxy:TeleportResetNpcOnGround(self._uuid)
            end)
        end
    end
    -- 【闪避步骤 4：位移后转向】完整迁入旧闪避：横移结束后重新朝向攻击者。
    self:_FaceAttackerImmediately(launcherUUID)

    self._dodgeHitReduceTotal = self._dodgeHitReduceTotal + DODGE_HIT_REDUCE_TIME
    if IsDebug then
        Warning("[8511][DodgeTakeover] regular hit: effects 8500036+8500032; left dash distance=" .. tostring(DODGE_DASH_DISTANCE) .. "; duration reduction=" .. tostring(self._dodgeHitReduceTotal) .. "; launcher=" .. tostring(launcherUUID))
    end
end

function XChar8511:_ApplyDodgeTimeStopToNearbyUnits(priorityTargetUUID)
    local affectedMap = {}
    local function addInRange(npcUUID)
        npcUUID = tonumber(npcUUID) or 0
        if npcUUID == 0 or npcUUID == self._uuid or affectedMap[npcUUID]
            or not self._proxy:CheckNpc(npcUUID) then return end
        local okDistance, distance = pcall(function()
            return self._proxy:CalcNpcDistance(self._uuid, npcUUID)
        end)
        if okDistance and (tonumber(distance) or 999999) <= DODGE_TIME_STOP_RANGE then
            affectedMap[npcUUID] = true
        end
    end
    addInRange(priorityTargetUUID)
    local okList, npcList = pcall(function() return self._proxy:GetNpcList() end)
    if okList and npcList ~= nil then
        for _, npcUUID in pairs(npcList) do addInRange(npcUUID) end
    end
    if next(affectedMap) == nil then
        if IsDebug then
            Warning("[8511][DodgeTakeover] time stop skipped: no valid target in range")
        end
        return
    end
    self:_ReleaseDodgeTimeStopLease()
    local lease, reason = ThreeStateTimeStop.Acquire(self._proxy, self._uuid,
        affectedMap, DODGE_TIME_STOP_DURATION, DODGE_TIME_STOP_SCALE)
    self._dodgeTimeStopLease = lease
    if not lease then
        if IsDebug then
            Warning("[8511][DodgeTakeover] time stop not applied: " .. tostring(reason))
        end
        return
    end
    if IsDebug then
        Warning("[8511][DodgeTakeover] time stop acquired; lease=" .. tostring(lease.id) .. "; duration=" .. tostring(DODGE_TIME_STOP_DURATION))
    end
end

---@param targetUUID number
function XChar8511:MoveDodgeToTargetLeft(targetUUID)
    if not targetUUID or targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) then
        return
    end
    local targetX, _, targetZ = self._proxy:TransformPointByActorOptimise(targetUUID, -DODGE_COUNTER_LEFT_DISTANCE, 0, 0)
    local _, selfY = self._proxy:GetNpcPositionOptimise(self._uuid)
    self._proxy:SetNpcPositionOptimise(self._uuid, targetX, selfY, targetZ, false)
    self._proxy:TeleportResetNpcOnGround(self._uuid)
    self:_FaceAttackerImmediately(targetUUID)
    if IsDebug then
        Warning("[8511][DodgeTakeover] 移至目标左侧1.5米", "目标", targetUUID)
    end
end

---@param launcherUUID number
---@param reason string
function XChar8511:_PlayDodgeCounterAction(launcherUUID, reason, acceptedHitTime)
    if not self._dodgeActive
        or not self._dodgeWindowStarted
        or not self._dodgeSuperHitListenEnabled
        or self._dodgeSkillStarted
        or self._dodgeWindowActionCasting then
        if IsDebug then
            Warning("[8511][DodgeTakeover] skip 8500033 dodge counter; active=" .. tostring(self._dodgeActive) .. ", window=" .. tostring(self._dodgeWindowStarted) .. ", superListen=" .. tostring(self._dodgeSuperHitListenEnabled) .. ", skillStarted="
                .. tostring(self._dodgeSkillStarted) .. ", casting=" .. tostring(self._dodgeWindowActionCasting) .. ", reason=" .. tostring(reason))
        end
        return
    end

    -- 延迟到下一帧执行时，仍按命中发生的时刻判断窗口有效性。
    local hitTime = tonumber(acceptedHitTime) or self._proxy:GetFightTime()
    if hitTime > self._dodgeWindowEnd then
        return
    end

    self:_ClearDodgePendingWindowHit()
    self._dodgeWindowActionCasting = true
    self._dodgeWindowActionStartTime = self._proxy:GetFightTime()
    self._dodgeRegularHitEnabled = false
    self._dodgeSuperHitListenEnabled = false
    self:_SetThreeStateOwnedFlag("dodge_immune", DODGE_IMMUNE_DAMAGE_FLAG, false)
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DODGE_BODY_EFFECT_BUFF_ID, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_BODY_EFFECT_BUFF_ID, 1)
    self:_ApplyDodgeTimeStopToNearbyUnits(launcherUUID)
    self:MoveDodgeToTargetLeft(launcherUUID)

    self._dodgeCounterActionStarted = self:_TryThreeStateAction("dodge_counter", DODGE_COUNTER_ACTION_ID, nil, DODGE_EXIT_CLEANUP_BUFF_ID)
    if not self._dodgeCounterActionStarted then self._dodgeWindowActionStartTime = 0; return end

    if IsDebug then
        Warning("[8511][DodgeTakeover] play 8500033 dodge counter: " .. tostring(reason))
    end
end

-- 每帧推进闪避：8 秒基础时长、受击扣时、蓝光、0.4 秒后窗口、窗口内受击播 8500033，超时发 8500010。
---@param dt number
function XChar8511:_UpdateDodgeTakeover(dt)
    if not self._dodgeActive then return end
    if not self._dodgeProtectionStarted then
        if self:_UpdateThreeStateStartupGate(BALL_COLOR_BLUE, dt) then
            self:_EnterDodgeBlueStart("real startup observed by event/poll")
        end
        return
    end
    self._dodgeUpdateSequence = (self._dodgeUpdateSequence or 0) + 1
    if self:_UpdateDodgePendingWindowHit() then return end
    if self._dodgeActive and self._dodgeElapsed >= DODGE_ARM_DELAY then self:_TryThreeStateDetector(BALL_COLOR_BLUE) end
    if not self._dodgeActive or self._dodgeSkillStarted then
        return
    end

    self._dodgeElapsed = self._dodgeElapsed + dt
    local now = self._proxy:GetFightTime()
    local dodgeRealTime = DODGE_DURATION - self._dodgeHitReduceTotal

    -- 【闪避步骤 3：循环动作】真实030成功后计时，1.5秒强制切8500031循环。
    if not self._dodgeLoopStarted
        and not self._dodgeWindowActionCasting
        and self._dodgeElapsed >= DODGE_LOOP_FORCE_DELAY then
        self:_ForceDodgeLoopAction("delay " .. tostring(DODGE_LOOP_FORCE_DELAY) .. "s elapsed")
    end

    -- 【闪避步骤 4：蓝攻检测】进入 0.5 秒后创建 8500002 检测子弹，挂在自己身上等待 BlueAttack 子弹对撞。


    -- 【闪避步骤 5：蓝光】时长到点，强制播放 8500034 并添加 8500046 蓝光提示特效。
    if not self._dodgeBlueStarted and self._dodgeElapsed >= dodgeRealTime then
        if not self:_TryThreeStateAction("dodge_blue", DODGE_BLUE_ACTION_ID, nil, DODGE_EXIT_CLEANUP_BUFF_ID) then return end
        self._dodgeBlueStarted = true
        self._dodgeBlueTime = now
        self._dodgeRegularHitEnabled = false

        self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_BLUE_LIGHT_BUFF_ID, 1)
        if IsDebug then
            Warning("[8511][DodgeTakeover] blue phase started; play 8500034 and wait " .. tostring(DODGE_BLUE_DELAY) .. "s")
        end
    end

    -- 【闪避步骤 6：窗口】蓝光后 0.4 秒，开启 2 秒窗口；BlueAttack 打穿继续常驻监听，普通受击只在本窗口触发 8500033。
    if self._dodgeBlueStarted and not self._dodgeWindowStarted and now >= self._dodgeBlueTime + DODGE_BLUE_DELAY then
        self._dodgeWindowStarted = true
        self._dodgeWindowEnd = now + DODGE_WINDOW_DURATION
        self._dodgeSuperHitListenEnabled = true
        -- 窗口期要能收到受击接口，因此移除无敌；霸体仍保留，避免被普通攻击打出闪避状态。
        self:_SetThreeStateOwnedFlag("dodge_immune", DODGE_IMMUNE_DAMAGE_FLAG, false)
        if IsDebug then
            Warning("[8511][DodgeTakeover] blue delay elapsed; two-second result window opened; immune removed for hit callback")
        end
    end

    -- 【闪避步骤 8：窗口超时】2 秒内未受击，进入 BlueSkill：发 8500010，继续保留霸体/身体/BlueAttack 打穿监听。
    if self._dodgeWindowStarted and not self._dodgeWindowActionCasting and now >= self._dodgeWindowEnd then
        self:_EnterDodgeBlueSkill("two-second window timeout")
        return
    end

    if self._dodgeWindowActionCasting and not self._dodgeCounterActionStarted then
        self._dodgeCounterActionStarted = self:_TryThreeStateAction("dodge_counter", DODGE_COUNTER_ACTION_ID, nil, DODGE_EXIT_CLEANUP_BUFF_ID)
        if self._dodgeCounterActionStarted then self._dodgeWindowActionStartTime = now end
    end
    -- 兜底只从033真正播放成功开始计时。
    if self._dodgeWindowActionCasting
        and self._dodgeWindowActionStartTime > 0
        and now >= self._dodgeWindowActionStartTime + DODGE_WINDOW_ACTION_FALLBACK_DURATION then
        self:_EnterDodgeBlueSkill("8500033 exit event fallback timeout")
    end
end
--#endregion

--#region 霸体接管（黄球激活 -> 8500060 -> Char_8510）

-- YellowTime：仅黄球激活后进入。开始时加身体特效、模型放大 Buff 和霸体 Flag；
-- 1.5 秒强制播 8500061；3.5 秒投放 8500010，后续技能完全交给状态树。Lua 只监听 8500013 或被打出状态清理。
function XChar8511:_EnterArmorTakeover()
    if not self:HasActiveSignalBall(BALL_COLOR_YELLOW) then return end
    if self._armorActive then
        return
    end

    self._armorActive = true
    self:_ResetThreeStateRun(BALL_COLOR_YELLOW)
    self._armorElapsed = 0
    self._armorLastHitTime = -9999
    self._armorReady = true
    self._armorLoopActionForced = false
    self._armorAttackReadyApplied = false

    self._proxy:ApplyMagic(self._uuid, self._uuid, ARMOR_BODY_EFFECT_BUFF_ID, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, ARMOR_MODEL_SCALE_BUFF_ID, 1)
    self:_SetThreeStateOwnedFlag("armor_armor", ARMOR_SUPER_ARMOR_FLAG, true)
    self._armorStartActionCast = self:_TryThreeStateAction("armor_start", ARMOR_START_ACTION_ID, nil, ARMOR_EXIT_CLEANUP_BUFF_ID)
end

function XChar8511:_FinishArmorTakeover(reason)
    if self._threeStateStarted then self._threeStateStarted[BALL_COLOR_YELLOW] = false end
    self:ClearSignalBallCycle(BALL_COLOR_YELLOW)
    self:_ClearThreeStateFx(BALL_COLOR_YELLOW)
    if not self._armorActive then
        return
    end

    self._armorActive = false
    self._armorReady = false
    self._armorLoopActionForced = false
    self._armorAttackReadyApplied = false

    for _, id in ipairs({
        ARMOR_LOOP_BUFF_ID,
        ARMOR_BODY_EFFECT_BUFF_ID,
        ARMOR_MODEL_SCALE_BUFF_ID,
        ARMOR_STATE_BUFF_ID,
        ARMOR_WINDOW_MARK_BUFF_ID,
    }) do
        self._proxy:RemoveBuffByKindAndCount(self._uuid, id, 0)
    end
    self:_SetThreeStateOwnedFlag("armor_armor", ARMOR_SUPER_ARMOR_FLAG, false)

    if IsDebug then
        Warning("[8511][ArmorTakeover] takeover finished: " .. tostring(reason))
    end
end

---@param reason string

-- 霸体普通受击：进入YellowTime后生效；转向并重播Lua的armor_hit特效（原8500066）。
function XChar8511:_OnArmorRegularHit(launcherUUID)
    local now = self._proxy:GetFightTime()
    if not self._armorReady or now - self._armorLastHitTime < ARMOR_HIT_CD then
        return
    end

    self._armorLastHitTime = now
    self:_FaceAttackerImmediately(launcherUUID)
    self:_PlayThreeStateFx("armor_hit")
end

-- 霸体新流程：开始后 1.5 秒强制播放 8500061；3.5 秒直接投放 8500010。
function XChar8511:_UpdateArmorTakeover(dt)
    if not self._armorActive then
        return
    end

    if not self._armorStartActionCast then
        self._armorStartActionCast = self:_TryThreeStateAction("armor_start", ARMOR_START_ACTION_ID, nil, ARMOR_EXIT_CLEANUP_BUFF_ID)
        if not self._armorStartActionCast then return end
    end
    self._armorElapsed = self._armorElapsed + dt

    if not self._armorLoopActionForced and self._armorElapsed >= ARMOR_READY_DELAY then
        self._armorLoopActionForced = self:_TryThreeStateAction("armor_loop", ARMOR_LOOP_ACTION_ID, nil, ARMOR_EXIT_CLEANUP_BUFF_ID)
        if IsDebug then
            Warning("[8511][ArmorTakeover] armor 1.5s: force loop 8500061")
        end
    end

    if self._armorReady
        and self._armorLoopActionForced
        and not self._armorAttackReadyApplied
        and self._armorElapsed >= ARMOR_READY_DELAY + ARMOR_ATTACK_READY_DELAY then
        self._armorAttackReadyApplied = true
        self:_ApplyThreeStateAttackReadyBuff("armor 2s ready finished")
        if IsDebug then
            Warning("[8511][ArmorTakeover] armor attack-ready buff 8500010 applied; wait state-tree cleanup")
        end
    end
end

--#endregion

--#region 仇恨系统

-- 给单个玩家补初始仇恨：开局（ScriptInit）与玩家复活（OnNpcReviveEvent）都会调用。
---@param npcUUID number 目标玩家 UUID
function XChar8511:_AddInitialPlayerThreat(npcUUID)
    if not self._proxy:CheckNpc(self._uuid) or not self._proxy:CheckNpc(npcUUID) then
        return
    end

    -- 第 3 个参数是仇恨比例（0 表示不改比例），第 4 个是仇恨值。
    self._proxy:AddThreat(self._uuid, npcUUID, 0, INITIAL_PLAYER_THREAT_VALUE)
end

-- 选择“最近的合法玩家”作为仇恨目标。
-- 当前实验：ScriptInit 里已暂停调用这个过程，保留代码方便随时切回。
function XChar8511:_SetNearestPlayerAsThreatTarget()
    local nearestTarget = 0
    local nearestDistance = nil
    local playerNpcList = self._proxy:GetPlayerNpcList()

    for _, npcId in pairs(playerNpcList) do
        if self:_IsTargetValid(npcId) then
            local distance = self._proxy:CalcNpcDistance(self._uuid, npcId)
            if not nearestDistance or distance < nearestDistance then
                nearestDistance = distance
                nearestTarget = npcId
            end
        end
    end

    if nearestTarget == 0 then
        return
    end

    self._proxy:AddThreat(self._uuid, nearestTarget, DEFAULT_THREAT_RATIO, DEFAULT_THREAT_VALUE)
    self._proxy:SetMaxThreatValueNpc(self._uuid, nearestTarget)
    self._proxy:SetFightTarget(self._uuid, nearestTarget)
end

-- 仇恨目标兜底链：最高仇恨目标 -> 当前战斗目标 -> 最近玩家。
function XChar8511:_EnsureThreatTarget()
    local maxThreatTarget = 0
    if self._proxy:CheckThreatList(self._uuid) then
        maxThreatTarget = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    end

    if self:_IsTargetValid(maxThreatTarget) then
        -- 强仇仍有效但普通仇恨表被单独清空时，补回树所需目标；已有普通最高值不强制覆盖。
        local valueTarget = self._proxy:GetMaxThreatValueNpc(self._uuid) or 0
        if not self:_IsTargetValid(valueTarget) then
            self._proxy:SetMaxThreatValueNpc(self._uuid, maxThreatTarget)
        end
        self._proxy:SetFightTarget(self._uuid, maxThreatTarget)
        return
    end

    local fightTarget = self._proxy:GetFightTargetId(self._uuid) or 0
    if self:_IsTargetValid(fightTarget) then
        self._proxy:SetMaxThreatValueNpc(self._uuid, fightTarget)
        return
    end

    self:_SetNearestPlayerAsThreatTarget()
end

-- 每帧维护“仇恨目标 Magic”：
-- 1) 身上没有仇恨来源 Magic（105257）时关闭窗口并清标记；
-- 2) 窗口刚开启时允许施加一次；
-- 3) 取当前最高仇恨目标，合法才施加 THREAT_TARGET_MAGIC_ID。
function XChar8511:_UpdateThreatTargetMagic()
    local hasSourceMagic = self._proxy:CheckBuffByKind(self._uuid, THREAT_TRIGGER_SOURCE_MAGIC_ID)
    if not hasSourceMagic then
        self._threatTargetMagicActive = false
        self._threatTargetMagicApplied = false
        return
    end

    if not self._threatTargetMagicActive then
        self._threatTargetMagicActive = true
        self._threatTargetMagicApplied = false
    end

    if self._threatTargetMagicApplied then
        return
    end

    local targetNpcId = 0
    if self._proxy:CheckThreatList(self._uuid) then
        targetNpcId = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    end

    -- 仇恨实验：暂停 Magic 选目标时的仇恨补充。
    -- if not self:_IsTargetValid(targetNpcId) then
    --     self:_EnsureThreatTarget()
    --     if self._proxy:CheckThreatList(self._uuid) then
    --         targetNpcId = self._proxy:GetMaxThreatNpc(self._uuid) or 0
    --     end
    -- end

    if not self:_IsTargetValid(targetNpcId) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, targetNpcId, THREAT_TARGET_MAGIC_ID, 1)
    self._threatTargetMagicApplied = true
end

--#endregion

--#region 反击计数（Counter）

-- 计数归零：把当前值与计时器都复位。
function XChar8511:_ResetCounterValue()
    self._counterCurrentValue = self._counterInitialValue
    self._counterValueResetTimer = 0
end

-- 每次受击累加计数；达到阈值立即触发 COUNTER_TRIGGER_MAGIC_ID 并归零。
function XChar8511:_AddCounterValue()
    self._counterCurrentValue = self._counterCurrentValue + COUNTER_VALUE_PER_HIT
    self._counterValueResetTimer = 0

    if self._counterCurrentValue < self._counterValueThreshold then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, COUNTER_TRIGGER_MAGIC_ID, 1)
    self:_ResetCounterValue()
end

-- 每帧推进归零计时：超过 COUNTER_VALUE_RESET_INTERVAL 没有新受击就清零。
---@param dt number
function XChar8511:_UpdateCounterValue(dt)
    if self._counterCurrentValue == self._counterInitialValue then
        return
    end

    self._counterValueResetTimer = self._counterValueResetTimer + dt
    if self._counterValueResetTimer >= COUNTER_VALUE_RESET_INTERVAL then
        self:_ResetCounterValue()
    end
end

--#endregion

--#region 连段护盾（Combo Protector）

-- 护盾值变化事件：连段动作期间护盾从“有”到“无”即视为护盾被打掉。
function XChar8511:XNpcChangeProtectorArgs(launcherId, targetId, value, totalValue)
    Base.XNpcChangeProtectorArgs(self, launcherId, targetId, value, totalValue)

    if targetId ~= self._uuid then
        return
    end

    -- 不在连段里、当前动作也不是连段动作时，不参与护盾判定。
    if not self._comboSkillCasting and not self._proxy:CheckNpcCurrentAction(self._uuid, COMBO_SKILL_ACTION_ID) then
        return
    end

    if totalValue > 0 then
        self._comboSkillCasting = true
        self._comboSkillHadProtector = true
        return
    end

    if self._comboSkillHadProtector and totalValue <= 0 then
        self:_OnComboSkillShieldBreak()
    end
end

-- 连段护盾状态复位：退出连段、护盾结算后都要调用，避免残留标记误触发。
function XChar8511:_ResetComboSkillState()
    self._comboSkillCasting = false
    self._comboSkillHadProtector = false
end

-- 护盾被打掉：施加护盾破碎标记 Magic，并复位状态。
function XChar8511:_OnComboSkillShieldBreak()
    self._proxy:AddBuff(self._uuid, SHIELD_BREAK_MAGIC_ID)
    self:_ResetComboSkillState()
end

-- 每帧同步连段护盾状态（事件可能漏帧，这里做兜底）：
-- 动作结束后复位；动作中护盾值 > 0 记一次“曾经有护盾”，随后护盾归零即判定破碎。
---@return boolean 是否仍处于受护盾保护的连段动作中
function XChar8511:_UpdateComboSkillState()
    if not self._proxy:CheckNpcCurrentAction(self._uuid, COMBO_SKILL_ACTION_ID) then
        if self._comboSkillCasting then
            self:_ResetComboSkillState()
        end
        return false
    end

    if self._proxy:CheckNpcCurActionIsDone(self._uuid) then
        self:_ResetComboSkillState()
        return false
    end

    self._comboSkillCasting = true

    local protectorValue = self._proxy:GetNpcProtector(self._uuid)
    if protectorValue > 0 then
        self._comboSkillHadProtector = true
    end

    if self._comboSkillHadProtector and protectorValue <= 0 then
        self:_OnComboSkillShieldBreak()
        return false
    end

    return true
end

--#endregion

--#region 破韧（Break Gauge）

-- 破韧扣减：优先使用传入值，未传则用默认扣减量；减到 0 时以 Break 条件清零。
---@param deductValue number|nil
function XChar8511:_DeductBreakGauge(deductValue)
    local currentBreakGauge = self._proxy:GetNpcBreakGauge(self._uuid) or 0
    local resultBreakGauge = currentBreakGauge - (deductValue or BREAK_GAUGE_DEDUCT_VALUE)

    if resultBreakGauge <= 0 then
        self._proxy:SetNpcBreakGauge(self._uuid, 0, ENpcBreakStateCondition.Break)
        return
    end

    self._proxy:SetNpcBreakGauge(self._uuid, resultBreakGauge, ENpcBreakStateCondition.Break)
end


-- 破韧开始（对齐 8025 的 OnNormalBrokenBefore）：进入破韧瞬间补"破韧通知 + 禁用韧性恢复 + 破韧标记 + 通用瘫痪"。
-- 说明：8510 继承 XFightBase，基类不会自动施加这组 buff（8025 继承 XHaru20MonsterBase，
-- 它会在 OnNormalBrokenBefore 里自动加前两个），因此这里按 8025 的最终效果显式施加。
function XChar8511:OnNpcBrokenBefore(launcherUUID, targetUUID, magicId)
    Base.OnNpcBrokenBefore(self, launcherUUID, targetUUID, magicId)

    if targetUUID ~= self._uuid then
        return
    end

    self:_ClearThreeStateTakeoverBuffsForForcedState("NpcBrokenBefore")

    if IsDebug then
        Warning("[8511][Break] " .. BuildBreakEventSnapshot(self, "事件：Npc破韧前（EWorldEvent.NpcBrokenBefore / 状态树事件名：Npc破韧前）- 加Buff前", launcherUUID, targetUUID, magicId))
    end

    -- 破韧通知：SetNpcPoiseBreakAtkTarget（角色侧破韧追击用）。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_NOTIFY_MAGIC_ID, 1)
    -- 破韧追击中禁用怪物韧性恢复：和破韧通知 / 通用瘫痪同条件添加。
    -- 1000522 暂时注销：先验证是否因禁用韧性恢复导致 RecoverBrokenAfter 不触发。
    -- self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_DISABLE_RECOVER_MAGIC_ID, 1)
    -- 破韧标记：纯标记，无实际效果。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID, 1)
    -- 通用瘫痪：SetNpcParalysis 1|Stun|0|0|0（参数与 8025 保持一致，用 0,0,0）。
    self._proxy:ApplyMagic(self._uuid, self._uuid, NORMAL_BREAK_PARALYSIS_MAGIC_ID, 0, 0, 0)

    local hasCurrentAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if IsDebug then
        Warning("[8511][Break] enter broken; currentAction=" .. tostring(hasCurrentAction and currentActionId or "nil") .. "; paralysisMagic=" .. tostring(NORMAL_BREAK_PARALYSIS_MAGIC_ID) .. " SetNpcParalysis(Stun); launcher=" .. tostring(launcherUUID)
            .. "; triggerMagic=" .. tostring(magicId))
    end
end

-- 韧性恢复开始（对齐 8025 的 OnNormalBrokenRecoverBefore）：先摘破韧标记。
function XChar8511:OnNpcRecoverBrokenBefore(targetUUID)
    Base.OnNpcRecoverBrokenBefore(self, targetUUID)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_STATE_MARK_MAGIC_ID)
end

-- 韧性恢复结束（对齐 8025 的 OnNormalBrokenRecoverAfter）：再摘破韧通知与通用瘫痪。
function XChar8511:OnNpcRecoverBrokenAfter(targetUUID)
    Base.OnNpcRecoverBrokenAfter(self, targetUUID)

    if targetUUID ~= self._uuid then
        return
    end

    if IsDebug then
        Warning("[8511][Break] " .. BuildBreakEventSnapshot(self, "事件：Npc恢复韧性后（EWorldEvent.NpcRecoverBrokenAfter / 状态树事件名：Npc恢复韧性后）- 移除Buff前", nil, targetUUID, nil))
    end

    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_NOTIFY_MAGIC_ID)
    -- 1000522 暂时注销：进入时未添加，这里也不再移除。
    -- self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_DISABLE_RECOVER_MAGIC_ID)
    self._proxy:RemoveBuff(self._uuid, NORMAL_BREAK_PARALYSIS_MAGIC_ID)

    if IsDebug then
        Warning("[8511][Break] " .. BuildBreakEventSnapshot(self, "事件：Npc恢复韧性后（EWorldEvent.NpcRecoverBrokenAfter / 状态树事件名：Npc恢复韧性后）- 移除Buff后", nil, targetUUID, nil))
    end
end

-- 破韧完成：自己挂破韧标记，并给攻击者挂标记 + 顿帧表现。
function XChar8511:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNpcBrokenAfter(self, launcherUUID, targetUUID, magicId)

    if targetUUID ~= self._uuid then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BROKEN_SELF_MAGIC_ID, 1)

    if not self:_IsTargetValid(launcherUUID) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, launcherUUID, BROKEN_ATTACKER_MAGIC_ID, 1)
    -- 8500306 为全组共用的顿帧表现（与拼刀共用同一 Magic）。
    self._proxy:ApplyMagic(self._uuid, launcherUUID, 8500306, 1)
end

-- 破韧扣减入口：走加 Buff 事件，buffTableId 或 buffId 命中破韧通道 Magic 时扣一次。
function XChar8511:OnNpcAddBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    Base.OnNpcAddBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffId)

    if npcUUID ~= self._uuid then
        return
    end

    if buffTableId == GUARD_PLAYER_LOCK_KEYS.ArmorBreakBuffId or buffId == GUARD_PLAYER_LOCK_KEYS.ArmorBreakBuffId then
        self:TryNotifyCommanderByArmorBreakBuff()
        return
    end


    -- 011/012 明确结束对应检测子弹，不依赖模块 active 标记或 Buff 覆盖顺序。
    if buffTableId == GUARD_EXIT_CLEANUP_BUFF_ID or buffId == GUARD_EXIT_CLEANUP_BUFF_ID then
        self:_DestroyGuardRedAttackDetectMissile("exit buff 8500011 added")
        self:ClearSignalBallCycle(BALL_COLOR_RED)
    elseif buffTableId == DODGE_EXIT_CLEANUP_BUFF_ID or buffId == DODGE_EXIT_CLEANUP_BUFF_ID then
        self:_DestroyDodgeBlueAttackDetectMissile("exit buff 8500012 added")
        self:ClearSignalBallCycle(BALL_COLOR_BLUE)
    elseif buffTableId == ARMOR_EXIT_CLEANUP_BUFF_ID or buffId == ARMOR_EXIT_CLEANUP_BUFF_ID then
        self:ClearSignalBallCycle(BALL_COLOR_YELLOW)
    end

    if buffTableId == SUPER_HARD_SKILL_CD_BUFF_ID or buffId == SUPER_HARD_SKILL_CD_BUFF_ID then
        self:_TryEnableSuperHardSkillCd("OnNpcAddBuffEvent")
    end

    if buffTableId == SPECIAL_MODE_DUMMY_BUFF_ID or buffId == SPECIAL_MODE_DUMMY_BUFF_ID then
        self:_PushSpecialModeByBuff(SPECIAL_MODE_DUMMY, "OnNpcAddBuffEvent 8500602")
        return
    end

    if buffTableId == SPECIAL_MODE_ROTATE_SKILL_BUFF_ID or buffId == SPECIAL_MODE_ROTATE_SKILL_BUFF_ID then
        self:_PushSpecialModeByBuff(SPECIAL_MODE_ROTATE_SKILL, "OnNpcAddBuffEvent 8500603")
        return
    end

    if buffTableId == SPECIAL_MODE_THREE_STATE_BUFF_ID or buffId == SPECIAL_MODE_THREE_STATE_BUFF_ID then
        self:_PushSpecialModeByBuff(SPECIAL_MODE_THREE_STATE, "OnNpcAddBuffEvent 8500604")
        return
    end

    if self:_ApplySignalBallBuffRule(tonumber(buffTableId) or 0, "OnNpcAddBuffEvent") then
        return
    end
    if self:_ApplySignalBallBuffRule(tonumber(buffId) or 0, "OnNpcAddBuffEvent") then
        return
    end

    if buffTableId == GUARD_EXIT_CLEANUP_BUFF_ID or buffId == GUARD_EXIT_CLEANUP_BUFF_ID
        or buffTableId == DODGE_EXIT_CLEANUP_BUFF_ID or buffId == DODGE_EXIT_CLEANUP_BUFF_ID
        or buffTableId == ARMOR_EXIT_CLEANUP_BUFF_ID or buffId == ARMOR_EXIT_CLEANUP_BUFF_ID then
        local exitBuffId = buffTableId
        if exitBuffId ~= GUARD_EXIT_CLEANUP_BUFF_ID and exitBuffId ~= DODGE_EXIT_CLEANUP_BUFF_ID
            and exitBuffId ~= ARMOR_EXIT_CLEANUP_BUFF_ID then
            exitBuffId = buffId
        end
        self:_ExitThreeStateByStateTreeCleanup("OnNpcAddBuffEvent three-state exit buff "
            .. tostring(exitBuffId), exitBuffId)
        return
    end

    -- 接管 Buff 已在上方按通用球规则处理；这里不再走旧入口。
    if buffTableId == GUARD_TAKEOVER_BUFF_ID
        or buffId == GUARD_TAKEOVER_BUFF_ID
        or buffTableId == DODGE_TAKEOVER_BUFF_ID
        or buffId == DODGE_TAKEOVER_BUFF_ID
        or buffTableId == ARMOR_TAKEOVER_BUFF_ID
        or buffId == ARMOR_TAKEOVER_BUFF_ID then
        return
    end

    if buffTableId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID and buffId ~= BREAK_GAUGE_DEDUCT_MAGIC_ID then
        return
    end

    self:_DeductBreakGauge()
end

function XChar8511:OnNpcRemoveBuffEvent(casterUUID, npcUUID, buffTableId, buffKinds, buffId)
    Base.OnNpcRemoveBuffEvent(self, casterUUID, npcUUID, buffTableId, buffKinds, buffId)

    if npcUUID ~= self._uuid then
        return
    end

    if buffTableId == GUARD_PLAYER_LOCK_KEYS.ArmorBreakBuffId or buffId == GUARD_PLAYER_LOCK_KEYS.ArmorBreakBuffId then
        self._armorBreakBuffNotified = false
    end

    if buffTableId == SUPER_HARD_SKILL_CD_BUFF_ID or buffId == SUPER_HARD_SKILL_CD_BUFF_ID then
        self:_TryEnableSuperHardSkillCd("OnNpcRemoveBuffEvent 8500601")
    end

    -- 010 被状态树覆盖/移除时立即回收红蓝检测子弹；完整状态退出仍由 011/012 或受击处理。
    -- 必须放在下方清理重入保护之前，兼容先移除 010、后通知退出 Buff 添加的顺序。
    if buffTableId == THREE_STATE_ATTACK_READY_BUFF_ID or buffId == THREE_STATE_ATTACK_READY_BUFF_ID then
        self:_DestroyGuardRedAttackDetectMissile("attack-ready buff 8500010 removed")
        self:_DestroyDodgeBlueAttackDetectMissile("attack-ready buff 8500010 removed")
    end

    if self._threeStateStateTreeCleaning
        and (buffTableId == THREE_STATE_ATTACK_READY_BUFF_ID
            or buffId == THREE_STATE_ATTACK_READY_BUFF_ID
            or buffTableId == GUARD_TAKEOVER_BUFF_ID
            or buffId == GUARD_TAKEOVER_BUFF_ID
            or buffTableId == DODGE_TAKEOVER_BUFF_ID
            or buffId == DODGE_TAKEOVER_BUFF_ID
            or buffTableId == ARMOR_TAKEOVER_BUFF_ID
            or buffId == ARMOR_TAKEOVER_BUFF_ID) then
        return
    end

    if self._threeStateForcedClearing
        and (buffTableId == THREE_STATE_ATTACK_READY_BUFF_ID
            or buffId == THREE_STATE_ATTACK_READY_BUFF_ID
            or buffTableId == GUARD_TAKEOVER_BUFF_ID
            or buffId == GUARD_TAKEOVER_BUFF_ID
            or buffTableId == DODGE_TAKEOVER_BUFF_ID
            or buffId == DODGE_TAKEOVER_BUFF_ID
            or buffTableId == ARMOR_TAKEOVER_BUFF_ID
            or buffId == ARMOR_TAKEOVER_BUFF_ID) then
        return
    end

    if self._specialMode == SPECIAL_MODE_THREE_STATE
        and (buffTableId == THREE_STATE_ATTACK_READY_BUFF_ID or buffId == THREE_STATE_ATTACK_READY_BUFF_ID) then
        -- 三状态统一退出只认：被打出状态，或状态树投放 8500011/8500012/8500013。
        -- 8500010 被覆盖/移除本身不再作为退出依据。
        return
    end

end
--#endregion

--#region 拼刀 / 弹刀（Parry / Counter）

-- 挂载弹刀 / 拼刀通用模块（幂等：ScriptInit 会在 GainControl 时重复执行）
-- 当前仅保留既有拼刀 Buff_8500209.lua 挂载；普通弹刀不挂 Buff 主控。
function XChar8511:_MountParryModules()
    if self._parryModuleMounted then
        return
    end

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._parryModuleMounted = true

    if ENABLE_LUA_PARRY then
        -- 旧逻辑仍在跑时不要挂模块，避免双份削韧/双份标记
        return
    end


    self._proxy:ApplyMagic(self._uuid, self._uuid, WRESTLE_MODULE_BUFF_ID, 1)
end

-- 给目标批量施加弹刀相关 Magic（先校验目标存活/合法，避免打空气）。
---@param targetNpcUUID number
---@param magicIds table<number, number>
function XChar8511:_ApplyCounterMagics(targetNpcUUID, magicIds)
    if not self._proxy:CheckNpc(targetNpcUUID) then
        return
    end

    for _, magicId in ipairs(magicIds) do
        self._proxy:AddBuff(targetNpcUUID, magicId)
    end
end

-- 弹刀触发主逻辑：
-- 1) 对自己：可选施加顿帧与破韧扣减 Magic，并施加本次拼刀 Magic；
-- 2) 对弹刀者：发射反馈子弹 + 施加拼刀 Magic；
-- 3) 重拼刀额外补镜头表现，并把角色顿帧延后 0.1 秒（等进入弹刀动作后再顿）。
---@param counterNpcUUID number
---@param magicIds table<number, number>
---@param addExtraBreakGaugeMagic boolean
function XChar8511:_AddCounterTriggerMagic(counterNpcUUID, magicIds, addExtraBreakGaugeMagic)
    if not self._proxy:CheckNpc(counterNpcUUID) then
        return
    end

    if self._proxy:CheckNpc(self._uuid) then
        if addExtraBreakGaugeMagic then
            -- 重弹刀：怪物立即顿帧，角色仍延后0.1秒。
            self._proxy:AddBuff(self._uuid, 8500310)
        end
        self:_ApplyCounterMagics(self._uuid, magicIds)
        if addExtraBreakGaugeMagic then
            self._proxy:AddBuff(self._uuid, BREAK_GAUGE_DEDUCT_MAGIC_ID)
        end
    end

    -- self._proxy:AddBuff(counterNpcUUID, COUNTER_SHARED_MAGIC_ID) -- 试验：关闭弹刀公共顿帧8500310
    self._proxy:LaunchMissile(counterNpcUUID, counterNpcUUID, COUNTER_MISSILE_LAUNCH_ID, COUNTER_MISSILE_ID, 1)
    self:_ApplyCounterMagics(counterNpcUUID, magicIds)
    if addExtraBreakGaugeMagic then
        -- 重弹刀镜头仅作用于弹刀者。
        self._proxy:AddBuff(counterNpcUUID, 8500335)
        self._proxy:AddBuff(counterNpcUUID, 8500336)
        self._proxy:AddBuff(counterNpcUUID, 8500356)
        -- 角色顿帧延后0.1秒，等待进入弹刀动作。
        self._proxy:AddTimerTask(0.1, function()
            if self._proxy:CheckNpc(counterNpcUUID) then
                self._proxy:AddBuff(counterNpcUUID, 8500337)
            end
        end)
    end
end

-- 真实子弹对撞：仅接受本轮红8500001或蓝8500002检测器；非破防不消耗检测器。
function XChar8511:OnMissileEnterMissile(triggerMissileUUID, triggerLauncherUUID, targetMissileUUID, targetLauncherUUID)
    Base.OnMissileEnterMissile(self, triggerMissileUUID, triggerLauncherUUID, targetMissileUUID, targetLauncherUUID)

    local selfMissileUUID, enemyMissileUUID, enemyNpcUUID, detectorTemplateId
    local redDetectorUUID = self._guardRedAttackDetectMissileUUID or 0
    local blueDetectorUUID = self._dodgeBlueAttackDetectMissileUUID or 0
    if self._guardActive and self._guardRedAttackDetectMissileActive then
        if triggerLauncherUUID == self._uuid and triggerMissileUUID == redDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = triggerMissileUUID, targetMissileUUID, targetLauncherUUID
        elseif targetLauncherUUID == self._uuid and targetMissileUUID == redDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = targetMissileUUID, triggerMissileUUID, triggerLauncherUUID
        end
        if selfMissileUUID then detectorTemplateId = GUARD_RED_ATTACK_DETECT_MISSILE_ID end
    end
    if not selfMissileUUID and self._dodgeActive and self._dodgeBlueAttackDetectMissileActive then
        if triggerLauncherUUID == self._uuid and triggerMissileUUID == blueDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = triggerMissileUUID, targetMissileUUID, targetLauncherUUID
        elseif targetLauncherUUID == self._uuid and targetMissileUUID == blueDetectorUUID then
            selfMissileUUID, enemyMissileUUID, enemyNpcUUID = targetMissileUUID, triggerMissileUUID, triggerLauncherUUID
        end
        if selfMissileUUID then detectorTemplateId = DODGE_BLUE_ATTACK_DETECT_MISSILE_ID end
    end
    if not selfMissileUUID or selfMissileUUID == 0 or enemyMissileUUID == nil or enemyMissileUUID == 0 then
        return
    end
    if enemyNpcUUID == nil or enemyNpcUUID == 0 or enemyNpcUUID == self._uuid
        or self._proxy:CompareNpcCamp(self._uuid, enemyNpcUUID) then
        return
    end

    -- PT指挥官攻击优先于RedAttack/BlueAttack与弹刀/超算；只接本轮真实检测弹。
    if self:_TryBreakThreeStateByCommanderPt(enemyNpcUUID, "detector collision") then return end

    local ownSuccess, ownTemplateId = self._proxy:MissileUUIDToTemplateId(selfMissileUUID)
    local enemySuccess, enemyTemplateId = self._proxy:MissileUUIDToTemplateId(enemyMissileUUID)
    if not ownSuccess or ownTemplateId ~= detectorTemplateId or not enemySuccess then
        return
    end
    local ownTags = self._proxy:GetMissileTemplateTags(ownTemplateId)
    local enemyTags = self._proxy:GetMissileTemplateTags(enemyTemplateId)
    local reason = "MissileEnterMissile enemyTemplate=" .. tostring(enemyTemplateId)
        .. "; detector=" .. tostring(selfMissileUUID) .. "; enemyMissile=" .. tostring(enemyMissileUUID)

    if detectorTemplateId == DODGE_BLUE_ATTACK_DETECT_MISSILE_ID then
        -- 必须是本轮8500002检测弹与敌方BlueAttack对撞，普通受击不作为蓝攻破防入口。
        if self:_IsDodgeBlueAttackTag(ownTags) and self:_IsDodgeBlueAttackTag(enemyTags) then
            self:_OnDodgeBlueAttackDetectTriggered(reason, enemyNpcUUID, enemyTemplateId)
        end
        return
    end

    if not self:_IsGuardRedAttackTag(ownTags) then
        return
    end
    if IsDebug then
        Warning("[8511][GuardTakeover] detector collision: " .. reason .. "; parryWindow=" .. tostring(self._guardParryListenEnabled))
    end
    if self:_IsGuardRedAttackTag(enemyTags) then
        self:_OnGuardRedAttackDetectTriggered(reason, enemyNpcUUID)
    elseif self._guardParryListenEnabled then
        self:_OnGuardParryCounterTriggered(enemyNpcUUID, reason)
    end
end

-- 弹刀 / 拼刀判定前事件：按双方 Tag 分流
--   - 持续拼刀（Sustain）或轻拼刀（Counter_Light）-> 轻反馈：少量破韧 + 轻拼刀 Magic；
--   - 打断型（Interrupt）-> 重反馈：顿帧 + 破韧扣减 + 镜头表现。
---@param triggerNpcUUID number
---@param counterNpcUUID number
---@param triggerTag table
---@param counterTag table
---@param triggerMissileTemplateId number
---@param triggerMissileUUID number
---@param contextId number
function XChar8511:OnNpcBeforeTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)
    Base.OnNpcBeforeTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag, triggerMissileTemplateId, triggerMissileUUID, contextId)

    -- 格挡交互由8500001和Lua窗口控制；取消Blockend遗留Trigger的通用弹刀判定。
    -- 按模板拦截，不依赖_guardActive，防止8500212存活5秒期间在格挡收尾后误触发After与成功广播。
    if triggerNpcUUID == self._uuid and triggerMissileTemplateId == GUARD_PLAYER_LOCK_KEYS.GuardRedTriggerMissileId and contextId ~= nil then
        self._proxy:SetTriggerCounterContextValue(contextId, false)
        if IsDebug then
            Warning("[8511][格挡] 拦截Blockend通用弹刀", "监听弹", triggerMissileTemplateId, "对方NPC", counterNpcUUID)
        end
        return
    end

    -- 玩家红球弹怪物：只处理自身飞天动作中的原生反制事件。
    -- 普通飞天和黄霸体中的飞天共用8510003，不依赖_armorActive。
    -- 监听窗口由技能中的真实Trigger子弹控制；这里不创建、修改或扩大窗口。
    if triggerNpcUUID == self._uuid and contextId ~= nil then
        self._redSkillParryPending = nil
        local active, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        if active and actionId == 8510003 then
            local isRed = GameplayTag.CSMatchAnyTag(counterTag,
                { EGameplayTag.Missile_Parry_Counter_Light_CommanderRed })
            local validPlayer = counterNpcUUID ~= self._uuid
                and self._proxy:CheckNpc(counterNpcUUID)
                and self._proxy:IsPlayerNpc(counterNpcUUID)
                and not self._proxy:CompareNpcCamp(self._uuid, counterNpcUUID)
            self._proxy:SetTriggerCounterContextValue(contextId, isRed and validPlayer)
            if isRed and validPlayer then
                self._redSkillParryPending = { Player = counterNpcUUID, Action = actionId,
                    CastId = castId, Missile = triggerMissileUUID, Time = self._proxy:GetFightTime() }
            end
            if IsDebug then
                Warning("[8511][红球弹怪物] 判定", "放行", isRed and validPlayer, "监听弹", triggerMissileTemplateId, "玩家", counterNpcUUID)
            end
            return
        end
    end

    -- 旧弹刀/拼刀分支当前关闭；普通弹刀不再交给独立 Buff 主控。
    --   这里只留对照日志；若要回滚旧逻辑，把文件顶部 ENABLE_LUA_PARRY 改成 true 即可
    if not ENABLE_LUA_PARRY then
        if ENABLE_PARRY_LOG then
            if IsDebug then
                Warning(format("[8511][模块接管] triggerTag=%s counterTag=%s missileTemplate=%s", tostring(triggerTag), tostring(counterTag), tostring(triggerMissileTemplateId)))
            end
        end
        return
    end

    local isSustain = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Sustain })
    local isLightCounter = GameplayTag.CSMatchAnyTag(counterTag, { EGameplayTag.Missile_Parry_Counter_Light })
    local isInterrupt = GameplayTag.CSMatchAnyTag(triggerTag, { EGameplayTag.Missile_Parry_Trigger_Interrupt })

    if isSustain or isLightCounter then
        self:_AddCounterTriggerMagic(counterNpcUUID, LIGHT_COUNTER_MAGIC_IDS, false)
        self:_DeductBreakGauge(LIGHT_COUNTER_BREAK_GAUGE_DEDUCT_VALUE)
        return
    end

    if isInterrupt then
        self:_AddCounterTriggerMagic(counterNpcUUID, HEAVY_COUNTER_SHARED_MAGIC_IDS, true)
    end
end


--#endregion

--#region 出生 / 复活 / 一次性表现

-- 出生表现：检测到出生动作时施加一次表现 Magic（用标记保证只播一次）。
function XChar8511:_UpdateBornEffect()
    if self._bornEffectPlayed then
        return
    end

    if not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Born) then
        return
    end

    self._bornEffectPlayed = true
    self._proxy:ApplyMagic(self._uuid, self._uuid, BORN_EFFECT_MAGIC_ID, 1)
end

--#region 指挥官PT命中与三状态Lua特效
-- 指挥官本体UUID在换手操角色时保持不变；出生尚未就绪或本体UUID变化时自动补注册。
function XChar8511:_UpdateCommanderPtHitListener()
    if self._threeStateTerminated then return end
    local ok, failure = pcall(function()
        local uuid = tonumber(self._proxy:GetLocalPlayerSelfNpcId()) or 0
        if uuid ~= 0 and not self._proxy:CheckNpc(uuid) then uuid = 0 end
        if uuid == self._commanderPtListenerUUID then return end
        self:_RemoveCommanderPtHitListener()
        if self._commanderPtListenerUUID ~= 0 then return end -- 注销失败时留待重试，防止双重监听。
        if uuid ~= 0 then
            self._proxy:RegisterEventByTarget(EWorldEvent.MissileHitPart, uuid)
            self._commanderPtListenerUUID = uuid
        end
    end)
    if not ok then self:_LogThreeStateFxFailure("pt_listener", failure) end
end

function XChar8511:_RemoveCommanderPtHitListener()
    local uuid = self._commanderPtListenerUUID or 0
    if uuid == 0 then return end
    local ok, failure = pcall(function() self._proxy:UnregisterEventByTarget(EWorldEvent.MissileHitPart, uuid) end)
    if ok then self._commanderPtListenerUUID = 0
    else self:_LogThreeStateFxFailure("pt_listener", failure) end
end

function XChar8511:_TryBreakThreeStateByCommanderPt(launcherUUID, reason)
    if self._threeStateTerminated or self._threeStateDead or self._commanderDeathRewardCount ~= nil
        or not self:_IsThreeStateModuleRunning() then return false end
    local ok, active = pcall(function()
        local uuid = tonumber(self._proxy:GetLocalPlayerSelfNpcId()) or 0
        if uuid == 0 or tonumber(launcherUUID) ~= uuid or not self._proxy:CheckNpc(uuid)
            or self._proxy:IsNpcDead(uuid) then return false end
        -- 正式接口查询当前玩法及PT生效态；预激活不算正式生效。
        -- 上方已确认攻击者是本地当前角色，保留原攻击者筛选。
        return self._proxy:Haru2IsCommanderPT() and self._proxy:Haru2IsPTActive()
    end)
    if not ok then self:_LogThreeStateFxFailure("pt_query", active); return false end
    if not active then return false end
    self:_UpdateThreeStateStartActions()
    local started = false
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        if self:_IsThreeStateColorRunning(color) and self._threeStateStarted[color]
            and self._threeStateRunEpoch[color] == self._specialModeEpoch then started = true; break end
    end
    if not started then return false end -- 准备阶段不视为正在三状态中。
    -- 统一出口会登记3次7000095奖励、清接管/010、检测弹、防护、身体与Lua受击特效，并通知树退出。
    self:_ClearThreeStateTakeoverBuffsForForcedState("commander PT: " .. tostring(reason))
    return true
end

-- 这是子弹命中怪物部位的前置通知，仅派发给发起者；监听指挥官个人通道再筛选目标自己。
-- 返回后引擎才解析本次受击与伤害；先卸三状态防护，使本次PT攻击按正常规则生效。
-- 只认真正进入霸体的本轮命中；准备阶段、其他颜色、死亡或重复通知不处理。
function XChar8511:_TryBreakArmorByMissile(launcherUUID, missileId)
    if missileId ~= GUARD_PLAYER_LOCK_KEYS.ArmorBreakMissileId then
        return false
    end
    return self:BreakArmorTakeover(launcherUUID, "armor broken by missile 700007301")
end

-- 命中前通知先清霸体；下一次Update、清理确认完成后才进入引擎击飞，避免被同次命中覆盖。
function XChar8511:_UpdateArmorBreakLaunch()
    local pending = self._armorBreakLaunchPending
    if not pending then
        return
    end
    if self._threeStateTerminated or self._threeStateDead or pending.Epoch ~= self._specialModeEpoch or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        self._armorBreakLaunchPending = false
        return
    end
    if self._threeStateCleanupPending and self._threeStateCleanupPending[BALL_COLOR_YELLOW] then
        return
    end
    self._armorBreakLaunchPending = false
    local npc = self._proxy.Level:GetActor(self._uuid)
    local succeeded = false
    local failure = "armor break: missing hit component"
    if npc ~= nil and npc.HitComponent ~= nil then
        local hitComponent = npc.HitComponent
        local hitEnums = StatusSyncFight
        local callSucceeded, callFailure = pcall(hitComponent.NpcBeHit, hitComponent, GUARD_PLAYER_LOCK_KEYS.ArmorBreakHitConfigId, hitEnums.EConfigHitType.BeHitFly, hitEnums.LogicHitFSMType.Air,
            hitEnums.EHitType.BeHitFlyBegin, GUARD_PLAYER_LOCK_KEYS.ArmorHitMoveDirection, pending.RotationPos, 0)
        if callSucceeded then
            succeeded = self._proxy:CheckNpcAction(self._uuid, ENpcAction.BeHit)
            failure = "armor break: failed to enter BeHit"
        else
            failure = tostring(callFailure)
        end
    end
    if not succeeded then
        if self._threeStateFxLastFailure.armor_break_launch ~= failure then
            self._threeStateFxLastFailure.armor_break_launch = failure
            Error("[8511][SignalBall] Lua FX/PT key=armor_break_launch; error=" .. failure)
        end
        if self._proxy:GetFightTime() < pending.Deadline and pending.Epoch == self._specialModeEpoch and not self._threeStateTerminated and not self._threeStateDead then
            self._armorBreakLaunchPending = pending or false
        end
    elseif IsDebug then
        Warning("[8511][ArmorTakeover] 700007301 broke armor: entered BeHitFly")
    end
end

function XChar8511:OnMissileHitPart(launcherUUID, targetUUID, missileId, partConfigId, partId, partTags, boneName)
    Base.OnMissileHitPart(self, launcherUUID, targetUUID, missileId, partConfigId, partId, partTags, boneName)
    if targetUUID ~= self._uuid then
        return
    end
    -- 黄光精防通知优先走霸体专用出口，PT同时生效时也必须有击飞且不重复结算。
    if self:_TryBreakArmorByMissile(launcherUUID, missileId) then
        return
    end
    if self:_TryBreakThreeStateByCommanderPt(launcherUUID, "missile hit part") then
        return
    end
    -- 无敌标记会跳过引擎的BeHitBegin，但命中部位事件仍正常派发，格挡反馈在这里保留。
    if self._guardActive and self._threeStateOwnedFlags.guard_hit_immune and launcherUUID ~= self._uuid and not self._proxy:CompareNpcCamp(self._uuid, launcherUUID) then
        self:_AddCounterValue()
        self:OnGuardRegularHit(launcherUUID)
    end
end

function XChar8511:_LogThreeStateFxFailure(key, failure)
    failure = tostring(failure)
    self._threeStateFxLastFailure = self._threeStateFxLastFailure or {}
    if self._threeStateFxLastFailure[key] == failure then return end
    self._threeStateFxLastFailure[key] = failure
    if IsDebug then
        Warning("[8511][SignalBall] Lua FX/PT key=" .. tostring(key) .. "; error=" .. failure)
    end
end

-- 仅使用项目正式Buff/Magic接口；不直接创建特效或操作Unity对象。
function XChar8511:_PlayThreeStateFx(key)
    if not XMain.IsClient or self._threeStateTerminated or self._threeStateDead then return false end
    local config = THREE_STATE_FX_CONFIG[key]
    if config == nil then return false end
    local played = false
    local ok, failure = pcall(function()
        if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then return end
        -- 表中Limit=1；先删除旧实例，避免重复添加被上限拒绝或刷新旧实例。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, config.buffId, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, config.buffId, 1)
        self._threeStateFx = self._threeStateFx or {}
        self._threeStateFx[key] = { owner = config.owner }
        self._threeStateFxLastFailure[key] = nil
        played = true
    end)
    if not ok then self:_LogThreeStateFxFailure(key, failure) end
    return ok and played
end

-- 按原状态清理时机移除效果Buff，只清本组效果，不触及身体描边Buff。
function XChar8511:_StopThreeStateFx(key)
    local config = THREE_STATE_FX_CONFIG[key]
    local ok, failure = pcall(function()
        if config and self._proxy:CheckNpc(self._uuid) then
            self._proxy:RemoveBuffByKindAndCount(self._uuid, config.buffId, 0)
        end
    end)
    if not ok then self:_LogThreeStateFxFailure(key, failure); return false end
    if self._threeStateFx then self._threeStateFx[key] = nil end
    return true
end

function XChar8511:_ClearThreeStateFx(color)
    if color == nil or color == BALL_COLOR_RED then self._guardShieldRetry = nil end
    -- 按配置清理，不依赖可能丢失或已过期的本地触发记录。
    for key, config in pairs(THREE_STATE_FX_CONFIG) do
        if color == nil or config.owner == color then self:_StopThreeStateFx(key) end
    end
    if color == nil then
        -- 复活/终止/新一轮死亡清理上轮死亡效果，避免残留。
        local ok, failure = pcall(function()
            if self._proxy:CheckNpc(self._uuid) then
                self._proxy:RemoveBuffByKindAndCount(self._uuid, DEATH_PROTOTYPE_EFFECT_BUFF_ID, 0)
            end
        end)
        if not ok then self:_LogThreeStateFxFailure("death_effect_buff", failure) end
    end
end
--#endregion

-- 指挥官能量奖励：7000095的1级效果执行次数，不是Buff层数，也不是Magic等级。
function XChar8511:_ApplyCommanderPtReward(count, reason)
    local ok, failure = pcall(function()
        local commanderUUID = tonumber(self._proxy:GetLocalPlayerSelfNpcId()) or 0
        if commanderUUID == 0 or not self._proxy:CheckNpc(commanderUUID)
            or self._proxy:IsNpcDead(commanderUUID) or not self._proxy:CheckNpc(self._uuid) then
            error("commander or source NPC unavailable")
        end
        self._proxy:ApplyMagic(self._uuid, commanderUUID, COMMANDER_PT_REWARD_MAGIC_ID, 1, 0, count)
    end)
    if not ok then
        if IsDebug then
            Warning("[8511][SignalBall] commander PT reward skipped; count=" .. tostring(count) .. "; reason=" .. tostring(reason) .. "; error=" .. tostring(failure))
        end
    end
    return ok
end

function XChar8511:_GetCommanderRewardFrame()
    local ok, frame = pcall(function() return tonumber(self._proxy.Level.Fight.Frame) end)
    return ok and frame or nil
end

function XChar8511:_QueueCommanderInterruptionReward(color, reason)
    if self._threeStateTerminated or self._commanderDeathRewardCount ~= nil
        or not self:_IsThreeStateColorRunning(color) or not self:_HasStartedThreeState(color)
        or self._threeStateRunEpoch[color] ~= self._specialModeEpoch then return end
    local serial = self._commanderRewardRunSerial[color] or 0
    if self._commanderRewardInterruptedRuns[color] == serial then return end
    -- 同一真实运行只登记一次，先登记再清状态/施加破防Magic。
    self._commanderRewardInterruptedRuns[color] = serial
    self._commanderInterruptionRewards[#self._commanderInterruptionRewards + 1] = {
        frame = self:_GetCommanderRewardFrame(), reason = reason,
    }
    -- 只在本轮真实打断时播放一次；正常结束和死亡清理不补播。
    self:PlayThreeStateBreakEffect(color)
end

function XChar8511:_CaptureCommanderDeathReward()
    if self._commanderDeathRewardCount ~= nil then return end
    self:_UpdateThreeStateStartActions()
    local count = 1
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        if self:_IsThreeStateColorRunning(color) and self._threeStateStarted[color]
            and self._threeStateRunEpoch[color] == self._specialModeEpoch then count = 3; break end
    end
    local frame = self:_GetCommanderRewardFrame()
    local remaining = {}
    for _, entry in ipairs(self._commanderInterruptionRewards) do
        if entry.frame == frame then
            -- 本地同帧破防/打断后致死只结算死亡3次，不再额外加打断3次。
            count = 3
        else
            remaining[#remaining + 1] = entry
        end
    end
    self._commanderInterruptionRewards = remaining
    self._commanderDeathRewardCount = count
end

function XChar8511:_FlushCommanderInterruptionRewards(force)
    local frame = self:_GetCommanderRewardFrame()
    local ready, remaining = {}, {}
    for _, entry in ipairs(self._commanderInterruptionRewards) do
        if force or frame == nil or entry.frame ~= frame then
            ready[#ready + 1] = entry
        else
            remaining[#remaining + 1] = entry
        end
    end
    -- 先移出队列，ApplyMagic同步回调或后续清理重试不会再发同一份。
    self._commanderInterruptionRewards = remaining
    for _, entry in ipairs(ready) do self:_ApplyCommanderPtReward(3, entry.reason) end
end

function XChar8511:OnNpcGoingDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcGoingDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid and not self._threeStateTerminated then
        self:_CaptureCommanderDeathReward()
        self:_ClearThreeStateFx()
    end
end

-- 临时死亡表现仅处理自己；NpcDie在C#进入Death并播放死亡动画之后发出。
function XChar8511:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, rebootType, rebootId)
    if npcUUID == self._uuid and not self._threeStateTerminated then
        self:_CaptureCommanderDeathReward()
        self:_ClearThreeStateFx()
        self:_FlushCommanderInterruptionRewards()
        if not self._commanderDeathRewardPaid then
            -- 先关闸门，再执行可能同步派发事件的Magic，重复死亡事件不再结算。
            self._commanderDeathRewardPaid = true
            self:_ApplyCommanderPtReward(self._commanderDeathRewardCount, "npc died")
        end
    end
    if npcUUID ~= self._uuid or self._threeStateTerminated
        or self._deathPrototypeStartNpcTime ~= nil or self._deathPrototypeTriggered then
        return
    end
    if not self._proxy:CheckNpc(self._uuid) then
        return
    end
    self._deathPrototypeStartNpcTime = self._proxy:GetNpcTime(self._uuid)
end

-- 死亡表现：在原渐隐触发时机施加本尺寸的死亡效果Buff。
function XChar8511:_UpdateDeathPrototype()
    local startTime = self._deathPrototypeStartNpcTime
    if startTime == nil or self._deathPrototypeTriggered or self._threeStateTerminated then return end
    if not self._proxy:CheckNpc(self._uuid) then return end
    if self._proxy:GetNpcTime(self._uuid) - startTime < DEATH_PROTOTYPE_DELAY then return end
    self._deathPrototypeTriggered = true
    if not XMain.IsClient then return end
    if not self._deathPrototypeFadeStarted then
        self._proxy:SetNpcFade(self._uuid, false, DEATH_PROTOTYPE_FADE_DURATION)
        self._deathPrototypeFadeStarted = true
    end
    local ok, failure = pcall(function()
        -- 保留死亡后第1秒的原时机；先移除再添加，死亡效果同样不叠层。
        self._proxy:RemoveBuffByKindAndCount(self._uuid, DEATH_PROTOTYPE_EFFECT_BUFF_ID, 0)
        self._proxy:ApplyMagic(self._uuid, self._uuid, DEATH_PROTOTYPE_EFFECT_BUFF_ID, 1)
    end)
    if not ok then self:_LogThreeStateFxFailure("death_effect_buff", failure) end
end

-- 复活事件：玩家复活时补一次初始仇恨，保证重新进场后仇恨关系还在。
function XChar8511:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    if npcUUID == self._uuid then
        self:_ClearThreeStateFx()
        if self._deathPrototypeFadeStarted and self._proxy:CheckNpc(self._uuid) then
            self._proxy:SetNpcFade(self._uuid, true, DEATH_PROTOTYPE_FADE_DURATION)
        end
        self._commanderRewardRunSerial = {}
        self._commanderRewardInterruptedRuns = {}
        self._commanderInterruptionRewards = {}
        self._commanderDeathRewardCount = nil
        self._commanderDeathRewardPaid = false
        self._deathPrototypeStartNpcTime = nil
        self._deathPrototypeTriggered = false
        self._deathPrototypeFadeStarted = false
        -- 同UUID复活不会重新Ctor，必须复位死亡闸门；不重置普通技能CD。
        self:_ResetThreeStateLifecycleForRestart("self revived")
        self._threeStateDead = false
        self._threeStateTreeActive = false
        self._threeStateTreeExitRequested = false
        self:_PublishThreeStateModeNotes()
    end

    if not isPlayer then
        return
    end

    self:_AddInitialPlayerThreat(npcUUID)
end

-- 受击开始：只统计打到自己的那次受击，用于反击计数。
function XChar8511:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)

    if targetUUID ~= self._uuid then
        return
    end

    self:_AddCounterValue()
    -- 受击入口兜底；主入口在MissileHitPart，早于是否可硬直与伤害计算。
    if self:_TryBreakThreeStateByCommanderPt(launcherUUID, "be-hit fallback") then return end

    if self._guardActive then
        self:OnGuardRegularHit(launcherUUID)
    end

    if self._armorActive then
        self:_OnArmorRegularHit(launcherUUID)
    end

    if self._dodgeActive then
        -- 普通窗口命中先登记；下一帧没有蓝攻破防，才触发超算。
        if self._dodgeWindowStarted and self._dodgeSuperHitListenEnabled and not self._dodgeSkillStarted then
            self:_QueueDodgeWindowHit(launcherUUID, "window hit by=" .. tostring(launcherUUID))
            return
        end

        if self._dodgeRegularHitEnabled then
            self:_OnDodgeRegularHit(launcherUUID)
        end
    end
end

function XChar8511:OnMissileColliderNpc(contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)
    Base.OnMissileColliderNpc(self, contextId, missileUUID, launcherNpcUUID, targetNpcUUID, result, type)

    -- 8500001 / 8500002 是挂在自己身上的“子弹对子弹”检测器。
    -- 命中 NPC 事件不能作为打穿依据，否则普通受击/自碰撞会误触发；红球破防/弹刀走 OnMissileEnterMissile，蓝球保留原事件入口。
end

-- 格挡接管的动作返回：起手完成后进 loop，弹刀动作完成后收尾。
function XChar8511:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    -- 退出事件证明起手动作曾真实进入，即使它在两次Update之间被打断。
    if launcherId == self._uuid then
        if self._guardActive and skillActionId == GUARD_START_ACTION_ID then self:_MarkThreeStateStarted(BALL_COLOR_RED) end
        if self._dodgeActive and skillActionId == DODGE_START_ACTION_ID then self:_MarkThreeStateStarted(BALL_COLOR_BLUE) end
        if self._armorActive and skillActionId == ARMOR_START_ACTION_ID then self:_MarkThreeStateStarted(BALL_COLOR_YELLOW) end
    end
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid then
        return
    end

    -- Lua强切会同步收到旧动作的退出；起手证据已记录，但不在这里嵌套播动作或发010。
    if (self._threeStateActionSwitchDepth or 0) > 0 then return end
    -- 受击等外部打断交给强制状态清理，不能把打断当成033正常完成。
    if isAbort or self._specialModeTransitioning or self._threeStateTerminated then return end

    -- 030正常结束切031；本轮033正常完成后进入BlueSkill。
    if skillActionId == DODGE_START_ACTION_ID and self._dodgeActive then
        if self._dodgeLoopStarted then
            if IsDebug then
                Warning("[8511][DodgeTakeover] 8500030 exit ignored; loop already forced; isAbort=" .. tostring(isAbort))
            end
            return
        end
        -- 播放动作 8500031：闪避循环。
        self:_ForceDodgeLoopAction("8500030 exit")
        return
    end

    if skillActionId == DODGE_COUNTER_ACTION_ID and self._dodgeActive and self._dodgeWindowActionCasting and self._dodgeCounterActionStarted
        and self._threeStateRunEpoch[BALL_COLOR_BLUE] == self._specialModeEpoch then
        self:_EnterDodgeBlueSkill("8500033 finished")
        return
    end

end
-- 技能动作启动：记录实际Cast并给本次选中的目标补目标标记 Magic。
function XChar8511:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    self:_CacheThreeStateStartupEvidence(skillId, launcherId, isAbort)
    if launcherId == self._uuid then self:_UpdateThreeStateStartActions() end
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)
    self:_OnSkillCdActionStarted(skillId, launcherId)

    if launcherId ~= self._uuid or skillId ~= TARGET_MAGIC_SKILL_ACTION_ID then
        return
    end

    if targetId ~= nil and targetId ~= 0 then
        self._proxy:ApplyMagic(self._uuid, targetId, SKILL_TARGET_MAGIC_ID, 1)
    end
end
-- FullChain 结算结束：施加一次性表现 Magic。
function XChar8511:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FULL_CHAIN_HYPER_COMPUTE_END_MAGIC_ID, 1)
end

--#endregion

--#region 通用工具

-- 目标合法性：存在、未进入濒死/死亡/重生流程。
---@param npcId number
---@return boolean
function XChar8511:_IsTargetValid(npcId)
    if not npcId or npcId == 0 then
        return false
    end

    if not self._proxy:CheckNpc(npcId) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Dying, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Death, -1) then
        return false
    end

    if self._proxy:CheckNpcFullActionState(npcId, ENpcAction.Revive, -1) then
        return false
    end

    return true
end

--#endregion

function XChar8511:_ClearDodgePendingWindowHit()
    self._dodgePendingWindowHit = nil
end

function XChar8511:_QueueDodgeWindowHit(launcherUUID, reason)
    if not self._dodgeActive or not self._dodgeWindowStarted
        or not self._dodgeSuperHitListenEnabled or self._dodgeSkillStarted
        or self._dodgeWindowActionCasting then
        return false
    end

    local now = self._proxy:GetFightTime()
    if now > self._dodgeWindowEnd then
        return false
    end
    -- 同一窗口只保留首个有效命中；下一帧确认没有蓝攻破防后才执行超算。
    if self._dodgePendingWindowHit == nil then
        self._dodgePendingWindowHit = {
            LauncherUUID = launcherUUID,
            HitTime = now,
            UpdateSequence = self._dodgeUpdateSequence or 0,
            Reason = reason,
        }
    end
    return true
end

function XChar8511:_UpdateDodgePendingWindowHit()
    local pending = self._dodgePendingWindowHit
    if pending == nil then
        return false
    end
    if not self._dodgeActive or not self._dodgeWindowStarted
        or not self._dodgeSuperHitListenEnabled or self._dodgeSkillStarted
        or self._dodgeWindowActionCasting then
        self:_ClearDodgePendingWindowHit()
        return false
    end

    -- Lua Update 可能晚于同帧受击事件；同时要求战斗时间推进，避免同帧抢先超算。
    if (self._dodgeUpdateSequence or 0) <= pending.UpdateSequence
        or self._proxy:GetFightTime() <= pending.HitTime then
        return true
    end

    self:_ClearDodgePendingWindowHit()
    self:_PlayDodgeCounterAction(pending.LauncherUUID,
        pending.Reason or "pending dodge window hit", pending.HitTime)
    return true
end

function XChar8511:_ReleaseDodgeTimeStopLease()
    local lease = self._dodgeTimeStopLease
    self._dodgeTimeStopLease = nil
    ThreeStateTimeStop.Release(lease)
end

function XChar8511:_UpdateThreeStateStartActions()
    self._threeStateStarted = self._threeStateStarted or {}
    local ok, success, actionId = pcall(function()
        return self._proxy:TryGetCurrentAction(self._uuid)
    end)
    if not ok or not success then return end
    if self._guardActive and actionId == GUARD_START_ACTION_ID then
        self:_MarkThreeStateStarted(BALL_COLOR_RED)
    elseif self._dodgeActive and actionId == DODGE_START_ACTION_ID then
        self:_MarkThreeStateStarted(BALL_COLOR_BLUE)
    elseif self._armorActive and actionId == ARMOR_START_ACTION_ID then
        self:_MarkThreeStateStarted(BALL_COLOR_YELLOW)
    end
end
function XChar8511:_HasStartedThreeState(color)
    self._threeStateStarted = self._threeStateStarted or {}
    self:_UpdateThreeStateStartActions()
    return self._threeStateStarted[color] == true
end

function XChar8511:_ResetThreeStateRun(color)
    self._threeStateStartupWaitElapsed = self._threeStateStartupWaitElapsed or {}
    self._threeStateStartupWaitElapsed[color] = 0
    if color == BALL_COLOR_BLUE then self._dodgeProtectionStarted = false end
    self._threeStateStarted = self._threeStateStarted or {}
    self._threeStateStarted[color] = false
    self._commanderRewardRunSerial[color] = (self._commanderRewardRunSerial[color] or 0) + 1
    self._threeStateRunEpoch[color] = self._specialModeEpoch
    self._threeStateStartupWaitElapsed[color] = 0
    self._threeStateActionSwitchDepth = 0
    self._guardParryActionStarted = false
    self._guardParryTargetUUID = 0
    self._guardRedActionStarted = false
    self._dodgeCounterActionStarted = false
    self._armorStartActionCast = false
    self._threeStateActionRetries = {}
    self._threeStateDetectorRetries = {}
    self:_ConsumeThreeStateStartupEvidence(color)
end
function XChar8511:_TryThreeStateAction(key, actionId, targetUUID, exitBuffId)
    self._threeStateActionRetries = self._threeStateActionRetries or {}
    local entry = self._threeStateActionRetries[key]
    if entry and entry.done then return true end
    local now = self._proxy:GetFightTime()
    if entry and (entry.failed or now < entry.nextTime) then return false end
    entry = entry or { attempts = 0, nextTime = 0 }
    self._threeStateActionRetries[key] = entry
    entry.attempts = entry.attempts + 1
    entry.nextTime = now + 0.1
    self._threeStateActionSwitchDepth = (self._threeStateActionSwitchDepth or 0) + 1
    local ok, result = pcall(function()
        self._proxy:AbortAction(self._uuid, true)
        if (exitBuffId == GUARD_EXIT_CLEANUP_BUFF_ID and not self._guardActive)
            or (exitBuffId == DODGE_EXIT_CLEANUP_BUFF_ID and not self._dodgeActive)
            or (exitBuffId == ARMOR_EXIT_CLEANUP_BUFF_ID and not self._armorActive) then
            return false
        end
        if targetUUID and targetUUID ~= 0 and self._proxy:CheckNpc(targetUUID) then
            return self._proxy:CastActionToTarget(self._uuid, actionId, targetUUID)
        end
        return self._proxy:CastAction(self._uuid, actionId)
    end)
    self._threeStateActionSwitchDepth = math.max(0, self._threeStateActionSwitchDepth - 1)
    if ok and result == true then
        entry.done = true
        self:_UpdateThreeStateStartActions()
        return true
    end
    if entry.attempts >= 10 then
        entry.failed = true
        if IsDebug then
            Warning("[8511][SignalBall] action retry exhausted id=" .. tostring(actionId) .. "; exit=" .. tostring(exitBuffId))
        end
        pcall(function() self._proxy:ApplyMagic(self._uuid, self._uuid, exitBuffId, 1) end)
        self:_ExitThreeStateByStateTreeCleanup("action retry exhausted", exitBuffId)
    end
    return false
end

function XChar8511:_TryThreeStateDetector(color)
    self._threeStateDetectorRetries = self._threeStateDetectorRetries or {}
    local red = color == BALL_COLOR_RED
    if (red and self._guardDetectorRetired) or (not red and self._dodgeDetectorRetired) then return end
    local active, uuid
    if red then
        active, uuid = self._guardRedAttackDetectMissileActive, self._guardRedAttackDetectMissileUUID
    else
        active, uuid = self._dodgeBlueAttackDetectMissileActive, self._dodgeBlueAttackDetectMissileUUID
    end
    local templateId = red and GUARD_RED_ATTACK_DETECT_MISSILE_ID or DODGE_BLUE_ATTACK_DETECT_MISSILE_ID
    if active then
        local ok, success, currentId = pcall(function() return self._proxy:MissileUUIDToTemplateId(uuid) end)
        if not ok then return end
        if success and currentId == templateId then return end
        -- 自然过期才允许续建，主动回收会先标记Retired。
        if red then
            self._guardRedAttackDetectMissileActive = false
            self._guardRedAttackDetectMissileUUID = 0
        else
            self._dodgeBlueAttackDetectMissileActive = false
            self._dodgeBlueAttackDetectMissileUUID = 0
            self._dodgeBlueAttackDetectMissileCreated = false
        end
        self._threeStateDetectorRetries[color] = nil
    end
    self._threeStateDetectorRetries = self._threeStateDetectorRetries or {}
    local entry = self._threeStateDetectorRetries[color] or { attempts = 0, nextTime = 0 }
    self._threeStateDetectorRetries[color] = entry
    local now = self._proxy:GetFightTime()
    if entry.failed or now < entry.nextTime then return end
    entry.attempts = entry.attempts + 1
    entry.nextTime = now + 0.1
    if red then self:_CreateGuardRedAttackDetectMissile() else self:_CreateDodgeBlueAttackDetectMissile() end
    local created
    if red then created = self._guardRedAttackDetectMissileActive
    else created = self._dodgeBlueAttackDetectMissileActive end
    if created then self._threeStateDetectorRetries[color] = nil; return end
    if entry.attempts >= 10 then
        entry.failed = true
        local exitBuffId = red and GUARD_EXIT_CLEANUP_BUFF_ID or DODGE_EXIT_CLEANUP_BUFF_ID
        if IsDebug then
            Warning("[8511][SignalBall] detector retry exhausted color=" .. tostring(color))
        end
        pcall(function() self._proxy:ApplyMagic(self._uuid, self._uuid, exitBuffId, 1) end)
        self:_ExitThreeStateByStateTreeCleanup("detector retry exhausted", exitBuffId)
    end
end

function XChar8511:_PollThreeStateExitBuffs()
    if self._guardActive and self:_HasBuffByKindOrId(GUARD_EXIT_CLEANUP_BUFF_ID) then
        self:_ExitThreeStateByStateTreeCleanup("existing 011", GUARD_EXIT_CLEANUP_BUFF_ID)
    end
    if self._dodgeActive and self:_HasBuffByKindOrId(DODGE_EXIT_CLEANUP_BUFF_ID) then
        self:_ExitThreeStateByStateTreeCleanup("existing 012", DODGE_EXIT_CLEANUP_BUFF_ID)
    end
    if self._armorActive and self:_HasBuffByKindOrId(ARMOR_EXIT_CLEANUP_BUFF_ID) then
        self:_ExitThreeStateByStateTreeCleanup("existing 013", ARMOR_EXIT_CLEANUP_BUFF_ID)
    end
end

function XChar8511:_RebuildSkillCdRuntime()
    if self._skillCdStartupReady ~= true then return end -- 初始随机等待期间不读取或改变运行CD。
    self._skillCdRuntime = {}
    local buffLevel = tonumber(self._skillCdTestBuffLevel) or 0
    for index, config in ipairs(self:_GetSkillCdConfig()) do
        local cd = tonumber(config.skillcd) or 0
        if buffLevel > 0 then
            cd = (index == buffLevel) and 0 or SKILL_CD_TEST_DISABLED_CD
        end
        self._skillCdRuntime[index] = cd
    end
end

function XChar8511:_ApplyEffectiveSkillMask()
    if self._skillCdStartupReady ~= true then
        self:_ApplyDummySkillMask() -- 复用全关Note的写法，不切换为木桩模式。
        return
    end
    if not self._skillCdNpcNotesInitialized then return end
    -- 切换过程不临时开放普通技能；最终模式初始化后统一恢复有效开关。
    if self._specialModeTransitioning then
        for noteKey, _ in pairs(SKILL_CD_ALL_NOTE_KEYS) do self:_SetSkillCdNpcNote(noteKey, 0) end
        self:_SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, 0)
        return
    end
    if self._specialMode == SPECIAL_MODE_DUMMY then
        self:_ApplyDummySkillMask()
        return
    elseif self._specialMode == SPECIAL_MODE_ROTATE_SKILL then
        self:_ApplyRotateSkillMask()
        return
    elseif self._specialMode == SPECIAL_MODE_THREE_STATE then
        self:_ApplyThreeStateSpecialModeMask()
        return
    end

    local configList = self:_GetSkillCdConfig()
    local buffLevel = tonumber(self._skillCdTestBuffLevel) or 0
    local noteValues = {}
    for noteKey, _ in pairs(SKILL_CD_ALL_NOTE_KEYS) do noteValues[noteKey] = buffLevel > 0 and 0 or 1 end
    if buffLevel > 0 then
        local config = configList[buffLevel]
        if self:_IsSkillCdManagedConfig(config) then noteValues[config.noteKey] = 1 end
    else
        for index, config in ipairs(configList) do
            if self:_IsSkillCdManagedConfig(config) and self._skillCdNoteTimers[index] ~= nil then
                noteValues[config.noteKey] = 0
            end
        end
    end
    for noteKey, value in pairs(noteValues) do self:_SetSkillCdNpcNote(noteKey, value) end
    self:_SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, (self._skillCdBattleTimer or 0) <= 0 and 1 or 0)
end

function XChar8511:_SnapshotSkillCdModeEntry()
    self._skillCdModeEntryActionId = nil
    self._skillCdModeEntryCastId = nil
    self._skillCdModeEntryEpoch = self._specialModeEpoch or 0
    local ok, success, _, _, actionId, castId = pcall(function()
        return self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    end)
    if ok and success then
        self._skillCdModeEntryActionId = tonumber(actionId)
        self._skillCdModeEntryCastId = tonumber(castId)
    end
    self._skillCdObservedActionId = nil
    self._skillCdObservedCastId = nil
    self._skillCdObservedEpoch = nil
end

function XChar8511:_OnSkillCdActionStarted(actionId, launcherId)
    if self._skillCdStartupReady ~= true then return end -- 初始随机等待期间不读取或改变运行CD。
    if launcherId ~= self._uuid or not self._skillCdNpcNotesInitialized or self._specialModeTransitioning then return end
    local ok, success, _, _, currentActionId, castId = pcall(function()
        return self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    end)
    actionId, currentActionId, castId = tonumber(actionId), tonumber(currentActionId), tonumber(castId)
    if not ok or not success or currentActionId ~= actionId or castId == nil or castId < 0 then return end
    local epoch = self._specialModeEpoch or 0
    if self._skillCdModeEntryEpoch == epoch
        and self._skillCdModeEntryActionId == actionId and self._skillCdModeEntryCastId == castId then return end
    if self._skillCdObservedEpoch == epoch
        and self._skillCdObservedActionId == actionId and self._skillCdObservedCastId == castId then return end
    self._skillCdObservedEpoch = epoch
    self._skillCdObservedActionId = actionId
    self._skillCdObservedCastId = castId
    local skillIndex = self:_ResolveSkillCdIndexByAction(actionId)
    if skillIndex == nil then return end
    if self._specialMode == SPECIAL_MODE_ROTATE_SKILL then
        if self:_IsThreeStateModuleRunning() or (self._skillCdBattleTimer or 0) > 0 then return end
        if skillIndex ~= (tonumber(self._specialModeRotateOpenedIndex) or 0)
            or skillIndex ~= self:_FindNextRotateSkillIndex() then return end
    end
    self:_StartSkillCdByIndex(skillIndex)
end

function XChar8511:_IsRotateSkillIdle()
    local ok, idle = pcall(function()
        if self._proxy:CheckNpcFullActionState(self._uuid, ENpcAction.Skill, -1) then return false end
        return self._proxy:CheckCanCastSkill(self._uuid) == true
    end)
    return ok and idle == true
end

function XChar8511:_UpdateThreeStateStartupGate(color, dt)
    -- 只有真实起手观察/事件才打开运行门槛，不能用球激活替代动作成功。
    if self:_HasStartedThreeState(color) then
        self._threeStateStartupWaitElapsed = self._threeStateStartupWaitElapsed or {}
        self._threeStateStartupWaitElapsed[color] = 0
        return true
    end

    self._threeStateStartupWaitElapsed = self._threeStateStartupWaitElapsed or {}
    local targetUUID = self:_ResolveThreatTarget()
    if not self:_IsTargetValid(targetUUID) then
        -- 无有效最高仇恨目标时留在本色准备，不计释放失败超时。
        self._threeStateStartupWaitElapsed[color] = 0
        return false
    end

    local elapsed = (self._threeStateStartupWaitElapsed[color] or 0)
        + math.max(tonumber(dt) or 0, 0)
    self._threeStateStartupWaitElapsed[color] = elapsed
    if elapsed >= 1.0 then
        self._threeStateStartupWaitElapsed[color] = 0
        -- Abort由公共模块处理本色准备复位与0.25s退避，不走Finish/604轮换推进。
        self:_AbortUnstartedThreeState(color, "valid target but startup action not observed within 1s")
    end
    return false
end

function XChar8511:_EnterDodgeBlueStart(reason)
    if not self._dodgeActive or self._dodgeProtectionStarted
        or not self:_HasStartedThreeState(BALL_COLOR_BLUE) then
        return
    end
    self._dodgeProtectionStarted = true
    self._dodgeElapsed = 0
    self._dodgeHitReduceTotal = 0
    self._dodgeLastHitTime = -9999
    self._dodgeRegularHitEnabled = true
    -- 真实030成功第一帧保留原身体、霸体与免伤；之后使用原0.5/1.5/8/0.4/2s参数。
    self:_SetThreeStateOwnedFlag("dodge_armor", DODGE_SUPER_ARMOR_FLAG, true)
    self:_SetThreeStateOwnedFlag("dodge_immune", DODGE_IMMUNE_DAMAGE_FLAG, true)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DODGE_BODY_EFFECT_BUFF_ID, 1)
    if IsDebug then
        Warning("[8511][DodgeTakeover] BlueStart: real 8500030 startup confirmed; reason=" .. tostring(reason))
    end
end

function XChar8511:_PublishThreeStateModeNotes()
    self:_SetSkillCdNpcNote(851099002, self._specialMode or SPECIAL_MODE_NORMAL)
    local color = self._threeStateCyclePendingColor and 0 or (self._threeStateCycleColor or 0)
    self:_SetSkillCdNpcNote(851099003, color)
    for c = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        local index = self:FindSignalBallIndexByColor(c)
        local context = index > 0 and self._proxy:GetBallSlotContext(index) or nil
        local ballState = context ~= nil and (tonumber(context.State) or 0) or 0
        self:_SetSkillCdNpcNote(851099003 + c, index)
        self:_SetSkillCdNpcNote(851099007 + c, ballState)
    end
    self:_SetSkillCdNpcNote(851099007, self._threeStateTreeExitRequested and 1 or 0)
end

function XChar8511:StateTreeTask(npcUUID, contextId, eventName)
    if npcUUID ~= self._uuid then
        return
    end
    -- 无有效目标待机入口：通过正式代理停止自身移动，不强制切换动作。
    if eventName == "NoTargetStopMove" then
        self._proxy:NpcStopMove(self._uuid)
        self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
        return
    end
    if eventName == "8510ThreeStateTreeEntered" then
        self._threeStateTreeEntrySerial = (self._threeStateTreeEntrySerial or 0) + 1
        self._threeStatePendingStartEvidence = {}
        self._threeStateTreeActive = true
    elseif eventName == "8510ThreeStateTreeExited" then
        self._threeStatePendingStartEvidence = {}
        self._threeStateTreeActive = false
        self._threeStateTreeExitRequested = false
        self:_PublishThreeStateModeNotes()
    else
        Base.StateTreeTask(self, npcUUID, contextId, eventName)
        return
    end
    self._proxy:SetStateTreeTaskContext(contextId, EStateTreeRunStatus.Succeeded)
end

function XChar8511:_RequestThreeStateTreeExit()
    if self._threeStateTreeActive then self._threeStateTreeExitRequested = true end
    self:_PublishThreeStateModeNotes()
end

function XChar8511:_ResolveThreatTarget()
    -- 起手失败计时与状态树使用同一种“最高普通仇恨值”目标，不能拿强仇目标替代树中空目标。
    local ok, target = pcall(function() return self._proxy:GetMaxThreatValueNpc(self._uuid) end)
    target = ok and (tonumber(target) or 0) or 0
    if self:_IsTargetValid(target) then return target end
    return 0
end

function XChar8511:_ThreeStateIdsByColor(color)
    if color == BALL_COLOR_RED then return GUARD_TAKEOVER_BUFF_ID, GUARD_EXIT_CLEANUP_BUFF_ID end
    if color == BALL_COLOR_BLUE then return DODGE_TAKEOVER_BUFF_ID, DODGE_EXIT_CLEANUP_BUFF_ID end
    return ARMOR_TAKEOVER_BUFF_ID, ARMOR_EXIT_CLEANUP_BUFF_ID
end

function XChar8511:_IsThreeStateColorRunning(color)
    if color == BALL_COLOR_RED then return self._guardActive == true end
    if color == BALL_COLOR_BLUE then return self._dodgeActive == true end
    return self._armorActive == true
end

function XChar8511:_FinishThreeStateColor(color, reason)
    if color == BALL_COLOR_RED then self:_FinishGuardTakeover(reason)
    elseif color == BALL_COLOR_BLUE then self:_FinishDodgeTakeover(reason)
    else self:_FinishArmorTakeover(reason) end
end

function XChar8511:_MarkThreeStateStarted(color)
    if not self:_IsThreeStateColorRunning(color)
        or self._threeStateRunEpoch[color] ~= self._specialModeEpoch then return end
    self._threeStateStarted[color] = true
    -- 实际起手被确认时立即防硬直，避免等下一帧进入RedStart之前被普通攻击打出。
    if color == BALL_COLOR_RED and self._guardState ~= GUARD_RED_STATE_SKILL and not self._guardDetectorRetired and not self._threeStateCleanupPending[color] and not self._threeStateStateTreeCleaning and not self._threeStateForcedClearing
        and not self._specialModeTransitioning and not self._threeStateOwnedFlags.guard_hit_immune and not self._threeStateTerminated and not self._threeStateDead then
        self:_SetThreeStateOwnedFlag("guard_hit_immune", GUARD_PLAYER_LOCK_KEYS.GuardHitImmuneFlag, true)
    end
    if self._specialMode == SPECIAL_MODE_THREE_STATE
        and self._threeStateCycleColor == color and not self._threeStateCyclePendingColor then
        self._threeStateCycleStarted = true
    end
end

function XChar8511:_IsSignalBallPreparationPaused()
    if self:_HasPendingThreeStateCleanup() then return true end
    return self._threeStateOwnedLedgerInvalid or self._threeStateTerminated or self._threeStateDead or self._specialModeTransitioning
        or self._threeStateStateTreeCleaning or self._threeStateForcedClearing
        or self:_IsThreeStateModuleRunning() or self._threeStateTreeExitRequested
        or self._threeStateCyclePendingColor ~= nil
end

function XChar8511:_CanPrepareSignalBall(color)
    if self:_IsSignalBallPreparationPaused() then return false end
    local untilTime = self._threeStateStartupRetryUntil[color] or 0
    return self._proxy:GetFightTime() >= untilTime
        and self._threeStateStartupRetryColor ~= color
end

function XChar8511:_PrepareSpecialModeTransition(oldMode, newMode)
    local oldCycleColor = oldMode == SPECIAL_MODE_THREE_STATE and self._threeStateCycleColor or nil
    local hadThreeState = self:_IsThreeStateModuleRunning() or self._threeStateTreeActive
    self._specialModeEpoch = (self._specialModeEpoch or 0) + 1
    self._specialModeTransitioning = true
    self:_ClearThreeStateFx()
    self._threeStatePendingStartEvidence = {}
    self._threeStateCycleColor = nil
    self._threeStateCyclePendingColor = nil
    self._threeStateCycleStarted = false
    self._threeStateStartupRetryColor = nil
    self._threeStateStartupRetryUntil = {}
    -- 先使旧轮失效，再清理，防止同步Buff/动作回调把旧轮恢复。
    self:_RequestThreeStateTreeExit()
    self._threeStateForcedClearing = true
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        if self:_IsThreeStateColorRunning(color) then
            local buffId = self:_ThreeStateIdsByColor(color)
            self:_FinishThreeStateColor(color, "special mode changed")
            self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
        end
    end
    if oldCycleColor then
        local buffId = self:_ThreeStateIdsByColor(oldCycleColor)
        self:ClearSignalBallCycle(oldCycleColor)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
    end
    self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_ATTACK_READY_BUFF_ID, 0)
    if hadThreeState then self:_StopExitedThreeStateAction() end
    self._threeStateForcedClearing = false
    self._specialModeTransitioning = false
    self:_PublishThreeStateModeNotes()
end

function XChar8511:_ApplyThreeStateSpecialModeMask()
    -- 604技能只走特殊子树；普通技能入口另由模式Note阻止。
    for noteKey, _ in pairs(SKILL_CD_ALL_NOTE_KEYS) do self:_SetSkillCdNpcNote(noteKey, 0) end
    self:_SetSkillCdNpcNote(SKILL_CD_ATTACK_COMMAND_NOTE_KEY, 0)
    self:_PublishThreeStateModeNotes()
end

function XChar8511:_RecordThreeStateCycleExit(color, started, reason)
    if self._specialMode ~= SPECIAL_MODE_THREE_STATE or self._threeStateTerminated
        or self._threeStateDead or self._specialModeTransitioning
        or self._threeStateCyclePendingColor or self._threeStateCycleColor ~= color then return end
    -- 同一轮只在确实运行后结束时前进一次；未起手失败保留本色重试。
    local nextColor = started and (color % 3 + 1) or color
    self._threeStateCyclePendingColor = nextColor
    self._threeStateCycleStarted = false
    self:_PublishThreeStateModeNotes()
    if IsDebug then
        Warning("[8511][SignalBall] cycle exit color=" .. tostring(color) .. "; next=" .. tostring(nextColor) .. "; reason=" .. tostring(reason))
    end
end

function XChar8511:_ExitThreeStateColor(color, reason)
    self._threeStateCleanupPending = self._threeStateCleanupPending or {}
    if not self._threeStateCleanupPending[color] then
        if not self:_IsThreeStateColorRunning(color) then return end
        local actionId, castId
        local okAction, hasAction, currentId = pcall(function() return self._proxy:TryGetCurrentAction(self._uuid) end)
        if okAction and hasAction then actionId = tonumber(currentId) end
        local okLife, hasLife, _, _, lifeActionId, lifeCastId = pcall(function()
            return self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        end)
        if okLife and hasLife and tonumber(lifeActionId) == actionId
            and tonumber(lifeCastId) and tonumber(lifeCastId) >= 0 then castId = tonumber(lifeCastId) end
        self._threeStateCleanupPending[color] = {
            reason = reason, epoch = self._specialModeEpoch, actionId = actionId or 0, castId = castId,
            started = self._threeStateStarted[color] == true
                and self._threeStateRunEpoch[color] == self._specialModeEpoch,
        }
    end
    self:_TryPendingThreeStateCleanup(color)
end

function XChar8511:_StopExitedThreeStateAction(expectedEpoch, expectedActionId, expectedCastId)
    -- 延迟清理不能打断模式切换后的普通/603动作，或同模式下已更换的新Cast。
    if expectedEpoch ~= nil and expectedEpoch ~= self._specialModeEpoch then return true end
    if self:_IsNpcInBeHitState() or not self._proxy:CheckNpcAction(self._uuid, ENpcAction.Skill) then return true end
    if expectedActionId ~= nil then
        local ok, hasAction, actionId = pcall(function() return self._proxy:TryGetCurrentAction(self._uuid) end)
        if expectedActionId == 0 or not ok or not hasAction or tonumber(actionId) ~= expectedActionId then return true end
    end
    if expectedCastId ~= nil then
        local ok, hasLife, _, _, _, castId = pcall(function() return self._proxy:TryGetNpcSkillLifecycle(self._uuid) end)
        if not ok or not hasLife or tonumber(castId) ~= expectedCastId then return true end
    end
    self._threeStateActionSwitchDepth = (self._threeStateActionSwitchDepth or 0) + 1
    local ok, failure = pcall(function() self._proxy:AbortAction(self._uuid, true) end)
    self._threeStateActionSwitchDepth = math.max(0, self._threeStateActionSwitchDepth - 1)
    if not ok then
        -- 原有无参数调用仍传播异常，由各自生命周期保底处理；pending路径返回失败等待重试。
        if expectedEpoch == nil then error(failure) end
        return false
    end
    return true
end

function XChar8511:_AbortUnstartedThreeState(color, reason)
    if not self:_IsThreeStateColorRunning(color) or self._threeStateStarted[color] then return end
    self._threeStateStartupRetryUntil[color] = self._proxy:GetFightTime() + 0.25
    self._threeStateStartupRetryColor = color
    self:_ExitThreeStateColor(color, reason)
    -- 与实际结束不同：604不推进，普通模式重新准备本色。
    if self._specialMode == SPECIAL_MODE_THREE_STATE then self._threeStateStartupRetryColor = nil end
end

function XChar8511:_UpdateThreeStateStartupRetries()
    local color = self._threeStateStartupRetryColor
    if not color or self._threeStateTerminated or self._threeStateDead
        or self._specialMode ~= SPECIAL_MODE_NORMAL or self:_IsThreeStateModuleRunning()
        or self._threeStateTreeActive or self._threeStateTreeExitRequested or self:_IsNpcInBeHitState()
        or self._proxy:GetFightTime() < (self._threeStateStartupRetryUntil[color] or 0) then return end
    local buffId, exitId = self:_ThreeStateIdsByColor(color)
    if self:_HasBuffByKindOrId(exitId) then return end
    self._threeStateStartupRetryColor = nil
    self:SyncInactiveSignalBallAndBuff(color, buffId)
    self:EnsureOneInactiveSignalBall(color)
    if not self:_HasBuffByKindOrId(buffId) then self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1) end
end

function XChar8511:_CacheThreeStateStartupEvidence(actionId, launcherId, isAbort)
    if launcherId ~= self._uuid or isAbort or not self._threeStateTreeActive
        or self._threeStateTreeExitRequested or self._specialModeTransitioning
        or self._threeStateTerminated or self._threeStateDead
        or self:_IsThreeStateModuleRunning() then return end
    local color
    if actionId == GUARD_START_ACTION_ID then color = BALL_COLOR_RED
    elseif actionId == DODGE_START_ACTION_ID then color = BALL_COLOR_BLUE
    else return end
    local _, exitId = self:_ThreeStateIdsByColor(color)
    if not self:HasActiveSignalBall(color) or self:_HasBuffByKindOrId(exitId) then return end
    -- CastAfter必须对应实际当前起手，不能把孤立ExitAction或迟到的同号通知当成证据。
    local ok, success, _, _, currentActionId, castId = pcall(function()
        return self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    end)
    if not ok or not success or tonumber(currentActionId) ~= actionId
        or tonumber(castId) == nil or tonumber(castId) < 0 then return end
    self._threeStatePendingStartEvidence = self._threeStatePendingStartEvidence or {}
    self._threeStatePendingStartEvidence[color] = {
        ModeEpoch = self._specialModeEpoch,
        TreeEntrySerial = self._threeStateTreeEntrySerial or 0,
    }
end

function XChar8511:_ConsumeThreeStateStartupEvidence(color)
    local evidence = self._threeStatePendingStartEvidence and self._threeStatePendingStartEvidence[color]
    -- 任一颜色进入后清空待领证据，旧颜色不能在同一特殊树的后续轮次重新领取。
    self._threeStatePendingStartEvidence = {}
    if evidence and self._threeStateTreeActive and not self._threeStateTreeExitRequested
        and evidence.ModeEpoch == self._specialModeEpoch
        and evidence.TreeEntrySerial == (self._threeStateTreeEntrySerial or 0) then
        self:_MarkThreeStateStarted(color)
    end
end

function XChar8511:OnNpcAfterTriggerCounter(triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    Base.OnNpcAfterTriggerCounter(self, triggerNpcUUID, counterNpcUUID, triggerTag, counterTag)
    local pending = self._redSkillParryPending
    self._redSkillParryPending = nil
    if triggerNpcUUID == self._uuid and pending and pending.Player == counterNpcUUID
        and self._proxy:GetFightTime() - pending.Time <= 0.25 then
        local active, _, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
        if active and actionId == pending.Action and castId == pending.CastId then
            -- 到After才说明原生判定成功。先停止原动作，避免帧事件继续创建攻击弹。
            self._proxy:AbortAction(self._uuid, true)
            if pending.Missile and pending.Missile ~= 0 then
                self._proxy:DestroyMissileByUUID(pending.Missile)
            end
            self:_ClearThreeStateTakeoverBuffsForForcedState("player red parry confirmed")
            self._proxy:RemoveBuffByKindAndCount(self._uuid, 8510033, 0)
            -- 使用现有受击配置进入真正BeHit状态，由现有受击节点接管。
            -- 不调用8500003：那是格挡时怪物弹开玩家的动作。
            local npc = self._proxy.Level:GetActor(self._uuid) -- 获取被弹刀怪物自身的引擎对象。
            local hitEnums = CS.StatusSyncFight -- 获取C#受击枚举所在的命名空间。
            npc.HitComponent:NpcBeHit( -- 调用引擎受击组件，进入真实BeHit状态并切换受击逻辑与动画。
                8500210, -- 受击配置ID：读取MissileBehit8500.tab中的8500210行；不是同号子弹或技能。
                hitEnums.EConfigHitType.HeavyRight, -- 本次实际受击类型：右重（6），显式传入，不直接采用表中的Type。
                hitEnums.LogicHitFSMType.Ground, -- 受击逻辑状态：地面受击；不会因怪物当前在空中而自动改成击飞。
                hitEnums.EHitType.HeavyRight, -- 受击动画状态：右重；由引擎重受击动画节点播放对应动画。
                CS.UnityEngine.Vector2(0, 5), -- 受击移动方向：XZ方向为零，本调用不提供水平击退方向。
                self._proxy:GetNpcPosition(counterNpcUUID), -- 受击朝向参考位置：本次成功弹刀玩家的位置。
                0, -- 受击保护配置ID：0表示不指定保护配置，并清空当前受击保护配置。
                3 -- 受击动画节点的持续时间覆盖参数，单位秒；保留当前3秒设置，传给ApplyRemappingDuration。
            ) -- 参数顺序与引擎XHitComponent.NpcBeHit方法一致。
            -- 只复用现有轻弹刀顿帧/镜头，不发射旧的8500210反馈弹（含伤害Magic）。
            self:_ApplyCounterMagics(self._uuid, LIGHT_COUNTER_MAGIC_IDS)
            self:_ApplyCounterMagics(counterNpcUUID, LIGHT_COUNTER_MAGIC_IDS)
            print("[8511][红球弹怪物] 成功", "玩家", counterNpcUUID,
                "被打断动作", actionId, "受击", "HeavyRight")
            return
        end
    end
    -- 只有被弹刀方通过真正的成功判定后才退出；Before事件被取消不会清掉三状态。
    if triggerNpcUUID == self._uuid then
        self:_ClearThreeStateTakeoverBuffsForForcedState("NpcAfterTriggerCounter: counter confirmed")
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---引擎确认玩家弹刀成功后，补发公共事件；原有受击和三状态退出仍由After回调处理。
---@param triggerNpcUUID number 被弹刀怪物UUID
---@param counterNpcUUID number 成功弹刀的玩家UUID
---@param triggerMissileUUID number 怪物Trigger监听子弹UUID
---@param triggerMissileTemplateId number 怪物Trigger监听子弹配置ID
---@param counterMissileUUID number 玩家Counter攻击子弹UUID
---@param counterMissileTemplateId number 玩家Counter攻击子弹配置ID
---@param triggerTag table 引擎传入的怪物子弹Tag列表，索引从0开始
---@param counterTag table 引擎传入的玩家子弹Tag列表，索引从0开始
function XChar8511:OnNpcCounterSuccessBroadcast(triggerNpcUUID, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
    Base.OnNpcCounterSuccessBroadcast(self, triggerNpcUUID, counterNpcUUID, triggerMissileUUID, triggerMissileTemplateId, counterMissileUUID, counterMissileTemplateId, triggerTag, counterTag)
    -- 每只怪物只发送自己被玩家弹刀的成功结果；格挡时怪物弹开玩家不走这里。
    if triggerNpcUUID ~= self._uuid or not self._proxy:IsPlayerNpc(counterNpcUUID) then
        return
    end

    -- 沿用公共XHaru20ParryContext格式。每次成功独立保存数据，发送后不清空或复用。
    -- 派发接口将原table传给各监听者；后续成功不能覆盖已传出的本次上下文。
    local context = {
        SourceType = "MissileCollision",
        TriggerNpcUUID = triggerNpcUUID,
        CounterNpcUUID = counterNpcUUID,
        TriggerMissileUUID = triggerMissileUUID,
        TriggerMissileTemplateId = triggerMissileTemplateId,
        CounterMissileUUID = counterMissileUUID,
        CounterMissileTemplateId = counterMissileTemplateId,
        TriggerTags = {},
        CounterTags = {},
        BuffKind = 0,
        ContextId = nil,
        EventName = "parrysuccess",
        CustomData = {},
    }
    -- 复制为普通Lua数组，发送后不保留C#列表引用。
    local triggerTags = context.TriggerTags
    for index = 0, triggerTag.Count - 1 do
        triggerTags[index + 1] = triggerTag[index]
    end
    local counterTags = context.CounterTags
    for index = 0, counterTag.Count - 1 do
        counterTags[index + 1] = counterTag[index]
    end
    self:DispatchLuaEvent(Npc, Haru20ParrySuccess, context)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
-- 003确认启动后播放Attack98；总受控1.5秒，第0.8秒只开放闪避。
---@param targetUUID number
function XChar8511:NotifyGuardParryCommander(targetUUID)
    if not IsClient or targetUUID == 0 or not self._proxy:CheckNpc(targetUUID) or not self._proxy:IsPlayerNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) then
        return
    end
    local played = self._proxy:CastSkillActionToNpcNotCheck(targetUUID, GUARD_PLAYER_LOCK_KEYS.ParryActionId, self._uuid, 0, GUARD_PLAYER_LOCK_KEYS.LockDuration)
    if not played then
        Error("[8511][GuardTakeover] Attack98播放失败；目标UUID=" .. tostring(targetUUID) .. "; actionId=" .. tostring(GUARD_PLAYER_LOCK_KEYS.ParryActionId))
    end
    -- 切换对方动作会同步派发退出事件，返回后不再给已结束的宿主持有新锁。
    if self._threeStateTerminated or self._threeStateDead or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    if self._guardPlayerLockUUID ~= targetUUID then
        self:ReleaseGuardPlayerLock()
        self._guardPlayerLockUUID = targetUUID
        local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.LockCountNoteKey))
        self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.LockCountNoteKey, count + 1)
        if count == 0 then
            for _, key in ipairs(GUARD_PLAYER_LOCK_KEYS) do
                self._proxy:SetNpcButtonOpEnabled(key, targetUUID, false)
            end
        end
    end
    -- 同一宿主重复命中只延长自己的一份；闪避已开放后再次命中才重新领锁。
    if self._guardPlayerDodgeLockEnd == 0 then
        local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey))
        self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey, count + 1)
        if count == 0 then
            self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Dodge, targetUUID, false)
        end
    end
    local now = self._proxy:GetFightTime()
    self._guardPlayerLockEnd = now + GUARD_PLAYER_LOCK_KEYS.LockDuration
    self._guardPlayerDodgeLockEnd = now + GUARD_PLAYER_LOCK_KEYS.DodgeLockDuration
    self._proxy:SetNpcNoteInt(self._uuid, GUARD_PLAYER_LOCK_KEYS.LockTargetNoteKey, targetUUID)
    self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_KEYS.LockEndNoteKey, self._guardPlayerLockEnd)
    self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey, self._guardPlayerDodgeLockEnd)
end

function XChar8511:UpdateGuardPlayerLock()
    local targetUUID = self._guardPlayerLockUUID
    if targetUUID == 0 then
        return
    end
    local now = self._proxy:GetFightTime()
    if not self._proxy:CheckNpc(targetUUID) or self._proxy:IsNpcDead(targetUUID) or now >= self._guardPlayerLockEnd then
        self:ReleaseGuardPlayerLock()
    elseif self._guardPlayerDodgeLockEnd ~= 0 and now >= self._guardPlayerDodgeLockEnd then
        self:ReleaseGuardPlayerDodgeLock()
    end
end

-- 只临时提高玩家闪避组动作的打断优先级；Attack98继续播放，实际闪避时才打断。
---@param targetUUID number
function XChar8511:OpenGuardPlayerDodgeActionWindow(targetUUID)
    local flagKey = GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey + #GUARD_PLAYER_LOCK_KEYS.DodgeActionIds + 1
    if self._proxy:GetNpcNoteInt(targetUUID, flagKey) ~= 0 then
        return
    end
    local hasParryAction, _, antiPriority = self._proxy:TryGetActionPriority(targetUUID, GUARD_PLAYER_LOCK_KEYS.ParryActionId)
    if not hasParryAction then
        Error("[8511][GuardTakeover] 无法读取Attack98抗打断优先级；目标UUID=" .. tostring(targetUUID))
        return
    end
    self._proxy:SetNpcNoteInt(targetUUID, flagKey, 1)
    for index, actionId in ipairs(GUARD_PLAYER_LOCK_KEYS.DodgeActionIds) do
        local hasAction, priority = self._proxy:TryGetActionPriority(targetUUID, actionId)
        if hasAction then
            self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey + index, priority)
            self._proxy:SetActionPriority(targetUUID, actionId, max(priority, antiPriority + 1))
        else
            Error("[8511][GuardTakeover] 玩家缺少闪避组动作；目标UUID=" .. tostring(targetUUID) .. "; actionId=" .. tostring(actionId))
        end
    end
end

-- 原优先级保存在玩家Note中，支持多个宿主重叠和Lua重建；最后一份总锁结束后恢复并清除记录。
---@param targetUUID number
function XChar8511:RestoreGuardPlayerDodgeActionPriority(targetUUID)
    local flagKey = GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey + #GUARD_PLAYER_LOCK_KEYS.DodgeActionIds + 1
    if self._proxy:GetNpcNoteInt(targetUUID, flagKey) == 0 then
        return
    end
    for index, actionId in ipairs(GUARD_PLAYER_LOCK_KEYS.DodgeActionIds) do
        local noteKey = GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey + index
        self._proxy:SetActionPriority(targetUUID, actionId, self._proxy:GetNpcNoteInt(targetUUID, noteKey))
        self._proxy:SetNpcNoteInt(targetUUID, noteKey, 0)
    end
    self._proxy:SetNpcNoteInt(targetUUID, flagKey, 0)
end

-- 闪避锁只归还自己持有的一份，最后一份到期后同时开放按键与动作打断，其他操作继续锁到1.5秒。
function XChar8511:ReleaseGuardPlayerDodgeLock()
    if self._guardPlayerDodgeLockEnd == 0 then
        return
    end
    local targetUUID = self._guardPlayerLockUUID
    self._guardPlayerDodgeLockEnd = 0
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey, 0)
    end
    if not self._proxy:CheckNpc(targetUUID) then
        return
    end
    local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey) - 1)
    self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.DodgeLockNoteKey, count)
    if count == 0 then
        if not self._proxy:IsNpcDead(targetUUID) then
            self:OpenGuardPlayerDodgeActionWindow(targetUUID)
        end
        self._proxy:SetNpcButtonOpEnabled(ENpcOperationKey.Dodge, targetUUID, true)
        if IsDebug then
            Warning("[8511][GuardTakeover] 玩家闪避锁释放，并开放Attack98闪避打断；目标UUID=" .. tostring(targetUUID))
        end
    end
end

function XChar8511:ReleaseGuardPlayerLock()
    local targetUUID = self._guardPlayerLockUUID
    if targetUUID == 0 then
        return
    end
    self:ReleaseGuardPlayerDodgeLock()
    self._guardPlayerLockUUID = 0
    self._guardPlayerLockEnd = 0
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:SetNpcNoteInt(self._uuid, GUARD_PLAYER_LOCK_KEYS.LockTargetNoteKey, 0)
        self._proxy:SetNpcNoteFloat(self._uuid, GUARD_PLAYER_LOCK_KEYS.LockEndNoteKey, 0)
    end
    if not self._proxy:CheckNpc(targetUUID) then
        return
    end
    local count = max(0, self._proxy:GetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.LockCountNoteKey) - 1)
    self._proxy:SetNpcNoteInt(targetUUID, GUARD_PLAYER_LOCK_KEYS.LockCountNoteKey, count)
    if count == 0 then
        self:RestoreGuardPlayerDodgeActionPriority(targetUUID)
        for _, key in ipairs(GUARD_PLAYER_LOCK_KEYS) do
            self._proxy:SetNpcButtonOpEnabled(key, targetUUID, true)
        end
    end
end

function XChar8511:_HasPendingThreeStateCleanup()
    return self._threeStateCleanupPending ~= nil and next(self._threeStateCleanupPending) ~= nil
end

function XChar8511:_RetryPendingThreeStateCleanup()
    if not self:_HasPendingThreeStateCleanup() then return false end
    local okNpc, exists = pcall(function() return self._proxy:CheckNpc(self._uuid) end)
    if not okNpc or not exists then return true end
    for color = BALL_COLOR_RED, BALL_COLOR_YELLOW do
        if self._threeStateCleanupPending[color] then self:_TryPendingThreeStateCleanup(color) end
    end
    return self:_HasPendingThreeStateCleanup()
end

function XChar8511:_TryPendingThreeStateCleanup(color)
    local entry = self._threeStateCleanupPending and self._threeStateCleanupPending[color]
    if not entry or entry.busy then return end
    local okTime, now = pcall(function() return self._proxy:GetFightTime() end)
    now = okTime and tonumber(now) or 0
    if okTime and now < (entry.nextTime or 0) then return end
    entry.busy = true
    entry.nextTime = now + 0.1
    local previousCleaning = self._threeStateStateTreeCleaning
    self._threeStateStateTreeCleaning = true
    local ok, failure = pcall(function()
        if not entry.recorded then
            -- 同一轮只记一次；模式已换代时旧清理不能推动新轮次。
            if entry.epoch == self._specialModeEpoch then
                self:_RecordThreeStateCycleExit(color, entry.started, entry.reason)
            end
            entry.recorded = true
        end
        if entry.epoch == self._specialModeEpoch then self:_RequestThreeStateTreeExit() end
        if not entry.finished then
            -- 原Finish蓝/黄在Active=false时跳过部分清理；仅在这次清理栈临时重新打开门槛。
            -- 同步回调受清理锁保护，失败后仍关闭Active，后续Update只重试清理。
            if color == BALL_COLOR_RED then self._guardActive = true
            elseif color == BALL_COLOR_BLUE then self._dodgeActive = true
            else self._armorActive = true end
            self:_FinishThreeStateColor(color, entry.reason)
            entry.finished = true
        end
        local buffId = self:_ThreeStateIdsByColor(color)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, buffId, 0)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, THREE_STATE_ATTACK_READY_BUFF_ID, 0)
        if not self:_StopExitedThreeStateAction(entry.epoch, entry.actionId, entry.castId) then
            error("old three-state action abort failed")
        end
    end)
    if color == BALL_COLOR_RED then self._guardActive = false
    elseif color == BALL_COLOR_BLUE then self._dodgeActive = false
    else self._armorActive = false end
    self._threeStateStateTreeCleaning = previousCleaning
    entry.busy = false
    if ok then
        self._threeStateCleanupPending[color] = nil
    else
        -- 不伪称成功；残留门槛持续阻补球/下一色，接口恢复后从已有Finish重试。
        failure = tostring(failure)
        if failure ~= entry.lastFailure then
            entry.lastFailure = failure
            if IsDebug then
                Warning("[8511][SignalBall] three-state cleanup pending color=" .. tostring(color) .. "; error=" .. failure)
            end
        end
    end
end

---@return boolean
function XChar8511:TryNotifyCommanderByArmorBreakBuff()
    if self._armorBreakBuffNotified or self._threeStateTerminated or self._threeStateDead then
        return false
    end
    -- 接收者是指挥官本体；通知不依赖黄光起手，也不执行破霸体或击飞。
    local commanderUUID = self._proxy:GetLocalPlayerSelfNpcId()
    if commanderUUID == 0 or not self._proxy:CheckNpc(commanderUUID) or self._proxy:IsNpcDead(commanderUUID) then
        return false
    end
    -- 先登记，避免施加213时的同步回调或下一帧补查重复通知。
    self._armorBreakBuffNotified = true
    self._proxy:AddBuff(commanderUUID, GUARD_PLAYER_LOCK_KEYS.ArmorBreakCommanderBuffId)
    return true
end

---@param launcherUUID number
---@param reason string
---@return boolean
function XChar8511:BreakArmorTakeover(launcherUUID, reason)
    if not self._armorActive or self._armorBreakLaunchPending or self._threeStateCleanupPending[BALL_COLOR_YELLOW]
        or self._threeStateTerminated or self._threeStateDead or self._commanderDeathRewardCount
        or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return false
    end
    self:_UpdateThreeStateStartActions()
    if not self._threeStateStarted[BALL_COLOR_YELLOW] or self._threeStateRunEpoch[BALL_COLOR_YELLOW] ~= self._specialModeEpoch then
        return false
    end

    -- 700007301命中沿用原破防、击飞、金色爆裂及奖励出口；先挂待处理请求，阻止同步回调重复触发。
    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    if launcherUUID ~= 0 and launcherUUID ~= self._uuid and self._proxy:CheckNpc(launcherUUID) then
        positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(launcherUUID)
    end
    local pending = self._armorBreakLaunchBuffer
    pending.Epoch = self._specialModeEpoch
    pending.RotationPos.x = positionX
    pending.RotationPos.y = positionY
    pending.RotationPos.z = positionZ
    pending.Deadline = self._proxy:GetFightTime() + 1.0
    self._armorBreakLaunchPending = pending
    self:_QueueCommanderInterruptionReward(BALL_COLOR_YELLOW, reason)
    self:_ExitThreeStateColor(BALL_COLOR_YELLOW, reason)
    return true
end

---@param color number
function XChar8511:PlayThreeStateBreakEffect(color)
    if not IsClient then
        return
    end
    local effectName = GUARD_PLAYER_LOCK_KEYS.RedBreakEffectName
    if color == BALL_COLOR_BLUE then
        effectName = GUARD_PLAYER_LOCK_KEYS.BlueBreakEffectName
    elseif color == BALL_COLOR_YELLOW then
        effectName = GUARD_PLAYER_LOCK_KEYS.YellowBreakEffectName
    end
    local positionX, positionY, positionZ = self._proxy:GetNpcPositionOptimise(self._uuid)
    local rotationX, rotationY, rotationZ = self._proxy:GetNpcRotationOptimise(self._uuid)
    self._proxy:CreateCommonEffectOptimise(effectName, positionX, positionY, positionZ, rotationX, rotationY, rotationZ)
end

---@param launcherUUID number
function XChar8511:OnGuardRegularHit(launcherUUID)
    local now = self._proxy:GetFightTime()
    if not self._guardRegularHitEnabled or now - self._guardLastHitTime < GUARD_HIT_CD or self._guardHitActionCasting then
        return
    end
    self._guardLastHitTime = now
    self._guardHitReduceTotal = self._guardHitReduceTotal + GUARD_HIT_REDUCE_TIME
    self:_FaceAttackerImmediately(launcherUUID)
    self:_MoveGuardBackFromAttacker(launcherUUID)
    self:_PlayThreeStateFx("guard_hit")
    if IsDebug then
        Warning("[8511][GuardTakeover] 普通命中仅触发盾受击反馈，不退出格挡；倒计时累计扣减=" .. tostring(self._guardHitReduceTotal))
    end
end

return XChar8511

