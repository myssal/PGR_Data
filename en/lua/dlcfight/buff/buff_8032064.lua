--v6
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
-- 黑洞和初始吸附仍使用此固定世界坐标，不随湍流的中轴布局改变。
local CENTER_X = 1679.66
local CENTER_Y = 507.5902
local CENTER_Z = 1683.07
-- 两侧边墙X内沿1657.341786与1705.978214的中线；后侧内沿Z=1719.0582135，原点留在墙内。
local STREAM_ORIGIN_X = 1681.66
local STREAM_ORIGIN_Z = 1718
-- 以原伤害轴向包围范围中点Z=1693反转180度，保留原50米范围，不把湍流翻到场地外。
local STREAM_DAMAGE_ORIGIN_Z = 1668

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
        local _, posY = proxy:GetNpcPositionOptimise(npcUUID)
        local streamOriginZ = STREAM_ORIGIN_Z
        local streamTargetZ = centerZ
        if buffId == STREAM_BUFF_ID then
            streamOriginZ = STREAM_DAMAGE_ORIGIN_Z
            streamTargetZ = STREAM_ORIGIN_Z
        end
        -- 伤害沿世界+Z展开，与预警网格由窄到宽的方向一致；旧预警分支仍保持原发射方向。
        -- 保留原高度、半径、夹角和触发时机；预警不延迟或补发伤害，技能被中断后不生成新的伤害子弹。
        local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, missileId, STREAM_ORIGIN_X, posY, streamOriginZ, STREAM_ORIGIN_X, posY, streamTargetZ, proxy:GetBuffLevel())
        if not success then
            XLog.Error("[Buff_8032064] 固定中轴湍流发射失败，发射ID8032002，子弹ID:" .. missileId)
        end
    end
end

return BuffScript
