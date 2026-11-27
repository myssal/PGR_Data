local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] lv9_1C 小节点（Mod1，1~5级）：苍色穹壁等效强化长夜 + 圣光祈祷攻击更强
--①苍色穹壁（动作1053041）释放 → 无条件全队挂圣光祈祷10531274（等效强化长夜祈光）
--  ⚠️不需要也不消耗武装标记（2026-10-14 局测用户纠正：苍色的治疗直接触发所有强化长夜效果，
--  且不占用技能3的长夜强化）——每次苍色穹壁都触发
--②圣光祈祷10531274落buff事件（caster=自己）→ 给同一目标挂攻击额外buff 10531277（+3%/级），level=天赋等级（事件里现读）
--  对任何来源的圣光祈祷都生效（长夜祈光触发的也吃，原文"圣光祈祷的攻击力提升效果更强"不限定来源）
---@class XBuffScript10531221 : XBuffBase
local XBuffScript10531221 = XDlcScriptManager.RegBuffScript(10531221, "XBuffScript10531221", Base)

local LivMod1 = 10535001              --第一风格标记buff（对齐角色脚本 _LivMod1；本节点Mod1专属）
local DomeAction = 1053041            --苍色穹壁动作（事件SkillActionId=动作ID）
--local ArmedMarkBuff = 10531273      --[已废弃-待review] 2026-10-14 局测纠正：苍色穹壁等效不再需要武装标记，常量停用
local HolyPrayerBuff = 10531274       --圣光祈祷（lv9_1/lv9_1C挂出，落buff即信号）
local ExtraAtkBuff = 10531277         --[已配表] 圣光祈祷·攻击额外（属性1 param3=300|600|900|1200|1500，Duration=8s，DyingRemove=0，无图标）

function XBuffScript10531221:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 苍色穹壁释放（CastActionAfter≈释放瞬间）→ 有武装标记则全队挂圣光祈祷（不消耗标记）
function XBuffScript10531221:OnNpcCastActionAfterEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionAfterEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end

    if skillId ~= DomeAction then
        return
    end

    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        --XLog.Warning("[天赋树Debug] lv9_1C 苍色穹壁，但非第一风格，跳过: skillId =", skillId)
        return
    end

    --2026-10-14 局测纠正：去掉武装标记守卫——苍色穹壁无条件等效强化长夜（用户原话：苍色的治疗应该可以直接触发所有强化长夜的效果）

    XLog.Warning("[天赋树Debug] lv9_1C 苍色穹壁等效强化长夜：全队挂圣光祈祷（不消耗标记）")
    self:TeamHolyPrayer()
end

-- 圣光祈祷落到任何玩家身上（含自己/队友，caster=自己）→ 同步挂攻击额外
function XBuffScript10531221:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    if buffId ~= HolyPrayerBuff or casterNpcUUID ~= self._uuid then
        return
    end

    --Mod1激活守卫（测试桩不分形态全量挂天赋，必须拦）
    if not self._proxy:CheckBuffByKind(self._uuid, LivMod1) then
        return
    end

    local level = self._proxy:GetBuffLevel()
    --XLog.Warning("[天赋树Debug] lv9_1C 签收圣光祈祷，挂攻击额外: npcUUID =", npcUUID, "level =", level)
    self._proxy:ApplyMagic(self._uuid, npcUUID, ExtraAtkBuff, level)
end

-- 全队存活玩家（含自己）挂圣光祈祷（与Buff_10531218.TeamHolyPrayer同构，LV7三件套同款复制模式）
function XBuffScript10531221:TeamHolyPrayer()
    self:ApplyHolyPrayer(self._uuid)
    for _, uuid in ipairs(self._proxy:GetPlayerNpcList()) do
        if uuid and uuid ~= 0 and uuid ~= self._uuid
            and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            self:ApplyHolyPrayer(uuid)
            --XLog.Warning("[天赋树Debug] lv9_1C 圣光祈祷命中队友: uuid =", uuid)
        end
    end
end

--[天赋树] 强制重建式挂法（2026-11-12）：先删后挂，保证每次触发都是全新实例、NpcAddBuff必发
--背景与机制见 Buff_10531218.ApplyHolyPrayer 头注，两边保持同构
function XBuffScript10531221:ApplyHolyPrayer(uuid)
    if self._proxy:CheckBuffByKind(uuid, HolyPrayerBuff) then
        self._proxy:RemoveBuff(uuid, HolyPrayerBuff)
    end
    self._proxy:ApplyMagic(self._uuid, uuid, HolyPrayerBuff, 1)
end

return XBuffScript10531221
