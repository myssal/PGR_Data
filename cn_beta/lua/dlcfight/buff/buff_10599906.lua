--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript10599906 : XBuffBase
local Buff = XDlcScriptManager.RegBuffScript(10599906, "XBuffScript10599906", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local min = math.min

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
-- 命中入口/防重复/计时均由子弹和Buff配置承担；这里结算基础奥义和天赋收益。
---@param isGainControl boolean
function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 重获控制不能再次兑现已经发生的命中。
    if isGainControl then
        return
    end
    if self._buffId == 10590710 then
        self:ApplyTalentMagic(10599903, 10599945)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10590704, 1, 0, 1)
    elseif self._buffId == 10599944 then
        self:ApplyTalentMagic(10599906, 10599932)
        self:ApplyTalentMagic(10599908, 10599935)
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10590103, 1, 0, 1)
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@param talentId number
---@param magicId number
function Buff:ApplyTalentMagic(talentId, magicId)
    local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, talentId)
    if exists and level > 0 then
        self._proxy:ApplyMagic(self._uuid, self._uuid, magicId, min(5, level), 0, 1)
    end
end

return Buff