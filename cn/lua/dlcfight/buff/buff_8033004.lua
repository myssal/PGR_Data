--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8033004 : XBuffBase
---@field _dodgePtRecovered boolean 本次闪避是否已消耗回能机会，只有新闪避输入成功输出才重置
local XBuffScript8033004 = XDlcScriptManager.RegBuffScript(8033004, "XBuffScript8033004", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local EXTREME_DODGE_TYPE = 1
local DODGE_OPERATION_KEY = CS.StatusSyncFight.ENpcOperationKey.Dodge
local PT_ENERGY_RECOVER_DIVISOR = 10
local PT_ENERGY_ADD_TYPE = CS.StatusSyncFight.EHaru2PTEnergyModifyType.Add
local PT_PRE_ACTIVATE_STATE = CS.StatusSyncFight.EHaru2PTState.PreActivate

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XBuffScript8033004:Ctor(proxy)
    self._dodgePtRecovered = false
end

---@param isGainControl boolean
---@return nil
function XBuffScript8033004:ScriptInit(isGainControl)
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
function XBuffScript8033004:OnSkillBeginBefore(launcherNpcUuid, targetNpcUuid, skillId, tags)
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
        self._dodgePtRecovered = false
    end
end

---@param sourceUUID number 闪避成功的角色 UUID
---@param attackerUUID number 被闪避的攻击者 UUID
---@param dodgeType number 闪避窗口类型
---@param missileTemplateId number 被闪避的子弹配置 ID
---@return nil
function XBuffScript8033004:OnNpcDodge(sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    Base.OnNpcDodge(self, sourceUUID, attackerUUID, dodgeType, missileTemplateId)
    if sourceUUID ~= self._uuid or dodgeType ~= EXTREME_DODGE_TYPE or self._dodgePtRecovered then
        return
    end

    -- 多颗子弹或同颗子弹重复碰撞只算一次；先占用机会，避免回能通知重入时再次结算。
    self._dodgePtRecovered = true
    self:RecoverPtEnergy()
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param eventArgs table
---@return nil
function XBuffScript8033004:HandleLuaEvent(eventType, eventArgs)
    Base.HandleLuaEvent(self, eventType, eventArgs)
    if eventType ~= EFightLuaEvent.Haru20ParrySuccess or eventArgs.CounterNpcUUID ~= self._uuid then
        return
    end

    -- 只接收怪物基类去重后的确认成功通知，不重复监听本端/同步弹刀回调。
    self:RecoverPtEnergy()
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript8033004:RecoverPtEnergy()
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc.IsLocalControl then
        return
    end

    local controller = npc.OriginController or npc.Controller
    local player = controller and controller.Player
    local powerTime = player and player.PowerTimeComponent
    if not powerTime then
        XLog.Error("[Buff8033004] 持有者所属玩家缺少 PT 组件；NpcUUID=" .. self._uuid)
        return
    end
    -- 沿用 PT 回能 Magic 的限制：系统关闭、PT进行中及指挥官预启动阶段不回能。
    if not powerTime.IsSystemEnabled or powerTime:IsPtActive() or powerTime.IsCommander and powerTime.CurrentState == PT_PRE_ACTIVATE_STATE then
        return
    end

    -- Buff 代理的 PT 查询会退到当前玩家，故直接读取持有者所属小队组件，避免联机回错队伍。
    local recoverEnergy = powerTime:GetPTMaxEnergy() // PT_ENERGY_RECOVER_DIVISOR
    if recoverEnergy > 0 then
        -- 统一入口负责上限裁剪、UI通知及满能量状态切换；不缓存组件引用。
        powerTime:ModifyPtEnergy(recoverEnergy, PT_ENERGY_ADD_TYPE)
    end
end

return XBuffScript8033004
