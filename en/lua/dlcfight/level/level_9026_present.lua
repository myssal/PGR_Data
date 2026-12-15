-- Rank3-1小怪关表现：沿用最新关卡表现格式，继承9025公共表现。
local XLevelScript9025 = require("Level/Level_9025_Present") -- 复用父类计时器、胜负UI和越界提示。

---@class XLevelScript9026_Present : XLevelScript9025_Present
local XLevelScript9026 = XDlcScriptManager.RegLevelPresentScript(9026, "XLevelPresentScript9026", XLevelScript9025) -- 使用表现注册接口和9026独立类名，避免与Logic注册混淆。

function XLevelScript9026:InitDeathZoneConfig() -- 配置本关外围及地底死区共用物件和Center；由9025父类Init调用，本端玩家越界回传统一继承父类。
    self._deathZoneId = 300047 -- 本关外围及地底死区共用的触发物件PlacedID。
    self._centerPoint = self._proxy:GetSpot(300015) -- 本关Center点；实际回传由Present父类统一执行。
end -- 父类Init自动调用本配置。

return XLevelScript9026 -- 返回9026表现类，Ctor、Init、Update、HandleEvent及胜负UI统一由9025父类提供。
