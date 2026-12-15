-- Rank5-3小怪关表现：继承9025公共表现；增援倒计时由Logic调用工程玩法计时器同步显示。
local XLevelScript9025 = require("Level/Level_9025_Present") -- 复用父类计时器、胜负UI和越界事件处理。

---@class XLevelScript9029_Present : XLevelScript9025_Present
local XLevelScript9029 = XDlcScriptManager.RegLevelPresentScript(9029, "XLevelPresentScript9029", XLevelScript9025) -- 注册9029表现类。

function XLevelScript9029:InitDeathZoneConfig() -- 配置本关外围及地底死区共用物件和Center；由9025父类Init调用，本端玩家越界回传统一继承父类。
    self._deathZoneId = 600178 -- 本关外围及地底死区共用的触发物件PlacedID。
    self._centerPoint = self._proxy:GetSpot(600033) -- 本关Center点；实际回传由Present父类统一执行。
end -- 父类Init自动调用本配置。

return XLevelScript9029 -- 返回9029表现类，继承父类Ctor、Update、HandleEvent及胜负UI。
