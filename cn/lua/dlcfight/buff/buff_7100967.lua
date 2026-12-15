-- 开场一次补70%PT：关卡编辑器只给怪物添加本Buff。
-- 挂上立即尝试；指挥官不存在或接收标记尚未同步时，每1战斗秒重试。
-- 7100968是指挥官端的一层常驻接收标记，多个怪物不会分别补能。
local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100967 = XDlcScriptManager.RegBuffScript(7100967, "XBuffScript7100967", Base)

function XBuffScript7100967:Ctor(proxy)
    self._proxy = proxy
    self._receiverBuff = 7100968
    self._retryInterval = 1 -- 战斗秒
    self._retryElapsed = 0
    self._hasDelivered = false
    self._lastWaitReason = ""
end

function XBuffScript7100967:LogWait(reason)
    if self._lastWaitReason ~= reason then
        self._lastWaitReason = reason
        XLog.Debug("[开场补PT7100967] 等待原因=" .. reason .. "；怪物=" .. tostring(self._uuid))
    end
end

function XBuffScript7100967:TryDeliver()
    if self._hasDelivered then
        return
    end
    local commanderId = self._proxy:GetLocalPlayerSelfNpcId()
    if not commanderId or commanderId <= 0 or not self._proxy:CheckNpc(commanderId) then
        self:LogWait("指挥官尚未出现")
        return
    end
    if not self._proxy:CheckBuffByKind(commanderId, self._receiverBuff) then
        -- 使用正式AddBuff Magic，由目标控制端执行；不调用废弃的AddBuff接口。
        self._proxy:ApplyMagic(commanderId, commanderId, self._receiverBuff, 1)
    end
    if self._proxy:CheckBuffByKind(commanderId, self._receiverBuff) then
        self._hasDelivered = true
        XLog.Debug("[开场补PT7100967] 接收标记已确认，停止重试；怪物=" .. tostring(self._uuid)
            .. "；指挥官=" .. commanderId .. "；接收Buff=" .. self._receiverBuff)
    else
        self:LogWait("接收标记尚未确认")
    end
end

function XBuffScript7100967:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 重新接管不清除本实例的交付状态。
    XLog.Debug("[开场补PT7100967] 20261210_开场一次补70PT；怪物=" .. tostring(self._uuid)
        .. "；重新接管=" .. tostring(isGainControl))
    self:TryDeliver()
end

function XBuffScript7100967:Update(dt)
    if self._hasDelivered then
        return
    end
    self._retryElapsed = self._retryElapsed + dt
    if self._retryElapsed >= self._retryInterval then
        self._retryElapsed = 0
        self:TryDeliver()
    end
end

function XBuffScript7100967:Terminate()
    self._hasDelivered = true
    Base.Terminate(self)
end

return XBuffScript7100967
