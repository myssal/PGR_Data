--v3
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript8039001 : XBuffBase
local BuffScript = XDlcScriptManager.RegBuffScript(8039001, "XBuffScript8039001", Base)

--------------------------------------------------------------------常量定义--------------------------------------------------------------------
local DEFAULT_PART_ID = 0
local HARD_LOCK_TYPE = 2 -- ELockTargetType.HardLock
local FORCE_LOCK_TYPE = 3 -- ELockTargetType.ForceLock

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
---@param isGainControl boolean
function BuffScript:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 一次性请求由玩家控制端执行；服务端、镜像端和控制权接管不重新锁定。
    if isGainControl or not XMain.IsClient then
        return
    end

    local proxy = self._proxy
    local playerUUID = self._uuid
    local localPlayerUUID = proxy:GetLocalPlayerNpcId()
    if localPlayerUUID == 0 then
        return
    end
    if playerUUID ~= localPlayerUUID then
        XLog.Error("[Buff8039001] 触发目标错误：Buff应由Boss施加给本机玩家。持有者：", playerUUID, "，本机玩家：", localPlayerUUID, "，施加者：", self._casterUUID)
        return
    end
    if not proxy:CheckNpc(playerUUID) or proxy:IsNpcDead(playerUUID) then
        return
    end

    -- 持有者是执行锁定的玩家，施加者才是需要被锁定的Boss。
    local bossUUID = self._casterUUID
    if bossUUID == 0 or bossUUID == playerUUID or not proxy:CheckNpc(bossUUID) then
        XLog.Error("[Buff8039001] 锁定目标无效：请保留Boss作为Magic来源。玩家：", playerUUID, "，施加者：", bossUUID)
        return
    end
    if proxy:IsNpcDead(bossUUID) then
        return
    end

    -- 第一个返回值是锁定点UID，第二个才是目标所属NPC的运行时UUID。
    local targetUID, targetUUID = proxy:GetLockTarget()
    local lockTargetType = proxy:GetCurLockTargetType()
    if lockTargetType == FORCE_LOCK_TYPE or targetUUID == bossUUID and lockTargetType == HARD_LOCK_TYPE then
        return
    end

    -- 已软锁到Boss时，直接使用真实锁定点，与玩家按锁定键的切换方式一致。
    if targetUUID == bossUUID then
        proxy:SetHardLock(playerUUID, targetUID)
    else
        -- 无部位表的NPC才使用0号部位；有配置时优先默认部位或唯一部位。
        local npcTemplate = proxy:GetNpcTemplate(bossUUID)
        local partTables = CS.StatusSyncFight.XPartConfig.GetPartTables(npcTemplate.Id)
        local partId = DEFAULT_PART_ID
        if partTables then
            local foundPart = false
            local partCount = partTables.Count
            local enumerator = partTables:GetEnumerator()
            while enumerator:MoveNext() do
                local partTemplate = enumerator.Current.Value
                if partTemplate.IsDefault or partCount == 1 then
                    partId = partTemplate.PartId
                    foundPart = true
                    break
                end
            end
            enumerator:Dispose()

            -- 多部位NPC没有默认部位时，只接受实际存在的0号部位，不猜测编号。
            if not foundPart and not partTables:ContainsKey(DEFAULT_PART_ID) then
                XLog.Error("[Buff8039001] 无法确定锁定部位：目标未配置默认部位、并非单部位且没有0号部位。玩家：", playerUUID, "，Boss：", bossUUID, "，单位ID：", npcTemplate.Id)
                return
            end
        end
        proxy:SetHardLockToPart(playerUUID, bossUUID, partId)
    end

    -- 只请求一次普通硬锁；不取消其他锁定限制，也不在玩家取消后持续重锁。
    local _, lockedUUID = proxy:GetLockTarget()
    local lockedType = proxy:GetCurLockTargetType()
    if lockedUUID ~= bossUUID or lockedType ~= HARD_LOCK_TYPE and lockedType ~= FORCE_LOCK_TYPE then
        XLog.Error("[Buff8039001] 普通硬锁请求未生效。玩家：", playerUUID, "，Boss：", bossUUID, "，当前目标：", lockedUUID, "，锁定类型：", lockedType, "。请检查目标索敌点及锁定变化回调。")
    end
end

return BuffScript
