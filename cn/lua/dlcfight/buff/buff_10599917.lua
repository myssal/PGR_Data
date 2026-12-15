--v2
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript10599917 : XBuffBase
---@field _ending boolean 是否结束
---@field _paying boolean 是否正在结算追加召唤费用
---@field _needsRestoreCleanup boolean 是否等待重连资源清理
---@field _needsInitialDance boolean 首次初始化是否等待处理当前鞭舞
---@field _spawnRetryAt number|false 下一次重试需要的累计扣能
---@field _spawnRejects table|false 本次落点筛选原因
local Buff = XDlcScriptManager.RegBuffScript(10599917, "XBuffScript10599917", Base)
local AnchorKey, ActiveKey, SpentKey, ReadyKey = 10599982, 10599983, 10599984, 10599985
local MainKey = 10599986
-- 由Char_1059注册和写入；恢复分身会话时不依赖已被GainControl清掉的形态Buff。
local WHIP_DANCE_STATE_KEY = 10599988
local SESSION_KEY = 10599980
local NPC_KEY = 10599981
local RECONNECT_MISSILES = { [10591212] = true, [10591213] = true, [10591214] = true, [10591215] = true, [10591216] = true, [10591221] = true }
local SYNC_KEYS = { AnchorKey, ActiveKey, SpentKey, ReadyKey, MainKey }
local Energy = ENpcAttrib.CustomEnergyGroup1
local FreeSpawnDistance = 3.5
local SpawnDistance, SpawnAngleRange, SpawnRetries = 5, 30, 12
local SelfFallbackDistance, SelfFallbackDirections = 2, 24
local SpawnExtents = { x = 0.25, y = 2, z = 0.25 }
local BoundaryClearance, SpawnRetryEnergy = 0.2, 10
local FootprintDirections = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 },
    { 0.7071, 0.7071 }, { -0.7071, 0.7071 }, { 0.7071, -0.7071 }, { -0.7071, -0.7071 } }

local function IsPosition(pos)
    if not pos then return false end
    for _, key in ipairs({ "x", "y", "z" }) do
        local value = pos[key]
        if type(value) ~= "number" or value ~= value or math.abs(value) == math.huge then return false end
    end
    return true
end

local function HorizontalDistanceSq(a, b)
    return (a.x - b.x) ^ 2 + (a.z - b.z) ^ 2
end

function Buff:ReadInt(key)
    local found, value = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, key)
    return found and value or 0
end

function Buff:WriteInt(key, value)
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, key, value)
end

---@param isGainControl boolean
function Buff:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    self._ending, self._paying = false, false
    self._spawnRetryAt, self._spawnRejects = false, false
    self._needsRestoreCleanup = isGainControl
    self._needsInitialDance = false
    for _, key in ipairs(SYNC_KEYS) do
        self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, key)
    end
    -- 重获控制不走初次赠送；待所有组件恢复完毕后结束旧分身并保留累计。
    if not isGainControl and self:ReadInt(ReadyKey) == 0 then
        self:WriteInt(ReadyKey, 1)
        self._needsInitialDance = self._proxy:CheckBuffByKind(self._uuid, 10590005)
    end
end

function Buff:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcRemoveBuff, self._uuid)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcDie, self._uuid)
    self._proxy:RegisterEvent(EWorldEvent.MissileCreate)
    self._proxy:RegisterNpcEnergyChangeEventByAttrib(self._uuid, Energy)
end

function Buff:BeginDance()
    if self._ending or self._needsRestoreCleanup or self:ReadInt(ActiveKey) == 1 then return end
    self:WriteInt(ActiveKey, 1)
    self:WriteInt(SpentKey, 0)
    self._spawnRetryAt = false
    if self._proxy:GetNpcAttribValue(self._uuid, Energy) >= 25 then self:Summon(false) end
end

function Buff:OnNpcAddBuffEvent(caster, target, buffId, kinds, runtimeId)
    Base.OnNpcAddBuffEvent(self, caster, target, buffId, kinds, runtimeId)
    if target == self._uuid and buffId == 10590005 then self:BeginDance() end
end

