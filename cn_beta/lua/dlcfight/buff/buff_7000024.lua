local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7000024: XBuffBase
local XBuffScript7000024 = XDlcScriptManager.RegBuffScript(7000024, "XBuffScript7000024", Base)

function XBuffScript7000024:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self.Stamp1 = self._proxy:GetNpcTime(self._uuid)
    self.Removed = false
end


function XBuffScript7000024:Update(dt)
    Base.Update(self, dt)

    if self.Removed then
        return
    end
    print(self._proxy:GetNpcTime(self._uuid),self.Stamp1)
    if self._proxy:GetNpcTime(self._uuid) - self.Stamp1 >= 2.1 then
        self.Removed = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, 7000014, 2)
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 7000024, 1)
        self._proxy:AddBuff(self._uuid, 7000003) --重置射击持续时间
        return
    end
end

function XBuffScript7000024:Terminate()


    Base.Terminate(self)
end

return XBuffScript7000024