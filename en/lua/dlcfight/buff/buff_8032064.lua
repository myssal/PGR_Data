--v4
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032064 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8032064, "XBuffScript8032064", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local BLACK_HOLE_BUFF_ID = 8032064
local STREAM_BUFF_ID = 8032066
local STREAM_WARNING_BUFF_ID = 8032079
local BLACK_HOLE_MISSILE_ID = 8032038
local INITIAL_PULL_MISSILE_ID = 8032064
local STREAM_MISSILE_ID = 8032040
local STREAM_WARNING_MISSILE_ID = 8032065
local POSITION_LAUNCH_ID = 8032002
-- 黑洞固定世界坐标；蓄力特效和朝黑洞释放的湍流同步使用此点位。
local CENTER_X = 1679.66
local CENTER_Y = 507.5902
local CENTER_Z = 1683.07

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 生成效果均由各自帧事件单次执行；切换控制权时不重复生成子弹。
    if isGainControl then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    local centerX = CENTER_X
    local centerY = CENTER_Y
    local centerZ = CENTER_Z
    local buffId = self._buffId
    if buffId == BLACK_HOLE_BUFF_ID then
        if not proxy:GetMissileTemplateTags(BLACK_HOLE_MISSILE_ID) then
            XLog.Error("[Buff_8032064] 缺少黑洞子弹8032038，请检查8032子弹编辑器导出")
            return
        end
        -- 圆形黑洞不依赖朝向；出生点和判定均固定在中心，不绑定施法者。
        local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, BLACK_HOLE_MISSILE_ID, centerX, centerY, centerZ, centerX, centerY, centerZ + 1, proxy:GetBuffLevel())
        if not success then
            XLog.Error("[Buff_8032064] 中央黑洞发射失败，请检查发射ID8032002和子弹8032038")
            return
        end
        if not proxy:GetMissileTemplateTags(INITIAL_PULL_MISSILE_ID) then
            XLog.Error("[Buff_8032064] 缺少强吸附子弹8032064，请检查8032子弹编辑器导出")
            return
        end
        -- 仅在黑洞出生时生成一次无伤害判定；后续由黑洞子弹的8032001维持弱牵引。
        local pullSuccess = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, INITIAL_PULL_MISSILE_ID, centerX, centerY, centerZ, centerX, centerY, centerZ + 1, proxy:GetBuffLevel())
        if not pullSuccess then
            XLog.Error("[Buff_8032064] 黑洞出生强吸附发射失败，请检查发射ID8032002和子弹8032064")
        end
    elseif buffId == STREAM_BUFF_ID or buffId == STREAM_WARNING_BUFF_ID then
        local missileId = STREAM_MISSILE_ID
        if buffId == STREAM_WARNING_BUFF_ID then
            missileId = STREAM_WARNING_MISSILE_ID
        end
        if not proxy:GetMissileTemplateTags(missileId) then
            XLog.Error("[Buff_8032064] 缺少湍流子弹，子弹ID:" .. missileId .. "，请检查8032子弹编辑器导出")
            return
        end
        local posX, posY, posZ = proxy:GetNpcPositionOptimise(npcUUID)
        -- 预警和伤害使用相同的出生点计算与中心目标，均保持水平朝向黑洞。
        -- 预警由独立帧事件提前触发，不延迟或补发伤害；技能被中断后不会产生新的伤害子弹。
        local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, missileId, posX, posY, posZ, centerX, posY, centerZ, proxy:GetBuffLevel())
        if not success then
            XLog.Error("[Buff_8032064] 朝中央黑洞发射湍流子弹失败，发射ID8032002，子弹ID:" .. missileId)
        end
    end
end

return BuffScript
