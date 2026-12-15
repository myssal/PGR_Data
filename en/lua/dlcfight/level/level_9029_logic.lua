-- Rank5-3小怪关：三组精英随机顺序各出现一次，每波最多补刷三轮随机普通怪群。
local XLevelScript9025 = require("Level/Level_9025_Logic") -- 保留父类Ctor创建的self._timer、玩家容器及语音组件。

---@class XLevelScript9029_Logic : XLevelScript9025_Logic
local XLevelScript9029 = XDlcScriptManager.RegLevelLogicScript(9029, "XLevel9029", XLevelScript9025) -- 注册9029逻辑类并指定父类。

local REINFORCEMENT_INTERVAL = 20 -- 补刷间隔：从当前主波开始，每20秒补刷一轮，可在这里调整。
local REINFORCEMENT_LIMIT = 3 -- 每个主波最多额外补刷三轮普通怪群，精英不会补刷。
local MAX_ALIVE_MONSTERS = 8 -- 精英和普通增援合计的场上存活数量上限。
local WAVE_GAP = 1 -- 当前波全部怪物清空后，等待1秒进入下一主波。

function XLevelScript9029:Init() -- 初始化9029新增状态，再执行父类完整初始化。
    self._isTerminated = false -- 标记脚本仍在运行。
    self._aliveEliteMonsters = {} -- 单独记录当前波精英的实体UUID。
    self._aliveEliteCount = 0 -- 当前波剩余精英数量。
    self._reinforcementCount = 0 -- 当前波已经补刷的轮数。
    self._nextWaveTime = nil -- 未安排下一波时保持nil。
    self._nextReinforcementTime = nil -- 未安排增援时保持nil。
    self._shownReinforcementTime = nil -- 记录UI当前显示的增援截止时间。
    XLevelScript9025.Init(self) -- 保留父类事件、公共NPC和结算变量；首波等待任一玩家UI恢复后延迟1秒。
    self._proxy:StopLevelPlayTimer() -- 清除上一个关卡可能残留的玩法倒计时。
end

-- 外围及地底死区由本关Present继承的ActorTrigger处理；Logic保留原点位、波次和同步职责。

function XLevelScript9029:InitLevelSpot() -- 按9029实际场景读取主波、增援及玩家点位。
    self._spawnPoint = {} -- 数组索引保持与下方配置一致。
    local levelSpot = {
        600001, -- 索引1：PB1，玩家1出生点。
        600002, -- 索引2：PB2，玩家2出生点。
        600003, -- 索引3：PB3，玩家3出生点。
        600004, -- 索引4：E101，精英A组：精英A。
        600005, -- 索引5：E102，精英A组：精英A。
        600006, -- 索引6：E103，精英A组：精英A。
        600007, -- 索引7：E201，精英B组：精英B。
        600008, -- 索引8：E202，精英B组：精英B。
        600009, -- 索引9：E203，精英B组：精英B。
        600010, -- 索引10：E204，精英B组：精英B。
        600011, -- 索引11：E301，混合精英组：精英B。
        600012, -- 索引12：E302，混合精英组：精英A。
        600013, -- 索引13：E303，混合精英组：精英A。
        600014, -- 索引14：E304，混合精英组：精英B。
        600015, -- 索引15：EX101，增援方案1：普通D。
        600016, -- 索引16：EX102，增援方案1：普通D。
        600017, -- 索引17：EX103，增援方案1：普通D。
        600018, -- 索引18：EX104，增援方案1：普通D。
        600019, -- 索引19：EX201，增援方案2：普通A。
        600020, -- 索引20：EX202，增援方案2：普通A。
        600021, -- 索引21：EX203，增援方案2：普通A。
        600022, -- 索引22：EX204，增援方案2：普通A。
        600023, -- 索引23：EX301，增援方案3：普通D。
        600024, -- 索引24：EX302，增援方案3：普通A。
        600025, -- 索引25：EX303，增援方案3：普通A。
        600026, -- 索引26：EX304，增援方案3：普通D。
        600027, -- 索引27：EX401，增援方案4：普通C。
        600028, -- 索引28：EX402，增援方案4：普通B。
        600029, -- 索引29：EX403，增援方案4：普通C。
        600030, -- 索引30：EX501，增援方案5：普通B。
        600031, -- 索引31：EX502，增援方案5：普通C。
        600032, -- 索引32：EX503，增援方案5：普通B。
        600033  -- 索引33：Center，实际场地中心。
    }
    for i = 1, #levelSpot do -- 按顺序读取33个实际点位。
        self._spawnPoint[i] = self._proxy:GetSpot(levelSpot[i]) -- 获取对应场景坐标。
    end
    self._centerPoint = self._spawnPoint[33] -- Center为600033；索引18是EX104增援点，不能覆盖。
