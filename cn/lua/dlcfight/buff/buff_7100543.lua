--v0
-- 词缀UT超杀：指挥官持有本Buff且PT真实生效时，UT三段及收尾期间允许拾取，并按固定间隔反复请求吸附新掉落的能量包。
-- 一套UT仅在第一段7000103成功开始时聚怪一次；中途添加词缀、进入PT或切到第二/第三段不会补发聚怪。
-- 7100643是短时聚怪Buff的同号AddBuff Magic；范围与吸附计时在Ctor，牵引速度、持续时间及强度在D100效果表。
-- 7100615是原UT帧事件管理的禁止拾取Kind；只处理该Kind，不按状态号101移除其他来源的禁止状态。
-- PT中途结束或主词缀卸载时，通过7100644恢复禁止拾取；辅助Buff有自己的动作检查，离开UT后清理，不依赖主词缀继续存在。
-- 吸附复用正式FightRewardAttract接口，每轮间隔大于最大飞行时长；原接口不预留上一批尚未到账的容量，联机到账边界仍需实机核对。
-- 不改UT阶段、扣能、PT倒计时、掉落量及玩家输入；吸包后是否续到下一段仍由指挥官原逻辑判断。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100543 : XBuffBase
local XBuffScript7100543 = XDlcScriptManager.RegBuffScript(7100543, "XBuffScript7100543", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100543:Ctor(proxy)
    self._proxy = proxy
    -- 官方指南禁止文件作用域配置变量；参数与调试开关保存在本Buff实例。
    self._isDebug = XMain.IsDebug
    self.GATHER_MAGIC_ID = 7100643
    self.RESTORE_BLOCK_MAGIC_ID = 7100644
    self.GATHER_RANGE = 10 -- 水平搜敌半径，单位米。
    self.ATTRACT_INTERVAL = 1 -- 重复吸附间隔，单位战斗秒，须大于最大飞行时间。
    self.ATTRACT_MIN_DURATION = 0.15 -- 最近能量包的飞行时间，单位秒。
    self.ATTRACT_MAX_DURATION = 0.6 -- 最远能量包的飞行时间，单位秒。
    self._hasControl = false
    self._isCommander = false
    self._isInUt = false
    self._isRewardEnabled = false
    self._hasOpenedPickup = false
    self._currentActionId = 0
    self._currentCastId = -1
    self._gatherHandledCastId = -1
    self._utSerial = 0
    self._attractCount = 0
    self._nextAttractTime = 0
end

function XBuffScript7100543:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._hasControl = true
    self._isRewardEnabled = false
    -- 接管同一实例时保留本套已经放开拾取的记录及聚怪消费标记，防止PT结束后回到同一动作漏恢复禁止拾取。
    local template = self._proxy:GetNpcTemplate(self._uuid)
    self._isCommander = template ~= nil and (template.BaseNpcId == 7000 or template.Id == 7000
        or template.BaseNpcId == 7101 or template.Id == 7101)
    -- 初始化只登记监听及状态；此时禁止经任何同步调用链施加AddBuff Magic。
    if self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100543] 初始化；角色=%s；实例=%s；指挥官=%s；接管=%s；聚怪Magic=7100643；恢复禁止Magic=7100644；修订=20261202_女指适配", self._uuid, self._buffUUID, self._isCommander, isGainControl))
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
function XBuffScript7100543:OnNpcCastActionAfterEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not self._hasControl or not self._isCommander then
        return
    end
    self:_RefreshState()
    if actionId ~= 7000103 or not self._isInUt or self._currentActionId ~= actionId then
        return
    end
    local castId = self._currentCastId
    if self._gatherHandledCastId == castId then
        return
    end
    -- 先消费本次起手机会，避免同步回调和重复动作事件多次聚怪；未处于PT的起手也不留到后来补发。
    self._gatherHandledCastId = castId
    if self._isRewardEnabled then
        self:_GatherEnemies()
    elseif self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100543] 首段开始但PT未生效，本套不聚怪；角色=%s；动作=%s；动作代次=%s；批次=%s；目标=%s", self._uuid, actionId, castId, self._utSerial, targetId))
    end
end

