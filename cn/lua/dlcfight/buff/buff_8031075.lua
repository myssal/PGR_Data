--v7
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031075 : XBuffBase
---@field _effectActive boolean
---@field _effectFinished boolean
---@field _orbApplied boolean
---@field _exitPending boolean
---@field _explosionPlayed boolean
local XBuffScript8031075 = XDlcScriptManager.RegBuffScript(8031075, "XBuffScript8031075", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ORB_BUFF_ID = 8031076
local EXPLOSION_BUFF_ID = 8031077
local REMOVE_INVISIBILITY_BUFF_ID = 8031017
local REMOVE_THROW_MARKER_BUFF_ID = 8031078
local CONTROL_BUFF_ID = 8038004
local THROW_RELEASE_ACTION_ID = 8031017
-- 与结束段0.4秒的释放子弹帧一致，不按玩家时间累加，避免时缓造成错位。
local THROW_RELEASE_TIME = 0.4

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031075:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    if self._effectActive or self._effectFinished or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    -- 投技只作用于玩家，非玩家持有者不得额外生成血球或爆炸。
    if not self._proxy:IsPlayerNpc(self._uuid) then
        self._effectActive = false
        self._effectFinished = true
        if IsDebug then
            XLog.Debug("[8031075][v7] 跳过非玩家血球：持有者/Boss", self._uuid, self._casterUUID)
        end
        return
    end

    self._exitPending = false
    self._explosionPlayed = false

    -- 接管已有 Buff 时只继承血球状态，不因重新取得控制权重复添加。
    if isGainControl then
        self._effectActive = self._proxy:CheckBuffByKind(self._uuid, ORB_BUFF_ID)
        self._effectFinished = not self._effectActive
        self._orbApplied = true
        return
    end

    self._effectActive = true
    self._orbApplied = false
    if IsDebug then
        XLog.Debug("[8031075][v7] 血球流程开始：持有者/Boss", self._uuid, self._casterUUID)
    end
end

function XBuffScript8031075:InitEventCallBackRegister()
    -- 此受击事件仅全局派发，回调内按持有者 UUID 过滤。
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
    self._proxy:RegisterEvent(EWorldEvent.NpcExitAction)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID number
---@param targetUUID number
---@param hitType EConfigHitType
function XBuffScript8031075:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)

    if targetUUID == self._uuid and self._effectActive then
        -- 下一次更新统一退出，避免在受击事件派发中移除控制 Buff 的事件监听。
        self._exitPending = true
    end
end

---@param skillActionId number
---@param launcherId number
---@param targetId number
---@param targetSceneObjId number
---@param isAbort boolean
function XBuffScript8031075:OnNpcExitActionEvent(skillActionId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcExitActionEvent(self, skillActionId, launcherId, targetId, targetSceneObjId, isAbort)

    -- 结束段已退出时兜底释放，前两段切换不解除投技控制。
    if self._effectActive and launcherId == self._casterUUID and skillActionId == THROW_RELEASE_ACTION_ID then
        self._exitPending = true
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8031075:Update(dt)
    Base.Update(self, dt)

    if not self._effectActive then
        return
    end

    if self._exitPending then
        self:PlayExitEffect()
        return
    end

    local proxy = self._proxy
    local casterUUID = self._casterUUID
    if casterUUID ~= self._uuid and proxy:CheckNpc(casterUUID) then
        local hasAction, actionId = proxy:TryGetCurrentAction(casterUUID)
        if hasAction and actionId == THROW_RELEASE_ACTION_ID then
            local hasElapsedTime, elapsedTime = proxy:TryGetNpcCurrentActionElapsedTime(casterUUID)
            if hasElapsedTime and elapsedTime >= THROW_RELEASE_TIME then
                if IsDebug then
                    XLog.Debug("[8031075][v7] 结束段释放节点触发血球退出：持有者/Boss/动作时间", self._uuid, casterUUID, elapsedTime)
                end
                self:PlayExitEffect()
                return
            end
        end
    end

    if self._orbApplied or not proxy:CheckNpc(self._uuid) then
        return
    end

    -- Buff 初始化阶段不能施加添加 Buff 的 Magic；添加调用完成后才记录状态。
    self._proxy:ApplyMagic(self._uuid, self._uuid, ORB_BUFF_ID, 1, 0, 0)
    self._orbApplied = true
end

function XBuffScript8031075:Terminate()
    self:PlayExitEffect()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript8031075:PlayExitEffect()
    if not self._effectActive then
        return
    end

    self._exitPending = true
    local proxy = self._proxy
    if proxy:CheckNpc(self._uuid) then
        -- 爆炸只播放一次；后续清理失败时保留退出请求，由下一次更新补清理。
        if not self._explosionPlayed then
            proxy:ApplyMagic(self._uuid, self._uuid, EXPLOSION_BUFF_ID, 1, 0, 0)
            self._explosionPlayed = true
        end
        -- 不依赖内部添加标记，退出时明确清理实际血球、隐身和投技标记。
        proxy:ApplyMagic(self._uuid, self._uuid, REMOVE_INVISIBILITY_BUFF_ID, 1, 0, 0)
        proxy:ApplyMagic(self._uuid, self._uuid, REMOVE_THROW_MARKER_BUFF_ID, 1, 0, 0)
        proxy:RemoveBuff(self._uuid, ORB_BUFF_ID)
        -- 由控制 Buff 的 Terminate 释放原有 UI 和输入计数，不覆盖其他流程的限制。
        proxy:RemoveBuff(self._uuid, CONTROL_BUFF_ID)
    end
    self._effectActive = false
    self._effectFinished = true
    self._orbApplied = false
    self._exitPending = false
    if IsDebug then
        XLog.Debug("[8031075][v7] 血球退出清理完成：持有者/Boss", self._uuid, self._casterUUID)
    end
end

return XBuffScript8031075
