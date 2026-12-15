--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031002 : XBuffBase
local XBuffScript8031002 = XDlcScriptManager.RegBuffScript(8031002, "XBuffScript8031002", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BUFF_KIND = 8031002

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031002:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID number
---@param targetUUID number
---@param hitType EConfigHitType
function XBuffScript8031002:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)
    -- 只响应 Buff 持有者受击，不要求扣血或实际进入受击动作。
    if targetUUID == self._uuid then
        self._proxy:RemoveBuff(self._uuid, BUFF_KIND)
    end
end

return XBuffScript8031002
