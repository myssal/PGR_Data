--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8510907 : XBuffBase
local XBuffScript8510907 = XDlcScriptManager.RegBuffScript(8510907, "XBuffScript8510907", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local PreActivate = EHaru2PTState.PreActivate

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_ACTIVE_BUFF_KIND = 7000215
local PT_REWARD_MAGIC_ID = 7000095
local PT_REWARD_LEVEL = 3

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8510907:Update(dt)
    Base.Update(self, dt)
    local uuid = self._uuid
    if self._proxy:IsNpcDead(uuid) or self._proxy:CheckBuffByKind(uuid, PT_ACTIVE_BUFF_KIND) then
        return
    end
    if uuid == self._proxy:GetLocalPlayerSelfNpcId()
        and (self._proxy:Haru2IsPTActive() or self._proxy:Haru2GetPTState() == PreActivate) then
        return
    end

    -- 每层代表一次破球。在发放前消费当前批次，奖励跟随指挥官。
    local rewardCount = self._proxy:GetBuffStacks(uuid, self._buffId)
    if rewardCount > 0 then
        self._proxy:RemoveBuffByKindAndCount(uuid, self._buffId, 0)
        self._proxy:ApplyMagic(uuid, uuid, PT_REWARD_MAGIC_ID, PT_REWARD_LEVEL, 0, rewardCount)
    end
end

return XBuffScript8510907