end

function XLevelScript9029:InitWaveConfig() -- 三组精英各出现一次，打乱顺序后形成三个主波。
    local enemyIdTable = { A = 9943, B = 9941, C = 9946, D = 9942, E = 9944, F = 9945 } -- A～D为普通怪，E为精英A，F为精英B。
    self._waveConfig = {
        { -- 精英A组：E101～E103，共3只精英A。
            { npcId = enemyIdTable.E, spotIndex = 4, isElite = true }, -- E101，600004：精英A。
            { npcId = enemyIdTable.E, spotIndex = 5, isElite = true }, -- E102，600005：精英A。
            { npcId = enemyIdTable.E, spotIndex = 6, isElite = true } -- E103，600006：精英A。
        },
        { -- 精英B组：E201～E204，共4只精英B。
            { npcId = enemyIdTable.F, spotIndex = 7, isElite = true }, -- E201，600007：精英B。
            { npcId = enemyIdTable.F, spotIndex = 8, isElite = true }, -- E202，600008：精英B。
            { npcId = enemyIdTable.F, spotIndex = 9, isElite = true }, -- E203，600009：精英B。
            { npcId = enemyIdTable.F, spotIndex = 10, isElite = true } -- E204，600010：精英B。
        },
        { -- 混合精英组：E301～E304，精英B、精英A、精英A、精英B，共4只，以最新图为准。
            { npcId = enemyIdTable.F, spotIndex = 11, isElite = true }, -- E301，600011：精英B。
            { npcId = enemyIdTable.E, spotIndex = 12, isElite = true }, -- E302，600012：精英A。
            { npcId = enemyIdTable.E, spotIndex = 13, isElite = true }, -- E303，600013：精英A。
            { npcId = enemyIdTable.F, spotIndex = 14, isElite = true } -- E304，600014：精英B。
        },
    }
    for i = #self._waveConfig, 2, -1 do -- 从最后一项向前洗牌，保证三组各保留一次。
        local j = self._proxy:Random(1, i) -- 使用工程随机接口等概率选择交换对象。
        self._waveConfig[i], self._waveConfig[j] = self._waveConfig[j], self._waveConfig[i] -- 只交换整组顺序，不改变怪物与点位的对应关系。
    end
    self._reinforcementConfig = { -- 五种增援组合供每轮单独抽取；同一主波允许再次抽中同一种。
        { -- 增援方案1：普通D×4，EX101～EX104。
            { npcId = enemyIdTable.D, spotIndex = 15 }, -- EX101，600015：普通D。
            { npcId = enemyIdTable.D, spotIndex = 16 }, -- EX102，600016：普通D。
            { npcId = enemyIdTable.D, spotIndex = 17 }, -- EX103，600017：普通D。
            { npcId = enemyIdTable.D, spotIndex = 18 } -- EX104，600018：普通D。
        },
        { -- 增援方案2：普通A×4，EX201～EX204。
            { npcId = enemyIdTable.A, spotIndex = 19 }, -- EX201，600019：普通A。
            { npcId = enemyIdTable.A, spotIndex = 20 }, -- EX202，600020：普通A。
            { npcId = enemyIdTable.A, spotIndex = 21 }, -- EX203，600021：普通A。
            { npcId = enemyIdTable.A, spotIndex = 22 } -- EX204，600022：普通A。
        },
        { -- 增援方案3：普通D、A、A、D，EX301～EX304。
            { npcId = enemyIdTable.D, spotIndex = 23 }, -- EX301，600023：普通D。
            { npcId = enemyIdTable.A, spotIndex = 24 }, -- EX302，600024：普通A。
            { npcId = enemyIdTable.A, spotIndex = 25 }, -- EX303，600025：普通A。
            { npcId = enemyIdTable.D, spotIndex = 26 } -- EX304，600026：普通D。
        },
        { -- 增援方案4：普通C、B、C，EX401～EX403。
            { npcId = enemyIdTable.C, spotIndex = 27 }, -- EX401，600027：普通C。
            { npcId = enemyIdTable.B, spotIndex = 28 }, -- EX402，600028：普通B。
            { npcId = enemyIdTable.C, spotIndex = 29 } -- EX403，600029：普通C。
        },
        { -- 增援方案5：普通B、C、B，EX501～EX503。
            { npcId = enemyIdTable.B, spotIndex = 30 }, -- EX501，600030：普通B。
            { npcId = enemyIdTable.C, spotIndex = 31 }, -- EX502，600031：普通C。
            { npcId = enemyIdTable.B, spotIndex = 32 } -- EX503，600032：普通B。
        },
    }
