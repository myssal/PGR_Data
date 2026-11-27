local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript105501904 : XBuffBase
local XBuffScript105501904 = XDlcScriptManager.RegBuffScript(105501904, "XBuffScript105501904", Base)

-- 参数1：目标缩放系数；参数2：淡入过渡时间；参数3：淡出过渡时间。
local FightPerformTimeScale = 0.5
local FightPerformTimeScaleEaseIn = 0
local FightPerformTimeScaleEaseOut = 0
-- 参数4：是否影响关卡自身；参数5：不受战斗演出缩放影响的NpcUUID列表。
local AffectLevel = true

function XBuffScript105501904:Init()
    Base.Init(self)

    -- 105501904添加时：按配置参数开启战斗演出时间缩放。
    local whiteListNpcs = { self._uuid }
    self._proxy:SetFightPerformTimeScale(
        FightPerformTimeScale,
        FightPerformTimeScaleEaseIn,
        FightPerformTimeScaleEaseOut,
        AffectLevel,
        whiteListNpcs
    )
end

return XBuffScript105501904
