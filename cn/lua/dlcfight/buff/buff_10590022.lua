local Base = require("Buff/BuffBase/XBuffBase")
local Buff = XDlcScriptManager.RegBuffScript(10590022, "XBuffScript10590022", Base)
local WindowExtensions = { [0] = 0, 1, 2, 4, 6, 8 }

function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._extension = self._extension or 0
    self._needsSync = true
end

function Buff:GetWindowExtension()
    local exists, level = self._proxy:TryQueryBuffLevel(self._casterUUID, 10599912)
    level = exists and math.max(0, math.min(5, math.floor(level or 0))) or 0
    return WindowExtensions[level]
end

function Buff:SyncWindow()
    local npc = self._proxy.Level:GetActor(self._uuid)
    if not npc then return false end
    local found, host = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found then return false end
    local extension = self:GetWindowExtension()
    local duration = host.Template.Duration + extension
    -- 时间接口实际是增减：只补目标与当前时长的差量，不重置ElapsedTime。
    local delta = duration - host.Duration
    if math.abs(delta) > 0.00001 then
        self._proxy:ChangeBuffTimeByTemplateId(10590022, delta,
            EBuffModifyType.Value, EBuffValueRefType.BornTime)
    end
    self._extension = extension
    self._proxy:StartButtonCountDown(self._uuid, ENpcOperationKey.Ball2,
        math.max(0, duration - 0.05 - host.ElapsedTime))
    return true
end

function Buff:Update(dt)
    Base.Update(self, dt)
    local extension = self:GetWindowExtension()
    if self._needsSync or extension ~= self._extension then
        self._needsSync = not self:SyncWindow()
    end
end

return Buff