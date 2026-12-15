--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8032079 : XBuffBase
local XBuffScript8032079 = XDlcScriptManager.RegBuffScript(8032079, "XBuffScript8032079", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local WARNING_MISSILE_ID = 8032065
local POSITION_LAUNCH_ID = 8032002
-- 与 Buff_8032064 中湍流伤害的水平目标一致，不使用目标玩家的位置。
local CENTER_X = 1679.66
local CENTER_Z = 1683.07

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

    -- 使用与湍流伤害8032040相同的出生点计算，保持水平朝向中央黑洞。
    -- Buff 自身结束不销毁警戒；显示时长由子弹8032065配置控制。
    local posX, posY, posZ = proxy:GetNpcPositionOptimise(npcUUID)
    local success = proxy:LaunchMissileFromPosToPosOptimise(npcUUID, POSITION_LAUNCH_ID, WARNING_MISSILE_ID, posX, posY, posZ, CENTER_X, posY, CENTER_Z, proxy:GetBuffLevel())
    if not success then
        XLog.Error("[Buff_8032079] 湍流警戒发射失败，请检查发射8032002和子弹8032065")
    end
end

return XBuffScript8032079