function Buff:OnNpcRemoveBuffEvent(caster, target, buffId, kinds, runtimeId)
    Base.OnNpcRemoveBuffEvent(self, caster, target, buffId, kinds, runtimeId)
    if not self._needsRestoreCleanup and target == self._uuid and buffId == 10590005 then
        -- 本体退出只结束计数，已付费的最后一只仍完成自己的Buff寿命。
        self:WriteInt(ActiveKey, 0)
        self:WriteInt(SpentKey, 0)
        self._spawnRetryAt = false
    end
end

function Buff:OnNpcEnergyChange(npcId, attribId, delta)
    Base.OnNpcEnergyChange(self, npcId, attribId, delta)
    if self._ending or self._needsRestoreCleanup or self._paying or npcId ~= self._uuid or attribId ~= Energy
        or delta >= 0 or self:ReadInt(ActiveKey) ~= 1
        or not self._proxy:CheckNpcCurrentAction(self._uuid, 1059012) then return end
    -- 每次实际扣能独立累计；正向回能不抵消，追加召唤费用由_paying排除。
    self:WriteInt(SpentKey, self:ReadInt(SpentKey) - delta)
    -- 在扣能回调立即结算费用，防止同帧退出形态先清空达到50的末次请求。
    if self:ReadInt(SpentKey) >= 50 and self:ReadInt(AnchorKey) == 0
        and (not self._spawnRetryAt or self:ReadInt(SpentKey) >= self._spawnRetryAt)
        and self._proxy:GetNpcAttribValue(self._uuid, Energy) >= 25 then
        if self:Summon(true) then self:WriteInt(SpentKey, self:ReadInt(SpentKey) - 50) end
    end
end

function Buff:RejectPaidSpawn(reason)
    self._spawnRejects = self._spawnRejects or {}
    self._spawnRejects[reason] = (self._spawnRejects[reason] or 0) + 1
end

