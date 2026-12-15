--[[
    【脚本用途】薪炎崇光：己方角色信号球消耗 → 给【己方全部角色】叠加 8030551（每消 1 球 10% 火弱点）
    【本版改动】
      1. 检测范围：从"只检测宿主自身" → 改为检测【己方角色列表 GetPlayerNpcList()】里的每个角色
      2. 施加目标：从"只加给自己" → 改为给【己方每个角色】都施加 8030551（各自叠各自的层）
      3. 双模式：有 Haru2SkillBallChargeChanged（7.0）走事件；没有（主干）自动回退每秒轮询
      4. 轮询模式按角色分别维护球数基线（_lastBallStates[npcId]）
    【效果链（表侧）】8030551：Duration=10 / Limit=6 / IsRefreshTime=1；Magic=803055100 = 属性122 +10%/层
]]
local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030550 : XBuffBase
local XBuffScript8030550 = XDlcScriptManager.RegBuffScript(8030550, "XBuffScript8030550", Base)

function XBuffScript8030550:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    ------------配置------------
    self._targetBuffId = 8030551
    -- 哪些球算"消球"：默认红(1)/蓝(2)/黄(3)
    self._countBallTypes = { [1] = true, [2] = true, [3] = true }
    self._minLayer = 1
    self._maxLayer = 8
    self._checkInterval = 1          -- 仅轮询模式
    -- ★ 检测范围：true = 己方所有角色（GetPlayerNpcList）；false = 仅宿主自己
    self._useFriendlyTeam = true
    -- ★ 施加目标：true = 给己方每个角色各加一份；false = 只给"消球的那个角色"加
    self._applyToAllFriendly = true
    self._debugLog = false

    ------------运行数据------------
    self._totalConsume = 0
    self._eventRegistered = false
    self._useEvent = false
    self._eventEnumValue = nil
    self._lastBallStates = {}        -- 轮询模式：按角色保存球数基线 [npcId] = state
    self._nextCheckTime = 0
    self._existTime = 0
    self._existLogInterval = 5
    self._nextExistLogTime = 5

    -- 调试打印（当前关闭；需要时取消注释）
    -- print("开始开始开始开始开始开始开始")
end

--- 运行期默认值兜底（本方法可能被 _BaseInit 早于 ScriptInit 调用 ⇒ 必须兜底）
function XBuffScript8030550:EnsureRuntimeDefaults()
    if self._targetBuffId == nil then self._targetBuffId = 8030551 end
    if self._checkInterval == nil then self._checkInterval = 1 end
    if self._minLayer == nil then self._minLayer = 1 end
    if self._maxLayer == nil then self._maxLayer = 8 end
    if self._countBallTypes == nil then self._countBallTypes = { [1] = true, [2] = true, [3] = true } end
    if self._useEvent == nil then self._useEvent = false end
    if self._useFriendlyTeam == nil then self._useFriendlyTeam = true end
    if self._applyToAllFriendly == nil then self._applyToAllFriendly = true end
    if self._lastBallStates == nil then self._lastBallStates = {} end
    if self._existLogInterval == nil then self._existLogInterval = 5 end
    if self._existTime == nil then self._existTime = 0 end
    if self._nextExistLogTime == nil then self._nextExistLogTime = self._existTime + self._existLogInterval end
    if self._nextCheckTime == nil then self._nextCheckTime = 0 end
end

--- 统一日志（★ 不碰 LOGW：本工程 _G 带 __index 元表，访问不存在的全局会被记成 [E] 错误）
---@param msg string
function XBuffScript8030550:Log(msg)
    -- 打印已关闭（需要时恢复：pcall(function() print(msg) end)）
end

