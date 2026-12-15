local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript7000025: XBuffBase
local XBuffScript7000025 = XDlcScriptManager.RegBuffScript(7000025, "XBuffScript7000025", Base)
local IndexBulletType = {
    0, --默认
    36000100, --Ω强化
    36000101, --信标强化
    36000102, --Ω强化冲击
    36000103, --信标强化冲击
}

function XBuffScript7000025:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self.Stamp1 = self._proxy:GetNpcTime(self._uuid)
    self.Removed = false
end


function XBuffScript7000025:Update(dt)
    Base.Update(self, dt)

    if self.Removed then
        return
    end
    print(self._proxy:GetNpcTime(self._uuid),self.Stamp1)
    if self._proxy:GetNpcTime(self._uuid) - self.Stamp1 >= 1.45 then
        self.Removed = true
        --读取子弹类型和数量
        if self._proxy:GetNpcNoteInt(self._uuid, 7000039) > 1  then --如果不是普通子弹
            -- 根据背包库存装弹，最多装7
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000094, math.min(self._proxy:GetMainLineAimBulletCount(IndexBulletType[self._proxy:GetNpcNoteInt(self._uuid, 7000039)]), 7))
        else
            -- 普通子弹就直接装满7
            self._proxy:ApplyMagic(self._uuid, self._uuid, 7000094, 7)
        end


        --删除自己
        self._proxy:RemoveBuffByKindAndCount(self._uuid, 7000025, 1)
        return
    end
end

function XBuffScript7000025:Terminate()


    Base.Terminate(self)
end

return XBuffScript7000025