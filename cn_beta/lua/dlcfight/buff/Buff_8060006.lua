--v1
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8060006 : XBuffBase
---@field magicId number 自身获得加成的Magic ID
---@field magicLevel number 词条Buff等级
---@field hasLevel boolean 是否已成功获取词条Buff等级
local XBuffScript8060006 = XDlcScriptManager.RegBuffScript(8060006, "XBuffScript8060006", Base)
--效果说明：使用治疗Magic治疗其他玩家后，给自己加攻击B区加成。
---@return nil
function XBuffScript8060006:Ctor()
    self.magicId=8060007
end

---@param isGainControl boolean 是否接管控制权
---@return nil
function XBuffScript8060006:ScriptInit(isGainControl)
    Base.ScriptInit(self,isGainControl)
    self.magicLevel=1 -- 初始占位，触发加成前必须成功获取实际等级。
    self.hasLevel=false
end

---@param dt number 帧间隔，单位秒
---@return nil
function XBuffScript8060006:Update(dt)
    Base.Update(self, dt)
    if self.hasLevel==false then
        self.hasLevel,self.magicLevel=self._proxy:TryQueryBuffLevel(self._uuid,8060006)--获取自身的BUFF等级
    end
end
--region EventCallBack
---@return nil
function XBuffScript8060006:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    -- 本地治疗结算和跨端治疗通知均派发此事件。
    self._proxy:RegisterEvent(EWorldEvent.NpcCure)
end

---@param launcherId number 治疗发起者UUID
---@param targetId number 治疗目标UUID
---@param magicId number 治疗Magic ID
---@param kind number 治疗类型
---@param value number 公式治疗量，包含溢出部分
---@param skillActionId number 来源技能ID
---@return nil
function XBuffScript8060006:OnNpcCureEvent(launcherId, targetId, magicId, kind, value, skillActionId)
    Base.OnNpcCureEvent(self, launcherId, targetId, magicId, kind, value, skillActionId)
    if launcherId ~= self._uuid or targetId == self._uuid or magicId <= 0 or value <= 0 then
        return
    end

    local launcherPlayerId = self._proxy:GetPlayerIdByNpc(launcherId)
    local targetPlayerId = self._proxy:GetPlayerIdByNpc(targetId)
    if launcherPlayerId <= 0 or targetPlayerId <= 0 or launcherPlayerId == targetPlayerId then
        return
    end

    -- 首次治疗可能早于Update，触发时补查等级，避免按占位等级发放加成。
    if not self.hasLevel then
        self.hasLevel, self.magicLevel = self._proxy:TryQueryBuffLevel(self._uuid, 8060006)
    end
    if not self.hasLevel or self.magicLevel <= 0 then
        return
    end

    self._proxy:ApplyMagic(self._uuid, self._uuid, self.magicId, self.magicLevel)
end
--endregion

---@param eventType number
---@param eventArgs userdata
---@return nil
function XBuffScript8060006:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)
end

---@return nil
function XBuffScript8060006:Terminate()
    Base.Terminate(self)
end

return XBuffScript8060006
