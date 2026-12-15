local Base = require("Common/XFightBase")
local SkillConfig = require("TempSkillConfigs/SkillConfig_8052")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
--local SkillForMonster = require("TempSkillConfigs/SkillConfigsForMonster")
---2.0黑幕关白龙
---@class XChar3506 : XRelinkMonsterBase
local XChar3506 = XDlcScriptManager.RegCharScript(3506, "XChar3506", Base)

function XChar3506:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 初始化韧性OD系统
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
    self._proxy:SetNpcOverDriveActive(self._uuid, true)
end

function XChar3506:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
end

function XChar3506:OnNpcBrokenBefore(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    self._proxy:ApplyMagic(self._uuid,self._uuid,8020007,1)
    XLog.Warning("[Char_3506] OnNpcBrokenBefore launcher=" .. tostring(launcherUUID) .. ", target=" .. tostring(targetUUID) .. ", magicId=" .. tostring(magicId))
end

function XChar3506:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    XLog.Warning("[Char_3506] OnNpcBrokenAfter launcher=" .. tostring(launcherUUID) .. ", target=" .. tostring(targetUUID) .. ", magicId=" .. tostring(magicId))
end

function XChar3506:OnNpcRecoverBrokenBefore(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    XLog.Warning("[Char_3506] OnNpcRecoverBrokenBefore target=" .. tostring(targetUUID))
end

function XChar3506:OnNpcRecoverBrokenAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    XLog.Warning("[Char_3506] OnNpcRecoverBrokenAfter target=" .. tostring(targetUUID))
end

return XChar3506
