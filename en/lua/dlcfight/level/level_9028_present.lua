-- Rank5-1小怪关表现：继承9025公共表现；增援倒计时由Logic调用工程玩法计时器同步显示。
local XLevelScript9025 = require("Level/Level_9025_Present") -- 复用父类计时器、胜负UI和越界事件处理。

---@class XLevelScript9028_Present : XLevelScript9025_Present
local XLevelScript9028 = XDlcScriptManager.RegLevelPresentScript(9028, "XLevelPresentScript9028", XLevelScript9025) -- 注册9028表现类。

function XLevelScript9028:InitDeathZoneConfig() -- 配置本关外围及地底死区共用物件和Center；由9025父类Init调用，本端玩家越界回传统一继承父类。
    self._deathZoneId = 510000 -- 本关外围及地底死区共用的触发物件PlacedID。
    self._centerPoint = self._proxy:GetSpot(500022) -- 本关Center点；实际回传由Present父类统一执行。
end -- 父类Init自动调用本配置。

return XLevelScript9028 -- 返回9028表现类，继承父类Ctor、Update、HandleEvent及胜负UI。
