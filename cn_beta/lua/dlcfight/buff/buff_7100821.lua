--v1
-- @resource-collect reviewed 7ad4d263440d8734d4e38c00af64837a5552f2ae54a7270ade518ad46022ee43
-- 7.0指挥官正式buff：动力甲7100821～7100824共用脚本7100821，入口等级固定为1。
-- 生命上限分别提供30%、60%、100%、0；闪避上限分别提供0、0、150点、300点，两种效果独立取最大。
-- 每个有效入口承担“本入口数值－剩余低档最高数值”的差额；各入口贡献相加等于当前最大值。
-- 首次安全Update及入口增删后的Update重算，只更新本入口已经施加的差额，不在初始化同步添加Buff。
-- 移除按同步记录撤还实际贡献，不按移除现场的低档资格推测；中途增删、控制权交接不会重复增减。
-- 同步黑板按Npc隔离：入口ID×10为实例归属，入口ID×10＋1为生命万分比贡献，入口ID×10＋2为闪避点数贡献。
-- 固定12个同步整数保留零值凭据，不创建协调器、辅助Buff或通用系统，不主动回血，不增加闪避回复率。
-- 源表交接：d单位D100.xlsm／效果；821～824的E列BuffScriptId均为7100821，F列MagicFunc及G～R列参数留空。
-- U／V列Duration／MaxDuration为-1，AA列Limit为1；不配置覆盖、互斥或额外挂载7100530。
-- 导出Buff还需确认IsDifferentPart=0、IsDifferentCaster=0，同一入口不能按部位或施加者创建多个实例。
-- 本脚本只负责生命和闪避上限，7100825的UT收益由独立注册Buff脚本处理。

-- 移除清理：按实例归属和每项同步贡献逐项撤还，防重复扣除；不写回旧绝对属性，不清除其他入口，剩余动力甲在安全Update重算最大值。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")

--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100821 : XBuffBase
---@field IsDebug boolean 在Ctor缓存调试开关，避免文件级非模块变量
---@field _entryBuffIds table<number> 连续入口Buff编号数组，按装备档位排列
---@field _lifePercentByEntry table<number> 连续生命上限加成数组，单位为万分比
---@field _dodgePointsByEntry table<number> 连续闪避上限加成数组，单位为能量点
---@field _entryIndex number 本入口在固定数组中的索引
---@field _ownerBBKey number 本入口同步实例归属键
---@field _lifeBBKey number 本入口同步生命贡献键
---@field _dodgeBBKey number 本入口同步闪避贡献键
---@field _hasControl boolean 当前是否持有控制权
---@field _isTerminated boolean 本实例是否已经结束
---@field _hasContributionRecord boolean 本实例是否已确认同步贡献记录
---@field _needsRefresh boolean 是否等待安全更新点重算贡献
local XBuffScript7100821 = XDlcScriptManager.RegBuffScript(7100821, "XBuffScript7100821", Base)

--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100821:Ctor()
    self.IsDebug = XMain.IsDebug
    self._luaEventDict = {}
    self._entryBuffIds = { 7100821, 7100822, 7100823, 7100824 }
    self._lifePercentByEntry = { 3000, 6000, 10000, 0 }
    self._dodgePointsByEntry = { 0, 0, 150, 300 }
    self._entryIndex = 0
    self._ownerBBKey = 0
    self._lifeBBKey = 0
    self._dodgeBBKey = 0
    self._hasControl = false
    self._isTerminated = false
    self._hasContributionRecord = false
    self._needsRefresh = false
end

