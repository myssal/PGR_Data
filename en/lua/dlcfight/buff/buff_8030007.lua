--[[
    脚本说明：
    1. 新工程路径：
       F:\kuro-7.0\Doc\ToolTable3D
    2. 新工程目标表格：
       F:\kuro-7.0\Doc\ToolTable3D\d单位G015.xlsm
    3. 新工程效果配置：
       新效果ID：8030007
       Lua脚本ID：8030007
       游戏内效果名：烬火袄现Ⅰ
       效果名称/说明：
       烬火袄现-行为树：角色在消耗信号球后，检测本次消耗量并触发 Boss 端的火属性弱点逻辑
    4. 旧工程复现来源：
       F:\kuro-7.0\Doc\ToolTable\x效果D025.xlsm
    5. 旧工程行为树来源：
       “行为树”工作表中的行为树ID 785336
    6. 对应老工程逻辑：
       旧工程中，效果 785336 是挂载在玩家角色身上的“信号球消耗识别器”，
       它会持续观察角色的球数变化，一旦消耗发生，就根据单消 / 二消 / 三消的
       变化量，给 Boss 施加对应的火弱点效果。这里的“火弱点效果”在老工程表现为
       785337，且它对应的效果值与连续触发叠层有关。
    7. 本脚本职责：
       8030007 本身不直接负责最终的层数结算和持续时间控制，它的主要职责是：
       - 读取当前角色的信号球数量变化
       - 计算本次消耗了多少球
       - 找到当前 Boss
       - 根据消耗量触发对应的 Boss 端弱点应用
       在这一步里，脚本只是把“消耗事件”转换成“Boss 端的触发条件”，真正的
       具体弱点结算和层数维护，则由后续对应效果/BUFF 脚本承接。
    8. 关键语义：
       785336 / 8030007 的本质是“事件监听器 + 触发器”，不是最终状态数值脚本。
       也就是说，这里负责“拿到谁消耗了多少球，触发 Boss 端弱点”，而不是把层数
       和持续时间完全写死在这一层。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8030007 : XFightBase
local XBuffScript8030007 = XDlcScriptManager.RegBuffScript(8030007, "XBuffScript8030007", Base)

function XBuffScript8030007:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    -- 8030007 的老工程语义：
    -- 1. 预处理：确认宿主角色和 Boss 状态
    -- 2. 初始化：记录首次信号球数量，避免第一次触发误判
    -- 3. 判断逻辑：检测当前角色分项球数量是否减少
    -- 4. 特判：布偶熊等特殊角色应走老行为树中的分支逻辑
    self._bossWeaknessMagicId = 8030008
    self._dollBearNpcId = 1141
    self._bossWeaknessLayer = 0
    self._lastBallState = nil
    self._bossUUID = nil
    self._ready = false
end

--- 预处理：确认宿主有效，并缓存 Boss UUID。
function XBuffScript8030007:PrepareRuntimeState()
    if self._ready then
        return true
    end

    if not self._proxy:CheckNpc(self._uuid) then
        return false
    end

    local template = self._proxy:GetNpcTemplate(self._uuid)
    if template == nil then
        return false
    end

    self._bossUUID = self:FindBoss()
    self._ready = true
    return true
end

--- 查找当前关卡中的 Boss。
---@return number|nil bossUUID
function XBuffScript8030007:FindBoss()
    for _, npcUUID in ipairs(self._proxy:GetNpcList()) do
        if npcUUID and npcUUID ~= 0 and self._proxy:CheckNpc(npcUUID) and
            not self._proxy:IsNpcDead(npcUUID) and
            self._proxy:GetNpcKind(npcUUID) == ENpcKind.BossMonster then
            return npcUUID
        end
    end

    return nil
end

--- 安全读取当前角色各层、各类型技能球的数量。
--- 初始化时没有可用旧值，只要任意一项读取失败就返回nil，等待下一帧重新初始化。
--- 运行过程中读取失败时沿用该项上一帧数值，避免把失败结果当成0而误判为消球。
---@param fallbackState table|nil @ 上一帧球数；初始化阶段传nil
---@return table|nil state
function XBuffScript8030007:ReadBallState(fallbackState)
    local state = {}
    for layer = 1, 8 do
        state[layer] = {}
        for _, ballType in ipairs({1, 2}) do
            local ok, value = pcall(function()
                return self._proxy:GetChargeSkillBallCount(self._uuid, layer, ballType)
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

    return state
end

--- 初始化：首次记录当前角色各层、各类型技能球的数量。
function XBuffScript8030007:InitializeBallState()
    local state = self:ReadBallState(nil)
    if state == nil then
        return false
    end

    self._lastBallState = state
    return true
end

--- 特判：老行为树中存在特殊角色分支，如布偶熊。
---@return boolean
function XBuffScript8030007:IsDollBear()
    local template = self._proxy:GetNpcTemplate(self._uuid)
    return template ~= nil and template.Id == self._dollBearNpcId
end

--- 判断逻辑：逐层、逐类型比较当前技能球数量与上一帧的差值。
--- 真正发生消耗的判定是：若当前值 < 上一帧值，则把这一层/这一类型的减少量累计起来。
--- 最后将所有减少量相加，得到本次真实消耗的球数。
function XBuffScript8030007:CheckBallConsume()
    -- 单项读取失败时，ReadBallState会保留该项上一帧数值。
    -- 接口恢复后再与保留值比较，真实消球仍可延后一帧补判，不会凭空增加层数。
    local currentState = self:ReadBallState(self._lastBallState)
    if currentState == nil then
        return false, 0
    end

    local totalConsume = 0
    if self._lastBallState ~= nil then
        for layer = 1, 8 do
            for _, ballType in ipairs({1, 2}) do
                local lastValue = self._lastBallState[layer] and self._lastBallState[layer][ballType] or 0
                local nowValue = currentState[layer] and currentState[layer][ballType] or 0
                if nowValue < lastValue then
                    totalConsume = totalConsume + (lastValue - nowValue)
                end
            end
        end
    end

    self._lastBallState = currentState

    if totalConsume <= 0 then
        return false, 0
    end

    return true, totalConsume
end

---@param dt number
function XBuffScript8030007:Update(dt)
   Base.Update(self, dt)

   if not self:PrepareRuntimeState() then
       return
   end

   if self._lastBallState == nil then
       self:InitializeBallState()
       return
   end

   local changed, consumeCount = self:CheckBallConsume()
   if not changed then
       return
   end

   if not self._bossUUID or not self._proxy:CheckNpc(self._bossUUID) or self._proxy:IsNpcDead(self._bossUUID) then
       self._bossUUID = self:FindBoss()
   end
   if not self._bossUUID then
       return
   end

   -- 只按“本次新增层数”处理，不再读取已有层数也不再算 baseLayer + applyCount。
   -- 语义是：
   -- 1. 只有 applyCount > 0 才继续触发加层逻辑。
   -- 2. 当前这次新增多少层，就直接应用多少层。
   -- 3. 该值做上限处理，最大 4 层。
   local applyCount = consumeCount
   if self:IsDollBear() then
       applyCount = math.min(consumeCount, 3)
   end

   if applyCount <= 0 then
       return
   end

   self._bossWeaknessLayer = applyCount
   if self._bossWeaknessLayer > 4 then
       self._bossWeaknessLayer = 4
   end

   -- 这里不再关心已有层数，直接按“新层数”应用这个同类 buff，
   -- 让其由 buff 系统按同类层数语义进行合并/刷新。
   self._proxy:ApplyMagic(self._uuid, self._bossUUID, self._bossWeaknessMagicId, 1, 0, self._bossWeaknessLayer)
end

function XBuffScript8030007:Terminate()
    Base.Terminate(self)
end

return XBuffScript8030007
