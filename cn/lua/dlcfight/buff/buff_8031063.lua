--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031063 : XBuffBase
---@field _removeForDeath boolean 已倒地或等待复活，禁止继续处理本次反击窗口
---@field _slowEndRequested boolean 已收到合击解除时缓通知，禁止继续输入或恢复减速
---@field _acceptedSkillPending boolean 原输入系统已接受技能，等待正常更新切换时缓
---@field _replayPending boolean 已收到按下输入，等待原缓存成功输出
---@field _retryUntil number 缓存重试截止战斗时间，不延长原输入记录的生命
---@field _replaying boolean 正在主动弹出缓存，防止技能事件重复完成同一次反击
---@field _lastInputFrame number 最近已处理的 Unity 输入帧，避免同帧重复打断
---@field _movementReleased boolean 本窗口是否已处理移动解速
local XBuffScript8031063 = XDlcScriptManager.RegBuffScript(8031063, "XBuffScript8031063", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient
local IsDebug = XMain.IsDebug
local Time = CS.UnityEngine.Time
local BeHit = CS.StatusSyncFight.ENpcAction.BeHit
local Debug = XLog.Debug
local NpcGoingDie = EWorldEvent.NpcGoingDie
local NpcWaitRevive = EWorldEvent.NpcWaitRevive
local NpcDie = EWorldEvent.NpcDie

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local WINDOW_BUFF_KIND = 8031063
local SLOW_BUFF_KIND = 8031060
local COUNTER_BUFF_KIND = 8031064
local COUNTER_MAGIC_ID = 8031064
local SLOW_END_BUFF_ID = 8031062
local SLOW_END_CASTER_NPC_ID = 8036
local COUNTER_INVINCIBLE_MAGIC_ID = 8031066
local INPUT_RETRY_TIME = 0.15
local FIRST_GAMEPLAY_KEY = ENpcOperationKey.Attack
local LAST_GAMEPLAY_KEY = ENpcOperationKey.Spear
local FIRST_SWITCH_KEY = ENpcOperationKey.SwitchNpc1
local LAST_SWITCH_KEY = ENpcOperationKey.SwitchNpc6

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031063:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._removeForDeath = self._removeForDeath == true or self._proxy:IsNpcDead(self._uuid)
    self._slowEndRequested = self._slowEndRequested == true
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(NpcGoingDie)
    self._proxy:RegisterEvent(NpcWaitRevive)
    self._proxy:RegisterEvent(NpcDie)
    self._acceptedSkillPending = false
    self._replayPending = false
    self._retryUntil = 0
    self._replaying = false
    self._lastInputFrame = -1
    self._movementReleased = false
    if IsClient then
        self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherNpcUuid number
---@param targetNpcUuid number
---@param skillId number
---@param tags table
function XBuffScript8031063:OnSkillBeginBefore(launcherNpcUuid, targetNpcUuid, skillId, tags)
    Base.OnSkillBeginBefore(self, launcherNpcUuid, targetNpcUuid, skillId, tags)
    if not IsClient or self._removeForDeath or self._slowEndRequested or launcherNpcUuid ~= self._uuid or self._replaying then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if npcUUID ~= proxy:GetLocalPlayerNpcId()
        or not proxy:CheckBuffByKind(npcUUID, SLOW_BUFF_KIND) and not proxy:CheckBuffByKind(npcUUID, COUNTER_BUFF_KIND) then
        return
    end
    local pressed, released = self:ReadCounterInput()
    if not pressed and not released and not self._replayPending then
        return
    end
    -- 事件派发中只记账，不移除时缓 Buff；主动回放的成功由调用处统一处理。
    self._lastInputFrame = Time.frameCount
    self._acceptedSkillPending = true
    self._replayPending = false
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8031063:Update(dt)
    Base.Update(self, dt)
    local proxy = self._proxy
    local npcUUID = self._uuid
    if self._slowEndRequested then
        self._acceptedSkillPending = false
        self._replayPending = false
        proxy:RemoveBuff(npcUUID, WINDOW_BUFF_KIND)
        return
    end
    if self._removeForDeath or proxy:IsNpcDead(npcUUID) then
        self._removeForDeath = true
        self._acceptedSkillPending = false
        self._replayPending = false
        proxy:RemoveBuff(npcUUID, WINDOW_BUFF_KIND)
        return
    end
    if not IsClient then
        return
    end
    if npcUUID ~= proxy:GetLocalPlayerNpcId() then
        self._acceptedSkillPending = false
        self._replayPending = false
        return
    end
    if not proxy:CheckBuffByKind(npcUUID, SLOW_BUFF_KIND) and not proxy:CheckBuffByKind(npcUUID, COUNTER_BUFF_KIND) then
        self._acceptedSkillPending = false
        self._replayPending = false
        return
    end
    if self._acceptedSkillPending then
        self._acceptedSkillPending = false
        self._replayPending = false
        self:CompleteCounter()
    end

    local inputFrame = Time.frameCount
    local pressed, released = self:ReadCounterInput()
    local newInput = inputFrame ~= self._lastInputFrame and (pressed or released)
    if newInput then
        self._lastInputFrame = inputFrame
        if pressed then
            -- 按下输入先解除动作阻塞；失败不销毁窗口，也不标记本次反击完成。
            if not proxy:CheckBuffByKind(npcUUID, COUNTER_BUFF_KIND) then
                proxy:ApplyMagic(npcUUID, npcUUID, COUNTER_MAGIC_ID, 1, 0, 1)
            end
            self:CancelCurrentAction()
            -- 原生动作退出也可能已弹出缓存；不能再回放或重试已经成功的输入。
            if self._acceptedSkillPending then
                self._acceptedSkillPending = false
                self._replayPending = false
                self:CompleteCounter()
                return
            end
            self._replayPending = true
            self._retryUntil = proxy:GetFightTime() + INPUT_RETRY_TIME
        else
            -- 抬键仍可使用原缓存选技，但不强制取消刚由按下输入释放的普攻。
            self:TryReplayInput()
            return
        end
    end

    if self._replayPending then
        if proxy:GetFightTime() > self._retryUntil then
            self._replayPending = false
            if IsDebug then
                Debug("[Buff8031063] 原缓存未成功输出，窗口继续接受后续输入。玩家：", npcUUID)
            end
            return
        end
        if proxy:CheckNpcAction(npcUUID, BeHit) then
            self:CancelCurrentAction()
        end
        if self._acceptedSkillPending then
            self._acceptedSkillPending = false
            self._replayPending = false
            self:CompleteCounter()
            return
        end
        self:TryReplayInput()
        return
    end

    -- 移动仅解除本窗口的缓速，不弹出技能缓存，也不消耗后续普攻的取消资格。
    if not self._movementReleased and proxy:HasMoveInput() and proxy:CheckBuffByKind(npcUUID, SLOW_BUFF_KIND) then
        self._movementReleased = true
        proxy:ApplyMagic(npcUUID, npcUUID, COUNTER_MAGIC_ID, 1, 0, 1)
        self:CancelCurrentAction()
    end
end

---@param eventType number
---@param eventArgs table
---@return nil
function XBuffScript8031063:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.NpcAddBuff and eventArgs.BuffTableId == SLOW_END_BUFF_ID then
        local casterTemplate = self._proxy:GetNpcTemplate(eventArgs.CasterUUID)
        if casterTemplate and casterTemplate.Id == SLOW_END_CASTER_NPC_ID then
            -- 8036007给范围内的玩家施加减速，结束帧事件却只作用于技能目标；所有持有者都监听这次结束通知。
            -- 这里只锁存，下一次正常Update再移除自身，避免事件派发中销毁正在读取的时缓脚本。
            self._slowEndRequested = true
        end
    end
    if (eventType == NpcGoingDie or eventType == NpcWaitRevive or eventType == NpcDie) and eventArgs.NpcId == self._uuid then
        -- 倒地事件早于死亡状态切换，先锁存，避免结束回调在复活后恢复时缓。
        self._removeForDeath = true
        self._acceptedSkillPending = false
        self._replayPending = false
        -- 框架会在本 Buff 的事件占用结束后执行移除，不在此处清理其他 Buff。
        self._proxy:RemoveBuff(self._uuid, WINDOW_BUFF_KIND)
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean pressed
---@return boolean released
function XBuffScript8031063:ReadCounterInput()
    local proxy = self._proxy
    local released = false
    for key = FIRST_GAMEPLAY_KEY, LAST_GAMEPLAY_KEY do
        if proxy:IsKeyDown(key) then
            return true, false
        end
        if proxy:IsKeyUp(key) then
            released = true
        end
    end
    for key = FIRST_SWITCH_KEY, LAST_SWITCH_KEY do
        if proxy:IsKeyDown(key) then
            return true, false
        end
    end
    return false, released
end

---@return nil
function XBuffScript8031063:CancelCurrentAction()
    local proxy = self._proxy
    local npcUUID = self._uuid
    proxy:AbortAction(npcUUID, true)
    if proxy:CheckNpcAction(npcUUID, BeHit) then
        -- 使用原生受击退出清理，不伪造输入或强制指定普攻技能。
        local npc = proxy.Level:GetActor(npcUUID)
        npc.FSMComponent:DoIdle()
    end
end

---@return boolean
function XBuffScript8031063:TryReplayInput()
    self._replaying = true
    local succeeded = self._proxy:PopInputCache(self._uuid)
    self._replaying = false
    if succeeded then
        self._replayPending = false
        self:CompleteCounter()
    end
    return succeeded
end

---@return nil
function XBuffScript8031063:CompleteCounter()
    local proxy = self._proxy
    local npcUUID = self._uuid
    -- 选技可能切换本端角色，不能再给已经切出的角色处理反击起手。
    if self._removeForDeath or self._slowEndRequested or npcUUID ~= proxy:GetLocalPlayerNpcId() or proxy:IsNpcDead(npcUUID) then
        return
    end
    self._movementReleased = true
    proxy:ApplyMagic(npcUUID, npcUUID, COUNTER_MAGIC_ID, 1, 0, 1)
    proxy:ApplyMagic(npcUUID, npcUUID, COUNTER_INVINCIBLE_MAGIC_ID, 1, 0, 1)
    if IsDebug then
        Debug("[Buff8031063] 输入成功输出，已启用反击解速及起手保护。玩家：", npcUUID)
    end
end

return XBuffScript8031063
