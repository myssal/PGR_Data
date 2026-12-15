--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060023 : XBuffBase
---@field _effectPending boolean 是否等待首次执行加攻减生命上限效果
local XBuffScript8060023 = XDlcScriptManager.RegBuffScript(8060023, "XBuffScript8060023", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local ATTACK_MAGIC_ID = 8060024
local LIFE_ATTRIB = 0
local MAX_LIFE_REDUCTION = -3000

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function XBuffScript8060023:Ctor()
    self._effectPending = false
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function XBuffScript8060023:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 新Buff在首帧执行；接管已有Buff时沿用同步结果，不重复扣上限或补满生命。
    self._effectPending = not isGainControl
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function XBuffScript8060023:Update(dt)
    Base.Update(self, dt)
    if not self._effectPending then
        return
    end

    self._effectPending = false
    local proxy = self._proxy
    proxy:ApplyMagic(self._uuid, self._uuid, ATTACK_MAGIC_ID, proxy:GetBuffLevel())
    proxy:AddNpcAttribAdditiveOptimise(self._uuid, LIFE_ATTRIB, 0, MAX_LIFE_REDUCTION)

    -- 正常入场将存活角色生命调整至新上限；切关保留继承血量。
    if proxy:GetLevelEnterType() ~= 2 then
        local currentLife = proxy:GetNpcAttribValueOptimise(self._uuid, LIFE_ATTRIB)
        local newMaxLife = proxy:GetNpcAttribMaxValueOptimise(self._uuid, LIFE_ATTRIB)
        if currentLife > 0 and newMaxLife > 0 and currentLife ~= newMaxLife then
            proxy:ChangeAttribValue(self._uuid, LIFE_ATTRIB, newMaxLife - currentLife, 0)
        end
    end
end

return XBuffScript8060023