end

function XLevelScript9029:FirstUpdate() -- 沿用父类玩家初始化，改用9029实际中心点。
    self._hasFirstUpdate = true -- 首次初始化只执行一次。
    for i = 1, math.min(#self._playerNpcList, 3) do -- 对应三个玩家出生点。
        self._proxy:SetNpcPosition(self._playerNpcList[i], self._spawnPoint[i]) -- 将玩家放在PB1～PB3。
        self._proxy:SetNpcFaceToPosition(self._playerNpcList[i], self._centerPoint) -- 面向600033，不能使用索引18。
    end
    if #self._playerNpcList == 1 and not self._proxy:CheckBuffByKind(self._playerNpcList[1], 1000495) then -- 沿用父类单人保护条件。
        self._proxy:ApplyMagic(self._playerNpcList[1], self._playerNpcList[1], 1000495) -- 添加单人复活保护。
        self._proxy:ApplyMagic(self._playerNpcList[1], self._playerNpcList[1], 1000516) -- 添加配套保护。
    end
end

function XLevelScript9029:GetSpawnTime() -- 补刷和波间等待共用战斗时钟；父类self._timer保持原样。
    return self._proxy:GetFightTime() -- 与Update传入的dt分离；该时钟在全局时停中是否推进需实机确认。
end

function XLevelScript9029:SpawnEnemy() -- 首波由父类在任一玩家UI恢复1秒后触发，后续波次仍由死亡事件推进。
    if self._isTerminated or self._hasLevelSettled or self._aliveWaveMonsterCount > 0 then return end -- 停止状态或上一波未清空时不刷怪。
    if self._nextWaveTime then return end -- 已安排切波时不重复安排。
    if self._currentWave >= #self._waveConfig then return end -- 最后一波之后没有新的主波。
    if self._currentWave == 0 then -- 第一波由父类收到UI就绪通知后延迟1秒触发。
        self:StartNextWave() -- 立即生成第一波。
    else
        self._nextWaveTime = self:GetSpawnTime() + WAVE_GAP -- 后续主波在清场1秒后生成。
    end
end

function XLevelScript9029:StartNextWave() -- 真正创建下一主波，并重置这波的增援状态。
    if self._isTerminated or self._hasLevelSettled or self._aliveWaveMonsterCount > 0 then return end -- 避免重复创建或结算后创建。
    local nextWave = self._currentWave + 1 -- 先计算下一波编号。
    local waveConfig = self._waveConfig[nextWave] -- 读取对应主波配置。
    if not waveConfig then return end -- 越过最后一波时停止。
    if not self:EnsureDecisionCluster() then
        XLog.Error(self._levelId .. "第" .. nextWave .. "波群组初始化失败，未生成怪物")
        return
    end
    self:StopReinforcements() -- 清除上一波增援任务及显示。
    self._nextWaveTime = nil -- 消耗当前切波任务。
    self._currentWave = nextWave -- 正式进入下一主波。
    self._aliveWaveMonsters = {} -- 主波和补刷怪共用父类存活表。
    self._aliveWaveMonsterCount = 0 -- 重置本波全部存活怪物数。
    self._aliveEliteMonsters = {} -- 清空上一波精英记录。
    self._aliveEliteCount = 0 -- 重置精英存活数。
    self._reinforcementCount = 0 -- 每波的补刷次数分别计算。
    self:SpawnMonsterList(waveConfig) -- 先生成本波初始的全部怪物。
    self:StartWaveBuffs(self._aliveWaveMonsters)
    if self._aliveEliteCount > 0 then -- 三个主波都从各自精英生成后开始安排补刷。
        self._nextReinforcementTime = self:GetSpawnTime() + REINFORCEMENT_INTERVAL -- 第一轮在本波开始20秒后发生。
        self:SyncReinforcementCountdown(self:GetSpawnTime()) -- 立即显示下一轮补刷倒计时。
    end
    XLog.Debug("召唤第" .. self._currentWave .. "波怪物，数量：" .. self._aliveWaveMonsterCount) -- 保留波次日志。
end

function XLevelScript9029:SpawnMonsterList(monsters) -- 生成主波或增援怪物，同步朝向并加入当前主波存活表，不触发狂暴。
    if not self:EnsureDecisionCluster() then
        XLog.Error(self._levelId .. "主波或增援群组初始化失败，未生成怪物")
        return
    end
    for _, config in ipairs(monsters) do -- 依次处理本轮需要生成的怪物。
        local npcId = self._proxy:GenerateNpc(config.npcId, self._monsterCamp, self._spawnPoint[config.spotIndex], self._monsterRot) -- 在对应实际点位生成怪物。
        self:RegisterDecisionClusterMonster(npcId) -- 精英和各轮普通增援共用当前群组。
        self._aliveWaveMonsters[npcId] = true -- 将实体加入当前主波存活表，补刷怪也会阻止提前切波。
        self._aliveWaveMonsterCount = self._aliveWaveMonsterCount + 1 -- 累计本波全部存活怪物数。
        if config.isElite then -- 只为精英增加独立计数。
            self._aliveEliteMonsters[npcId] = true -- 保存精英实体UUID。
            self._aliveEliteCount = self._aliveEliteCount + 1 -- 精英全灭时可立即停止后续补刷。
        end
        self._proxy:SetNpcRotation(
            npcId,
            self._proxy:GetNpcOffsetRotation(npcId, self._centerPoint, { x = 0, y = 0, z = 0 }, true)
        ) -- 面向600033中心点，并将朝向同步给怪物控制端。
        local context = self._proxy:GetFullChainContext() -- 读取工程现有FC领域状态。
        if context and context.CurFullChainState == 3 then -- 状态3表示FC领域阶段。
            self._proxy:ApplyMagic(self.commonNpc_UUID, npcId, 1200028, 1) -- 领域中新怪立即获得现有瘫痪效果，解除由公共NPC1200处理。
        end
    end
end

function XLevelScript9029:Update(dt) -- 切关或卸载后停止更新，其余时间先执行父类更新，再处理9029专属刷怪调度。
    if self._isLevelLogicStopped or self._isTerminated then return end -- 切关或卸载后不再推进。
    XLevelScript9025.Update(self, dt) -- 原self._timer、玩家初始化、语音和团灭判定继续正常运行。
    if self._isLevelLogicStopped or self._hasLevelSettled then return end -- 父类本帧切关或已经结算时不再补刷。
    local now = self:GetSpawnTime() -- 读取当前战斗时间，不用受缩放dt累计增援间隔。
    if self._nextWaveTime and now >= self._nextWaveTime then -- 清场后的1秒等待已到期。
        self:StartNextWave() -- 新主波从实际生成时刻开始自己的20秒计时。
    end
    while self._nextReinforcementTime and now >= self._nextReinforcementTime do -- 长帧跨过多个截止时间时补执行已到期轮次。
        local due = self._nextReinforcementTime -- 保存本轮计划时间，下一轮仍按20秒间隔排列。
        self._nextReinforcementTime = nil -- 先消耗本轮任务，避免重复执行。
        if self._aliveEliteCount <= 0 or self._reinforcementCount >= REINFORCEMENT_LIMIT then break end -- 精英全灭或次数耗尽时停止。
        self._reinforcementCount = self._reinforcementCount + 1 -- 每个20秒增援机会计一轮，满员时跳过也不延后本波计划。
        local remainingSlots = MAX_ALIVE_MONSTERS - self._aliveWaveMonsterCount -- 精英与已刷普通怪共用存活计数。
        if remainingSlots > 0 then -- 场上已达8只时，不抽组合、不生成怪物或登记强化组。
            local variantIndex = self._proxy:Random(1, #self._reinforcementConfig)
            local selectedMonsters = {} -- 复制本轮组合，随机裁减不能修改原始配置。
            for i, config in ipairs(self._reinforcementConfig[variantIndex]) do
                selectedMonsters[i] = config
            end
            while #selectedMonsters > remainingSlots do
                table.remove(selectedMonsters, self._proxy:Random(1, #selectedMonsters))
            end
            self:SpawnMonsterList(selectedMonsters) -- 保留所选怪物原有出生点，刷新后总数不超过8。
        end
        if self._reinforcementCount < REINFORCEMENT_LIMIT and self._aliveEliteCount > 0 then -- 只在仍有名额且精英存活时继续。
            self._nextReinforcementTime = due + REINFORCEMENT_INTERVAL -- 第2、3轮分别在本波开始40、60秒时发生。
        end
    end
    self:SyncReinforcementCountdown(now) -- 更新倒计时，达到三轮上限后隐藏。
end

function XLevelScript9029:HandleEvent(eventType, eventArgs) -- 切关或卸载后忽略事件，其余时间先处理精英计数，再交由父类处理存活总数和胜负推进。
    if self._isLevelLogicStopped or self._isTerminated then return end -- 切关或卸载后忽略事件。
    if not self._hasLevelSettled and eventType == EWorldEvent.NpcDie and not eventArgs.IsPlayer then -- 仅处理有效战斗阶段的非玩家死亡。
        local npcId = eventArgs.NpcId -- 获取死亡实体UUID。
        if self._aliveEliteMonsters[npcId] then -- 未记录或重复的死亡事件不扣减精英数。
            self._aliveEliteMonsters[npcId] = nil -- 移除死亡精英。
            self._aliveEliteCount = self._aliveEliteCount - 1 -- 同步减少精英计数。
            if self._aliveEliteCount == 0 then self:StopReinforcements() end -- 精英全灭立即取消后续补刷并隐藏倒计时。
        end
    end
    XLevelScript9025.HandleEvent(self, eventType, eventArgs) -- 主波和已生成增援全部清空后才切波；第三波清场后结算胜利。
end

function XLevelScript9029:SyncReinforcementCountdown(now) -- 使用工程现有玩法计时器显示下一轮普通怪补刷倒计时。
    local deadline = self._nextReinforcementTime -- nil表示没有等待中的后续增援。
    if deadline then -- 存在后续增援时显示剩余秒数。
        local remaining = math.max(0, deadline - now) -- 防止长帧导致负数显示。
        if self._shownReinforcementTime ~= deadline then -- 新一轮补刷任务重新启动显示。
            self._proxy:StartLevelPlayTimer(remaining, true, 0) -- 使用倒计时模式，不开启临近结束提示阈值。
        else
            local shown = self._proxy:GetLevelPlayTimerCurTime() -- 读取计时器显示所依据的实际剩余时间。
            if math.abs(shown - remaining) > 0.1 then -- 只有明显偏差才校正显示。
                self._proxy:AddLevelPlayTimerTime(remaining - shown) -- 让UI跟随刷怪截止时间，避免暂停或缩放引起漂移。
            end
        end
    elseif self._shownReinforcementTime then -- 精英全灭或已刷三轮后没有后续任务。
        self._proxy:StopLevelPlayTimer() -- 终止并隐藏补刷倒计时。
    end
    self._shownReinforcementTime = deadline -- 记住当前显示对应哪一轮增援。
end

function XLevelScript9029:StopReinforcements() -- 主动取消待刷任务，不删除已经生成的普通怪。
    self._nextReinforcementTime = nil -- 清除截止时间就不会再触发后续增援。
    if self._shownReinforcementTime then self._proxy:StopLevelPlayTimer() end -- 当前有倒计时时立即隐藏。
    self._shownReinforcementTime = nil -- 清空UI任务记录。
end

function XLevelScript9029:SettleLevel(isPlayerWin) -- 胜负结算前先停止9029额外调度。
    if self._hasLevelSettled then return end -- 防止重复结算。
    self._nextWaveTime = nil -- 结算后取消等待中的下一主波。
    self:StopReinforcements() -- 同时取消增援及其倒计时。
    XLevelScript9025.SettleLevel(self, isPlayerWin) -- 保留父类内存40001、保护BUFF、语音及按连续作战状态分流的结算和退出行为。
end

function XLevelScript9029:Terminate() -- 卸载时停止新增调度。
    self._isTerminated = true -- 后续Update、SpawnEnemy及事件直接返回。
    self._nextWaveTime = nil -- 清除待刷主波。
    self:StopReinforcements() -- 清除待刷普通怪及倒计时。
end

return XLevelScript9029 -- 返回独立9029逻辑类，父类仍负责通用关卡流程。
