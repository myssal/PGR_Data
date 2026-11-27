-- Rank4-2小怪关表现：沿用9026_Present的继承结构。
local XLevelScript9025 = require("Level/Level_9025_Present") -- 复用父类计时器、胜负UI、环境音和事件处理。

---@class XLevelScript9027_Present : XLevelScript9025_Present
local XLevelScript9027 = XDlcScriptManager.RegLevelPresentScript(9027, "XLevelPresentScript9027", XLevelScript9025) -- 注册9027表现脚本；使用Present接口，避免与Logic脚本冲突。

function XLevelScript9027:InitDeathZoneConfig() -- 配置本关外围及地底死区共用物件和Center；由9025父类Init调用，本端玩家越界回传统一继承父类。
    self._deathZoneId = 410002 -- 本关外围及地底死区共用的触发物件PlacedID。
    self._centerPoint = self._proxy:GetSpot(400020) -- 本关Center点；实际回传由Present父类统一执行。
end -- 父类Init自动调用本配置。

return XLevelScript9027 -- 返回表现脚本类；Ctor、Update、HandleEvent及胜负UI由9025父类提供。
