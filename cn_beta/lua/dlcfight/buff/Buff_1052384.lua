--------------------------------------------------------------------require文件--------------------------------------------------------------------
---@type XBuffBase
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052384 : XBuffBase
local XBuffScript1052384 = XDlcScriptManager.RegBuffScript(1052384, "XBuffScript1052384", Base)

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
--效果说明：七实防御状态，防御禁止恢复buff，有可能异常残留
function XBuffScript1052384:Init()--初始化
    Base.Init(self)
    -----------------------------配置------------------------
    --XLog.Warning("监测防御buff存在状态，若当前技能异常退出，移除效果")
end

---@param dt number @ delta time
function XBuffScript1052384:Update(dt)
    Base.Update(self, dt)
    ----触发效果--------------------------------------------------------------------
    self:CheckCurAction()
end

---@param eventType number
---@param eventArgs userdata
function XBuffScript1052384:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript1052384:Terminate()
    Base.Terminate(self)

end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript1052384:CheckCurAction()
    local _, actionId = self._proxy:TryGetCurrentAction(self._uuid)
    -- 举盾起手也禁止自然回能，避免新配置的Buff在起手期间被提前移除。
    if not (actionId == 1052006 or actionId == 1052035 or actionId == 1052020 or actionId == 1052024
            or actionId == 1052034 or actionId == 1052036 or actionId == 1052038 or actionId == 1052039 or actionId == 1052040 or actionId == 1052043) then
        --XLog.Warning("防御异常退出")
        self._proxy:RemoveBuffByKindAndCount(self._uuid,1052384,0)
    end

end

return XBuffScript1052384
