-- Relink小怪关与BOSS关共用的玩家败北判断，由Logic调用，关卡继续负责失败表现和结算。
---@class XRelinkPlayerDefeat
local XRelinkPlayerDefeat = XClass(nil, "XRelinkPlayerDefeat")

---@param proxy XDlcCSharpFuncs
function XRelinkPlayerDefeat:Ctor(proxy) -- 保存关卡代理和战斗时钟，累计掉线状态由每关Init创建。
    self._proxy = proxy
    self._fight = proxy.Level.Fight
end

function XRelinkPlayerDefeat:Init() -- 每关重置各玩家累计掉线时长；15秒以内仍按在线玩家参与判负。
    self._disconnectGraceTime = 15
    self._disconnectTimeByPlayerId = {}
end

function XRelinkPlayerDefeat:Update() -- 用未缩放时间累计当前掉线玩家的时长；重连只暂停累计，按玩家ID保留记录以兼容更换角色。
    local deltaTime = self._fight.UnscaledDelta
    for _, npcId in ipairs(self._proxy:GetPlayerNpcList()) do
        if self._proxy:CheckNpcIsDisconnect(npcId) then
            local playerId = self._proxy:GetPlayerIdByNpc(npcId)
            if playerId ~= 0 then
                self._disconnectTimeByPlayerId[playerId] = (self._disconnectTimeByPlayerId[playerId] or 0) + deltaTime
            end
        end
    end
end

---@param npcId number @玩家当前上场NPC的UUID。
---@return boolean @当前在线或本关累计掉线不超过15秒时返回true。
function XRelinkPlayerDefeat:IsPlayerConsideredOnline(npcId) -- 统一提供判负和传送人数共用的在线宽限判断；重连后正常计入，不清除已有累计时长。
    if not self._proxy:CheckNpcIsDisconnect(npcId) then return true end
    local playerId = self._proxy:GetPlayerIdByNpc(npcId)
    local disconnectedTime = self._disconnectTimeByPlayerId[playerId] or 0
    return disconnectedTime <= self._disconnectGraceTime
end

---@param proxy XDlcCSharpFuncs
---@param npcId number @玩家当前上场NPC的UUID。
---@return boolean @是否仍有单人或装备提供的复活机会。
function XRelinkPlayerDefeat.CheckPlayerRebornChance(proxy, npcId) -- 沿用现有三种复活Buff，统一查询玩家剩余复活机会。
    return proxy:CheckBuffByKind(npcId, 1000495)
        or proxy:CheckBuffByKind(npcId, 1000516)
        or proxy:CheckBuffByKind(npcId, 8060029)
end

---@param proxy XDlcCSharpFuncs
---@param disconnectTracker XRelinkPlayerDefeat|nil @本关累计掉线记录；不传时沿用直接忽略离线玩家的原规则。
---@return boolean @所有参与判定的玩家均倒下且无复活机会，或所有玩家当前离线且各自累计超过15秒时返回true。
function XRelinkPlayerDefeat.CheckAllPlayersDefeated(proxy, disconnectTracker) -- 复用在线宽限判断检查玩家生死和复活机会；超时且当前离线才忽略，初始化空列表暂不判负。
    local playerNpcList = proxy:GetPlayerNpcList()
    if #playerNpcList == 0 then
        return false -- 玩家NPC尚未建立时，避免初始化阶段提前失败。
    end

    for _, npcId in ipairs(playerNpcList) do
        if (disconnectTracker and disconnectTracker:IsPlayerConsideredOnline(npcId))
            or (not disconnectTracker and not proxy:CheckNpcIsDisconnect(npcId)) then
            if not proxy:CheckNpcFullActionState(npcId, ENpcAction.Revive, ENpcReviveSubState.WaitRevive)
                or proxy:CheckNpcFullActionState(npcId, ENpcAction.Revive, ENpcReviveSubState.Reviving)
                or XRelinkPlayerDefeat.CheckPlayerRebornChance(proxy, npcId) then
                return false -- 任一参与判定的玩家仍存活、正在复活或有复活机会时，继续战斗；宽限期不会延后全员倒下且无复活机会的失败。
            end
        end
    end
    return true -- 参与判定的玩家全倒且无法复活，或全员当前离线并各自累计超时，交给原有失败流程。
end

return XRelinkPlayerDefeat
