local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript106101715 : XBuffBase
local XBuffScript106101715 = XDlcScriptManager.RegBuffScript(106101715, "XBuffScript106101715", Base)

local EnterExStageKeyframeEvent = "changeToEx"
local EnterNormalStageKeyframeEvent = "changeToNormal"
local ExStageBuff = 105501115
local CoreSkillReadyBuff = 105501104
local ExStageCoreEnergyBuff = 106101818
local MaxTalentLevel = 5

function XBuffScript106101715:Init()
    Base.Init(self)

    -- 重连时已在二阶段只恢复状态，不补发一次性的进入二阶段能量。
    self._isExStage = self:IsExStage()
end

function XBuffScript106101715:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEventByTarget(EWorldEvent.NpcSkillActionKeyframeSendEvent, self._uuid)
end

-- 二阶段切换帧：715持有者每次真正进入二阶段时，按715等级补充对应等级的核心能量。
function XBuffScript106101715:OnNpcSkillActionKeyframeSendEvent(launcher, eventName, skillActionId, keyFrameId, skillId)
    Base.OnNpcSkillActionKeyframeSendEvent(self, launcher, eventName, skillActionId, keyFrameId, skillId)

    if launcher ~= self._uuid then
        return
    end

    if eventName == EnterNormalStageKeyframeEvent then
        self._isExStage = false
        return
    end

    if eventName ~= EnterExStageKeyframeEvent or self._isExStage then
        return
    end

    self._isExStage = true

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, ExStageCoreEnergyBuff, talentLevel)
end

-- 715等级读取：818的等级与715当前等级一致，数值配置负责5/10/15/20/25的属性48增量。
function XBuffScript106101715:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

-- 重连状态识别：二阶段标记或其后继核心就绪标记存在时，仅恢复状态而不补发进场能量。
function XBuffScript106101715:IsExStage()
    local exStacks = self._proxy:GetBuffStacks(self._uuid, ExStageBuff) or 0
    if exStacks > 0 then
        return true
    end

    local coreReadyStacks = self._proxy:GetBuffStacks(self._uuid, CoreSkillReadyBuff) or 0
    return coreReadyStacks > 0
end

return XBuffScript106101715
