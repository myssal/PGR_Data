--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031002 : XBuffBase
---@field _hasControl boolean 当前是否允许处理本实例的受击移除
---@field _removePending boolean 是否已收到持有者受击并等待逻辑更新移除
local XBuffScript8031002 = XDlcScriptManager.RegBuffScript(8031002, "XBuffScript8031002", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BUFF_KIND = 8031002

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param proxy XDlcCSharpFuncs
---@return nil
function XBuffScript8031002:Ctor(proxy)
    self._hasControl = false
    self._removePending = false
end

---@param isGainControl boolean 是否因获得控制权初始化
---@return nil
function XBuffScript8031002:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._hasControl = true
    -- 重新接管本实例时保留已经收到的受击标记，不在初始化或事件回调中移除Buff。
    self._proxy:RegisterEvent(EWorldEvent.OnNpcBeHitBegin)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param launcherUUID number
---@param targetUUID number
---@param hitType EConfigHitType
---@return nil
function XBuffScript8031002:OnNpcBeHitBegin(launcherUUID, targetUUID, hitType)
    Base.OnNpcBeHitBegin(self, launcherUUID, targetUUID, hitType)
    -- 只响应Buff持有者受击，不要求扣血或实际进入受击动作；同帧多次受击合并为一次移除。
    if self._hasControl and targetUUID == self._uuid then
        self._removePending = true
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本次逻辑更新的间隔，单位为秒
---@return nil
function XBuffScript8031002:Update(dt)
    Base.Update(self, dt)
    if not self._hasControl or not self._removePending then
        return
    end

    -- 先清状态，防止移除通知同步重入；XBuff.UpdateScript外层的Occupy保护会延后代理回收。
    self._removePending = false
    self._hasControl = false
    self._proxy:RemoveBuff(self._uuid, BUFF_KIND)
end

---@return nil
function XBuffScript8031002:CancelControl()
    self._hasControl = false
    -- 不在旧控制端移除；同一实例重新接管时可在安全Update中处理已收到的标记。
    Base.CancelControl(self)
end

---@return nil
function XBuffScript8031002:Terminate()
    self._hasControl = false
    self._removePending = false
    Base.Terminate(self)
end

return XBuffScript8031002
