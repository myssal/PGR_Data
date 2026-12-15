local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv4_2A 小节点（Shared）：释放【黄道恩典】或【纯挚宣誓】后，暴击伤害+10%/级，持续15s（表侧终值，白板原文7%/级）
---@class XBuffScript10531208 : XBuffBase
local XBuffScript10531208 = XDlcScriptManager.RegBuffScript(10531208, "XBuffScript10531208", Base)

local CritDamageBuff = 10531255        --暴伤+10%×level持续15s（AddBuff→buff10531255，效果magic 1053125500=属性7分级10~50，表侧已配）
local Skill2Ids = {                    --技能2及其派生（对齐角色脚本 _skill20Id/_skill21Id）
    [1053020] = true,                  --黄道恩典
    [1053021] = true,                  --纯挚宣誓
}
local MaxTalentLevel = 5

--[已废弃-待review] Init 缓存 _talentLevel 已废弃（2026-11-18：断线重连后buff走DeserializeScript+GainControl，不跑Init，缓存值=nil会在事件里崩）：
--function XBuffScript10531208:Init()
--    Base.Init(self)
--
--    local talentLevel = self._proxy:GetBuffLevel() or 0
--    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
--end

--[断线重连兼容] 天赋等级事件里现读（不依赖Init缓存；GetBuffLevel读buff实例等级，重连后由快照恢复，随时有效），106101714 同法
function XBuffScript10531208:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

function XBuffScript10531208:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
end

-- 释放黄道恩典/纯挚宣誓后获得暴伤buff（重复释放刷新）
function XBuffScript10531208:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or not Skill2Ids[skillId] then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, CritDamageBuff, talentLevel)
    --XLog.Warning("[天赋树Debug] lv4_2A 触发: skillId =", skillId, ", 挂暴伤buff CritDamageBuff =", CritDamageBuff, ", talentLevel =", talentLevel)
end

return XBuffScript10531208