--- 取"己方角色"（★ 自己 + GetPlayerNpcList 里的存活目标；对齐项目标准写法 Buff_106101721/Buff_8030002）
--- 关键：GetPlayerNpcList 是否含"自己"不稳定 ⇒ 必须显式加自己；列表 uuid 必须 CheckNpc 校验才可用
---@return table uuid 数组
function XBuffScript8030550:GetFriendlyUuids()
    local result = {}
    local set = {}

    -- 永远包含自己
    if self._uuid ~= nil and self._uuid ~= 0 then
        set[self._uuid] = true
    end

    local ok, list = pcall(function()
        return self._proxy:GetPlayerNpcList()
    end)
    if ok and type(list) == "table" then
        for _, uuid in ipairs(list) do
            if uuid ~= nil and uuid ~= 0 then
                set[uuid] = true
            end
        end
    end

    -- 只保留"当前存在"的目标（避免无效 uuid 被 pcall 静默吞掉）
    for uuid, _ in pairs(set) do
        if uuid == self._uuid then
            result[#result + 1] = uuid          -- 自己即使暂时查不到也保留
        else
            local ok2, alive = pcall(function()
                return self._proxy:CheckNpc(uuid)
            end)
            if ok2 and alive then
                result[#result + 1] = uuid
            end
        end
    end

    return result
end

--- 该 npc 是否属于"本次要检测的角色"（己方列表成员；关闭开关时退化为"仅自己"）
---@param npcId number
---@return boolean
function XBuffScript8030550:IsTargetOwner(npcId)
    if npcId == nil then
        return false
    end

    if not self._useFriendlyTeam then
        return npcId == self._uuid
    end

    for _, uuid in ipairs(self:GetFriendlyUuids()) do
        if uuid == npcId then
            return true
        end
    end

    return false
end

--- 该球是否计入（层区间 + 类型开关）
---@param layer number
---@param ballType number 1红 2蓝 3黄
---@return boolean
function XBuffScript8030550:IsBallCounted(layer, ballType)
    if layer == nil or ballType == nil then
        return false
    end
    if layer < (self._minLayer or 1) or layer > (self._maxLayer or 8) then
        return false
    end
    return (self._countBallTypes or {})[ballType] == true
end

--- 事件注册（XBuffBase._BaseInit 会调用，早于 ScriptInit ⇒ 先兜底默认值）
function XBuffScript8030550:InitEventCallBackRegister()
    self:EnsureRuntimeDefaults()

    if Base.InitEventCallBackRegister ~= nil then
        Base.InitEventCallBackRegister(self)
    end

    local ok, evt = pcall(function()
        return EWorldEvent.Haru2SkillBallChargeChanged
    end)

    if not ok or evt == nil then
        self._useEvent = false
        self._eventRegistered = false
        self._eventEnumValue = nil
        local now = self._proxy:GetNpcTime(self._uuid) or 0
        self._nextCheckTime = now + (self._checkInterval or 1)
        self:InitializeAllBallStates()
        return
    end

    self._eventEnumValue = evt
    self._proxy:RegisterEvent(evt)
    self._eventRegistered = true
    self._useEvent = true
end

--- 世界事件分发
function XBuffScript8030550:HandleEvent(eventType, eventArgs)
    Base.HandleEvent(self, eventType, eventArgs)

    if self._eventEnumValue == nil or eventType ~= self._eventEnumValue then
        return
    end

    -- 调试打印（当前关闭）：print("发球发球发球发球发球发球发球发球")
    if self._useEvent then
        self:OnSkillBallChargeChanged(eventArgs)
    end
end

--- 【事件模式】某角色的球数变化 ⇒ 只在"减少"时按减少量给己方角色叠层
---@param args table { NpcId, Layer, BallType, OldValue, NewValue }
function XBuffScript8030550:OnSkillBallChargeChanged(args)
    if args == nil then
        return
    end

    self:EnsureRuntimeDefaults()

    local npcId = args.NpcId
    local layer = args.Layer
    local ballType = args.BallType
    local delta = (args.NewValue or 0) - (args.OldValue or 0)

    if delta >= 0 then
        return
    end
    if not self:IsTargetOwner(npcId) then
        return
    end
    if not self:IsBallCounted(layer, ballType) then
        return
    end

    self:ApplyTargetBuff(-delta, npcId)
end

------------【轮询模式】仅在没有 Haru2SkillBallChargeChanged 的分支使用------------

--- 读取指定角色的球数（失败沿用上一份有效值；初始化阶段失败返回 nil）
---@param npcId number
---@param fallbackState table|nil
---@return table|nil
function XBuffScript8030550:ReadBallState(npcId, fallbackState)
    local state = {}
    local minLayer = self._minLayer or 1
    local maxLayer = self._maxLayer or 8
    local types = self._countBallTypes or { [1] = true, [2] = true, [3] = true }

    for layer = minLayer, maxLayer do
        state[layer] = {}
        for ballType, enable in pairs(types) do
            if enable then
                local ok, value = pcall(function()
                    return self._proxy:GetChargeSkillBallCount(npcId, layer, ballType)
                end)

                if not ok or type(value) ~= "number" then
                    local fallbackValue = fallbackState and fallbackState[layer] and fallbackState[layer][ballType]
                    if fallbackValue == nil then
                        return nil
                    end
                    value = fallbackValue
                end

                state[layer][ballType] = value
            end
        end
    end

    return state
end

--- 为所有需要检测的角色建立初始球数基线
function XBuffScript8030550:InitializeAllBallStates()
    self._lastBallStates = self._lastBallStates or {}
    for _, uuid in ipairs(self:GetFriendlyUuids()) do
        local state = self:ReadBallState(uuid, nil)
        if state ~= nil then
            self._lastBallStates[uuid] = state
        end
    end
end

--- 比较某角色本次与上次球数，返回净减少量
---@param npcId number
---@return boolean changed, number consumeCount
function XBuffScript8030550:CheckBallConsume(npcId)
    local lastState = (self._lastBallStates or {})[npcId]
    if lastState == nil then
        return false, 0
    end

    local currentState = self:ReadBallState(npcId, lastState)
    if currentState == nil then
        return false, 0
    end

    local totalConsume = 0
    local minLayer = self._minLayer or 1
    local maxLayer = self._maxLayer or 8
    local types = self._countBallTypes or { [1] = true, [2] = true, [3] = true }

    for layer = minLayer, maxLayer do
        for ballType, enable in pairs(types) do
            if enable then
                local lastValue = lastState[layer] and lastState[layer][ballType] or 0
                local currentValue = currentState[layer] and currentState[layer][ballType] or 0
                if currentValue < lastValue then
                    totalConsume = totalConsume + (lastValue - currentValue)
                end
            end
        end
    end

    self._lastBallStates[npcId] = currentState
    return totalConsume > 0, totalConsume
end

--- 每秒轮询（遍历己方每个角色）
---@param dt number
function XBuffScript8030550:Update(dt)
    Base.Update(self, dt)

    self:EnsureRuntimeDefaults()

    -- 调试打印（当前关闭）：每 5 秒打印存在时长
    self._existTime = (self._existTime or 0) + dt
    if self._existTime >= (self._nextExistLogTime or 5) then
        self._nextExistLogTime = self._existTime + (self._existLogInterval or 5)
        -- print(string.format("[8030550] 已存在 %.1f 秒", self._existTime))
    end

    if self._useEvent then
        return
    end

    if not self._proxy:CheckNpc(self._uuid) then
        return
    end

    local currentTime = self._proxy:GetNpcTime(self._uuid) or 0
    if currentTime < (self._nextCheckTime or 0) then
        return
    end
    self._nextCheckTime = currentTime + (self._checkInterval or 1)

    for _, uuid in ipairs(self:GetFriendlyUuids()) do
        if self._lastBallStates[uuid] == nil then
            local state = self:ReadBallState(uuid, nil)
            if state ~= nil then
                self._lastBallStates[uuid] = state
            end
        else
            local changed, consumeCount = self:CheckBallConsume(uuid)
            if changed then
                self:ApplyTargetBuff(consumeCount, uuid)
            end
        end
    end
end

------------共用出口------------

--- 本次消球 ⇒ 给【己方角色】叠加 8030551
---@param consumeCount number 本次消球数（= 层数）
---@param sourceNpcId number|nil 消球的角色（_applyToAllFriendly=false 时只给他）
function XBuffScript8030550:ApplyTargetBuff(consumeCount, sourceNpcId)
    if consumeCount == nil or consumeCount <= 0 then
        return
    end

    self._totalConsume = (self._totalConsume or 0) + consumeCount
    local buffId = self._targetBuffId or 8030551

    local targets = {}
    if self._applyToAllFriendly then
        targets = self:GetFriendlyUuids()
    elseif sourceNpcId ~= nil and sourceNpcId ~= 0 then
        targets[1] = sourceNpcId
    else
        targets[1] = self._uuid
    end

    for _, uuid in ipairs(targets) do
        if uuid ~= nil and uuid ~= 0 then
            pcall(function()
                self._proxy:ApplyMagic(self._uuid, uuid, buffId, 1, 0, consumeCount)
            end)
        end
    end
end

function XBuffScript8030550:Terminate()
    if self._proxy ~= nil and self._eventRegistered and self._eventEnumValue ~= nil then
        pcall(function()
            self._proxy:UnregisterEvent(self._eventEnumValue)
        end)
    end
    Base.Terminate(self)
end

return XBuffScript8030550


