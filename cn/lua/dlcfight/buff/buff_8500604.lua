--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500604 : XBuffBase
---@field _elapsedTime number 计时余额，初始化预置20秒用于首次立即发放。
---@field _nextBallIndex integer 下次附加的球色序号：1红、2蓝、3黄。
local XBuffScript8500604 = XDlcScriptManager.RegBuffScript(8500604, "XBuffScript8500604", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BALL_INTERVAL = 15
local BALL_BUFF_IDS = { 8500000, 8500030, 8500060 }
local BALL_COUNT = 3

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8500604:ScriptInit(isGainControl)
    -- 初始化不施加Buff；预置一次计时额度，首次逻辑帧立即给红球，之后每20秒给下一色。
    self._elapsedTime = BALL_INTERVAL
    self._nextBallIndex = 1
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8500604:Update(dt)
    Base.Update(self, dt)
    if self._proxy:IsNpcDead(self._uuid) then
        return
    end
    self._elapsedTime = self._elapsedTime + dt
    while self._elapsedTime >= BALL_INTERVAL do
        self._elapsedTime = self._elapsedTime - BALL_INTERVAL
        local buffId = BALL_BUFF_IDS[self._nextBallIndex]
        self._nextBallIndex = self._nextBallIndex % BALL_COUNT + 1
        -- 自己施加给自己，每次执行一次加Buff效果；实际叠层上限由效果表决定。
        self._proxy:ApplyMagic(self._uuid, self._uuid, buffId, 1, 0, 1)
    end
end

return XBuffScript8500604
