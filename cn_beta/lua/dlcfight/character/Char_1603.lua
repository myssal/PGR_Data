local Base = require("Character/FightCharBase/XDlcPartnerBase")
local TutorialPartner = require("Character/Common/XRelinkTutorialPartner")
local SkillConfig = require("TempSkillConfigs/SkillConfig_8052")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")

---复用原丽芙极昼教学AI，9021按阶段普攻，大招由关卡串联。
---@class XChar1603 : XDlcPartnerBase
local XChar1603 = XDlcScriptManager.RegCharScript(1603, "XChar1603", Base)

---在读配置前的脚本配置
function XChar1603:PartnerScriptConfigBeforeReadConfig()
    self.partnerId = 1603 --设置
end

-- 仅在9021接入新教学伙伴配置，其他关卡继续使用原伙伴初始化。
function XChar1603:ScriptInit(isGainControl)
    self._isTutorial9021 = self._proxy:GetCurrentLevelId() == 9021
    if self._isTutorial9021 then
        TutorialPartner.ScriptInit(self, isGainControl)
        self._attackAction = self._cfg.Action.HealerAttack
    else
        Base.ScriptInit(self, isGainControl)
    end
end

-- 9021按关卡许可朝白龙普攻，不自行释放大招；其他关卡保留原伙伴AI更新。
function XChar1603:Update(dt)
    if self._isTutorial9021 then
        TutorialPartner.Update(self, dt)
    else
        Base.Update(self, dt)
    end
end

return XChar1603