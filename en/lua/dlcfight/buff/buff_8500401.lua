--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500401 : XBuffBase
---@field _hasControl boolean 是否由本端维护宿主的属性增量
---@field _reduction integer 按 Buff 实例保存已扣除的造成仇恨系数
local XBuffScript8500401 = XDlcScriptManager.RegBuffScript(8500401, "XBuffScript8500401", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local CauseDamageThreatCoe = ENpcAttrib.CauseDamageThreatCoe

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8500401:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._hasControl = true
    self._reduction = self._reduction or 0
    if not isGainControl then
        self:SuppressDamageThreat()
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8500401:Update(dt)
    Base.Update(self, dt)
    if self._hasControl then
        self:SuppressDamageThreat()
    end
end

function XBuffScript8500401:CancelControl()
    self._hasControl = false
    Base.CancelControl(self)
end

function XBuffScript8500401:Terminate()
    if self._hasControl then
        self._hasControl = false
        local proxy = self._proxy
        local uuid = self._uuid
        local reduction = self._reduction or 0
        self._reduction = 0
        if reduction > 0 and proxy:CheckNpc(uuid) then
            proxy:AddNpcAttribAdditiveOptimise(uuid, CauseDamageThreatCoe, reduction, 0)
        end
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript8500401:SuppressDamageThreat()
    local proxy = self._proxy
    local uuid = self._uuid
    local coefficient = proxy:GetNpcAttribValueOptimise(uuid, CauseDamageThreatCoe)
    if coefficient <= 0 then
        return
    end

    -- 伤害结算仅在此系数大于 0 时添加普通仇恨。
    -- 记录本 Buff 的扣除量，移除时保留其他效果对该属性的改动。
    self._reduction = (self._reduction or 0) + coefficient
    proxy:AddNpcAttribAdditiveOptimise(uuid, CauseDamageThreatCoe, -coefficient, 0)
end

return XBuffScript8500401
