--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031024 : XBuffBase
local XBuffScript8031024 = XDlcScriptManager.RegBuffScript(8031024, "XBuffScript8031024", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DEFAULT_SUMMON_NPC_ID = 8037
local FEMALE_01_SUMMON_NPC_ID = 8049
local MALE_02_SUMMON_NPC_ID = 8050
local FEMALE_02_SUMMON_NPC_ID = 8065
local FEMALE_01_MODEL_ID = "Com1ChieffMd01001SG"
local MALE_02_MODEL_ID = "Com1ChiefmMd02001SG"
local FEMALE_02_MODEL_ID = "Com1ChieffMd02001SG"
local FEMALE_03_MODEL_ID = "Com1ChieffMd03001SG"
-- 100108 的 PB1 (1699.63, 425.729, 6756.24951) 加原偏移 (49.12, 6.27, 74.35) 换算为固定世界坐标。
local SUMMON_POSITION_X = 1748.75
local SUMMON_POSITION_Y = 431.999
local SUMMON_POSITION_Z = 6830.59951

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function XBuffScript8031024:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    local proxy = self._proxy
    -- 只在 Buff 初次添加时召唤，控制权转移不会重复生成。
    if isGainControl or not proxy:CheckNpc(self._uuid) then
        return
    end

    -- 初版及第三套男指挥官模型默认召唤8037；第三套女模型与初版女模型共同使用8049，其他映射不变。
    local summonNpcId = DEFAULT_SUMMON_NPC_ID
    if CS.StatusSyncFight.XFightConfig.IsClient then
        local playerUUID = proxy:GetLocalPlayerSelfNpcId()
        local playerNpc = proxy.Level:GetActor(playerUUID)
        if playerNpc then
            local rlNpc = playerNpc.RLNpc
            if rlNpc then
                local modelId = rlNpc.ModelId
                if modelId == FEMALE_01_MODEL_ID or modelId == FEMALE_03_MODEL_ID then
                    summonNpcId = FEMALE_01_SUMMON_NPC_ID
                elseif modelId == MALE_02_MODEL_ID then
                    summonNpcId = MALE_02_SUMMON_NPC_ID
                elseif modelId == FEMALE_02_MODEL_ID then
                    summonNpcId = FEMALE_02_SUMMON_NPC_ID
                end
            end
        end
    end

    local rotationX, rotationY, rotationZ = proxy:GetNpcRotationOptimise(self._uuid)
    local camp = proxy:GetNpcCamp(self._uuid)

    -- 召唤单位挂到 Buff 持有者名下，继承阵营和朝向；固定出生位置不随持有者移动或旋转。
    proxy:GenerateNpcForParentOptimise(self._uuid, summonNpcId, camp, SUMMON_POSITION_X, SUMMON_POSITION_Y, SUMMON_POSITION_Z, rotationX, rotationY, rotationZ)
end

return XBuffScript8031024
