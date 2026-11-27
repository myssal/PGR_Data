local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv9_1B 小节点（1~5级）：【裁决印记】引爆的伤害时额外提供1层【颂奏层数】，且提升本次引爆伤害20/40/60/80/100%
--两个钩子都滤引爆伤害magic 10581259（=引爆子弹10581117的携带效果，只有引爆才用它，天然纯净）：
--  ①+1层颂奏：OnNpcDamageEvent命中即寄加层标记10531262（Char_1053统一入账；⭐极昼中会按存量规则丢弃——极昼期间不可累计颂奏）
--    每次引爆伤害命中寄1次（AOE多只怪独立引爆=各自+1层，用户定稿）
--  ②引爆增伤：ChangeDamageBeforeCalc按ContextId上下文增伤 10581258（ChangeDamageAdditive 70|2000|4000|6000|8000|10000分级）
--⭐lv9_1C的概率引爆同源同magicId，也吃本节点的+层/增伤（2026-10-13已告知用户的联动）
---@class XBuffScript10581210 : XBuffBase
local XBuffScript10581210 = XDlcScriptManager.RegBuffScript(10581210, "XBuffScript10581210", Base)

local DetonateDamageMagic = 10581259   --[待配表] 引爆伤害magic（复105302062参数，子弹10581117携带）
local BoostDamageMagic = 10581258      --[待配表] 引爆增伤（ChangeDamageAdditive 70|2000|4000|6000|8000|10000分级）
local TalentSongAddMarkBuff = 10531262 --[存量] 天赋加层标记（Char_1053签收入账；极昼中丢弃）
local LivMod2 = 10580005           --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local MaxTalentLevel = 5

function XBuffScript10581210:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcDamage)
    self._proxy:RegisterEvent(EWorldEvent.NpcChangeDamageBeforeCalc)
end

-- ①引爆伤害命中 → 寄+1层颂奏标记
function XBuffScript10581210:OnNpcDamageEvent(launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)
    Base.OnNpcDamageEvent(self, launcherId, targetId, magicId, kind, physicalDamage, elementDamage, elementType, realDamage, isCritical, skillActionId, magicTags, customValue, partId)

    if launcherId ~= self._uuid or magicId ~= DetonateDamageMagic then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, TalentSongAddMarkBuff, 1)
    --XLog.Warning("[天赋树Debug] Mod2 lv9_1B 引爆命中: target =", targetId, "，寄+1层颂奏标记")
end

-- ②引爆伤害结算前 → 上下文增伤（level=天赋级，事件里现读）
function XBuffScript10581210:ChangeDamageBeforeCalc(eventArgs)
    Base.ChangeDamageBeforeCalc(self, eventArgs)

    --[镜像端Debug] 临时排查镜像端增伤不生效：验证事件到达+uuid懒取结果（联机回归后删）
    if eventArgs and eventArgs.Id == DetonateDamageMagic then
        XLog.Warning("[镜像端Debug] lv9_1B 事件到达: _uuid =", self._uuid, ", Launcher =", eventArgs.Launcher, ", Id =", eventArgs.Id, ", GetBuffLevel =", self._proxy:GetBuffLevel())
    end

    if not eventArgs or eventArgs.Launcher ~= self._uuid then
        return
    end

    --Mod2激活守卫
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod2) then
        return
    end

    if eventArgs.Id ~= DetonateDamageMagic then
        return
    end

    local level = self._proxy:GetBuffLevel() or 0
    level = math.min(math.max(level, 0), MaxTalentLevel)
    if level <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, BoostDamageMagic, level, eventArgs.ContextId, 1)
    --XLog.Warning("[天赋树Debug] Mod2 lv9_1B 引爆增伤生效: 档位 =", level, "（+20%/级）")
end

return XBuffScript10581210
