local Base = require("Buff/BuffBase/XBuffBase")

--[天赋树] Mod2 lv7_1B 小节点（1~5级）：释放极限技时获得3层【奥义蓄能】，且额外获得40/80/120/160/200点奥义值
--触发=CastActionBefore（动作1053060=极限技，事件SkillActionId=动作ID；⚠️勿与技能ID 105860 混淆）+ isAbort守卫
--蓄能=10581266 ApplyMagic第6参count=3（GetBuffStacks数实例，Limit=3表侧封顶）
--奥义值=属性41，修改属性值 10581255（固定值差值40|80|120|160|200分级，level=天赋级）
--注：极限技通常霸体不可断，isAbort守卫基本不会拦到；真被打断则不获得（不白嫖）
---@class XBuffScript10581207 : XBuffBase
local XBuffScript10581207 = XDlcScriptManager.RegBuffScript(10581207, "XBuffScript10581207", Base)

local UltChargeBuff = 10581266     --[待配表] 奥义蓄能（lv7_1大节点的蓄能buff，本节点+3层）
local UltEnergyMagic = 10581255    --[待配表] 奥义值（修改属性值 41|40|80|120|160|200 分级）
local LimitAction = 1053060        --极限技动作（事件SkillActionId=动作ID）
local ChargeCount = 3              --每次+3层
local LivMod2 = 10580005           --第二风格标记buff（Mod2激活守卫：测试桩不分形态全量挂天赋，必须拦）
local MaxTalentLevel = 5

function XBuffScript10581207:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)

    self._proxy:RegisterEvent(EWorldEvent.NpcCastActionBefore)
end

function XBuffScript10581207:OnNpcCastActionBeforeEvent(skillId, launcherId, targetId, targetSceneObjId, isAbort)
    Base.OnNpcCastActionBeforeEvent(self, skillId, launcherId, targetId, targetSceneObjId, isAbort)

    if launcherId ~= self._uuid or isAbort then
        return
    end
    if skillId ~= LimitAction then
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

    self._proxy:ApplyMagic(self._uuid, self._uuid, UltChargeBuff, 1, 0, ChargeCount)
    self._proxy:ApplyMagic(self._uuid, self._uuid, UltEnergyMagic, level)
    --XLog.Warning("[天赋树Debug] Mod2 lv7_1B 极限技: 奥义蓄能+", ChargeCount, "，奥义值+", level * 40)
end

return XBuffScript10581207
