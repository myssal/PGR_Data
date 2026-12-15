--v3
-- @resource-collect magic 7100510 *
-- @resource-collect magic 7100511 2
-- @resource-collect magic 7100511 3
-- @resource-collect reviewed 10af58a879ddd97224cafbc7fd891026b3fa73f338916182ed11dc531bbd7a4b
-- 本人红球直接击杀或由红球引出斩杀时回能。破韧只记录目标，本人造成实际死亡后才发放。
-- 一级固定施加7100510，按效果表回复10点红球能量。二、三级仍按下方权重选效果，数值从表读取。

--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100509 : XBuffBase
---@field _groundRedDamageMagics table<number, boolean> 地面红球伤害编号
---@field _directRedDeathMagics table<number, boolean> 空中红球直接击杀及专用红球斩杀编号
---@field _nativeFlashDeathMagicId number 原生一闪处决伤害编号
---@field _throwDeathMagicId number 空中红球和压制投技共用的处决伤害编号
---@field _airRedExecutionActionId number 空中红球投技动作编号
---@field _primaryEnergyMagicId number 一级固定回能效果及高等级首选效果编号
---@field _secondaryEnergyMagicId number 高等级另一回能效果编号
---@field _primaryEnergyWeight number 高等级首选效果抽取权重
---@field _secondaryEnergyWeight number 高等级另一效果抽取权重
---@field _redEnergyAttrib number 红球能量属性编号
---@field _isDebug boolean 项目调试开关
---@field _redFlashTargets table<number, boolean> 本人地面红球在当前破韧周期命中的目标
---@field _airExecutionTargets table<number, boolean> 本人空中红球投技处决伤害的目标
---@field _rewardedTargets table<number, boolean> 当前生命已结算的目标
local XBuffScript7100509 = XDlcScriptManager.RegBuffScript(7100509, "XBuffScript7100509", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100509:Ctor()
    self._groundRedDamageMagics = { [7100107] = true, [7100108] = true, [7100109] = true }
    self._directRedDeathMagics = { [7100112] = true, [7100116] = true, [7100117] = true, [7100118] = true }
    self._nativeFlashDeathMagicId = 7100114
    self._throwDeathMagicId = 7100115
    self._airRedExecutionActionId = 7000084
    self._primaryEnergyMagicId = 7100510
    self._secondaryEnergyMagicId = 7100511
    -- 可调参数：二、三级两个效果的相对权重，使用非负整数。一级固定选7100510。
    self._primaryEnergyWeight = 50
    self._secondaryEnergyWeight = 50
    self._redEnergyAttrib = 49
    self._isDebug = XMain.IsDebug
    self._redFlashTargets = {}
    self._airExecutionTargets = {}
    self._rewardedTargets = {}
end

function XBuffScript7100509:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
    self._proxy:RegisterEvent(EWorldEvent.NpcRevive)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherId number 伤害来源实体编号
---@param targetId number 伤害目标实体编号
---@param magicId number 伤害效果编号
---@param kind number 伤害类型
---@param physicalDamage number 物理伤害
---@param elementDamage number 元素伤害
---@param elementType number 元素类型
---@param realDamage number 实际伤害
---@param isCritical boolean 是否暴击
---@param skillActionId number 伤害来源动作编号
---@param magicTags userdata 伤害效果标签列表
---@param customValue number 伤害自定义值
---@param partId number 命中部位编号
function XBuffScript7100509:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if magicId == self._throwDeathMagicId then
        -- 压制斩也使用7100115，凭伤害事件携带的动作区分。后来的同编号伤害会更新本次归属。
        if launcherId == self._uuid and skillActionId == self._airRedExecutionActionId then
            self._airExecutionTargets[targetId] = true
        else
            self._airExecutionTargets[targetId] = nil
        end
    elseif launcherId == self._uuid and self._groundRedDamageMagics[magicId] and self._proxy:GetNpcInBrokenState(targetId) then
        -- 地面红球命中已经破韧的目标，角色也会给该目标开放原生一闪。
        self._redFlashTargets[targetId] = true
    end
end

---@param launcherUUID number 破韧伤害来源实体编号
---@param targetUUID number 进入破韧的目标实体编号
---@param magicId number 破韧伤害效果编号
function XBuffScript7100509:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    Base.OnNpcBrokenAfter(self, launcherUUID, targetUUID, magicId)
    if launcherUUID == self._uuid and self._groundRedDamageMagics[magicId] and not self._rewardedTargets[targetUUID] then
        self._redFlashTargets[targetUUID] = true
    end
end

---@param targetUUID number 恢复弱点的目标实体编号
function XBuffScript7100509:OnNpcRecoverBrokenAfter(targetUUID)
    Base.OnNpcRecoverBrokenAfter(self, targetUUID)
    self._redFlashTargets[targetUUID] = nil
end

---@param npcUUID number 死亡实体编号
---@param npcPlaceId number 单位摆放编号
---@param npcKind number 单位类型
---@param isPlayer boolean 是否为玩家
---@param killerUUID number 击杀者实体编号
---@param magicId number 造成死亡的效果编号
---@param deathType number 死亡类型
---@param deathId number 死亡行为编号
---@param reviveType number 复活类型
---@param reviveId number 复活行为编号
function XBuffScript7100509:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID, magicId, deathType, deathId, reviveType, reviveId)

    local redFlash = self._redFlashTargets[npcUUID]
    local airExecution = self._airExecutionTargets[npcUUID]
    self._redFlashTargets[npcUUID] = nil
    self._airExecutionTargets[npcUUID] = nil
    if killerUUID ~= self._uuid or npcUUID == self._uuid or self._rewardedTargets[npcUUID] then
        return
    end

    if self._groundRedDamageMagics[magicId] or self._directRedDeathMagics[magicId] then
        self:GrantEnergy(npcUUID, magicId, "红球击杀或专用斩杀")
    elseif magicId == self._nativeFlashDeathMagicId and redFlash then
        self:GrantEnergy(npcUUID, magicId, "地面红球引出的原生一闪")
    elseif magicId == self._throwDeathMagicId and airExecution then
        self:GrantEnergy(npcUUID, magicId, "空中红球投技斩杀")
    end
