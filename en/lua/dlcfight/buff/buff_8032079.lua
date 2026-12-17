--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032079 : XBuffBase
local XBuffScript8032079 = XDlcScriptManager.RegBuffScript(8032079, "XBuffScript8032079", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local WARNING_MISSILE_ID = 8032065
local POSITION_LAUNCH_ID = 8032002
local WARNING_HEIGHT_OFFSET = 2.5
-- 与Buff_8032064共用场地中轴后侧原点和世界-Z朝向，不读取玩家位置。
local STREAM_ORIGIN_X = 1681.66
local STREAM_ORIGIN_Z = 1718
local STREAM_TARGET_Z = 1683.07

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
---@return nil
function XBuffScript8032079:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    -- 仅在首次添加时生成，接管控制权时不重复发射警戒子弹。
    if isGainControl then
        return
    end
    local proxy = self._proxy
    local npcUUID = self._uuid
    if not proxy:CheckNpc(npcUUID) or proxy:IsNpcDead(npcUUID) then
        return
    end
    if not proxy:GetMissileTemplateTags(WARNING_MISSILE_ID) then
        XLog.Error("[Buff_8032079] 缺少警戒子弹8032065，请重载并生成8032子弹配置")
        return
    end

    -- 与湍流伤害8032040保持同X/Z原点和世界-Z朝向，预警生成高度偏移改为2.5米（比上一版降低5.5米）。
    -- 子弹8032065保留非贴地与特效Y轴180度旋转，用位置偏移补偿Main节点旋转后的位移；Buff结束不销毁警戒。
    local _, posY = proxy:GetNpcPositionOptimise(npcUUID)
    local launchY = posY + WARNING_HEIGHT_OFFSET
    local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, WARNING_MISSILE_ID, STREAM_ORIGIN_X, launchY, STREAM_ORIGIN_Z, STREAM_ORIGIN_X, launchY, STREAM_TARGET_Z, proxy:GetBuffLevel())
    if not success then
        XLog.Error("[Buff_8032079] 湍流警戒发射失败，请检查发射8032002和子弹8032065")
    end
end

return XBuffScript8032079
