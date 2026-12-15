--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500367 : XBuffBase
---@field _isHidden boolean 本实例是否负责恢复表现层显示。
local XBuffScript8500367 = XDlcScriptManager.RegBuffScript(8500367, "XBuffScript8500367", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
function XBuffScript8500367:Ctor(proxy)
    self._proxy = proxy
    self._isHidden = false
end

---@param isGainControl boolean
function XBuffScript8500367:ScriptInit(isGainControl)
    -- Buff目标为自身；只隐藏表现层，保留逻辑受击盒。
    self._proxy:SetRLNpcActive(self._uuid, false)
    self._isHidden = true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript8500367:CancelControl()
    -- 交接时保留隐身，由新控制端接管；旧实例不再负责恢复显示。
    self._isHidden = false
    Base.CancelControl(self)
end

function XBuffScript8500367:Terminate()
    if self._isHidden then
        self._isHidden = false
        self._proxy:SetRLNpcActive(self._uuid, true)
    end
    Base.Terminate(self)
end

return XBuffScript8500367
