local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv2_1 大节点（恒定1级，不读GetBuffLevel）：每次获得/消耗1层【大颂奏】获得伤害上限提升10%，持续20s，最高叠加3层
--检测=属性49(CustomEnergyGroup2)能量变化监听，获得/消耗都触发（delta≠0），与技能ID完全解耦（2026-10-13 用户定的设计原则）
--叠层=同名buff实例堆叠（GetBuffStacks=数实例，Limit=3表侧封顶）；⭐整体刷新（2026-10-13 用户定稿，非独立计时）：
--每次触发全清后按新层数重挂，所有实例同寿命、同倒计时
--10581269=lv9_1C进战初始化标记：标记在场期间的大颂奏变动不触发本节点（用户定：进战送的1层不吃LV2效果）
---@class XBuffScript10581201 : XBuffBase
local XBuffScript10581201 = XDlcScriptManager.RegBuffScript(10581201, "XBuffScript10581201", Base)

local GrandSongAttrib = ENpcAttrib.CustomEnergyGroup2 --大颂奏（属性49）
local DmgCapBuff = 10581261   --[待配表] 伤害上限+10%/层（属性77 DmgLimitP param2=1000，Duration=20s，Limit=3，DyingRemove=0，无图标）
local InitMarkBuff = 10581269 --[待配表] lv9_1C进战初始化标记（Duration=2s，在场期间本节点不触发）
local LivMod2 = 10580005      --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local MaxStacks = 3           --最高叠加3层

function XBuffScript10581201:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, GrandSongAttrib)
end

-- 大颂奏变动（获得delta>0 / 消耗delta<0 都算）→ 每变动1层叠1层伤害上限，整体刷新
function XBuffScript10581201:OnNpcEnergyChange(npcUUID, attribId, delta)
    Base.OnNpcEnergyChange(self, npcUUID, attribId, delta)

    if npcUUID ~= self._uuid or attribId ~= GrandSongAttrib or delta == 0 then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    --lv9_1C进战初始化赠送的大颂奏不触发本节点
    if self._proxy:CheckBuffByKind(self._uuid, InitMarkBuff) then
        --XLog.Warning("[天赋树Debug] Mod2 lv2_1 初始化标记在场，跳过: delta =", delta)
        return
    end

    local oldStacks = self._proxy:GetBuffStacks(self._uuid, DmgCapBuff) or 0
    local newStacks = math.min(MaxStacks, oldStacks + math.abs(delta))
    --整体刷新：全清再按新层数重挂（满3层时纯刷新时长）
    self._proxy:RemoveBuffByKindAndCount(self._uuid, DmgCapBuff, 0)
    self._proxy:ApplyMagic(self._uuid, self._uuid, DmgCapBuff, 1, 0, newStacks)
    --XLog.Warning("[天赋树Debug] Mod2 lv2_1 大颂奏变动: delta =", delta, ", 伤害上限层数 =", oldStacks, "->", newStacks, "（整体刷新20s）")
end

return XBuffScript10581201
