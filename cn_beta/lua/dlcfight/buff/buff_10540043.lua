local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript10540043 : XBuffBase
local XBuffScript10540043 = XDlcScriptManager.RegBuffScript(10540043, "XBuffScript10540043", Base)


function XBuffScript10540043:Init()
    --初始化
    Base.Init(self)

    ------------配置------------
    --XLog.Warning("Buff脚本已加载"..10540043)
end

---@param dt number @ delta time 
function XBuffScript10540043:Update(dt)
    --每帧执行
    Base.Update(self, dt)
    self:CheckCurAction()
    ------------执行------------

end

--region EventCallBack
function XBuffScript10540043:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    --XLog.Warning("注册伤害事件")
    self._proxy:RegisterEvent(EWorldEvent.NpcDamage) --注册伤害事件
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)         -- OnNpcCastActionBeforeEvent
    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)    
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) 
end

--endregion

---@param eventType number
---@param eventArgs userdata
function XBuffScript10540043:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

function XBuffScript10540043:Terminate()
    Base.Terminate(self)
end


function XBuffScript10540043:CheckCurAction()
    if not (self._proxy:CheckNpcCurrentAction(self._uuid,1054026) or  self._proxy:CheckNpcCurrentAction(self._uuid,1054027)
            or self._proxy:CheckNpcCurrentAction(self._uuid,1054028) or  self._proxy:CheckNpcCurrentAction(self._uuid,1054046) or  
            self._proxy:CheckNpcCurrentAction(self._uuid,1054047) or self._proxy:CheckNpcCurrentAction(self._uuid,1054019) or
            self._proxy:CheckNpcCurrentAction(self._uuid,1054020) )then
        --XLog.Warning("防御异常退出")
        self._proxy:RemoveBuffByKindAndCount(self._uuid,10540043,0)
    end
end


return XBuffScript10540043
