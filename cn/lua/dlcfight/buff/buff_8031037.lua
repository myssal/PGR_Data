local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8031037 : XBuffBase
local XBuffScript8031037 = XDlcScriptManager.RegBuffScript(8031037, "XBuffScript8031037", Base)

function XBuffScript8031037:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在本机主控玩家初次获得 Buff 时换人，避免服务端或其他玩家客户端重复执行。
    if isGainControl or not XMain.IsClient or not self._proxy:CheckNpc(self._uuid)
            or not self._proxy:IsPlayerNpc(self._uuid)
            or self._uuid ~= self._proxy:GetLocalPlayerNpcId() then
        return
    end

    -- 依次选择换人栏中的存活队友；只有一名角色时不执行换人。
    local targetUUID = 0
    for _, key in ipairs({ ENpcOperationKey.SwitchNpc1, ENpcOperationKey.SwitchNpc2 }) do
        local uuid = self._proxy:GetCharByKey(key)
        if uuid and uuid ~= 0 and uuid ~= self._uuid
                and self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            targetUUID = uuid
            break
        end
    end

    if targetUUID == 0 then
        return
    end

    local position = self._proxy:GetNpcPosition(self._uuid)
    if not position then
        return
    end

    -- 玩法强制换人仍须通过队伍与换人锁校验；失败时不改变当前角色。
    local context = self._proxy:StartGameplaySwitchChar(targetUUID)
    if not context then
        return
    end
    if context.OutNpcUUID ~= self._uuid or context.InNpcUUID ~= targetUUID then
        self._proxy:AbortSwitchChar(context)
        return
    end

    -- 旧角色保持在场上；新角色在旧角色位置入场，不额外触发登场技能。
    context.ActualOutState = ECharState.Stay
    context.ActualSwitchType = ECharSwitchType.Normal
    context.ExpectedSwitchInType = ECharSwitchInType.Move
    context.ActualSwitchInType = ECharSwitchInType.Move
    context.ActualInPosition = position
    self._proxy:ExecSwitchChar(context, 0.1)
end

return XBuffScript8031037