function Buff:GetSpawnFailureSummary()
    local reasons = {}
    for reason, count in pairs(self._spawnRejects or {}) do
        reasons[#reasons + 1] = reason .. "=" .. count
    end
    table.sort(reasons)
    return table.concat(reasons, "，")
end

-- 正常点保留半米导航余量；边界兜底用实际地面/空气墙检查，避免重复吃掉导航烘焙的边缘余量。
function Buff:ValidatePaidSpawn(owner, point, target, side, rightX, rightZ, boundary)
    local nav = self._proxy.Level.NavMesh
    if not nav or not nav.IsValid then return self:RejectPaidSpawn("导航未加载") end
    if not IsPosition(point) then return self:RejectPaidSpawn("候选坐标无效") end
    local found, pos = nav:FindNearestPointOnNavMesh(point, SpawnExtents)
    if not found or not IsPosition(pos) then return self:RejectPaidSpawn("导航点查询失败") end
    if HorizontalDistanceSq(pos, point) > 0.25 ^ 2 or math.abs(pos.y - point.y) > 2 then
        return self:RejectPaidSpawn("导航修正过远或不同高度")
    end
    if target then
        local dx, dz = pos.x - target.x, pos.z - target.z
        if side * (dx * rightX + dz * rightZ) <= 0.01
            or dx * dx + dz * dz < 4.75 ^ 2 or dx * dx + dz * dz > 5.25 ^ 2 then
            return self:RejectPaidSpawn("不满足另一侧5米规则")
        end
    end
    local clearance = boundary and BoundaryClearance or 0.5
    local ground, distance = self._proxy:GetGroundDist(pos, 0.5)
    if not ground or distance > 0.25 then return self:RejectPaidSpawn("脚下无近地面") end
    if owner:CheckObstacleToPoint(1, pos) then return self:RejectPaidSpawn("本体到落点穿空气墙") end
    if self._proxy:CheckSphereObstacle(self._uuid, { x = pos.x, y = pos.y + 1, z = pos.z }, clearance) then
        return self:RejectPaidSpawn("落点贴空气墙")
    end
    for _, direction in ipairs(FootprintDirections) do
        local probe = { x = pos.x + direction[1] * clearance, y = pos.y, z = pos.z + direction[2] * clearance }
        if boundary then
            -- 导航中心已有效；周边只需真实地面承托，不要求整圈仍在内缩后的导航面。
            local supported, gap = self._proxy:GetGroundDist(probe, 0.5)
            if not supported or gap > 0.25 then return self:RejectPaidSpawn("边界脚边无地面") end
        else
            local onMesh, around = nav:FindNearestPointOnNavMesh(probe, { x = 0.1, y = 0.5, z = 0.1 })
            if not onMesh or not IsPosition(around) or HorizontalDistanceSq(probe, around) > 0.02 ^ 2
                or math.abs(around.y - pos.y) > 0.5 then return self:RejectPaidSpawn("正常点半米导航余量不足") end
        end
    end
    local startFound, start = nav:FindNearestPointOnNavMesh(owner.Position, { x = 1, y = 3, z = 1 })
    if not startFound or not IsPosition(start) or HorizontalDistanceSq(start, owner.Position) > 1 then
        return self:RejectPaidSpawn("本体不在有效导航附近")
    end
    self._spawnPath = self._spawnPath or CS.System.Collections.Generic.List(CS.UnityEngine.Vector3)()
    local status = nav:FindPath(0.5, 0.05, SpawnExtents, start, pos, self._spawnPath)
    -- 只接受完整路径，断开的导航岛、部分路径和查询失败都不能生成。
    if status ~= CS.StatusSyncFight.XNavMesh.DtStatus.DT_SUCCESS or self._spawnPath.Count == 0 then
        return self:RejectPaidSpawn("无完整导航路径(" .. tostring(status) .. ")")
    end
    local last = self._spawnPath[self._spawnPath.Count - 1]
    if HorizontalDistanceSq(last, pos) > 0.25 ^ 2 or math.abs(last.y - pos.y) > 0.5 then
        return self:RejectPaidSpawn("导航路径未到落点")
    end
    return pos
end

-- 5米规则点不可用时，选距离该期望点最近的可靠边界内侧点，不能把查询失败当成功。
function Buff:GetBoundarySpawn(owner, wanted, center, side, rightX, rightZ)
    local nav = self._proxy.Level.NavMesh
    if not nav or not nav.IsValid or not IsPosition(wanted) then return end
    local candidates, visited = {}, {}
    local function isSameSide(pos)
        return not center or side * ((pos.x - center.x) * rightX + (pos.z - center.z) * rightZ) > 0.01
    end
    local function collect(point, extents)
        local found, pos = nav:FindNearestPointOnNavMesh(point, extents or { x = 0.5, y = 3, z = 0.5 })
        if not found or not IsPosition(pos) or math.abs(pos.y - owner.Position.y) > 3 then
            self:RejectPaidSpawn("边界导航采样无效")
            return
        end
        -- 先去重/排序再做物理和路径校验，避免小地图大量候选被投影到同一个边缘点。
        local key = math.floor(pos.x * 20 + 0.5) .. ":" .. math.floor(pos.y * 20 + 0.5)
            .. ":" .. math.floor(pos.z * 20 + 0.5)
        if not visited[key] then
            visited[key] = true
            candidates[#candidates + 1] = { pos = pos, score = HorizontalDistanceSq(pos, wanted), sameSide = isSameSide(pos) }
        end
    end
    local query = wanted
    local blocked, hit = owner:CheckObstacleToPoint(1, wanted)
    if blocked and IsPosition(hit) then
        local dx, dz = owner.Position.x - hit.x, owner.Position.z - hit.z
        local length = math.sqrt(dx * dx + dz * dz)
        if length > 0.001 then
            query = { x = hit.x + dx / length * (BoundaryClearance + 0.1), y = wanted.y,
                z = hit.z + dz / length * (BoundaryClearance + 0.1) }
        end
    end
    -- 边界最近点附近先补密集方向和多个半径，随后扩大到二维区域，不能只沿两条线回收。
    local found, nearest = nav:FindNearestPointOnNavMesh(query, { x = 8, y = 3, z = 8 })
    if found and IsPosition(nearest) then
        collect(nearest)
        for _, radius in ipairs({ 0.25, 0.5, 1, 2 }) do
            for degrees = 0, 337.5, 22.5 do
                local rad = math.rad(degrees)
                collect({ x = nearest.x + radius * math.cos(rad), y = nearest.y,
                    z = nearest.z + radius * math.sin(rad) })
            end
        end
    end
    -- 最近面在墙外/断开的导航岛上时，沿规则点向目标和本体回收，再挑最近的有效候选。
    local function retreat(anchor)
        if not IsPosition(anchor) then return end
        local length = math.sqrt(HorizontalDistanceSq(anchor, wanted))
        local count = math.max(1, math.min(128, math.ceil(length / 0.25)))
        for i = 1, count do
            local t = i / count
            local point = { x = wanted.x + (anchor.x - wanted.x) * t, y = anchor.y,
                z = wanted.z + (anchor.z - wanted.z) * t }
            collect(point)
        end
    end
    retreat(center)
    retreat(owner.Position)
    local function collectArea(anchor)
        if not IsPosition(anchor) then return end
        for dx = -6, 6 do
            for dz = -6, 6 do
                collect({ x = anchor.x + dx * 0.5, y = anchor.y, z = anchor.z + dz * 0.5 })
            end
        end
    end
    if found and IsPosition(nearest) then collectArea(nearest) end
    collectArea(center)
    collectArea(owner.Position)
    table.sort(candidates, function(a, b)
        if a.sameSide ~= b.sameSide then return a.sameSide end
        if a.score ~= b.score then return a.score < b.score end
        if a.pos.x ~= b.pos.x then return a.pos.x < b.pos.x end
        return a.pos.z < b.pos.z
    end)
    local best
    for _, candidate in ipairs(candidates) do
        best = self:ValidatePaidSpawn(owner, candidate.pos, nil, nil, nil, nil, true)
        if best then break end
    end
    if not best then return end
    -- 只在可靠候选附近向期望点收敛，仍优先保持规则侧；地图容不下时才允许换侧。
    local keepSide = isSameSide(best)
    for _, step in ipairs({ 0.25, 0.125, 0.0625, 0.03125 }) do
        local point = best
        for dx = -1, 1 do
            for dz = -1, 1 do
                if dx ~= 0 or dz ~= 0 then
                    local candidate = { x = point.x + dx * step, y = point.y, z = point.z + dz * step }
                    if HorizontalDistanceSq(candidate, wanted) < HorizontalDistanceSq(best, wanted)
                        and (not keepSide or isSameSide(candidate)) then
                        local pos = self:ValidatePaidSpawn(owner, candidate, nil, nil, nil, nil, true)
                        if pos and HorizontalDistanceSq(pos, wanted) < HorizontalDistanceSq(best, wanted)
                            and (not keepSide or isSameSide(pos)) then best = pos end
                    end
                end
            end
        end
    end
    return best
end

-- 最后保底不依赖导航；随机起始方向后绕自身2米整圈补查，只接受能实际站稳的点。
function Buff:GetSelfFallbackSpawnPosition(owner)
    if not owner or not IsPosition(owner.Position) then return self:RejectPaidSpawn("本体坐标无效") end
    local center = owner.Position
    local startAngle = self._proxy:RandomFloat(0, 360)
    for i = 0, SelfFallbackDirections - 1 do
        local rad = math.rad(startAngle + i * 360 / SelfFallbackDirections)
        local point = { x = center.x + SelfFallbackDistance * math.cos(rad), y = center.y,
            z = center.z + SelfFallbackDistance * math.sin(rad) }
        if owner:CheckObstacleToPoint(1, point) then
            self:RejectPaidSpawn("自身2米保底方向穿空气墙")
        else
            -- 只借用本体碰撞体做贴地/占位检查，不移动本体，也不采用失败时返回的本体坐标。
            local fixed, pos = self._proxy:FixGroundPosByNpc(center, point, self._uuid, 2, false)
            if not fixed or not IsPosition(pos) then
                self:RejectPaidSpawn("自身2米保底地面或占位无效")
            elseif HorizontalDistanceSq(pos, point) > 0.01 ^ 2 or math.abs(pos.y - center.y) > 2 then
                -- 横向裁剪/挤出后已不是2米规则点时，换方向，不把分身挤回本体脚下。
                self:RejectPaidSpawn("自身2米保底修正偏离规则点")
            else
                local ground, distance = self._proxy:GetGroundDist(pos, 0.5)
                local supported = ground and distance <= 0.25
                for _, direction in ipairs(FootprintDirections) do
                    if not supported then break end
                    local probe = { x = pos.x + direction[1] * BoundaryClearance, y = pos.y,
                        z = pos.z + direction[2] * BoundaryClearance }
                    local found, gap = self._proxy:GetGroundDist(probe, 0.5)
                    supported = found and gap <= 0.25
                end
                if not supported then
                    self:RejectPaidSpawn("自身2米保底脚边无地面")
                elseif owner:CheckObstacleToPoint(1, pos) or self._proxy:CheckSphereObstacle(self._uuid,
                    { x = pos.x, y = pos.y + 1, z = pos.z }, BoundaryClearance) then
                    self:RejectPaidSpawn("自身2米保底落点贴空气墙")
                else
                    return pos
                end
            end
        end
    end
end

function Buff:GetPaidSpawnPosition(owner)
    local nav = self._proxy.Level.NavMesh
    if not nav or not nav.IsValid then
        self:RejectPaidSpawn("导航未加载")
        return self:GetSelfFallbackSpawnPosition(owner)
    end
    local targetId = self._proxy:GetNpcFocusTarget(self._uuid)
    if not targetId or targetId == 0 or not self._proxy:CheckNpc(targetId) or self._proxy:IsNpcDead(targetId) then
        targetId = self._proxy:GetFightTargetId(self._uuid)
    end
    if not targetId or targetId == 0 or targetId == self._uuid
        or not self._proxy:CheckNpc(targetId) or self._proxy:IsNpcDead(targetId) then
        -- 无目标先取自身右侧5米，出界时优先收回右侧最近的安全边界。
        local point = self._proxy:GetNpcOffsetPositionByFacing(self._uuid, { x = 0, y = 90, z = 0 }, SpawnDistance)
        local pos = self:ValidatePaidSpawn(owner, point)
        if pos then return pos end
        local yaw = math.rad(self._proxy:GetNpcRotation(self._uuid).y)
        pos = self:GetBoundarySpawn(owner, point, owner.Position, 1, math.cos(yaw), -math.sin(yaw))
        return pos or self:GetSelfFallbackSpawnPosition(owner)
    end
    local target = self._proxy.Level:GetActor(targetId)
    if not target or not IsPosition(target.Position) or not IsPosition(owner.Position) then
        self:RejectPaidSpawn("本体或目标坐标无效")
        return self:GetSelfFallbackSpawnPosition(owner)
    end
    local center = target.Position
    local yaw = math.rad(self._proxy:GetNpcRotation(targetId).y)
    local forwardX, forwardZ = math.sin(yaw), math.cos(yaw)
    local rightX, rightZ = forwardZ, -forwardX
    local dx, dz = owner.Position.x - center.x, owner.Position.z - center.z
    local lateral, forward = dx * rightX + dz * rightZ, dx * forwardX + dz * forwardZ
    local side = lateral > 0 and -1 or 1
    -- 镜像本体相对目标的方向，再归一到5米；本体在线上/重合时选目标右侧。
    local angle = math.abs(lateral) < 0.01 and 90 or math.deg(math.atan(math.abs(lateral), forward))
    angle = math.max(5, math.min(175, angle))
    local wanted
    local function tryAngle(degrees)
        local rad = math.rad(degrees)
        local point = { x = center.x + SpawnDistance * (forwardX * math.cos(rad) + rightX * side * math.sin(rad)),
            y = center.y, z = center.z + SpawnDistance * (forwardZ * math.cos(rad) + rightZ * side * math.sin(rad)) }
        wanted = wanted or point
        return self:ValidatePaidSpawn(owner, point, center, side, rightX, rightZ)
    end
    for _ = 1, SpawnRetries do
        local pos = tryAngle(self._proxy:RandomFloat(math.max(5, angle - SpawnAngleRange), math.min(175, angle + SpawnAngleRange)))
        if pos then return pos end
    end
    -- 墙边随机扇区全失败时，在同一侧5米圆弧上补查，不跨轴、不直接采用原候选点。
    local pos = tryAngle(angle)
    if pos then return pos end
    for degrees = 15, 165, 15 do
        pos = tryAngle(degrees)
        if pos then return pos end
    end
    pos = self:GetBoundarySpawn(owner, wanted, center, side, rightX, rightZ)
    return pos or self:GetSelfFallbackSpawnPosition(owner)
end

function Buff:Summon(paid)
    if self._needsRestoreCleanup then
        return false
    end
    local owner = self._proxy.Level:GetActor(self._uuid)
    if not owner or not owner.IsLocalControl or self._proxy:IsNpcDead(self._uuid)
        or self:ReadInt(AnchorKey) > 0 then return false end
    if paid and self._proxy:GetNpcAttribValue(self._uuid, Energy) < 25 then return false end
    local spawnPosition
    if paid then
        -- 失败不吞掉累计50点：每再实际扣10点重试，不用Lua秒数计时，也不因回能重置累计。
        self._spawnRetryAt = self:ReadInt(SpentKey) + SpawnRetryEnergy
        self._spawnRejects = {}
        local pos = self:GetPaidSpawnPosition(owner)
        if not pos then
            XLog.Error("[暗比分身] 未找到安全的付费分身落点，保留旧分身且不扣召唤能量。筛选原因："
                .. self:GetSpawnFailureSummary())
            return false
        end
        spawnPosition = pos
    else
        local pos = self._proxy:GetNpcOffsetPositionByFacing(self._uuid, { x = 0, y = 0, z = 0 }, FreeSpawnDistance)
        if not IsPosition(pos) then
            XLog.Error("[暗比分身] 免费分身前方落点获取失败，保留旧分身。")
            return false
        end
        spawnPosition = pos
    end
    local before = self._proxy:GetNpcAttribValue(self._uuid, Energy)
    if paid then
        self._paying = true
        self._proxy:ApplyMagic(self._uuid, self._uuid, 10590046, 1)
        self._paying = false
        local cost = before - self._proxy:GetNpcAttribValue(self._uuid, Energy)
        if cost ~= 25 then
            if cost > 0 then self._proxy:ChangeAttribValue(self._uuid, Energy, cost, 0) end
            XLog.Error("[暗比分身] 10590046未正确扣除25能量，请检查原表/导出。")
            return false
        end
    end
    local success, id = self._proxy:LaunchMissile(self._uuid, self._uuid, 10591801, 10591221, 1)
    -- 免费首个在自身前方3.5米，付费使用目标规则；只改锚点位置，0.2秒子弹链继承此落点。
    if success and id > 0 then
        self._proxy:SetMissilePosition(id, spawnPosition)
        local anchor = self._proxy.Level:GetActor(id)
        if not anchor or not IsPosition(anchor.Position) or HorizontalDistanceSq(anchor.Position, spawnPosition) > 0.01 ^ 2
            or math.abs(anchor.Position.y - spawnPosition.y) > 0.01 then
            success = false
            XLog.Error("[暗比分身] 分身锚点未移动到指定落点。")
        end
    end
    if success and id > 0 then
        -- 新锚点创建、定位验证成功后才清旧；仍早于0.2秒生成新主弹，避免误清新组。
        owner.BuffComponent:TryRemoveBuffByTemplateId(10590043)
        self:WriteInt(AnchorKey, id)
        self._spawnRetryAt = false
        return true
    end
    if id and id > 0 then self._proxy:DestroyMissileByUUID(id) end
    if paid then
        self._paying = true
        self._proxy:ChangeAttribValue(self._uuid, Energy, 25, 0)
        self._paying = false
    end
    XLog.Error("[暗比分身] 10591221锚点发射失败，未收取召唤费用。")
    return false
end

function Buff:OnMissileCreateEvent(missileId)
    Base.OnMissileCreateEvent(self, missileId)
    local missile = self._proxy.Level:GetActor(missileId)
    if not self._ending and not self._needsRestoreCleanup and missile and missile.Template.Id == 10591212 and missile.Launcher
        and missile.Launcher.UUID == self._uuid and missile.Launcher.IsLocalControl
        and self:ReadInt(AnchorKey) > 0 then
        -- 延续原生0.2秒子弹链；创建回调只记录，下一次Update再添加生命周期。
        self:WriteInt(MainKey, missileId)
    end
end

---@param dt number
function Buff:Update(dt)
    Base.Update(self, dt)
    local owner = self._proxy.Level:GetActor(self._uuid)
    if self._ending or not owner or not owner.IsLocalControl then return end
    if self._needsRestoreCleanup then
        local spent = self:ReadInt(SpentKey)
        local formMark = self:ReadInt(WHIP_DANCE_STATE_KEY)
        self:ClearResources()
        self:WriteInt(ReadyKey, 1)
        -- 角色和Buff的首帧顺序都可成立；恢复鞭舞不是新入场，不赠免费分身、不重置已消耗量。
        if not self._proxy:IsNpcDead(self._uuid) and formMark == 10590005 then
            self:WriteInt(ActiveKey, 1)
            self:WriteInt(SpentKey, spent)
        end
        self._needsRestoreCleanup = false
        return
    end
    if self._proxy:IsNpcDead(self._uuid) then
        -- 死亡事件已经清理后不再每帧扫描全场；只兜底仍有会话或未交接资源的情况。
        if self:ReadInt(ActiveKey) > 0 or self:ReadInt(AnchorKey) > 0 or self:ReadInt(MainKey) > 0 or self:ReadInt(SESSION_KEY) > 0 then
            self:ClearResources()
        end
        return
    end
    if self._needsInitialDance then
        self._needsInitialDance = false
        if self._proxy:CheckBuffByKind(self._uuid, 10590005) then
            self:BeginDance()
        end
    end
    local anchorId = self:ReadInt(AnchorKey)
    -- 主弹交接身份也同步保存，重获控制不重复生成或遗失尚未接管的主弹。
    local mainId = self:ReadInt(MainKey)
    if mainId > 0 then
        local missile = self._proxy.Level:GetActor(mainId)
        self:WriteInt(MainKey, 0)
        self:WriteInt(AnchorKey, 0)
        require("Buff/Buff_10590043").TryStartDance(self._proxy, missile, self._uuid)
    elseif anchorId > 0 and not self._proxy:CheckActorExist(anchorId) then
        self:WriteInt(AnchorKey, 0)
    end
end

function Buff:ClearResources()
    self._spawnRetryAt, self._spawnRejects = false, false
    local anchorId = self:ReadInt(AnchorKey)
    if anchorId > 0 then self._proxy:DestroyMissileByUUID(anchorId) end
    local mainId = self:ReadInt(MainKey)
    if mainId > 0 then self._proxy:DestroyMissileByUUID(mainId) end
    local owner = self._proxy.Level:GetActor(self._uuid)
    if owner then owner.BuffComponent:TryRemoveBuffByTemplateId(10590043) end
    -- 生命周期Buff可能已在GainControl里移除；按本体归属兜底，不能漏掉旧主弹/特效链或影响其他暗比。
    local actors = self._proxy.Level:GetActorListCopy()
    for index = 0, actors.Count - 1 do
        local actor = actors[index].Actor
        if actor and actor.ActorType == CS.StatusSyncFight.EActorType.Missile and actor.Launcher
            and actor.Launcher.UUID == self._uuid and RECONNECT_MISSILES[actor.Template.Id] then
            self._proxy:DestroyMissileByUUID(actor.UUID)
        elseif actor and actor.ActorType == CS.StatusSyncFight.EActorType.Npc and actor.Template.Id == 1159
            and actor.Parent and actor.Parent.UUID == self._uuid then
            self._proxy:DestroyAllMissileDependOnLauncher(actor.UUID)
            self._proxy:DestroyNpcDelay(actor.UUID)
        end
    end
    self:WriteInt(AnchorKey, 0)
    self:WriteInt(ActiveKey, 0)
    self:WriteInt(SpentKey, 0)
    self:WriteInt(MainKey, 0)
    self:WriteInt(SESSION_KEY, 0)
    self:WriteInt(NPC_KEY, 0)
end

function Buff:OnNpcDieEvent(npcId, ...)
    Base.OnNpcDieEvent(self, npcId, ...)
    if npcId == self._uuid then self:ClearResources() end
end

function Buff:Terminate()
    self._ending = true
    self:ClearResources()
    self:WriteInt(ReadyKey, 0)
    for _, key in ipairs(SYNC_KEYS) do
        self._proxy:UnregisterBBSync(XVarDomain.Npc, self._uuid, key)
    end
    Base.Terminate(self)
end

return Buff
