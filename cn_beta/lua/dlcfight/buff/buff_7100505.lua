-- 【三级可调参数】单位为秒；一、二级15秒，三级999秒为夸张验收值，验收后须重新定值。
-- 目标仍沿用旧参考10511108，尚未确认是指挥官正式连段状态；本轮不擅自换ID。
-- 当前7.0运行表BuffA009中该参考状态基础时长为1.5秒，不固定假设基础是2秒。
local RED_BALL_CHAIN_STATE_BUFF_ID = 10511108
local EXTRA_DURATION_BY_LEVEL = { [1] = 15, [2] = 15, [3] = 999 }
local MAX_BUFF_LEVEL = 3
-- 每个状态实例只加一次；控制权接管不重复加时。等级变化作用于之后新建的状态。
-- 原生按模板改时会同时修改所有同号实例，因此目标状态应保持单实例；叠加时拒绝以免重复。
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7100505 : XBuffBase
local XBuffScript7100505 = XDlcScriptManager.RegBuffScript(7100505, "XBuffScript7100505", Base)

function XBuffScript7100505:Ctor()
    self._redBallChainStateBuffId = RED_BALL_CHAIN_STATE_BUFF_ID
end

function XBuffScript7100505:LogWait(reason)
    if self._waitReason == reason then return end
    self._waitReason = reason
    if reason then
        XLog.Warning("7100505：角色=" .. tostring(self._uuid) .. "，目标状态Buff="
            .. tostring(self._redBallChainStateBuffId) .. "，跳过加时，原因=" .. reason)
    end
end

function XBuffScript7100505:GetChainState()
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc or not npc.BuffComponent then return end
    local buffs = npc.BuffComponent:GetBuffTable():Copy()
    local state
    for index = 0, buffs.Count - 1 do
        local buff = buffs[index]
        if buff and buff.Template and buff.Template.Id == self._redBallChainStateBuffId and not buff.IsEnd then
            if state then self:LogWait("目标状态存在多个实例，按模板加时无法单独去重"); return end
            state = buff
        end
    end
    return state
end

function XBuffScript7100505:ExtendChainStateDuration()
    if self._terminated or self._extending or self._redBallChainStateBuffId <= 0 then return end
    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level ~= math.floor(level) or level < 1 or level > MAX_BUFF_LEVEL then
        self:LogWait("主Buff等级不是1至3的整数，实际=" .. tostring(level)); return
    end
    local seconds = EXTRA_DURATION_BY_LEVEL[level]
    if type(seconds) ~= "number" or seconds ~= seconds or seconds == math.huge or seconds <= 0 then
        self:LogWait("该等级延长秒数未配置或不是有效正数，等级=" .. level); return
    end
    local state = self:GetChainState()
    if not state or state.Id == self._extendedStateId or not state.IsAlive or state.Duration < 0 then return end
    -- 原生Value模式直接在当前总时长上累加；BornTime只在万分比模式中参与计算。
    self._extending = true
    local ok, reason = pcall(function()
        self._proxy:ChangeBuffTimeByTemplateId(
            self._redBallChainStateBuffId,
            seconds,
            EBuffModifyType.Value,
            EBuffValueRefType.BornTime
        )
    end)
    self._extending = false
    if not ok then self:LogWait("原生加时接口失败，状态实例=" .. state.Id .. "，原因=" .. tostring(reason)); return end
    self._extendedStateId = state.Id
    self:LogWait(nil)
    XLog.Warning("7100505：角色=" .. tostring(self._uuid) .. "，主Buff等级=" .. level
        .. "，连段状态Buff=" .. self._redBallChainStateBuffId .. "，状态实例=" .. state.Id
        .. "，本次延长=" .. seconds .. "秒；最终时长受状态表最大持续时间限制")
end

function XBuffScript7100505:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._terminated = false
    if isGainControl then
        -- 时长由原生Buff同步，接管时保留已有状态的去重记录，不再叠加。
        local state = self:GetChainState()
        if state then self._extendedStateId = state.Id end
    else
        self:ExtendChainStateDuration()
    end
end

function XBuffScript7100505:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 覆盖效果 Buff 生效后才产生的红球连段状态。
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

function XBuffScript7100505:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)

    if npcUUID ~= self._uuid or buffId ~= self._redBallChainStateBuffId then
        return
    end

    self:ExtendChainStateDuration()
end

function XBuffScript7100505:Terminate()
    self._terminated = true
    self._proxy:UnregisterEvent(EWorldEvent.NpcAddBuff)
    Base.Terminate(self)
end

return XBuffScript7100505