---@param isGainControl boolean 是否为控制权接管
function XBuffScript7100821:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._isTerminated then
        return
    end

    self._hasControl = true
    self._hasContributionRecord = false
    self._needsRefresh = false
    self._entryIndex = self._buffId - self._entryBuffIds[1] + 1
    local level = self._proxy:GetBuffLevel()
    if self._entryIndex < 1 or self._entryIndex > #self._entryBuffIds or level ~= 1 then
        XLog.Error("[动力甲7100821] 入口配置错误，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，等级=" .. level .. "；仅支持7100821～7100824固定一级")
        return
    end

    self._ownerBBKey = self._buffId * 10
    self._lifeBBKey = self._ownerBBKey + 1
    self._dodgeBBKey = self._ownerBBKey + 2
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, self._ownerBBKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, self._lifeBBKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, self._dodgeBBKey)

    local hasOwner, ownerUUID = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey)
    if hasOwner and ownerUUID == self._buffUUID then
        local hasLife, lifePercent = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._lifeBBKey)
        local hasDodge, dodgePoints = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._dodgeBBKey)
        if not hasLife or not hasDodge then
            XLog.Error("[动力甲7100821] 同步贡献记录缺失，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "；停止补加，不能猜测已有属性增量")
            return
        end
        if self.IsDebug then
            XLog.Debug("[动力甲7100821] 恢复本实例贡献，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，生命万分比=" .. lifePercent .. "，闪避点数=" .. dodgePoints .. "，接管控制=" .. tostring(isGainControl))
        end
    elseif hasOwner and ownerUUID ~= 0 then
        XLog.Error("[动力甲7100821] 同入口存在其他实例记录，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，记录实例=" .. ownerUUID .. "；请核对Limit=1及施加者、部位隔离配置")
        return
    elseif isGainControl then
        -- 接管必须恢复已有凭据；未收到同步记录时不能把已有收益再次补加。
        XLog.Error("[动力甲7100821] 接管控制缺少本实例同步凭据，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "；停止补加，需核对黑板同步")
        return
    else
        -- 新实例先创建零值记录，最后登记归属；初始化不添加Buff，也不改变任何属性。
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._lifeBBKey, 0)
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._dodgeBBKey, 0)
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey, self._buffUUID)
        if self.IsDebug then
            XLog.Debug("[动力甲7100821] 获得入口资格，等待安全更新，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，生命万分比=" .. self._lifePercentByEntry[self._entryIndex] .. "，闪避点数=" .. self._dodgePointsByEntry[self._entryIndex])
        end
    end

    self._hasContributionRecord = true
    self._needsRefresh = true
end

function XBuffScript7100821:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEvent(EWorldEvent.NpcAddBuff)
    self._proxy:RegisterEvent(EWorldEvent.NpcRemoveBuff)
end

