--v1
local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv5_1 大节点（Mod1）：FullChain联动（大节点恒定1级，不读GetBuffLevel）
--①进入FC（连锁超算空间开启）→ 刷新技能1/技能2当前CD + 颂奏层数直接补满12层
--②FC期间进入【极昼形态】→ 自动向全队（含自己）释放一次【长夜祈光】的治疗效果
--层数系统不直接碰：补满走"补满标记"buff 10531266，角色脚本签收后统一入账（触发正常的档位buff/换组/援助治疗连带）
--治疗magic复用长夜祈光本体（Mod1固定105308002+特效105306019/105306020，对齐角色脚本Skill31_healSelf/healTeam的magic选择）
--isResume=断线重连恢复FC：恢复FC状态、跳过刷CD；补满颂奏按本轮记档补漏，避免必杀技期间错过首次收益后永远无法补满
---@class XBuffScript10531210 : XBuffBase
---@field _inFullChain boolean
---@field _needsFullChainStateSync boolean
local XBuffScript10531210 = XDlcScriptManager.RegBuffScript(10531210, "XBuffScript10531210", Base)

local LivMod1 = 10535001                 --第一风格标记buff（对齐角色脚本 _LivMod1）
local CoreStateBuff = 105305002          --极昼形态标记buff
local Skill1CdRefreshMagic = 10531257    --[待配表] 修改技能组当前CD：技能1默认组105304，清零
local Skill2CdRefreshMagic = 10531258    --[待配表] 修改技能组当前CD：技能2默认组105305，清零
local FullSongMarkBuff = 10531266        --[待配表] 补满颂奏标记buff（角色脚本签收：读属性48算缺口→补满12层→即焚）
local TeamPrayerHealMagic = 105308002    --长夜祈光治疗magic（Mod1，对齐角色脚本 _skill31HealMagic）
local TeamPrayerHealEffect = 105306019   --队友受疗特效（对齐角色脚本 _healTeamEffect）
local SelfPrayerHealEffect = 105306020   --自己受疗特效（对齐角色脚本 _healSelfEffect）
local FULL_SONG_GRANTED_BLACKBOARD_KEY = 1053121001 --本轮FC是否已发补满颂奏；NPC黑板随断线快照恢复
local FULL_CHAIN_HYPER_COMPUTE_STATE = 3 --EFullChainState.InHyperCompute

--[已废弃-待review] Init 初始化 _inFullChain 已废弃（2026-11-19：断线重连后buff走DeserializeScript+GainControl，不跑Init，
--_inFullChain=nil → "FC期间进极昼自动全队祈光"被 not nil 守卫静默拦死——QA"天赋重连后效果不生效"同型问题）：
--function XBuffScript10531210:Init()
--    Base.Init(self)
--
--    self._inFullChain = false
--end

--[断线重连兼容] ScriptInit 在 Init(false)/GainControl(true) 两条路径都会跑（重连后buff走DeserializeScript→GainControl，不跑Init）——
--运行时状态初值必须放这里；黑板只注册不重置，保留快照中的本轮补满记档
---@param isGainControl boolean
function XBuffScript10531210:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._inFullChain = false            --当前是否在FC超算空间中
    self._needsFullChainStateSync = isGainControl == true
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, FULL_SONG_GRANTED_BLACKBOARD_KEY)
end

function XBuffScript10531210:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.EnterFullChainHyperCompute)
    self._proxy:RegisterEvent(EWorldEvent.FullChainHyperComputeEnd)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 进入FC：刷新技能1/2 CD + 寄补满颂奏标记
-- 重连只跳过刷CD；补满颂奏读取本轮记档，已获得过不重复发，错过首次进入事件则补发一次
---@param isResume boolean
function XBuffScript10531210:OnEnterFullChainHyperCompute(isResume)
    Base.OnEnterFullChainHyperCompute(self, isResume)

    self._needsFullChainStateSync = false
    self._inFullChain = true
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        return
    end

    if not isResume then
        -- 新一轮正常进入总是发放并重写记档，避免上轮FC结束时未执行脚本而残留旧记档
        self._proxy:ApplyMagic(self._uuid, self._uuid, Skill1CdRefreshMagic, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, Skill2CdRefreshMagic, 1)
        self._proxy:ApplyMagic(self._uuid, self._uuid, FullSongMarkBuff, 1)
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, FULL_SONG_GRANTED_BLACKBOARD_KEY, 1)
        return
    end

    local _, fullSongGranted = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, FULL_SONG_GRANTED_BLACKBOARD_KEY)
    if fullSongGranted == 1 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, FullSongMarkBuff, 1)
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, FULL_SONG_GRANTED_BLACKBOARD_KEY, 1)
end

-- FC结束：清状态标记与本轮补满记档
function XBuffScript10531210:OnFullChainHyperComputeEnd()
    Base.OnFullChainHyperComputeEnd(self)

    self._needsFullChainStateSync = false
    self._inFullChain = false
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, FULL_SONG_GRANTED_BLACKBOARD_KEY, 0)
end

-- FC期间进入极昼形态 → 自动全队长夜祈光（每次进极昼都触发；单FC内二次进极昼几乎不可能，不做次数锁）
function XBuffScript10531210:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= CoreStateBuff then
        return
    end

    if not self._inFullChain then
        --XLog.Warning("[天赋树Debug] lv5_1 进入极昼，但不在FC中，跳过全队祈光")
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv5_1 进入极昼，但非第一风格，跳过全队祈光")
        return
    end

    --XLog.Warning("[天赋树Debug] lv5_1 FC期间进入极昼：自动全队长夜祈光")
    self:TeamPrayerHeal()
end

-- 重连接管后补查FC状态，不依赖恢复事件与Buff脚本初始化的先后顺序
---@param dt number
function XBuffScript10531210:Update(dt)
    Base.Update(self, dt)

    self:TrySyncFullChainState()
end

-- FC状态尚未就绪时保留标记，下个Update继续重试；恢复事件已到达时无需重复查询
function XBuffScript10531210:TrySyncFullChainState()
    if not self._needsFullChainStateSync then
        return
    end

    local context = self._proxy:GetFullChainContext()
    if not context or not context.CurFullChainState then
        return
    end

    self._needsFullChainStateSync = false
    if context.CurFullChainState:GetHashCode() == FULL_CHAIN_HYPER_COMPUTE_STATE then
        self:OnEnterFullChainHyperCompute(true)
    end
end

-- 全队长夜祈光治疗效果：自己+所有存活队友（筛选逻辑对齐106101712的GetLivePlayerUuids）
function XBuffScript10531210:TeamPrayerHeal()
    self._proxy:ApplyMagic(self._uuid, self._uuid, TeamPrayerHealMagic, 1)
    self._proxy:ApplyMagic(self._uuid, self._uuid, SelfPrayerHealEffect, 1)
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid and uuid ~= 0 and uuid ~= self._uuid
            and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            self._proxy:ApplyMagic(self._uuid, uuid, TeamPrayerHealMagic, 1)
            self._proxy:ApplyMagic(self._uuid, uuid, TeamPrayerHealEffect, 1)
            --XLog.Warning("[天赋树Debug] lv5_1 全队祈光命中队友: uuid =", uuid)
        end
    end
end

return XBuffScript10531210
