-- 开场一次补70%PT：只能作为7100967投递给指挥官的接收标记。
-- 配置为无限持续、最多1层、不区分施法者、不刷新、死亡不立即移除。
-- 7100969是ModifyPtEnergy Magic：7000|0|1，增加PT上限的70%。
-- 补能在指挥官控制端执行；确认实际能量后停止，本场保留标记防重复。
local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100968 = XDlcScriptManager.RegBuffScript(7100968, "XBuffScript7100968", Base)

function XBuffScript7100968:Ctor(proxy)
    self._proxy = proxy
    self._energyMagic = 7100969
    self._ptDisabledBuff = 7000207 -- 指挥官未解锁PT时的原生标记
    self._retryInterval = 1 -- 战斗秒
    self._retryElapsed = 0
    self._hasGranted = false
    self._isApplying = false
    self._lastWaitReason = ""
end

function XBuffScript7100968:LogWait(reason)
    if self._lastWaitReason ~= reason then
        self._lastWaitReason = reason
        XLog.Debug("[开场补PT7100968] 等待原因=" .. reason .. "；指挥官=" .. tostring(self._uuid))
    end
end

function XBuffScript7100968:TryGrant()
    if self._hasGranted or self._isApplying then
        return
    end
    if not self._uuid or self._uuid <= 0 or not self._proxy:CheckNpc(self._uuid) then
        self:LogWait("指挥官尚未就绪")
        return
    end
    if self._proxy:CheckBuffByKind(self._uuid, self._ptDisabledBuff) then
        self:LogWait("PT尚未解锁")
        return
    end
    if self._proxy:Haru2IsPTActive() or self._proxy:Haru2GetPTState() == EHaru2PTState.PreActivate then
        self:LogWait("PT正在生效或预激活")
        return
    end
    local maxEnergy = self._proxy:Haru2GetPTMaxEnergy()
    if maxEnergy <= 0 then
        self:LogWait("PT能量上限尚未就绪")
        return
    end
    local beforeEnergy = self._proxy:Haru2GetPTEnergy()
    local expectedEnergy = math.min(maxEnergy, beforeEnergy + math.floor(maxEnergy * 7000 / 10000))
    self._isApplying = true -- 防止同步回调重入，不把请求本身当作成功。
    if beforeEnergy < maxEnergy then
        self._proxy:ApplyMagic(self._uuid, self._uuid, self._energyMagic, 1)
    end
    local afterEnergy = self._proxy:Haru2GetPTEnergy()
    self._isApplying = false
    if afterEnergy == expectedEnergy then
        self._hasGranted = true
        XLog.Debug("[开场补PT7100968] 一次补能完成，保留标记并停止重试；指挥官=" .. self._uuid
            .. "；Magic=" .. self._energyMagic .. "；补前=" .. beforeEnergy .. "；补后=" .. afterEnergy
            .. "；上限=" .. maxEnergy)
    else
        self:LogWait("补能未生效，保留机会")
    end
end

function XBuffScript7100968:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 重新接管不重置_hasGranted，重复挂Buff由目标端层数限制拒绝。
    XLog.Debug("[开场补PT7100968] 20261210_开场一次补70PT；指挥官=" .. tostring(self._uuid)
        .. "；重新接管=" .. tostring(isGainControl))
    self:TryGrant()
end

function XBuffScript7100968:Update(dt)
    if self._hasGranted then
        return
    end
    self._retryElapsed = self._retryElapsed + dt
    if self._retryElapsed >= self._retryInterval then
        self._retryElapsed = 0
        self:TryGrant()
    end
end

function XBuffScript7100968:Terminate()
    self._hasGranted = true
    Base.Terminate(self)
end

return XBuffScript7100968
