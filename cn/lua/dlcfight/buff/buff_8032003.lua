local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8032003 : XBuffBase
local XBuffScript8032003 = XDlcScriptManager.RegBuffScript(8032003, "XBuffScript8032003", Base)

local MISSILE_ID = 8032003

function XBuffScript8032003:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 只在 Buff 首次添加时清理；控制权切换不重复触发。
    if isGainControl then
        return
    end

    -- 遍历场上 Actor 快照，避免销毁子弹时修改正在遍历的活动列表。
    local actors = self._proxy.Level:GetActorListCopy()
    for i = 0, actors.Count - 1 do
        local actor = actors[i].Actor
        if actor and actor.ActorType == CS.StatusSyncFight.EActorType.Missile
                and actor.Template and actor.Template.Id == MISSILE_ID then
            -- 子弹配置 ID 只用于筛选；销毁接口需要运行时 UUID。
            self._proxy:DestroyMissileByUUID(actor.UUID)
        end
    end
end

return XBuffScript8032003
