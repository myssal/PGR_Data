local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv2_1A 小节点（1~5级）：每次获得1层【大颂奏】，技能3【长夜祈光】CD -1/2/3/4/5s
--检测=属性49(CustomEnergyGroup2)能量变化监听，仅获得（delta>0）触发，与技能ID解耦
--技能3长夜祈光=动作1053040/技能组105807（2026-10-13 用户拍板：与Mod1对称都是sk4H组，⚠️不是105806）
--减CD走「修改技能组当前CD」magic 10581251：G=105807，I=-1|-2|-3|-4|-5分级，level=天赋级
--10581269=lv9_1C进战初始化标记：标记在场期间的获得不触发（用户定：进战送的1层不吃LV2效果）
---@class XBuffScript10581202 : XBuffBase
local XBuffScript10581202 = XDlcScriptManager.RegBuffScript(10581202, "XBuffScript10581202", Base)

local GrandSongAttrib = ENpcAttrib.CustomEnergyGroup2 --大颂奏（属性49）
local ReduceCdMagic = 10581251  --[待配表] 修改技能组当前CD：G=技能组105807（长夜祈光组），I=-1|-2|-3|-4|-5分级
local InitMarkBuff = 10581269   --[待配表] lv9_1C进战初始化标记（在场期间本节点不触发）
local LivMod2 = 10580005        --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local MaxTalentLevel = 5

function XBuffScript10581202:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, GrandSongAttrib)
end

-- 获得大颂奏（delta>0）→ 每层减一次技能3 CD（多层变动按层数倍触发，用户定稿）
function XBuffScript10581202:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= GrandSongAttrib or delta <= 0 then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    if self._proxy:CheckBuffByKind(self._uuid, InitMarkBuff) then
        --XLog.Warning("[天赋树Debug] Mod2 lv2_1A 初始化标记在场，跳过: delta =", delta)
        return
    end

    --等级事件里现读（等级会变的场景不只在Init缓存）
    local level = self._proxy:GetBuffLevel() or 0
    level = math.min(math.max(level, 0), MaxTalentLevel)
    if level <= 0 then
        return
    end

    for i = 1, delta do
        self._proxy:ApplyMagic(self._uuid, self._uuid, ReduceCdMagic, level)
    end
    --XLog.Warning("[天赋树Debug] Mod2 lv2_1A 获得大颂奏: delta =", delta, ", 技能3 CD -", level, "s ×", delta, "次")
end

return XBuffScript10581202
