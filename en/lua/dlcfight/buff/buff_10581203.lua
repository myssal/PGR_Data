local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv2_1B 小节点（1~5级）：每次消耗1层【大颂奏】，技能4【赤染棘冠】CD -2/4/6/8/10s
--检测=属性49(CustomEnergyGroup2)能量变化监听，仅消耗（delta<0）触发，与技能ID解耦
--技能4赤染棘冠=动作1053034/技能组105806（2026-10-13 用户拍板：⚠️与直觉相反，105807是技能3长夜祈光组）
--减CD走「修改技能组当前CD」magic 10581252：G=105806，I=-2|-4|-6|-8|-10分级，level=天赋级
--初始化标记10581269只挡"获得"，消耗不受其影响（进战赠送后无消耗路径），无需守卫
---@class XBuffScript10581203 : XBuffBase
local XBuffScript10581203 = XDlcScriptManager.RegBuffScript(10581203, "XBuffScript10581203", Base)

local GrandSongAttrib = ENpcAttrib.CustomEnergyGroup2 --大颂奏（属性49）
local ReduceCdMagic = 10581252  --[待配表] 修改技能组当前CD：G=技能组105806（赤染棘冠组），I=-2|-4|-6|-8|-10分级
local LivMod2 = 10580005        --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local MaxTalentLevel = 5

function XBuffScript10581203:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, GrandSongAttrib)
end

-- 消耗大颂奏（delta<0）→ 每层减一次技能4 CD（多层变动按层数倍触发，用户定稿）
function XBuffScript10581203:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= GrandSongAttrib or delta >= 0 then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    local level = self._proxy:GetBuffLevel() or 0
    level = math.min(math.max(level, 0), MaxTalentLevel)
    if level <= 0 then
        return
    end

    local times = math.abs(delta)
    for i = 1, times do
        self._proxy:ApplyMagic(self._uuid, self._uuid, ReduceCdMagic, level)
    end
    --XLog.Warning("[天赋树Debug] Mod2 lv2_1B 消耗大颂奏: delta =", delta, ", 技能4 CD -", level * 2, "s ×", times, "次")
end

return XBuffScript10581203
