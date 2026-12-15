--v1
local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv7_1A 小节点（Shared双形态，1~5级）：【终焉审判】额外提供暴击率+5%/级（全场友军，含自己）
--触发与窗口跟随终焉审判本体（lv7_1，树结构保证有1A必有lv7_1）：OD Break进窗口给全队挂10531269
--多Boss并存按目标集合引用计数：还有一个boss处于Break，全队增益就保留；全部出窗口才摘
--boss窗口期内死亡 = 按出窗口处理（用户定：boss死亡清除所有相关debuff和全队增益）
--角色死亡不清自身增益（用户定）：buff表侧DyingRemove=0，lua也不做玩家死亡清理
--等级=极昼自己的天赋等级，挂buff时现读GetBuffLevel
---@class XBuffScript10531213 : XBuffBase
local XBuffScript10531213 = XDlcScriptManager.RegBuffScript(10531213, "XBuffScript10531213", Base)

local TeamCritBuff = 10531269      --[待配表] 终焉审判·暴击率（挂全场友军：属性5暴击率+5%/级，5档500|1000|1500|2000|2500；Duration=-1由lua管移除；DyingRemove=0角色死亡不清）
local MaxTalentLevel = 5

--[已废弃-待review] Init 初始化 _judgedTargets 已废弃（2026-11-19：断线重连后buff走DeserializeScript+GainControl，不跑Init，
--集合=nil → 窗口结束/目标死亡事件里索引 self._judgedTargets[targetUUID] 直接崩——QA"天赋重连后报错"同型问题）：
--function XBuffScript10531213:Init()
--    Base.Init(self)
--
--    self._judgedTargets = {}
--end

--[断线重连兼容] ScriptInit 在 Init(false)/GainControl(true) 两条路径都会跑（重连后buff走DeserializeScript→GainControl，不跑Init）——
--运行时状态初值必须放这里，重连后才能正常工作
function XBuffScript10531213:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    self._judgedTargets = {}         --当前处于Break窗口的目标集合 [targetUUID]=true（全队增益的引用计数）
end

function XBuffScript10531213:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcODBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcODExitBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

-- OD Break进窗口 → 目标入集合 + 全队挂暴击率（重复进窗口=Cover刷新，无害）
function XBuffScript10531213:OnNpcODBreakAfter(targetUUID)
    Base.OnNpcODBreakAfter(self, targetUUID)

    if not targetUUID or targetUUID == 0 then
        return
    end

    if not self._proxy:CheckNpc(targetUUID) then
        --XLog.Warning("[天赋树Debug] lv7_1A OD Break目标无效，跳过: targetUUID =", targetUUID)
        return
    end

    --XLog.Warning("[天赋树Debug] lv7_1A 终焉审判窗口开启，全队挂暴击率: targetUUID =", targetUUID)
    self._judgedTargets[targetUUID] = true
    self:ApplyTeamBuff()
end

-- 单个窗口结束 → 集合归空才摘全队增益
function XBuffScript10531213:OnNpcODExitBreakAfter(targetUUID)
    Base.OnNpcODExitBreakAfter(self, targetUUID)

    self:RemoveJudgedTarget(targetUUID, "窗口结束")
end

-- boss窗口期内死亡 → 按出窗口处理
function XBuffScript10531213:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)

    self:RemoveJudgedTarget(npcUUID, "目标死亡")
end

-- 目标出窗口统一处理：移出集合，集合归空才摘全队增益
function XBuffScript10531213:RemoveJudgedTarget(targetUUID, reason)
    if not self._judgedTargets[targetUUID] then
        return
    end

    self._judgedTargets[targetUUID] = nil
    --XLog.Warning("[天赋树Debug] lv7_1A 目标出窗口: targetUUID =", targetUUID, "reason =", reason)

    if next(self._judgedTargets) then
        --XLog.Warning("[天赋树Debug] lv7_1A 仍有其他目标处于终焉审判，全队增益保留")
        return
    end

    --XLog.Warning("[天赋树Debug] lv7_1A 终焉审判全部结束，摘除全队暴击率")
    self:RemoveTeamBuff()
end

-- 全队（含自己）挂暴击率，level=天赋等级；死亡队友身上buff按规则不清（DyingRemove=0），无需补挂
function XBuffScript10531213:ApplyTeamBuff()
    local proxy = self._proxy
    local owner = self._uuid
    if proxy:CheckNpcIsDisconnect(owner) then
        return
    end
    local players = proxy:GetPlayerNpcList()
    local talentLevel = 0
    local winner = 0
    -- 两个小节点分别在入窗时读取在线同队最高档，不在窗口内重新结算。
    for _, uuid in ipairs(players) do
        if proxy:CompareNpcCamp(owner, uuid) and not proxy:CheckNpcIsDisconnect(uuid) then
            local found, level = proxy:TryQueryBuffLevel(uuid, 10531213)
            local candidateLevel = found and math.min(level, MaxTalentLevel) or 0
            if candidateLevel > talentLevel or candidateLevel > 0 and candidateLevel == talentLevel and uuid < winner then
                talentLevel = candidateLevel
                winner = uuid
            end
        end
    end
    if winner ~= owner then
        return
    end
    for _, uuid in ipairs(players) do
        if proxy:CompareNpcCamp(owner, uuid) and not proxy:IsNpcDead(uuid) and not proxy:CheckBuffByKind(uuid, TeamCritBuff) then
            proxy:ApplyMagic(owner, uuid, TeamCritBuff, talentLevel)
        end
    end
end

-- 全队摘除
function XBuffScript10531213:RemoveTeamBuff()
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid and uuid ~= 0 and self._proxy:CheckNpc(uuid) then
            self._proxy:RemoveBuff(uuid, TeamCritBuff)
        end
    end
end

-- 玩家退出或天赋被摘不结束已生效窗口；由Boss退窗、死亡或外挂回收。
function XBuffScript10531213:Terminate()
    Base.Terminate(self)
end

return XBuffScript10531213