--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterNpcUUID number 施加者Npc编号
---@param npcUUID number 宿主Npc编号
---@param buffId number 新增入口Buff配置编号
---@param buffKinds table Buff种类列表，由基类按正式事件传入
---@param buffUUId number 新增Buff运行时实例编号
function XBuffScript7100821:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if not self._hasControl or self._isTerminated or npcUUID ~= self._uuid or buffId < self._entryBuffIds[1] or buffId > self._entryBuffIds[#self._entryBuffIds] then
        return
    end
    self._needsRefresh = true
    if self.IsDebug then
        XLog.Debug("[动力甲7100821] 入口增加，待重算贡献，角色=" .. npcUUID .. "，本入口=" .. self._buffId .. "，新增Buff=" .. buffId .. "，新增实例=" .. buffUUId .. "，施加者=" .. casterNpcUUID)
    end
end

---@param casterNpcUUID number 施加者Npc编号
---@param npcUUID number 宿主Npc编号
---@param buffId number 移除入口Buff配置编号
---@param buffKinds table Buff种类列表，由基类按正式事件传入
---@param buffUUId number 移除Buff运行时实例编号
function XBuffScript7100821:OnNpcRemoveBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    Base.OnNpcRemoveBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUId)
    if not self._hasControl or self._isTerminated or npcUUID ~= self._uuid or buffId < self._entryBuffIds[1] or buffId > self._entryBuffIds[#self._entryBuffIds] then
        return
    end
    -- 移除事件早于ID／Kind索引清理；这里只标记，后续Update才查询剩余入口。
    self._needsRefresh = true
    if self.IsDebug then
        XLog.Debug("[动力甲7100821] 入口移除，待重算贡献，角色=" .. npcUUID .. "，本入口=" .. self._buffId .. "，移除Buff=" .. buffId .. "，移除实例=" .. buffUUId .. "，施加者=" .. casterNpcUUID)
    end
end

--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 本帧间隔，单位为秒
function XBuffScript7100821:Update(dt)
    Base.Update(self, dt)
    if self._isTerminated or not self._hasControl or not self._hasContributionRecord or not self._needsRefresh then
        return
    end
    -- 先消费本轮标记，若正式接口同步引发入口变化，事件仍可为下一轮重新置位。
    self._needsRefresh = false
    self:RefreshContribution()
end

function XBuffScript7100821:CancelControl()
    local hadControl = self._hasControl
    self._hasControl = false
    self._needsRefresh = false
    Base.CancelControl(self)
    if hadControl and self.IsDebug then
        XLog.Debug("[动力甲7100821] 失去控制，保留同步贡献，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "；接管端从已有凭据恢复")
    end
end

function XBuffScript7100821:Terminate()
    if self._isTerminated then
        return
    end
    self._isTerminated = true
    self._needsRefresh = false
    -- 析构以正式同步贡献为准，不依赖本地初始化/接管成功标记；无控制权时交给当前主控清理。
    if self._hasControl and self._ownerBBKey ~= 0 and self._proxy:CheckActorExist(self._uuid) then
        local hasOwner, ownerUUID = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey)
        if hasOwner and ownerUUID == self._buffUUID then
            local hasLife, lifePercent = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._lifeBBKey)
            local hasDodge, dodgePoints = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._dodgeBBKey)
            -- 各属性独立撤还；一项凭据缺失不能使另一项已确认的加成残留，未知项不猜数值。
            if hasLife then
                self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._lifeBBKey, 0)
                if lifePercent ~= 0 then
                    self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.Life, 0, -lifePercent)
                end
            else
                XLog.Error("[动力甲7100821] 移除时第一项属性贡献缺失，未猜测扣除量，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，属性=" .. ENpcAttrib.Life)
            end
            if self._hasControl then
                if hasDodge then
                    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._dodgeBBKey, 0)
                    if dodgePoints ~= 0 then
                        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.DodgeEnergy, -dodgePoints, 0)
                    end
                else
                    XLog.Error("[动力甲7100821] 移除时第二项属性贡献缺失，未猜测扣除量，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，属性=" .. ENpcAttrib.DodgeEnergy)
                end
                if self._hasControl and hasLife and hasDodge then
                    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey, 0)
                    if self.IsDebug then
                        XLog.Debug("[动力甲7100821] 入口结束，只撤实际贡献；角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，第一项撤还=" .. lifePercent .. "，第二项撤还=" .. dodgePoints)
                    end
                end
            end
        else
            XLog.Error("[动力甲7100821] 移除时贡献归属缺失或不符，未撤其他实例加成，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID)
        end
    end
    self._hasControl = false
    self._hasContributionRecord = false
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript7100821:RefreshContribution()
    local lowerLifePercent = 0
    local lowerDodgePoints = 0
    for index = 1, self._entryIndex - 1 do
        local exists, level = self._proxy:TryQueryBuffLevel(self._uuid, self._entryBuffIds[index])
        if exists and level == 1 then
            if self._lifePercentByEntry[index] > lowerLifePercent then
                lowerLifePercent = self._lifePercentByEntry[index]
            end
            if self._dodgePointsByEntry[index] > lowerDodgePoints then
                lowerDodgePoints = self._dodgePointsByEntry[index]
            end
        end
    end

    local desiredLifePercent = self._lifePercentByEntry[self._entryIndex] - lowerLifePercent
    local desiredDodgePoints = self._dodgePointsByEntry[self._entryIndex] - lowerDodgePoints
    if desiredLifePercent < 0 then
        desiredLifePercent = 0
    end
    if desiredDodgePoints < 0 then
        desiredDodgePoints = 0
    end

    local hasLife, appliedLifePercent = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._lifeBBKey)
    local hasDodge, appliedDodgePoints = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._dodgeBBKey)
    if not hasLife or not hasDodge then
        self._hasContributionRecord = false
        XLog.Error("[动力甲7100821] 重算时同步贡献丢失，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "；停止补加，需核对黑板同步")
        return
    end

    local lifeDelta = desiredLifePercent - appliedLifePercent
    if lifeDelta ~= 0 then
        -- 先登记目标贡献，属性通知若同步结束本实例，Terminate撤还的就是已写入的新贡献。
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._lifeBBKey, desiredLifePercent)
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.Life, 0, lifeDelta)
        if self._isTerminated or not self._hasControl then
            return
        end
        if self.IsDebug then
            XLog.Debug("[动力甲7100821] 生命上限贡献更新，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，属性=" .. ENpcAttrib.Life .. "，低档最高万分比=" .. lowerLifePercent .. "，本入口万分比=" .. desiredLifePercent .. "，本次差额=" .. lifeDelta)
        end
    end

    local dodgeDelta = desiredDodgePoints - appliedDodgePoints
    if dodgeDelta ~= 0 then
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._dodgeBBKey, desiredDodgePoints)
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.DodgeEnergy, dodgeDelta, 0)
        if self._isTerminated or not self._hasControl then
            return
        end
        if self.IsDebug then
            XLog.Debug("[动力甲7100821] 闪避上限贡献更新，角色=" .. self._uuid .. "，Buff=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，属性=" .. ENpcAttrib.DodgeEnergy .. "，低档最高点数=" .. lowerDodgePoints .. "，本入口点数=" .. desiredDodgePoints .. "，本次差额=" .. dodgeDelta)
        end
    end
end

return XBuffScript7100821
