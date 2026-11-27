local Base = require("Common/XFightBase")
local SkillConfig = require("TempSkillConfigs/SkillConfig_8052")
local EGameplayTag = require("Enum/XGameplayTag")
local GameplayTag = require("Tools/GameplayTag/GameplayTag")
--local SkillForMonster = require("TempSkillConfigs/SkillConfigsForMonster")
---2.0黑幕关无人机
---@class XChar3505 : XRelinkMonsterBase
local XChar3505 = XDlcScriptManager.RegCharScript(3505, "XChar3505", Base)

function XChar3505:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 初始化韧性OD系统
    self._proxy:SetNpcBreakGaugeActive(self._uuid, true)
    self._proxy:SetNpcOverDriveActive(self._uuid, true)
end

function XChar3505:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcBrokenAfter)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenBefore)
    self._proxy:RegisterEvent(EWorldEvent.NpcRecoverBrokenAfter)
end

function XChar3505:OnNpcBrokenBefore(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    self._proxy:ApplyMagic(self._uuid,self._uuid,8020007,1)
    XLog.Warning("[Char_3505] OnNpcBrokenBefore launcher=" .. tostring(launcherUUID) .. ", target=" .. tostring(targetUUID) .. ", magicId=" .. tostring(magicId))
end

function XChar3505:OnNpcBrokenAfter(launcherUUID, targetUUID, magicId)
    if targetUUID ~= self._uuid then
        return
    end
    XLog.Warning("[Char_3505] OnNpcBrokenAfter launcher=" .. tostring(launcherUUID) .. ", target=" .. tostring(targetUUID) .. ", magicId=" .. tostring(magicId))
end

function XChar3505:OnNpcRecoverBrokenBefore(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    XLog.Warning("[Char_3505] OnNpcRecoverBrokenBefore target=" .. tostring(targetUUID))
end

function XChar3505:OnNpcRecoverBrokenAfter(targetUUID)
    if targetUUID ~= self._uuid then
        return
    end
    XLog.Warning("[Char_3505] OnNpcRecoverBrokenAfter target=" .. tostring(targetUUID))
end

return XChar3505
