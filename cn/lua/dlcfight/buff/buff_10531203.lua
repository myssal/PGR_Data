local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv2_1B 小节点（Mod1）：进入【极昼形态】后，治疗增幅+20%/级，持续10s
---@class XBuffScript10531203 : XBuffBase
local XBuffScript10531203 = XDlcScriptManager.RegBuffScript(10531203, "XBuffScript10531203", Base)

local LivMod1 = 10535001               --第一风格标记buff（形态替换节点门槛，对齐角色脚本_LivMod1）
local CoreStateBuff = 105305002        --极昼形态标记buff
local HealAmpMagic = 10531253          --修改属性加成（治疗增幅+20%/级，持续10s）
local MaxTalentLevel = 5

--[已废弃-待review] Init 缓存 _talentLevel 已废弃（2026-11-18：断线重连后buff走DeserializeScript+GainControl，不跑Init，缓存值=nil会在事件里崩）：
--function XBuffScript10531203:Init()
--    Base.Init(self)
--
--    local talentLevel = self._proxy:GetBuffLevel() or 0
--    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
--end

--[断线重连兼容] 天赋等级事件里现读（不依赖Init缓存；GetBuffLevel读buff实例等级，重连后由快照恢复，随时有效），106101714 同法
function XBuffScript10531203:GetCurrentTalentLevel()
    local talentLevel = self._proxy:GetBuffLevel() or 0
    return math.min(math.max(talentLevel, 0), MaxTalentLevel)
end

function XBuffScript10531203:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 进入极昼形态时，按天赋等级获得10s治疗增幅
function XBuffScript10531203:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= CoreStateBuff then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        return
    end

    local talentLevel = self:GetCurrentTalentLevel()
    if talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, HealAmpMagic, talentLevel)
end

return XBuffScript10531203
