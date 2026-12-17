--v0
-- 吸取ut能量：本Buff生效后的首次更新，请求吸取当前关卡已经掉落的战斗能量包。
-- 每个Buff实例只请求一次；吸取与发奖继续由原生奖励流程负责，Buff结束不取消已经开始的吸取。
-- 原生接口按当前角色各类能量缺额选择掉落，满能量和补满后剩余的包不会强制清空。
-- 本脚本不解除禁止战斗奖励的状态，不修改角色能量，也不改关卡或角色Lua。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100548 : XBuffBase
---@field _hasTriggered boolean 本实例是否已发起吸取请求
local XBuffScript7100548 = XDlcScriptManager.RegBuffScript(7100548, "XBuffScript7100548", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local IsDebug = XMain.IsDebug

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ATTRACT_MIN_DURATION = 0.15 -- 最近能量包的吸取飞行时间，单位秒。
local ATTRACT_MAX_DURATION = 0.2 -- 最远能量包的吸取飞行时间，单位秒。

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XBuffScript7100548:Ctor(proxy)
    self._proxy = proxy
    self._hasTriggered = false
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次Buff更新经过的战斗时间，单位秒
function XBuffScript7100548:Update(dt)
    Base.Update(self, dt)
    if self._hasTriggered then
        return
    end
    -- 不在ScriptInit中执行吸取，避免奖励阶段推进与Buff初始化同步重入。
    self._hasTriggered = true
    local npcUUID = self._proxy:GetSelfBuffNpcUUID()
    self._proxy:FightRewardAttract(npcUUID, ATTRACT_MIN_DURATION, ATTRACT_MAX_DURATION)
    if IsDebug then
        XLog.Debug(string.format("[吸取ut能量7100548] 已发起吸取请求；宿主UUID=%s；最近耗时=%.2f；最远耗时=%.2f；版本=v0", npcUUID, ATTRACT_MIN_DURATION, ATTRACT_MAX_DURATION))
    end
end

return XBuffScript7100548