end

---@param npcUUID number 复活实体编号
---@param npcPlaceId number 单位摆放编号
---@param npcKind number 单位类型
---@param isPlayer boolean 是否为玩家
function XBuffScript7100509:OnNpcReviveEvent(npcUUID, npcPlaceId, npcKind, isPlayer)
    Base.OnNpcReviveEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer)
    self._redFlashTargets[npcUUID] = nil
    self._airExecutionTargets[npcUUID] = nil
    self._rewardedTargets[npcUUID] = nil
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript7100509:CancelControl()
    Base.CancelControl(self)
    -- 失去控制后代理会撤销事件监听，恢复前可能错过破韧恢复和复活。
    for targetId in pairs(self._redFlashTargets) do
        self._redFlashTargets[targetId] = nil
    end
    for targetId in pairs(self._airExecutionTargets) do
        self._airExecutionTargets[targetId] = nil
    end
    for targetId in pairs(self._rewardedTargets) do
        self._rewardedTargets[targetId] = nil
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param targetUUID number 死亡目标实体编号
---@param deathMagicId number 造成死亡的效果编号
---@param source string 经校验的红球来源
function XBuffScript7100509:GrantEnergy(targetUUID, deathMagicId, source)
    local proxy = self._proxy
    local ownerUUID = self._uuid
    local level = proxy:GetBuffLevel()
    if level < 1 or level > 3 then
        XLog.Error("[7100509 红球回能] 等级超出范围，角色=", ownerUUID, "，目标=", targetUUID, "，等级=", level)
        return
    end

    local energyMagicId = self._primaryEnergyMagicId
    if level > 1 then
        local primaryWeight = math.max(0, self._primaryEnergyWeight)
        local totalWeight = primaryWeight + math.max(0, self._secondaryEnergyWeight)
        if totalWeight == 0 then
            return
        end
        if proxy:Random(1, totalWeight) > primaryWeight then
            energyMagicId = self._secondaryEnergyMagicId
        end
    end

    -- 先占用本次死亡的奖励资格，再施加瞬时效果，避免同步事件重入重复回能。
    self._rewardedTargets[targetUUID] = true
    local beforeEnergy = 0
    local isDebug = self._isDebug
    local redEnergyAttrib = self._redEnergyAttrib
    if isDebug then
        beforeEnergy = proxy:GetNpcAttribValue(ownerUUID, redEnergyAttrib)
    end
    proxy:ApplyMagic(ownerUUID, ownerUUID, energyMagicId, level)
    if isDebug then
        local afterEnergy = proxy:GetNpcAttribValue(ownerUUID, redEnergyAttrib)
        XLog.Debug("[7100509 红球回能 v1] 角色=", ownerUUID, "，目标=", targetUUID, "，死亡效果=", deathMagicId, "，来源=", source,
            "，等级=", level, "，回能效果=", energyMagicId, "，红球能量=", beforeEnergy, "→", afterEnergy)
    end
end

return XBuffScript7100509
