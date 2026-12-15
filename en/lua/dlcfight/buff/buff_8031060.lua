--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031060 : XBuffBase
---@field _triggered boolean
local XBuffScript8031060 = XDlcScriptManager.RegBuffScript(8031060, "XBuffScript8031060", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsClient = XMain.IsClient

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local COUNTER_WINDOW_BUFF_ID = 8031063
local COUNTER_MAGIC_ID = 8031064
local COUNTER_INVINCIBLE_MAGIC_ID = 8031066
local FIRST_GAMEPLAY_KEY = ENpcOperationKey.Attack
local LAST_GAMEPLAY_KEY = ENpcOperationKey.Spear
local FIRST_SWITCH_KEY = ENpcOperationKey.SwitchNpc1
local LAST_SWITCH_KEY = ENpcOperationKey.SwitchNpc6

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031060:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._triggered = false
    if IsClient then
        -- 该事件通过全局通道派发，回调中再核对 Buff 持有者。
        self._proxy:RegisterEvent(EWorldEvent.NpcSkillBeginBefore)
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherNpcUuid number
---@param targetNpcUuid number
---@param skillId number
---@param tags table
function XBuffScript8031060:OnSkillBeginBefore(launcherNpcUuid, targetNpcUuid, skillId, tags)
    Base.OnSkillBeginBefore(self, launcherNpcUuid, targetNpcUuid, skillId, tags)
    if launcherNpcUuid ~= self._uuid then
        return
    end

    -- 原输入系统已经接受本次技能，不能再打断或重复派发这次输入。
    self:TryTriggerCounter(false)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8031060:Update(dt)
    Base.Update(self, dt)
    self:TryTriggerCounter(true)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean
function XBuffScript8031060:HasCounterInput()
    local proxy = self._proxy
    if proxy:HasMoveInput() then
        return true
    end
    for key = FIRST_GAMEPLAY_KEY, LAST_GAMEPLAY_KEY do
        -- 抬起也属于有效输入；只读取输入边沿，不伪造新的按下或重置长按计时。
        if proxy:IsKeyDown(key) or proxy:IsKeyUp(key) then
            return true
        end
    end
    for key = FIRST_SWITCH_KEY, LAST_SWITCH_KEY do
        if proxy:IsKeyDown(key) then
            return true
        end
    end
    return false
end

---@param replayInput boolean
function XBuffScript8031060:TryTriggerCounter(replayInput)
    if self._triggered or not IsClient then
        return
    end

    local npcUUID = self._uuid
    local proxy = self._proxy
    -- 本机输入只能用于当前由本机操控的 Buff 持有者，且必须处于反击窗口。
    if npcUUID ~= proxy:GetLocalPlayerNpcId() or not proxy:CheckBuffByKind(npcUUID, COUNTER_WINDOW_BUFF_ID) then
        return
    end
    if not self:HasCounterInput() then
        return
    end

    -- 8031064 覆盖 8031060；先标记防止重入，再解除缓速，让动作结束与选技读取新状态。
    self._triggered = true
    local releasedSkill = not replayInput
    proxy:ApplyMagic(npcUUID, npcUUID, COUNTER_MAGIC_ID, 1, 0, 0)
    if replayInput then
        proxy:AbortAction(npcUUID, true)
        -- AbortAction 只打断技能；受击必须退出原生状态机，统一清理受击位移、动画与输入限制。
        if proxy:CheckNpcAction(npcUUID, CS.StatusSyncFight.ENpcAction.BeHit) then
            local npc = proxy.Level:GetActor(npcUUID)
            npc.FSMComponent:DoIdle()
        end
        -- 原缓存保存输入类型与时长，弹出时重新检查输出条件；不指定技能，也不模拟按键。
        -- 已消费、过期或当前不能输出的输入由原系统拒绝，不额外补发。
        releasedSkill = proxy:PopInputCache(npcUUID)
    end
    if releasedSkill then
        -- 使用独立短时无敌，只在本次输入成功选技后添加，避免失败输入或清理其他来源的无敌。
        proxy:ApplyMagic(npcUUID, npcUUID, COUNTER_INVINCIBLE_MAGIC_ID, 1, 0, 1)
    end
end

return XBuffScript8031060
