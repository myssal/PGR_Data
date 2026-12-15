local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv9_1A 小节点（Mod1，1~5级）：【圣光祈祷】额外+6%/级的伤害上限
--信号=圣光祈祷10531274落buff事件（caster=丽芙自己）→ 给同一目标挂伤害上限buff 10531275，level=天赋等级（事件里现读）
--属性77=DmgLimitP：技能伤害上限×(1+p/10000)（XFightNumeric.cs:941 SkillDamageLimit），攻击方属性；
--基础值为0故走param2固定值，600=6%（lv1~5=6%/12%/18%/24%/30%）
---@class XBuffScript10531219 : XBuffBase
local XBuffScript10531219 = XDlcScriptManager.RegBuffScript(10531219, "XBuffScript10531219", Base)

local HolyPrayerBuff = 10531274       --圣光祈祷（lv9_1/lv9_1C挂出，落buff即信号）
local DmgLimitBuff = 10531275         --[已配表] 圣光祈祷·伤害上限（属性77 param2=600|1200|1800|2400|3000，Duration=8s，DyingRemove=0，无图标）
local LivMod1 = 10535001              --第一风格标记buff（Mod1激活守卫：测试桩不分形态全量挂天赋，必须拦）

function XBuffScript10531219:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 圣光祈祷落到任何玩家身上（含自己/队友，caster=自己）→ 同步挂伤害上限
function XBuffScript10531219:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if buffId ~= HolyPrayerBuff or casterNpcUUID ~= self._uuid then
        return
    end

    --Mod1激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        return
    end

    local level = self._proxy:GetBuffLevel()
    XLog.Warning("[天赋树Debug] lv9_1A 签收圣光祈祷，挂伤害上限: npcUUID =", npcUUID, "level =", level)
    self._proxy:ApplyMagic(self._uuid, npcUUID, DmgLimitBuff, level)
end

return XBuffScript10531219
