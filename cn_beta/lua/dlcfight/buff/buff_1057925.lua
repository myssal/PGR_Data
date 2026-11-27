local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript1057925 : XBuffBase
local XBuffScript1057925 = XDlcScriptManager.RegBuffScript(1057925, "XBuffScript1057925", Base)

local VulnerabilityMagicId = 1057926

-- 按子弹实际来源动作判定，避免延迟命中时角色已经切换动作。
-- 纳入剑盾/盾斧各主动技能及强化派生的伤害子弹；特效、护盾等辅助子弹不触发。
-- 普攻、超解、必杀及追击不纳入此天赋。
local SkillHitMissiles = {
    [1057010] = { [10571002] = true }, -- 一技能
    [1057011] = { [10571102] = true }, -- 一技能派生
    [1052075] = { [10521002] = true }, -- 强化一技能
    [1057012] = { [10571202] = true, [10571206] = true }, -- 剑盾二技能：耀雷风暴
    [1057032] = { [10573202] = true, [10573203] = true }, -- 剑盾二技能派生：疾雷重劈
    [1057013] = { [10571302] = true, [10571303] = true, [10579107] = true }, -- 剑盾变盾斧及弹刀成功派生
    [1057014] = { [10571402] = true, [10571403] = true }, -- 盾斧变剑盾
    [1057029] = { [10572902] = true }, -- 盾斧一技能：龙车持续攻击
    [1057077] = { [10572902] = true }, -- 盾斧一技能：龙车追加持续攻击
    [1057078] = { [10573302] = true, [10573303] = true }, -- 盾斧一技能：龙车收尾
    [1057079] = { [10577903] = true, [10577904] = true }, -- 盾斧二技能
    [1057080] = { [10577814] = true, [10577815] = true }, -- 盾斧二技能派生
    [1057081] = { [10578102] = true, [10578106] = true }, -- 剑盾二技能特殊强化
    [1057082] = { [10578202] = true, [10578203] = true }, -- 剑盾二技能特殊强化派生
}

function XBuffScript1057925:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.MissileHit)
end

function XBuffScript1057925:OnMissileHitEvent(missileUUID, targetNpcUUID, launcherNpcUUID)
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

return XBuffScript1057925
