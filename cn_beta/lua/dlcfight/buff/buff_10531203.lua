local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv2_1B 小节点（Mod1）：进入【极昼形态】后，治疗增幅+20%/级，持续10s
---@class XBuffScript10531203 : XBuffBase
local XBuffScript10531203 = XDlcScriptManager.RegBuffScript(10531203, "XBuffScript10531203", Base)

local LivMod1 = 10535001               --第一风格标记buff（形态替换节点门槛，对齐角色脚本_LivMod1）
local CoreStateBuff = 105305002        --极昼形态标记buff
local HealAmpMagic = 10531253          --修改属性加成（治疗增幅+20%/级，持续10s）
local MaxTalentLevel = 5

function XBuffScript10531203:Init()
    Base.Init(self)

    local talentLevel = self._proxy:GetBuffLevel() or 0
    self._talentLevel = math.min(math.max(talentLevel, 0), MaxTalentLevel)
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

    if self._talentLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, HealAmpMagic, self._talentLevel)
end

return XBuffScript10531203
