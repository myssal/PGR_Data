--v0
-- 清空UT并循环吸取，最多9次：首次更新清空宿主UT并施加7100548，之后仅在UT回满时开始下一轮。
-- 每轮至少等待0.25秒，每0.05秒检查一次；次数包含首次，未回满不消耗次数。
-- 第9轮发起后再等待0.25秒，移除本Buff并保留最后所得能量；原生吸取流程独立继续。
-- 仅宿主为当前操控角色时推进；原生7100548仍按各类能量缺额吸取，不强制清空全部掉落。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100549 : XBuffBase
---@field _loopCount number 已发起的清空吸取轮数
---@field _roundElapsed number 当前轮经过的战斗时间，单位秒
---@field _checkElapsed number 距上次检查经过的战斗时间，单位秒
---@field _isWaitingLogged boolean 当前轮是否已经输出等待日志
---@field _isFinished boolean 本实例是否已经结束
local XBuffScript7100549 = XDlcScriptManager.RegBuffScript(7100549, "XBuffScript7100549", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local UT_ATTRIB = 48 -- 指挥官UT，自定义能量组1。
local ATTRACT_BUFF = 7100548 -- 添加该Buff的同号Magic也为7100548。
local SELF_BUFF_KIND = 7100549 -- 本Buff仅允许一个实例，用于结束时移除自身。
local MAX_LOOPS = 9 -- 包含首次清空吸取。
local MIN_ROUND_WAIT = 0.25 -- 7100548最长飞行0.2秒，再给启动与到账留0.05秒。
local CHECK_INTERVAL = 0.05 -- 满能量检查间隔，单位战斗秒。
local CLEAR_PERCENT = -10000 -- 按当前能量的负100%清空，不修改能量上限。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XBuffScript7100549:Ctor(proxy)
    self._proxy = proxy
    self._loopCount = 0
    self._roundElapsed = 0
    self._checkElapsed = 0
    self._isWaitingLogged = false
    self._isFinished = false
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次Buff更新经过的战斗时间，单位秒
function XBuffScript7100549:Update(dt)
    Base.Update(self, dt)
    if self._isFinished then
        return
    end
    if self._loopCount > 0 then
        self._roundElapsed = self._roundElapsed + dt
        self._checkElapsed = self._checkElapsed + dt
        if self._roundElapsed < MIN_ROUND_WAIT or self._checkElapsed < CHECK_INTERVAL then
            return
        end
    end
    self._checkElapsed = 0
    local npcUUID = self._uuid
    if self._proxy:GetLocalPlayerNpcId() ~= npcUUID then
        return
    end
    local currentUT = self._proxy:GetNpcAttribValueOptimise(npcUUID, UT_ATTRIB)
    if self._loopCount >= MAX_LOOPS then
        self._isFinished = true
        if IsDebug then
            XLog.Debug(string.format("[UT循环吸取7100549] 已发起9轮，结束本Buff；宿主UUID=%s；当前UT=%s；末轮等待=%.2f秒；版本=v0", npcUUID, currentUT, self._roundElapsed))
        end
        self._proxy:RemoveBuff(npcUUID, SELF_BUFF_KIND)
        return
    end
    local maxUT = self._proxy:GetNpcAttribMaxValueOptimise(npcUUID, UT_ATTRIB)
    if maxUT <= 0 then
        self._isFinished = true
        XLog.Error(string.format("[UT循环吸取7100549] UT上限无效，停止；宿主UUID=%s；UT上限=%s；版本=v0", npcUUID, maxUT))
        self._proxy:RemoveBuff(npcUUID, SELF_BUFF_KIND)
        return
    end
    if self._loopCount > 0 and currentUT < maxUT then
        if not self._isWaitingLogged then
            self._isWaitingLogged = true
            if IsDebug then
                XLog.Debug(string.format("[UT循环吸取7100549] 第%s轮等待UT回满，不消耗次数；UT=%s/%s；已等待=%.2f秒；版本=v0", self._loopCount, currentUT, maxUT, self._roundElapsed))
            end
        end
        return
    end
    local elapsed = self._roundElapsed
    self._loopCount = self._loopCount + 1
    self._roundElapsed = 0
    self._checkElapsed = 0
    self._isWaitingLogged = false
    -- 添加Buff放在Update中执行；先清能量，再替换548，保证每轮创建可再次触发的新实例。
    self._proxy:ChangeAttribValue(npcUUID, UT_ATTRIB, 0, CLEAR_PERCENT)
    self._proxy:RemoveBuff(npcUUID, ATTRACT_BUFF)
    self._proxy:ApplyMagic(npcUUID, npcUUID, ATTRACT_BUFF, 1)
    if IsDebug then
        XLog.Debug(string.format("[UT循环吸取7100549] 第%s/%s轮，清空UT并添加7100548；宿主UUID=%s；清空前UT=%s/%s；上轮等待=%.2f秒；版本=v0", self._loopCount, MAX_LOOPS, npcUUID, currentUT, maxUT, elapsed))
    end
end

return XBuffScript7100549
