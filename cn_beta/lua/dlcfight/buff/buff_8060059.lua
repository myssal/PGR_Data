--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local BuffBase = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8060059 : XBuffBase
---@field _executePending boolean 是否等待首次执行
local BuffScript = XDlcScriptManager.RegBuffScript(8060059, "XBuffScript8060059", BuffBase)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local CHILD_MAGIC_ID = 8060000
local SWITCH_LEVEL_ENTER_TYPE = 2

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@return nil
function BuffScript:Ctor()
    self._executePending = false
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function BuffScript:ScriptInit(isGainControl)
    BuffBase.ScriptInit(self, isGainControl)
    -- 首次初始化后执行一次，换端接管不重复执行。
    self._executePending = not isGainControl
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔，单位秒
---@return nil
function BuffScript:Update(dt)
    BuffBase.Update(self, dt)
    if not self._executePending then
        return
    end

    self._executePending = false
    if self._proxy:GetLevelEnterType() == SWITCH_LEVEL_ENTER_TYPE then
        return
    end

    local level = self._proxy:GetBuffLevel()
    self._proxy:ApplyMagic(self._uuid, self._uuid, CHILD_MAGIC_ID, level)
end

---@return nil
function BuffScript:Terminate()
    self._executePending = false
    BuffBase.Terminate(self)
end

return BuffScript
