--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032064 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032064, "XBuffScript8032064", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BLACK_HOLE_BUFF_ID = 8032064
local STREAM_BUFF_ID = 8032066
local BLACK_HOLE_MISSILE_ID = 8032038
local STREAM_MISSILE_ID = 8032040
local POSITION_LAUNCH_ID = 8032002
local CENTER_SPOT_ID = 90000005
-- 与100108二阶段落雷使用同一场地中心：PB2相对偏移(0.76,0,6.62)。
local CENTER_OFFSET_X = 0.76
local CENTER_OFFSET_Z = 6.62
local GROUND_PROBE_HEIGHT = 8
local GROUND_RAY_DISTANCE = 30
local SERVER_GROUND_Y = 507.44
local GROUND_OFFSET_Y = 0.05

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 两种效果都由帧事件单次执行；切换控制权时不重复生成子弹。
    if isGainControl then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    local spotX, spotY, spotZ = proxy:GetSpotOptimise(CENTER_SPOT_ID)
    if spotX == 0 and spotY == 0 and spotZ == 0 then
        XLog.Error("[Buff_8032064] 缺少100108二阶段PB2点位90000005，取消黑洞相关效果")
        return
    end
    local centerX = spotX + CENTER_OFFSET_X
    local centerZ = spotZ + CENTER_OFFSET_Z
    local buffId = self._buffId
    if buffId == BLACK_HOLE_BUFF_ID then
        if not proxy:GetMissileTemplateTags(BLACK_HOLE_MISSILE_ID) then
            XLog.Error("[Buff_8032064] 缺少黑洞子弹8032038，请检查8032子弹编辑器导出")
            return
        end
        local probeY = spotY + GROUND_PROBE_HEIGHT
        local found, distance = proxy:GetGroundDistOptimise(centerX, probeY, centerZ, GROUND_RAY_DISTANCE)
        local centerY = SERVER_GROUND_Y + GROUND_OFFSET_Y
        if found then
            centerY = probeY - distance + GROUND_OFFSET_Y
        end
        -- 圆形黑洞不依赖朝向；出生点和判定均固定在中心，不绑定施法者。
        local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, BLACK_HOLE_MISSILE_ID, centerX, centerY, centerZ, centerX, centerY, centerZ + 1, proxy:GetBuffLevel())
        if not success then
            XLog.Error("[Buff_8032064] 中央黑洞发射失败，请检查发射ID8032002和子弹8032038")
        end
    elseif buffId == STREAM_BUFF_ID then
        if not proxy:GetMissileTemplateTags(STREAM_MISSILE_ID) then
            XLog.Error("[Buff_8032064] 缺少湍流伤害子弹8032040，请检查8032子弹编辑器导出")
            return
        end
        local posX, posY, posZ = proxy:GetNpcPositionOptimise(npcUUID)
        -- 明确传入中心目标，避免角色朝向黑洞、伤害仍沿旧玩家目标生成。
        -- 保持水平释放，使湍流刀光和扇形判定不因地面高度差俯仰。
        local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, STREAM_MISSILE_ID, posX, posY, posZ, centerX, posY, centerZ, proxy:GetBuffLevel())
        if not success then
            XLog.Error("[Buff_8032064] 朝中央黑洞释放湍流失败，请检查发射ID8032002和子弹8032040")
        end
    end
end

return BuffScript
