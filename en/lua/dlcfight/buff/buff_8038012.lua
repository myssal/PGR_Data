--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8038012 : XBuffBase
---@field _destroyRequested boolean 已请求销毁持有者，避免重复进入销毁队列
local BuffScript = XDlcScriptManager.RegBuffScript(8038012, "XBuffScript8038012", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DESTROY_DELAY_SECONDS = 30

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因接管控制权初始化
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._destroyRequested = isGainControl and self._destroyRequested == true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if self._destroyRequested then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid
    local npc = proxy.Level:GetActor(npcUUID)
    if not npc then
        return
    end
    -- 按本Buff运行时实例读取原生计时；控制权接管、重连不另起30秒倒计时。
    local found, buff = npc.BuffComponent:GetBuffTable():TryGetValue(self._buffUUID)
    if not found or buff.ElapsedTime - buff.Delay < DESTROY_DELAY_SECONDS then
        return
    end

    self._destroyRequested = true
    -- 销毁的是Buff持有者；先进入原生延迟销毁队列，避免回调内同步回收NPC及脚本代理。
    proxy:DestroyNpcDelay(npcUUID)
end

return BuffScript
