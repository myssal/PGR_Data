local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv2_1 大节点（Mod1）：进入【极昼形态】后，技能3【长夜祈光】CD-10s
--大节点无等级成长，恒定1级
---@class XBuffScript10531201 : XBuffBase
local XBuffScript10531201 = XDlcScriptManager.RegBuffScript(10531201, "XBuffScript10531201", Base)

local LivMod1 = 10535001               --第一风格标记buff（形态替换节点门槛，对齐角色脚本_LivMod1）
local CoreStateBuff = 105305002        --极昼形态标记buff
local Skill3CdReduceMagic = 10531251   --修改技能组当前CD（技能3，-10s）

function XBuffScript10531201:Init()
    Base.Init(self)
end

function XBuffScript10531201:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 进入极昼形态时减技能3当前CD（大节点恒定1级）
function XBuffScript10531201:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if npcUUID ~= self._uuid or buffId ~= CoreStateBuff then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, Skill3CdReduceMagic, 1)
end

return XBuffScript10531201
