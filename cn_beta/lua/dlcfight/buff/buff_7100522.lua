-- 【三级接入预留】掉落比例单位为百分比；二、三级暂沿用一级，待设计修改。
-- 当前掉包仍是空事件占位，以下配置不会自行生成能量包，也不是掉落概率。
local UT_PACKAGE_PERCENT_BY_LEVEL = { [1] = 50, [2] = 50, [3] = 50 }
local Base = require("Buff/BuffBase/XBuffBase")

local XBuffScript7100522 = XDlcScriptManager.RegBuffScript(7100522, "XBuffScript7100522", Base)

-- UT超杀击杀或UT斩杀敌人后掉落50%UT能量包。
-- 当前仅保留死亡事件占位，不执行条件判断，也不生成能量包。

function XBuffScript7100522:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcDie)
end

function XBuffScript7100522:OnNpcDieEvent(npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
    magicId, deathType, deathId, rebootType, rebootId)
    Base.OnNpcDieEvent(self, npcUUID, npcPlaceId, npcKind, isPlayer, killerUUID,
        magicId, deathType, deathId, rebootType, rebootId)

    -- 占位：后续判断UT超杀/UT斩杀归属后，按实际等级读取UT_PACKAGE_PERCENT_BY_LEVEL。
    -- 尚未接正式掉包接口，不因死亡事件到达就给奖励。
end

function XBuffScript7100522:Terminate()
    self._proxy:UnregisterEvent(EWorldEvent.NpcDie)
    Base.Terminate(self)
end

return XBuffScript7100522
