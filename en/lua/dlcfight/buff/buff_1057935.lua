--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1057935 : XBuffBase
---@field _dodgeActionId number 最近一次闪避的动作ID，0表示尚未记录
---@field _dodgeActionCastId number 最近一次闪避动作的释放批次，-1表示尚未记录
---@field _dodgeRewarded boolean 本次闪避是否已回能或已关闭奖励资格
local XBuffScript1057935 = XDlcScriptManager.RegBuffScript(1057935, "XBuffScript1057935", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local min = math.min

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ARMOR_BUFF_ID = 105294
local RESTORE_ENERGY_MAGIC_ID = 1057936
local PERFECT_DODGE_TYPE = 1
local SWORD_SHIELD_DODGE_ACTION_ID = 1057005
local AXE_DODGE_ACTION_ID = 1057065
local SWORD_SHIELD_SECOND_DODGE_ACTION_ID = 1057074
local AXE_SECOND_DODGE_ACTION_ID = 1057075

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否恢复脚本控制权
function XBuffScript1057935:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._dodgeActionId = 0
    self._dodgeActionCastId = -1
    self._dodgeRewarded = true
    local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction then
        self:RecordDodgeAction(actionId)
    end
    -- Lua奖励记录不会自动同步；恢复控制权时关闭当前批次，等下一次闪避起手再开放。
    if isGainControl then
        self._dodgeRewarded = true
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param skillActionId number 动作ID
---@param launcherId number 发动者UUID
---@param targetId number 目标UUID
---@param targetSceneObjId number 目标场景物件UUID
---@param isAbort boolean 是否打断
function XBuffScript1057935:OnNpcCastActionAfterEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId == self._uuid then
        self:RecordDodgeAction(skillActionId)
    end
end

-- 仅自身极限闪避成功触发；普通闪避输入和格挡动作均不结算。
---@param sourceUUID number 闪避者UUID
---@param attackerUUID number 攻击者UUID
---@param dodgeType number 闪避窗口类型
---@param missileTemplateId number 子弹配置ID
function XBuffScript1057935:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    if sourceUUID ~= self._uuid or dodgeType ~= PERFECT_DODGE_TYPE or self._dodgeRewarded then
        return
    end

    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or template.Id ~= 1057 or self._proxy:IsNpcDead(self._uuid)
        or not self._proxy:CheckBuffByKind(self._uuid, ARMOR_BUFF_ID) then
        return
    end
    local level = self._proxy:GetBuffLevel()
    if level >= 1 then
        -- 先标记再回能，拦截同批次多子弹、联机重复事件及同步回调重入。
        self._dodgeRewarded = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, RESTORE_ENERGY_MAGIC_ID, min(level, 5), 0, 1)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript1057935:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)
end

---@param actionId number 动作ID
function XBuffScript1057935:RecordDodgeAction(actionId)
    if actionId ~= SWORD_SHIELD_DODGE_ACTION_ID and actionId ~= AXE_DODGE_ACTION_ID
        and actionId ~= SWORD_SHIELD_SECOND_DODGE_ACTION_ID and actionId ~= AXE_SECOND_DODGE_ACTION_ID then
        return
    end
    local castId = self._proxy:GetNpcSkillActionCastId(self._uuid, actionId)
    if castId < 0 or actionId == self._dodgeActionId and castId == self._dodgeActionCastId then
        return
    end
    -- 仅真正的新闪避批次重置资格；动作退出、反击派生及护盾刷新均保留去重记录。
    -- 闪避事件本身不带来源批次，旧请求跨到下一次闪避的情况仍需联机回归。
    self._dodgeActionId = actionId
    self._dodgeActionCastId = castId
    self._dodgeRewarded = false
end

return XBuffScript1057935
