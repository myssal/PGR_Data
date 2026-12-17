--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031069 : XBuffBase
---@field _completed boolean 是否已向玩家队伍施加本次触发效果
local BuffScript = XDlcScriptManager.RegBuffScript(8031069, "XBuffScript8031069", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TEAM_BUFF_MAGIC_ID = 8031061

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean 是否因接管控制权初始化
---@return nil
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._completed = isGainControl and self._completed == true
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---首次更新时执行，避免在Buff初始化期间同步添加其他Buff。
---@param dt number
---@return nil
function BuffScript:Update(dt)
    Base.Update(self, dt)
    if self._completed then
        return
    end

    local proxy = self._proxy
    -- 包含当前主控、编队后台角色，以及处于Stay状态的留场助战。
    local playerNpcs = proxy:GetPlayerNpcList(true)
    local launcherNpcId = self._uuid
    self._completed = true
    for i = 1, #playerNpcs do
        proxy:ApplyMagic(launcherNpcId, playerNpcs[i], TEAM_BUFF_MAGIC_ID)
    end
end

return BuffScript
