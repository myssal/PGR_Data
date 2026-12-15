--v1
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript1052905 : XBuffBase
local XBuffScript1052905 = XDlcScriptManager.RegBuffScript(1052905, "XBuffScript1052905", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local SWORD_SHIELD_FORM_BUFF_ID = 105217
local SWORD_DASH_DERIVATION_BUFF_ID = 1052834
local JUMP_SLASH_DERIVATION_BUFF_ID = 1052835

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XBuffScript1052905:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId) --创建buff事件
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    -- 只接收持有者当前剑盾形态的强化派生，其他角色的标记不改变本人的技能组。
    if npcUUID ~= self._uuid or buffId ~= SWORD_DASH_DERIVATION_BUFF_ID and buffId ~= JUMP_SLASH_DERIVATION_BUFF_ID then
        return
    end
    if not self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
        return
    end
    if buffId == SWORD_DASH_DERIVATION_BUFF_ID then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105717)
    end

    if buffId == JUMP_SLASH_DERIVATION_BUFF_ID then
        self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105718)
    end
end

---@param casterNpcUUID number
---@param npcUUID number
---@param buffId number
---@param buffKinds table
---@param buffUUId number
function XBuffScript1052905:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId) --删除buff事件
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if npcUUID ~= self._uuid then
        return
    end
    if buffId == SWORD_DASH_DERIVATION_BUFF_ID then
        if self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
            if not self._proxy:CheckNpcCurrentAction(self._uuid, 1057081) or not self._proxy:CheckBuffByKind(self._uuid, JUMP_SLASH_DERIVATION_BUFF_ID) then
                self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105704)
            end
        end
    end

    if buffId == JUMP_SLASH_DERIVATION_BUFF_ID then
        if self._proxy:CheckBuffByKind(self._uuid, SWORD_SHIELD_FORM_BUFF_ID) then
            self._proxy:SetSkillGroup(self._uuid, ENpcOperationKey.Ball2, 105704)
        end
    end
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
---@return nil
function XBuffScript1052905:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff) --注册添加buff事件
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff) --注册移除buff事件
end

return XBuffScript1052905
