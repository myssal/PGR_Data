--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033008 : XBuffBase
---@field _dodgeUtRecovered boolean 本次闪避是否已消耗回能机会，只有新闪避输入成功输出才重置
local XBuffScript8033008 = XDlcScriptManager.RegBuffScript(8033008, "XBuffScript8033008", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local EXTREME_DODGE_TYPE = 1
local DODGE_OPERATION_KEY = CS.StatusSyncFight.ENpcOperationKey.Dodge
local UT_ENERGY_RECOVER_DIVISOR = 10
local UT_ENERGY_ATTRIB = CS.StatusSyncFight.ENpcAttrib.CustomEnergyGroup1

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XBuffScript8033008:Ctor(proxy)
    self._dodgeUtRecovered = false
end

---@param isGainControl boolean
---@return nil
function XBuffScript8033008:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if not self._proxy:IsPlayerNpc(self._uuid) then
        return
    end

    -- NpcDodge 只走全局频道，回调中按持有者 UUID 筛选。
    self._proxy:RegisterEvent(EWorldEvent.NpcDodge)
    self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
    self:RegisterLuaEvent(EFightLuaEvent.Haru20ParrySuccess)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherNpcUuid number 技能释放者 UUID
---@param targetNpcUuid number 技能启动前的目标 UUID
---@param skillId number 正在启动的 Skill 配置 ID
---@param tags table 技能标签，沿用基类的 C# List 契约
---@return nil
function XBuffScript8033008:OnSkillBeginBefore(launcherNpcUuid, targetNpcUuid, skillId, tags)
    Base.OnSkillBeginBefore(self, launcherNpcUuid, targetNpcUuid, skillId, tags)
    if launcherNpcUuid ~= self._uuid then
        return
    end

    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc.IsLocalControl then
        return
    end
    local found, skill = npc.SkillComponentNew:TryGetSkill(skillId)
    if found and skill.CastOperationKey == DODGE_OPERATION_KEY then
        -- Skill.Exec 已记录实际消耗的输入键；按下但未成功输出不重置，精闪/长闪的脚本续段也不重置。
        self._dodgeUtRecovered = false
    end
end

---@param sourceUUID number 闪避成功的角色 UUID
---@param attackerUUID number 被闪避的攻击者 UUID
---@param dodgeType number 闪避窗口类型
---@param missileTemplateId number 被闪避的子弹配置 ID
---@return nil
function XBuffScript8033008:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    if sourceUUID ~= self._uuid or dodgeType ~= EXTREME_DODGE_TYPE or self._dodgeUtRecovered then
        return
    end

    -- 多颗子弹或同颗子弹重复碰撞只算一次；先占用机会，避免回能通知重入时再次结算。
    self._dodgeUtRecovered = true
    self:RecoverUtEnergy()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param eventArgs table
---@return nil
function XBuffScript8033008:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
    if eventType ~= EFightLuaEvent.Haru20ParrySuccess or eventArgs.CounterNpcUUID ~= self._uuid then
        return
    end

    -- 只接收怪物基类去重后的确认成功通知，不重复监听本端/同步弹刀回调。
    self:RecoverUtEnergy()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript8033008:RecoverUtEnergy()
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc.IsLocalControl then
        return
    end

    -- 指挥官 UT 使用自定义能量组1（属性48），恢复持有者自身资源，不修改小队 PT。
    local maxEnergy = self._proxy:GetNpcAttribMaxValue(self._uuid, UT_ENERGY_ATTRIB)
    local recoverEnergy = maxEnergy // UT_ENERGY_RECOVER_DIVISOR
    if recoverEnergy > 0 then
        -- ChangeAttribValue 的百分比按当前值计算，所以传固定的上限10%及百分比0；原生入口负责裁剪、同步和能量通知。
        self._proxy:ChangeAttribValue(self._uuid, UT_ENERGY_ATTRIB, recoverEnergy, 0)
    end
end

return XBuffScript8033008
