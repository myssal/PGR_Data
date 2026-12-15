--v1
-- 主词缀7100537可挂在指挥官或当前锁定目标；只认本端指挥官自施加7000045。
-- 两处都挂时优先使用指挥官实例，防止同一次标记重复施加眩晕。
-- 当前目标须为存活敌方普通小怪，且没有红格挡、蓝闪避、黄霸体状态标记或高亮色球；精英、首领不施加眩晕。
-- 通用状态Kind为1000528/1000527/1000542；旧怪物状态Kind为8500000/8500030/8500060。
-- 可调眩晕时间由7100539的增益表控制，单位为秒；既有3秒保持，不在脚本中改时长。
-- 7100539的同号添加增益效果须按三级配置，按当前主增益的合法整数等级1、2、3原样传级。
-- 各级效果直接使用用户最新表格；持续时间仍是表内统一3秒，本文件不修改表或自行放大数值。
-- 没有球槽的普通小怪仍可眩晕；已持有色球状态标记时直接拒绝，不依赖UI球槽是否同步。
-- 参数和普通数组在Ctor创建；日志直接使用XLog，不在Update轮询或创建自定义模块。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100537 : XBuffBase
---@field _colorStateBuffKinds table<integer> 红格挡、蓝闪避、黄霸体的通用及旧版Buff Kind数组
local XBuffScript7100537 = XDlcScriptManager.RegBuffScript(7100537, "XBuffScript7100537", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100537:Ctor(proxy)
    self._proxy = proxy
    self._isDebug = XMain.IsDebug
    self._commanderNpcId = 7000
    self._affixBuffId = 7100537
    self._strongJumpBuffId = 7000045
    self._stunBuffMagicId = 7100539
    self._ballSlotMaxCount = 6
    self._ballStateHighlight = 3
    self._colorStateBuffKinds = { 1000528, 1000527, 1000542, 8500000, 8500030, 8500060 }
end

function XBuffScript7100537:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._isDebug then
        XLog.Debug(string.format("[指挥官词缀7100537] 初始化，等待自施加7000045；宿主=%s；接管=%s；修订=20261202_女指适配", tostring(self._uuid), tostring(isGainControl)))
    end
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterNpcUUID number 新增标记的施加者实体编号
---@param npcUUID number 新增标记的接收者实体编号
---@param buffId number 新增标记的配置编号
---@param buffUUId number 新增标记的运行时编号
function XBuffScript7100537:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)

    -- 全场Buff实例都会收到此事件；只认本端指挥官把7000045加给自己。
    if buffId ~= self._strongJumpBuffId then
        return
    end
    local commanderUUID = self._proxy:GetLocalPlayerNpcId()
    if commanderUUID == nil or commanderUUID == 0
        or npcUUID ~= commanderUUID or casterNpcUUID ~= commanderUUID then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 非本端指挥官自施加7000045，取消眩晕；指挥官=%s；施加者=%s；接收者=%s", tostring(commanderUUID), tostring(casterNpcUUID), tostring(npcUUID)))
        end
        return
    end
    if self._isDebug then
        XLog.Debug(string.format("[指挥官词缀7100537] 获得自施加7000045，检查当前目标；指挥官=%s；宿主=%s；标记运行编号=%s", tostring(commanderUUID), tostring(self._uuid), tostring(buffUUId)))
    end

    local ownerTemplate = self._proxy:GetNpcTemplate(commanderUUID)
    if ownerTemplate == nil
        or ownerTemplate.BaseNpcId ~= self._commanderNpcId and ownerTemplate.Id ~= self._commanderNpcId
            and ownerTemplate.BaseNpcId ~= 7101 and ownerTemplate.Id ~= 7101 then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 模板不是指挥官，取消眩晕；角色=%s；模板=%s", tostring(commanderUUID), tostring(ownerTemplate and ownerTemplate.Id)))
        end
        return
    end

    -- 第一个返回值是锁定点编号，第二个才是被锁定目标所属的实体编号。
    local _, targetUUID = self._proxy:GetLockTarget()
    if targetUUID == nil or targetUUID == 0 or targetUUID == commanderUUID
        or not self._proxy:CheckNpc(targetUUID) then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 当前锁定目标无效，取消眩晕；指挥官=%s；目标=%s", tostring(commanderUUID), tostring(targetUUID)))
        end
        return
    end

    -- 主词缀通常由指挥官持有；兼容配置或GM测试把7100537挂在当前目标上的情况。
    -- 若两边都持有，只让指挥官实例处理，避免同一个7000045事件重复施加眩晕。
    if self._uuid ~= commanderUUID and self._uuid ~= targetUUID then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] Buff不在指挥官或当前目标上，跳过；宿主=%s；指挥官=%s；目标=%s", tostring(self._uuid), tostring(commanderUUID), tostring(targetUUID)))
        end
        return
    end
    if self._uuid == targetUUID and self._uuid ~= commanderUUID
        and self._proxy:CheckBuffByKind(commanderUUID, self._affixBuffId) then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 指挥官实例优先，本目标实例跳过；指挥官=%s；目标=%s", tostring(commanderUUID), tostring(targetUUID)))
        end
        return
    end

    local targetTemplate = self._proxy:GetNpcTemplate(targetUUID)
    -- 单位表Kind为3才是普通小怪；4为精英、5为首领，均不施加眩晕。
    if targetTemplate == nil or targetTemplate.Kind ~= ENpcKind.NormalMonster then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 目标不是普通小怪，取消眩晕；目标=%s；种类=%s", tostring(targetUUID), tostring(targetTemplate and targetTemplate.Kind)))
        end
        return
    end
    if self._proxy:IsNpcDead(targetUUID)
        or self._proxy:GetNpcCamp(targetUUID) == self._proxy:GetNpcCamp(commanderUUID) then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 目标死亡或同阵营，取消眩晕；指挥官=%s；目标=%s", tostring(commanderUUID), tostring(targetUUID)))
        end
        return
    end
    local isColorBallState, stateBuffKind, ballColor, ballIndex = self:IsTargetInColorBallState(targetUUID)
    if isColorBallState then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 目标处于色球状态，取消眩晕；角色=%s；目标=%s；状态Kind=%s；球颜色=%s；槽位=%s；眩晕效果=7100539", tostring(commanderUUID), tostring(targetUUID), tostring(stateBuffKind), tostring(ballColor), tostring(ballIndex)))
        end
        return
    end

    local level = self._proxy:GetBuffLevel()
    if type(level) ~= "number" or level < 1 or level > 3 or level % 1 ~= 0 then
        if self._isDebug then
            XLog.Debug(string.format("[指挥官词缀7100537] 等级非法，取消眩晕；目标=%s；等级=%s", tostring(targetUUID), tostring(level)))
        end
        return
    end

    -- 7100539必须配成有持续时间的Buff；同号添加Buff效果负责施加，眩晕时长由表控制。
    -- 以本次添加事件为准，不额外检查伤害、动作或距离，也不延迟重新索敌。
    self._proxy:ApplyMagic(commanderUUID, targetUUID, self._stunBuffMagicId, level)
    if self._isDebug then
        XLog.Debug(string.format("[指挥官词缀7100537] 非色球小怪，已请求施加7100539眩晕；指挥官=%s；目标=%s；等级=%s；标记运行编号=%s", tostring(commanderUUID), tostring(targetUUID), tostring(level), tostring(buffUUId)))
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
function XBuffScript7100537:Terminate()
    if self._isDebug then
        XLog.Debug(string.format("[指挥官词缀7100537] 增益结束，注销7000045监听；宿主=%s", tostring(self._uuid)))
    end
    self._proxy:UnregisterEvent(EWorldEvent.NpcAddBuff)
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript7100537:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
end

