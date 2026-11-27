--[[
    【脚本用途】
    8500009「状态树节点追踪」：把状态树每跳一个节点就打印出来（A → B 形式，带节点 id 与名称）。
    - 同一帧内连续跳多个节点也**按顺序全部打印**
    - 由 Buff_8500000（格挡）在**首次进入时**施加，只加一次

    【打印示例】
    [8500009][状态树] #1  (起始) → [12]格挡loop t=40.112
    [8500009][状态树] #2  [12]格挡loop → [13]格挡结束 t=41.233
    [8500009][状态树] 结束(Terminate)  共记录节点跳转  17 次

    【说明】原「机制清场」逻辑已移除（清理改由各主控 lua / 状态树收场 buff 负责）。
    【缺口】需要「状态树进入节点」的事件（能给出 节点id + 名称），见 InitEventCallBackRegister 的 TODO。
]]

local Base = require("Buff/BuffBase/XBuffBase")

---@class XBuffScript8500009 : XBuffBase
local XBuffScript8500009 = XDlcScriptManager.RegBuffScript(8500009, "XBuffScript8500009", Base)

-- ★ 调试打印总开关
local DEBUG_LOG = true

-- ★ 日志输出：print 在本工程【不进控制台】，统一走 XLog（带 print 兜底）
local function LOGW(...)
    local n = select("#", ...)
    local parts = {}
    for i = 1, n do parts[i] = tostring((select(i, ...))) end
    local text = table.concat(parts, " ")
    if XLog and XLog.Warning then XLog.Warning(text) else print(text) end
end
-- ★ 状态树 8503 节点 StateGuid → 名称 映射（由 8503.json 自动导出，共 84 条）
local STATE_GUID_NAMES = {
    [850300000] = "Root",
    [850300001] = "Root",
    [850300002] = "Root",
    [850300004] = "存活",
    [850300005] = "非战斗中",
    [850300006] = "挂机idle",
    [850300007] = "战斗中",
    [850300008] = "被动行为",
    [850300009] = "ODBreak",
    [850300010] = "破韧",
    [850300011] = "受击状态",
    [850300012] = "主动行为",
    [850300013] = "OD前",
    [850300014] = "Attack01",
    [850300015] = "Attack02",
    [850300016] = "Attack03",
    [850300017] = "Attack04",
    [850300018] = "Attack05",
    [850300019] = "OD中",
    [850300020] = "Attack06",
    [850300021] = "Attack07",
    [850300022] = "Attack08",
    [850300023] = "Attack09",
    [850300024] = "Attack10",
    [850300025] = "徘徊游荡",
    [850300027] = "通用闪避状态",
    [850300029] = "特殊状态",
    [850300039] = "格挡",
    [850300063] = "霸体",
    [850300065] = "挥舞巨钳",
    [850300094] = "被打断状态",
    [850300095] = "delay过渡",
    [850300096] = "破韧行为",
    [850300097] = "FC时瘫痪",
    [850300098] = "被弹刀动作",
    [850300099] = "状态判定",
    [850300100] = "测试节点",
    [850300101] = "反击",
    [850300102] = "强制施放必杀",
    [850300103] = "被嘲讽",
    [850300104] = "近距离抉择",
    [850300105] = "远距离抉择",
    [850300031] = "游荡",
    [850300032] = "靠近游荡",
    [850300033] = "技能",
    [850300034] = "近距离技能",
    [850300035] = "挥舞巨钳",
    [850300036] = "冲锋起手-远目标",
    [850300037] = "嘲讽技能组",
    [850300068] = "挥舞巨钳",
    [850300069] = "冲锋起手-远目标",
    [850300070] = "远距离技能",
    [850300071] = "冲锋起手",
    [850300072] = "必杀",
    [850300073] = "大防反起手",
    [850300074] = "连招技能",
    [850300075] = "冲锋中",
    [850300076] = "冲锋下砸",
    [850300106] = "冲锋结束",
    [850300107] = "大防反收招",
    [850300108] = "大防反破盾",
    [850300003] = "死亡",
    [850300030] = "格挡开始",
    [850300040] = "格挡失败",
    [850300028] = "临时的移除buff",
    [850300038] = "格挡loop",
    [850300045] = "格挡结束",
    [850300026] = "清理格挡",
    [850300041] = "闪避",
    [850300050] = "格挡弹刀",
    [850300046] = "暂定一次攻击",
    [850300042] = "闪避开始",
    [850300043] = "闪避loop",
    [850300044] = "闪避结束",
    [850300048] = "暂定一次闪避攻击",
    [850300051] = "清理闪避",
    [850300047] = "霸体开始",
    [850300049] = "霸体loop",
    [850300052] = "霸体结束",
    [850300053] = "霸体拼刀",
    [850300054] = "暂定一次霸体攻击",
    [850300055] = "霸体失败",
    [850300056] = "清理霸体",
    [850300057] = "处决状态",
}

