local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1052922 : XBuffBase
local XBuffScript1052922 = XDlcScriptManager.RegBuffScript(1052922, "XBuffScript1052922", Base)

local VulnerabilityMagicId = 1052923

-- 按子弹实际来源动作判定，避免延迟命中时角色已经切换动作。
-- 只纳入一、三技能的攻击子弹；二技能嘲讽及特效、护盾等辅助子弹不触发。
local SkillHitMissiles = {
    [1052010] = { [10521002] = true }, -- 一技能
    [1052011] = { [10521102] = true }, -- 一技能派生
    [1052075] = { [10521002] = true }, -- 强化一技能
    [1052013] = { [10521302] = true, [10521303] = true, [10521305] = true }, -- 剑盾变盾斧
    [1052014] = { [10521402] = true, [10521403] = true }, -- 盾斧变剑盾
}

function XBuffScript1052922:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
end

function XBuffScript1052922:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
    Base.OnMissileHitEvent(self, missileUUID, targetNpcUUID, launcherNpcUUID)
    if launcherNpcUUID ~= self._uuid or not targetNpcUUID or targetNpcUUID == 0
        or targetNpcUUID == self._uuid then
        return
    end
    if not self._proxy:CheckNpc(targetNpcUUID)
        or self._proxy:CompareNpcCamp(self._uuid, targetNpcUUID) then
        return
    end

    local found, actionId = self._proxy:GetMissileActionId(missileUUID)
    local allowedMissiles = found and SkillHitMissiles[actionId]
    if not allowedMissiles then
        return
    end
    local hasMissile, missileId = self._proxy:MissileUUIDToTemplateId(missileUUID)
    if not hasMissile or not allowedMissiles[missileId] then
        return
    end

    -- 每次有效命中添加一层，多段可以叠层；三层上限和持续/刷新策略由 Buff 表控制。
    -- 效果每层固定 2%，不随天赋等级变化。满层仍调用 AddBuff，以保留表配置的刷新行为。
    self._proxy:ApplyMagic(self._uuid, targetNpcUUID, VulnerabilityMagicId, 1)
end

return XBuffScript1052922