function XBuffScript7100543:OnNpcExitActionEvent(actionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, actionId, launcherId, targetId, targetSceneObjId, isAbort)
    if launcherId ~= self._uuid or not self._hasControl or not self:_IsUtAction(actionId) then
        return
    end
    -- 段间跳转也会以中断标记退出；下一次Update读取真实当前动作，避免在同步跳段过程中提前结束整套UT。
    if self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100543] 动作退出，等待实际后继动作；角色=%s；动作=%s；目标=%s；中断=%s；批次=%s", self._uuid, actionId, targetId, isAbort, self._utSerial))
    end
end

function XBuffScript7100543:OnPowerTimeStateChanged(playerUUID, prevState, nextState)
    Base.OnPowerTimeStateChanged(self, playerUUID, prevState, nextState)
    if self._hasControl and self._isCommander then
        self:_RefreshState()
    end
end

function XBuffScript7100543:OnPowerTimeCountDownFinish(playerUUID, state)
    Base.OnPowerTimeCountDownFinish(self, playerUUID, state)
    if self._hasControl and self._isCommander then
        self:_RefreshState()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript7100543:Update(dt)
    Base.Update(self, dt)
    if not self._hasControl or not self._isCommander then
        return
    end
    self:_RefreshState()
    if not self._isRewardEnabled then
        return
    end
    local now = self._proxy:GetFightTime()
    if now < self._nextAttractTime then
        return
    end
    self._nextAttractTime = now + self.ATTRACT_INTERVAL
    self._attractCount = self._attractCount + 1
    self._proxy:FightRewardAttract(self._uuid, self.ATTRACT_MIN_DURATION, self.ATTRACT_MAX_DURATION)
end

function XBuffScript7100543:CancelControl()
    self._hasControl = false
    self._isRewardEnabled = false
    if self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100543] 失去控制，停止吸附；角色=%s；动作=%s；批次=%s", self._uuid, self._currentActionId, self._utSerial))
    end
    Base.CancelControl(self)
end

function XBuffScript7100543:Terminate()
    self._hasControl = false
    self._isRewardEnabled = false
    -- 主词缀已卸载也要恢复剩余UT的禁止拾取；辅助Buff负责最终动作退出，不留下永久禁止状态。
    if self._hasOpenedPickup and self._isCommander and self._proxy:GetLocalPlayerNpcId() == self._uuid and self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid) then
        local hasAction, actionId = self._proxy:TryGetCurrentAction(self._uuid)
        if hasAction and self:_IsUtAction(actionId) then
            self:_EnsureRewardBlocked()
        end
    end
    if self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100543] 主Buff结束，停止吸附及监听；角色=%s；动作=%s；批次=%s；吸附轮数=%s", self._uuid, self._currentActionId, self._utSerial, self._attractCount))
    end
    self._proxy:UnregisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:UnregisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:UnregisterEvent(EWorldEvent.PowerTimeStateChanged)
    self._proxy:UnregisterEvent(EWorldEvent.PowerTimeCountDownFinish)
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript7100543:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeStateChanged)
    self._proxy:RegisterEvent(EWorldEvent.PowerTimeCountDownFinish)
end

function XBuffScript7100543:_IsUtAction(actionId)
    return actionId == 7000103 or actionId == 7000104 or actionId == 7000105 or actionId == 7000106
end

function XBuffScript7100543:_EnsureRewardBlocked()
    if not self._proxy:CheckBuffByKind(self._uuid, 7100615) and not self._proxy:CheckBuffByKind(self._uuid, self.RESTORE_BLOCK_MAGIC_ID) then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self.RESTORE_BLOCK_MAGIC_ID, 1)
        if self._isDebug then
            XLog.Debug(string.format("[词缀UT超杀7100543] 恢复UT禁止拾取；角色=%s；动作=%s；辅助Buff=7100644；批次=%s", self._uuid, self._currentActionId, self._utSerial))
        end
    end
end

