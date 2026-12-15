--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8035001 : XBuffBase
local XBuffScript8035001 = XDlcScriptManager.RegBuffScript(8035001, "XBuffScript8035001", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Error = XLog.Error
local format = string.format
local ipairs = ipairs

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local LAUNCH_ID = 8035000
local MISSILE_IDS = { 8035000, 8035001, 8035002, 8035003 }
local SPAWN_X = 1703.03
local SPAWN_Y = 424.22
local SPAWN_Z = 6791.56
local MISSILE_LEVEL = 1

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8035001:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 仅在 Buff 首次生效时发射，控制权切换不重复生成子弹。
    if isGainControl or not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local proxy = self._proxy
    local npcUUID = self._uuid

    -- 四颗子弹共用 8035000 发射配置及同一世界坐标；相同起终点不指定飞行方向。
    for _, missileId in ipairs(MISSILE_IDS) do
        if proxy:GetMissileTemplateTags(missileId) then
            local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, LAUNCH_ID, missileId, SPAWN_X, SPAWN_Y, SPAWN_Z, SPAWN_X, SPAWN_Y, SPAWN_Z, MISSILE_LEVEL)
            if not success then
                Error(format("[Buff_8035001] 子弹 %d 发射失败，请检查发射配置 %d 和 NPC 控制权", missileId, LAUNCH_ID))
            end
        else
            Error(format("[Buff_8035001] 缺少子弹配置 %d，请在子弹编辑器创建并导出", missileId))
        end
    end
end

return XBuffScript8035001
