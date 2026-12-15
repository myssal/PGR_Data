--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500605 : XBuffBase
---@field _fullLifeActive boolean 锁满血是否生效
---@field _lockLifeApplied boolean 本实例是否持有一份锁1血计数
local XBuffScript8500605 = XDlcScriptManager.RegBuffScript(8500605, "XBuffScript8500605", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否为获得控制权后的初始化
function XBuffScript8500605:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._fullLifeActive = true
    if not self._lockLifeApplied and self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid) then
        -- 只添加本实例的一份计数，防止直接扣血在补满前致死；不再施加独立的1000446 Buff。
        self._proxy:AddNpcFlag(self._uuid, ENpcFlag.LockLife)
        self._lockLifeApplied = true
    end
    self:FillLife()
end

function XBuffScript8500605:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param eventArgs ChangeDamageBeforeCalcEventArgs 当前伤害结算参数
function XBuffScript8500605:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)
    if not self._fullLifeActive or eventArgs.Target ~= self._uuid then
        return
    end
    -- 清零本次扣血分量，不修改削韧倍率、不添加免伤状态，保留受击和三状态判定。
    self._proxy:SetBeforeDamageMagicContext(eventArgs.ContextId, 0, 0, 0, 0, eventArgs.IsCrit)
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔秒数
function XBuffScript8500605:Update(dt)
    Base.Update(self, dt)
    -- 同时覆盖最大生命变化、直接扣血等不经过伤害前事件的路径；只有欠血时才写入。
    self:FillLife()
end

function XBuffScript8500605:CancelControl()
    self:ReleaseFullLife()
    Base.CancelControl(self)
end

function XBuffScript8500605:Terminate()
    self:ReleaseFullLife()
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript8500605:FillLife()
    if not self._fullLifeActive or not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid) then
        return
    end
    local maxLife = self._proxy:GetNpcAttribMaxValue(self._uuid, ENpcAttrib.Life)
    local currentLife = self._proxy:GetNpcAttribValue(self._uuid, ENpcAttrib.Life)
    if currentLife < maxLife then
        self._proxy:ChangeAttribValue(self._uuid, ENpcAttrib.Life, maxLife - currentLife, 0)
    end
end

function XBuffScript8500605:ReleaseFullLife()
    self._fullLifeActive = false
    self._proxy:UnregisterEventByTarget(EWorldEvent.NpcChangeDamageBeforeCalc, self._uuid)
    if self._lockLifeApplied then
        self._lockLifeApplied = false
        if self._proxy:CheckNpc(self._uuid) then
            -- 仅撤销本实例增加的计数，不清除其他来源的锁血。
            self._proxy:RemoveNpcFlag(self._uuid, ENpcFlag.LockLife)
        end
    end
end

return XBuffScript8500605
