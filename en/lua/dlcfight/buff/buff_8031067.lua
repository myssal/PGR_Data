--v0
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8031067 : XBuffBase
local XBuffScript8031067 = XDlcScriptManager.RegBuffScript(8031067, "XBuffScript8031067", Base)

--------------------------------------------------------------------_G常量缓存--------------------------------------------------------------------
local Npc = CS.StatusSyncFight.EActorType.Npc

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local TWIN_NPC_ID = 8036
local PARTNER_NPC_ID = 8037
local PARTNER_MALE_NPC_ID = 8049
local PARTNER_FEMALE_NPC_ID = 8050
local PARTNER_ALTERNATE_NPC_ID = 8065
local MISSING_TWIN_MAGIC_ID = 8031068

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---从首次更新开始检查；初始化阶段不执行添加Buff的Magic。
---@param dt number
---@return nil
function XBuffScript8031067:Update(dt)
    Base.Update(self, dt)
    local proxy = self._proxy
    local npcUUID = self._uuid
    if proxy:GetBuffStacks(npcUUID, MISSING_TWIN_MAGIC_ID) > 0 then
        return
    end

    local hasTwin = false
    local hasPartner = false
    -- 直接遍历关卡当前Actor，避免每帧调用GetNpcList创建全量Lua表或缓存已移除的单位。
    local enumerator = proxy.Level:GetActors():GetEnumerator()
    while enumerator:MoveNext() do
        local actor = enumerator.Current
        if actor.ActorType == Npc and actor.Active then
            local actorUUID = actor.UUID
            local template = proxy:GetNpcTemplate(actorUUID)
            local templateId = template.Id
            if (templateId == TWIN_NPC_ID or templateId == PARTNER_NPC_ID or templateId == PARTNER_MALE_NPC_ID or templateId == PARTNER_FEMALE_NPC_ID or templateId == PARTNER_ALTERNATE_NPC_ID) and not proxy:IsNpcDead(actorUUID) then
                if templateId == TWIN_NPC_ID then
                    hasTwin = true
                else
                    hasPartner = true
                end
                if hasTwin and hasPartner then
                    break
                end
            end
        end
    end
    enumerator:Dispose()

    if not hasTwin or not hasPartner then
        -- 先结束遍历再添加；8031068按现有Cover配置移除本Buff，由原生Update占用保护延后完成回收。
        proxy:ApplyMagic(npcUUID, npcUUID, MISSING_TWIN_MAGIC_ID, 1)
    end
end

return XBuffScript8031067
