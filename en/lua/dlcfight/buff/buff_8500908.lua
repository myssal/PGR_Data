--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8500908 : XBuffBase
local XBuffScript8500908 = XDlcScriptManager.RegBuffScript(8500908, "XBuffScript8500908", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local PreActivate = EHaru2PTState.PreActivate

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local PT_ACTIVE_BUFF_KIND = 7000215
local PT_REWARD_MAGIC_ID = 7000095
local PT_REWARD_LEVEL = 1

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number
function XBuffScript8500908:Update(dt)
    Base.Update(self, dt)
    local uuid = self._uuid
    if self._proxy:IsNpcDead(uuid) or self._proxy:CheckBuffByKind(uuid, PT_ACTIVE_BUFF_KIND) then
        return
    end
    if uuid == self._proxy:GetLocalPlayerSelfNpcId()
        and (self._proxy:Haru2IsPTActive() or self._proxy:Haru2GetPTState() == PreActivate) then
        return
    end
    -- 每层是一笔5000PT击杀收益；缓存随指挥官保存，不依赖来源怪物继续存在。
    local rewardCount = self._proxy:GetBuffStacks(uuid, self._buffId)
    if rewardCount > 0 then
        self._proxy:RemoveBuffByKindAndCount(uuid, self._buffId, 0)
        self._proxy:ApplyMagic(uuid, uuid, PT_REWARD_MAGIC_ID, PT_REWARD_LEVEL, 0, rewardCount)
    end
end

return XBuffScript8500908
