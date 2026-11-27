-- 9021白毛、极昼教学伙伴共用的轻量AI；不运行玩家输入或自行释放大招。
local Base = require("Common/XFightBase")
local TutorialConfig = require("Level/LevelConfig/RelinkTutorial9021Config")
local Partner = XClass(Base, "XRelinkTutorialPartner")

-- 初始化对应单位的普攻连段与循环间隔；NPC身份与框架事件仍由XFightBase初始化。
function Partner:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._cfg = TutorialConfig.New()
    self._attackTime = 0
    self._attackAction = self._cfg.Action.PartnerAttack
    self._attackCombo = self._cfg.PartnerAttackCombos[self._proxy:GetNpcTemplate(self._uuid).Id]
    self._attackIndex = 1
end

-- 入场动作完整结束后循环普攻连段；大招及FC合演由关卡暂停AI，进入领域后恢复循环。
function Partner:Update(dt)
    if dt <= 0 then return end
    if not self._proxy:CheckLevelMemoryInt(self._cfg.Memory.PartnerAI)
        or self._proxy:GetLevelMemoryInt(self._cfg.Memory.PartnerAI) ~= 1 then
        self._attackIndex, self._attackTime = 1, 0
        return
    end
    local boss = self._proxy:GetLevelMemoryInt(self._cfg.Memory.Boss)
    if boss <= 0 or self._proxy:IsNpcDead(boss) then return end
    for _, action in ipairs({ self._cfg.Action.PartnerEntry, self._cfg.Action.PartnerEntryFinish,
        self._cfg.Action.HealerEntry }) do
        if self._proxy:CheckNpcCurrentAction(self._uuid, action) then return end
    end
    if not self._proxy:CheckNpcCurActionIsDone(self._uuid) then return end
    if self._attackIndex == 1 then
        self._attackTime = self._attackTime + dt
        if self._attackTime < self._cfg.PartnerAttackInterval then return end
    end
    if self._proxy:CastSkillActionToNpcNotCheck(self._uuid, self._attackCombo[self._attackIndex], boss, 0, 0) then
        self._attackTime = 0
        self._attackIndex = self._attackIndex % #self._attackCombo + 1
    end
end

return Partner
