--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffFinalJudgement10531278 : XBuffBase
---@field _reportUpdate boolean 是否尚未记录首次更新
---@field _entryGrace number 新挂载时等待入窗状态落地的剩余时间
---@field _closeDone boolean 是否已经请求清理
---@field _removePending boolean 是否等待下一次更新移除自身
local Script = XDlcScriptManager.RegBuffScript(10531278, "XBuffFinalJudgement10531278", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug
local Warning = XLog.Warning
local ipairs = ipairs

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local MANAGER_BUFF_ID = 10531278
local VULNERABILITY_BUFF_ID = 10531268
local CRIT_BUFF_ID = 10531269
local CRIT_DAMAGE_BUFF_ID = 10531270
local ENTRY_GRACE_TIME = 0.2
local REMOVE_TYPE = CS.StatusSyncFight.EBuffEndType.RemoveByKind

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function Script:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._reportUpdate = true
    self._entryGrace = isGainControl and 0 or ENTRY_GRACE_TIME
    self._closeDone = false
    self._removePending = false
    if IsDebug then
        Warning("[终焉审判外挂] Boss主控初始化", "targetUUID", self._uuid, "buffUUID", self._buffUUID, "isGainControl", isGainControl)
    end
end

function Script:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcODExitBreakAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param targetUUID number
function Script:OnNpcODExitBreakAfter(targetUUID)
    if targetUUID == self._uuid then
        self:CloseJudgement()
    end
end

---@param npcUUID number
function Script:OnNpcDieEvent(npcUUID)
    if npcUUID == self._uuid then
        self:CloseJudgement()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function Script:Update(dt)
    Base.Update(self, dt)
    if self._removePending then
        local boss = self._proxy.Level:GetActor(self._uuid)
        if boss and boss.IsLocalControl then
            self._removePending = false
            -- Buff 更新期间有 Occupy 保护，代理 Update 结束后才实际回收。
            boss.BuffComponent:TryRemoveBuff(self._buffUUID, REMOVE_TYPE)
        end
        return
    end
    if self._closeDone ~= false then
        return
    end
    self:UpdateJudgementWindow(dt)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param npc userdata
---@return boolean
local function IsInODBreak(npc)
    local resilience = npc.ResilienceComponent
    return resilience ~= nil and resilience.OverDrive ~= nil and resilience.OverDrive.IsBreakState
end

---@param dt number
function Script:UpdateJudgementWindow(dt)
    local proxy = self._proxy
    local boss = proxy.Level:GetActor(self._uuid)
    if not boss or not boss.IsLocalControl then
        return
    end
    -- 直接读取原生布尔值；GetNpcOverDriveState 在实机返回枚举对象，不能与 Lua 数字直接比较。
    local inBreak = IsInODBreak(boss)
    if self._reportUpdate then
        self._reportUpdate = false
        if IsDebug then
            Warning("[终焉审判外挂] Boss主控首次更新", "targetUUID", self._uuid, "buffUUID", self._buffUUID, "isODBreak", inBreak)
        end
    end
    if proxy:IsNpcDead(self._uuid) then
        self:CloseJudgement()
    elseif inBreak then
        self._entryGrace = 0
    elseif self._entryGrace <= dt then
        self:CloseJudgement()
    else
        self._entryGrace = self._entryGrace - dt
    end
end

---@param target userdata
---@param buffId number
local function RemoveEffect(target, buffId)
    local component = target.BuffComponent
    local buffs = component:GetBuffTable():Copy()
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff.Template.Id == buffId then
            component:TryRemoveBuff(buff.Id, REMOVE_TYPE)
            return
        end
    end
end

function Script:CloseJudgement()
    if self._closeDone ~= false then
        return
    end
    local proxy = self._proxy
    local bossId = self._uuid
    local boss = proxy.Level:GetActor(bossId)
    if not boss or not boss.IsLocalControl then
        return
    end
    self._closeDone = true
    if proxy:CheckBuffByKind(bossId, VULNERABILITY_BUFF_ID) then
        RemoveEffect(boss, VULNERABILITY_BUFF_ID)
    end

    local keepTeamEffects = false
    for _, npcId in ipairs(proxy:GetNpcList()) do
        if npcId ~= bossId and not proxy:IsNpcDead(npcId) then
            local npc = proxy.Level:GetActor(npcId)
            if npc and IsInODBreak(npc) and proxy:CompareNpcCamp(bossId, npcId)
                and (proxy:CheckBuffByKind(npcId, MANAGER_BUFF_ID) or proxy:CheckBuffByKind(npcId, VULNERABILITY_BUFF_ID)) then
                keepTeamEffects = true
                break
            end
        end
    end
    if not keepTeamEffects then
        for _, npcId in ipairs(proxy:GetPlayerNpcList(true)) do
            if not proxy:CompareNpcCamp(bossId, npcId) then
                local player = proxy.Level:GetActor(npcId)
                if player and proxy:CheckBuffByKind(npcId, CRIT_BUFF_ID) then
                    RemoveEffect(player, CRIT_BUFF_ID)
                end
                if player and proxy:CheckBuffByKind(npcId, CRIT_DAMAGE_BUFF_ID) then
                    RemoveEffect(player, CRIT_DAMAGE_BUFF_ID)
                end
            end
        end
    end
    if IsDebug then
        Warning("[终焉审判外挂] 退窗回收请求完成", "targetUUID", bossId, "keepTeamEffects", keepTeamEffects)
    end
    -- 先结束当前事件回调，下一次更新再请求移除自身。
    self._removePending = true
end

return Script
