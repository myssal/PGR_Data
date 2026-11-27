local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv9_1B 小节点（Mod1，1~5级）：强化【长夜祈光】额外提供持续治疗dot
--信号=圣光祈祷10531274落buff事件（caster=丽芙自己）→ 给同一目标挂持续治疗buff 10531276，level=天赋等级（事件里现读）
--10531276结构照抄援助治疗dot（1053080011）：Duration=5 + TriggerInterval=1 + TriggerMagic=10531260，
--TriggerMagic继承buff等级（C# XBuffComponent.cs:1337 ApplyBuffActivateMagic(..., buff.Lv, ...) 实锤）
--→ 每跳治疗=治疗Relink 10531260的J列分级值=极昼最大生命1%/级（lv1~5=每秒1%/2%/3%/4%/5%，共5跳）
---@class XBuffScript10531220 : XBuffBase
local XBuffScript10531220 = XDlcScriptManager.RegBuffScript(10531220, "XBuffScript10531220", Base)

local HolyPrayerBuff = 10531274       --圣光祈祷（lv9_1/lv9_1C挂出，落buff即信号）
local HotBuff = 10531276              --[已配表] 强化长夜·持续治疗（Duration=5，TriggerInterval=1，TriggerMagic=10531260，DyingRemove=1，无图标）
local LivMod1 = 10535001              --第一风格标记buff（Mod1激活守卫：测试桩不分形态全量挂天赋，必须拦）

function XBuffScript10531220:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    --self._proxy:RegisterEvent(EWorldEvent.NpcCure)   --[天赋树Debug] 临时探针：追查50点dot来源（已查明=GM默认lv1非bug，2026-10-14提交前注释）
end

--[天赋树Debug] 临时探针：打印丽芙受到的每一笔治疗的来源（magicId/value+乘区拆解），查完删；2026-10-14 提交前整段注释
--[[
function XBuffScript10531220:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)

    if targetId ~= self._uuid then
        return
    end

    --乘区拆解：治疗量 = maxHP × J[级]万分比 × (1+HealAmpP/万) × (1+HealTakenAmpP/万)
    local _, hotLv = self._proxy:TryQueryBuffLevel(self._uuid, HotBuff)
    local launcher = (launcherId and launcherId ~= 0) and launcherId or self._uuid
    XLog.Warning("[天赋树Debug] lv9_1B 治疗来源: magicId =", magicId, ", value =", value,
        ", launcherId =", launcherId, ", skillActionId =", skillActionId,
        ", HotBuff在场 =", self._proxy:CheckBuffByKind(self._uuid, HotBuff),
        ", HotLv =", hotLv,
        ", maxHP =", self._proxy:GetNpcAttribMaxValue(self._uuid, 0),
        ", HealAmpP83 =", self._proxy:GetNpcAttribValue(launcher, 83),
        ", HealTakenAmpP150 =", self._proxy:GetNpcAttribValue(self._uuid, 150))
end
--]]

-- 圣光祈祷落到任何玩家身上（含自己/队友，caster=自己）→ 同步挂持续治疗
function XBuffScript10531220:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if buffId ~= HolyPrayerBuff or casterNpcUUID ~= self._uuid then
        return
    end

    --Mod1激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        return
    end

    local level = self._proxy:GetBuffLevel()
    --XLog.Warning("[天赋树Debug] lv9_1B 签收圣光祈祷，挂持续治疗: npcUUID =", npcUUID, "level =", level)
    self._proxy:ApplyMagic(self._uuid, npcUUID, HotBuff, level)
end

return XBuffScript10531220