function XBuffScript7100543:_RefreshState()
    local isValidOwner = self._proxy:GetLocalPlayerNpcId() == self._uuid and self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid)
    if not isValidOwner then
        if self._isRewardEnabled and self._isDebug then
            XLog.Debug(string.format("[词缀UT超杀7100543] 角色死亡、不可用或非当前操控角色，停止吸附；角色=%s；动作=%s；批次=%s", self._uuid, self._currentActionId, self._utSerial))
        end
        self._isRewardEnabled = false
        return
    end
    local actionId = 0
    local castId = -1
    local hasAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
    if hasAction then
        actionId = currentActionId
        castId = self._proxy:GetNpcSkillActionCastId(self._uuid)
    end
    local isInUt = isValidOwner and self:_IsUtAction(actionId)
    if isInUt and (not self._isInUt or actionId == 7000103 and (self._currentActionId ~= actionId or self._currentCastId ~= castId)) then
        self._utSerial = self._utSerial + 1
        self._attractCount = 0
        self._hasOpenedPickup = false
    end
    if self._isDebug and (self._isInUt ~= isInUt or isInUt and self._currentActionId ~= actionId) then
        XLog.Debug(string.format("[词缀UT超杀7100543] UT动作状态变化；角色=%s；原动作=%s；新动作=%s；UT中=%s；批次=%s", self._uuid, self._currentActionId, actionId, isInUt, self._utSerial))
    end
    self._isInUt = isInUt
    self._currentActionId = actionId
    self._currentCastId = castId
    local isRewardEnabled = isInUt and self._proxy:Haru2IsPTActive()
    if isRewardEnabled then
        self._hasOpenedPickup = true
        -- 仅移除UT专用Kind及本功能辅助Kind；其他来源的状态101继续保留。
        if self._proxy:CheckBuffByKind(self._uuid, 7100615) then
            self._proxy:RemoveBuff(self._uuid, 7100615)
        end
        if self._proxy:CheckBuffByKind(self._uuid, self.RESTORE_BLOCK_MAGIC_ID) then
            self._proxy:RemoveBuff(self._uuid, self.RESTORE_BLOCK_MAGIC_ID)
        end
    elseif isInUt and self._hasOpenedPickup then
        self:_EnsureRewardBlocked()
    elseif isValidOwner and self._proxy:CheckBuffByKind(self._uuid, self.RESTORE_BLOCK_MAGIC_ID) then
        self._proxy:RemoveBuff(self._uuid, self.RESTORE_BLOCK_MAGIC_ID)
    end
    if self._isRewardEnabled ~= isRewardEnabled and self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100543] 吸附及拾取资格变化；角色=%s；动作=%s；资格=%s；批次=%s", self._uuid, actionId, isRewardEnabled, self._utSerial))
    end
    self._isRewardEnabled = isRewardEnabled
end

function XBuffScript7100543:_GatherEnemies()
    local ownerCamp = self._proxy:GetNpcCamp(self._uuid)
    -- 该正式接口每次创建当前Npc数组，没有接收复用数组的重载；只在本套首段起手调用一次，不在Update搜敌。
    local npcList = self._proxy:GetNpcList()
    local targetCount = 0
    for index = 1, #npcList do
        local targetId = npcList[index]
        if targetId ~= self._uuid and self._proxy:CheckNpc(targetId) and not self._proxy:IsNpcDead(targetId) and self._proxy:GetNpcCamp(targetId) ~= ownerCamp then
            local kind = self._proxy:GetNpcKind(targetId)
            if (kind == 3 or kind == 4 or kind == 5) and self._proxy:GetNpcDistance(self._uuid, targetId, true) <= self.GATHER_RANGE then
                self._proxy:ApplyMagic(self._uuid, targetId, self.GATHER_MAGIC_ID, 1)
                targetCount = targetCount + 1
                if self._isDebug then
                    XLog.Debug(string.format("[词缀UT超杀7100543] 请求首段聚怪；角色=%s；目标=%s；动作=7000103；动作代次=%s；Magic=7100643；半径米=%s；批次=%s", self._uuid, targetId, self._currentCastId, self.GATHER_RANGE, self._utSerial))
                end
            end
        end
    end
    if targetCount == 0 and self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100543] 首段聚怪无范围内敌人，已消费本次机会；角色=%s；动作=7000103；半径米=%s；批次=%s", self._uuid, self.GATHER_RANGE, self._utSerial))
    end
end

return XBuffScript7100543
