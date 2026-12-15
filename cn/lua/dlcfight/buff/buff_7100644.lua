--v0
-- 7100543的辅助禁止拾取Buff：主词缀在PT结束或卸载时施加，主Magic在D100中为AddNpcState101。
-- 使用独立Kind7100644；只清理自己，不移除其他来源的禁止拾取，也不改角色的原UT流程。
-- 主词缀不再存在时仍独立检查当前动作；离开UT、死亡或失控后移除，避免永久禁止拾取。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100644 : XBuffBase
local XBuffScript7100644 = XDlcScriptManager.RegBuffScript(7100644, "XBuffScript7100644", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100644:Ctor(proxy)
    self._proxy = proxy
    self._isDebug = XMain.IsDebug
    self._hasControl = false
end

function XBuffScript7100644:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._hasControl = true
    if self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100644] 辅助禁止拾取开始；角色=%s；Buff实例=%s；主Magic=710064400；接管=%s", self._uuid, self._buffUUID, isGainControl))
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript7100644:Update(dt)
    Base.Update(self, dt)
    if not self._hasControl then
        return
    end
    local isValidOwner = self._proxy:CheckNpc(self._uuid) and not self._proxy:IsNpcDead(self._uuid)
    local isInUt = false
    local actionId = 0
    if isValidOwner then
        local hasAction, currentActionId = self._proxy:TryGetCurrentAction(self._uuid)
        actionId = currentActionId
        isInUt = hasAction and (actionId == 7000103 or actionId == 7000104 or actionId == 7000105 or actionId == 7000106)
    end
    local hasPermission = isValidOwner and self._proxy:CheckBuffByKind(self._uuid, 7100543) and self._proxy:Haru2IsPTActive()
    if not isInUt or hasPermission then
        self._hasControl = false
        if self._isDebug then
            XLog.Debug(string.format("[词缀UT超杀7100644] 清理辅助禁止拾取；角色=%s；动作=%s；UT中=%s；恢复资格=%s；Buff实例=%s", self._uuid, actionId, isInUt, hasPermission, self._buffUUID))
        end
        if self._proxy:CheckNpc(self._uuid) then
            self._proxy:RemoveBuff(self._uuid, 7100644)
        end
    end
end

function XBuffScript7100644:CancelControl()
    self._hasControl = false
    if self._proxy:CheckNpc(self._uuid) then
        self._proxy:RemoveBuff(self._uuid, 7100644)
    end
    Base.CancelControl(self)
end

function XBuffScript7100644:Terminate()
    self._hasControl = false
    if self._isDebug then
        XLog.Debug(string.format("[词缀UT超杀7100644] 辅助Buff结束，撤销其状态101；角色=%s；Buff实例=%s", self._uuid, self._buffUUID))
    end
    Base.Terminate(self)
end

return XBuffScript7100644