-- 先检查正式状态标记，兼容状态树和旧怪物脚本；无标记时再检查红、蓝、黄高亮球。
-- 未点亮、待激活和灰置球本身不算正在执行色球流程；没有球槽的普通小怪允许眩晕。
---@param targetUUID number 当前锁定敌人的实体编号
---@return boolean isColorBallState 是否持有色球状态或存在高亮色球
---@return number stateBuffKind 命中的状态Kind，球槽命中时为0
---@return number ballColor 高亮球颜色，状态Kind命中时为0
---@return number ballIndex 高亮球槽位，状态Kind命中时为0
function XBuffScript7100537:IsTargetInColorBallState(targetUUID)
    local kinds = self._colorStateBuffKinds
    for index = 1, #kinds do
        local kind = kinds[index]
        if self._proxy:CheckBuffByKind(targetUUID, kind) then
            return true, kind, 0, 0
        end
    end
    for index = 1, self._ballSlotMaxCount do
        -- 正式接口对没有球槽的目标返回Color/State/Index全0；代理复用结果表，必须当次读完。
        local context = self._proxy:GetBallSlotContext(index, targetUUID)
        if context ~= nil and context.State == self._ballStateHighlight
            and (context.Color == 1 or context.Color == 2 or context.Color == 3) then
            return true, 0, context.Color, index
        end
    end
    return false, 0, 0, 0
end

return XBuffScript7100537
