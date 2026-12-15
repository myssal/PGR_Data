local Base = require("Buff/BuffBase/XBuffBase")
local Vector3 = XMain.IsClient and CS.UnityEngine.Vector3 or CS.HaruMath.Vector3

---@class XBuffScript8031041 : XBuffBase
local XBuffScript8031041 = XDlcScriptManager.RegBuffScript(8031041, "XBuffScript8031041", Base)

local SUMMON_NPC_ID = 8039
local SUMMON_RADIUS = 10
local SUMMON_INTERVAL = 2
local MAX_SUMMONED_NPCS = 5

function XBuffScript8031041:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- Control transfer should not restart an existing buff's countdown.
    if not isGainControl then
        self._summonElapsed = 0
    end
end

-- Count living 8039 NPCs in the entire level, not just this buff's children.
function XBuffScript8031041:CountSummonedNpcs()
    local count = 0
    for _, uuid in ipairs(self._proxy:GetNpcList() or {}) do
        if self._proxy:CheckNpc(uuid) and not self._proxy:IsNpcDead(uuid) then
            local template = self._proxy:GetNpcTemplate(uuid)
            if template and template.Id == SUMMON_NPC_ID then
                count = count + 1
                if count >= MAX_SUMMONED_NPCS then
                    return count
                end
            end
        end
    end
    return count
end

function XBuffScript8031041:Update(dt)
    Base.Update(self, dt)
    if not dt or dt <= 0 then
        return
    end

    self._summonElapsed = (self._summonElapsed or 0) + dt
    if self._summonElapsed < SUMMON_INTERVAL then
        return
    end
    self._summonElapsed = self._summonElapsed % SUMMON_INTERVAL

    -- Keep polling while capped so a removed 8039 frees a slot later.
    if not self._proxy:CheckNpc(self._uuid) or self._proxy:IsNpcDead(self._uuid)
            or self:CountSummonedNpcs() >= MAX_SUMMONED_NPCS then
        return
    end

    self:SummonNpc()
end

function XBuffScript8031041:SummonNpc()
    -- Prefer the current player threat target; fall back to an active player.
    local playerUUID = self._proxy:GetMaxThreatNpc(self._uuid)
    if not playerUUID or playerUUID == 0
            or not self._proxy:CheckNpc(playerUUID)
            or not self._proxy:IsPlayerNpc(playerUUID) then
        playerUUID = nil
        for _, uuid in ipairs(self._proxy:GetPlayerNpcList(false) or {}) do
            if uuid ~= self._uuid and self._proxy:CheckNpc(uuid) then
                playerUUID = uuid
                break
            end
        end
    end

    if not playerUUID then
        return
    end

    local playerPosition = self._proxy:GetNpcPosition(playerUUID)
    if not playerPosition then
        return
    end

    -- Sample a uniform angle on the horizontal circle around the player.
    local angle = self._proxy:RandomFloat(0, 2 * math.pi)
    local position = Vector3(
            playerPosition.x + SUMMON_RADIUS * math.cos(angle),
            playerPosition.y,
            playerPosition.z + SUMMON_RADIUS * math.sin(angle)
    )

    local rotation = self._proxy:GetNpcRotation(self._uuid)
    local camp = self._proxy:GetNpcCamp(self._uuid)

    -- Parent the new NPC to the holder for control transfer and cleanup.
    self._proxy:GenerateNpcForParent(self._uuid, SUMMON_NPC_ID, camp, position, rotation)
end

return XBuffScript8031041