-- 查节点名（查不到返回 "未知(guid)"）
local function ResolveStateName(guid)
    local n = STATE_GUID_NAMES[guid]
    return n ~= nil and n or ("未知(" .. tostring(guid) .. ")")
end

function XBuffScript8500009:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)

    ------------配置------------
    self._baseBuffId = 8500009

    ------------运行数据------------
    self._nodeSeq = 0
    self._prevId = nil
    self._prevName = nil
    self._lastActionId = nil -- 上一帧的动作 id（轮询用）

    ------------执行------------
    self:DBG("挂载(状态树节点追踪)  buff=", self._baseBuffId)
end

function XBuffScript8500009:DBG(...)
    if not DEBUG_LOG then
        return
    end
    LOGW("[8500009][状态树]", ...)
end

function XBuffScript8500009:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
end

-- ★ 状态树每进入一个节点都会走到这里（一次调用 = 一次跳转）
-- 打印形式：A(id+名称) → B(id+名称)；第一个节点显示「(起始) → B」
---@param stateId number @ 节点 id
---@param stateName string @ 节点名称
function XBuffScript8500009:OnStateTreeStateEntered(stateId, stateName)
    Base.OnStateTreeStateEntered(self, stateId, stateName)

    self._nodeSeq = self._nodeSeq + 1

    local fromText = "(起始)"
    if self._prevId ~= nil then
        fromText = "[" .. tostring(self._prevId) .. "]" .. tostring(self._prevName)
    end
        local name = (stateName ~= nil and stateName ~= "") and stateName or ResolveStateName(stateId)
    local toText = "[" .. tostring(stateId) .. "]" .. tostring(name)

    self:DBG("#" .. self._nodeSeq, fromText, "→", toText, "t=", string.format("%.3f", self._proxy:GetFightTime()))

    self._prevId = stateId
    self._prevName = stateName
end



-- ★ 轮询兜底：每帧比对"当前动作"，变化即打印（动作变化 ≈ 状态跳转；同帧多次跳只留最后一个）
function XBuffScript8500009:Update(dt)
    Base.Update(self, dt)

    if not DEBUG_LOG then
        return
    end

    local actionId = nil
    local actionType = -1
    local ok = pcall(function()
        local _, id, t = self._proxy:TryGetCurrentAction(self._uuid, 0, 0)
        actionId = id
        actionType = t
    end)
    if not ok or actionId == nil then
        return
    end

    if actionId ~= self._lastActionId then
        self._nodeSeq = self._nodeSeq + 1

        local fromText = "(起始)"
        if self._lastActionId ~= nil then
            fromText = "动作" .. tostring(self._lastActionId)
        end

        self:DBG("#" .. self._nodeSeq, fromText, "→ 动作", tostring(actionId), "(type=" .. tostring(actionType) .. ")", "t=", string.format("%.3f", self._proxy:GetFightTime()))

        self._lastActionId = actionId
    end
end

function XBuffScript8500009:Terminate()
    self:DBG("结束(Terminate)  共记录节点跳转 ", self._nodeSeq, " 次")
    Base.Terminate(self)
end

return XBuffScript8500009
