--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500000 : XBuffBase
---@field _redActive boolean 自身是否存在激活的红球
local XBuffScript8500000 = XDlcScriptManager.RegBuffScript(8500000, "XBuffScript8500000", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local RED_BALL_COLOR = 1
local ACTIVE_BALL_STATE = 2
local MAX_BALL_COUNT = 6
local HIT_MARK_MAGIC_ID = 8500018

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8500000:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- Buff创建或接管时，红球可能已经激活，直接读取当前状态。
    self._redActive = self:HasActiveRedBall()
end

function XBuffScript8500000:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.Haru2MonsterBallSlotChanged)
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param missileUUID number 子弹实例UUID
---@param targetNpcUUID number 命中目标UUID
---@param launcherNpcUUID number 子弹发起者UUID
function XBuffScript8500000:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if targetNpcUUID ~= self._uuid or not self._redActive then
        return
    end
    -- 有效子弹命中先于伤害和受击动作判定；无伤害、无硬直也传递印记，不额外添加检测CD。
    self._proxy:ApplyMagic(self._uuid, self._uuid, HIT_MARK_MAGIC_ID, 1, 0, 1)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param eventType number
---@param eventArgs userdata
function XBuffScript8500000:HandleEvent(eventType, eventArgs)
    if eventType == EWorldEvent.Haru2MonsterBallSlotChanged then
        if eventArgs.NpcUuid == self._uuid then
            -- 红球未激活、被删除或转为其他状态时停止传递受击印记。
            self._redActive = self:HasActiveRedBall()
        end
        return
    end
    Base.HandleEvent(self, eventType, eventArgs)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return boolean
function XBuffScript8500000:HasActiveRedBall()
    for ballIndex = 1, MAX_BALL_COUNT do
        -- 返回表由代理复用，只在本次调用中读取，不能跨调用保存。
        local ballContext = self._proxy:GetBallSlotContext(ballIndex, self._uuid)
        if ballContext.Color == RED_BALL_COLOR and ballContext.State == ACTIVE_BALL_STATE then
            return true
        end
    end
    return false
end

return XBuffScript8500000
