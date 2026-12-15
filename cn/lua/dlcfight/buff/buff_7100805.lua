--v3
-- @resource-collect magic 7100891 1
-- @resource-collect magic 7100894 1
-- @resource-collect reviewed fb86d870783101f592b3a0eec8cde2e6ec44077e1392791bdc78fb7ad3d98860
-- 刀五级7100805与枪五级7100815共用脚本，但各自独立提供攻击力、击破力百分之五十，双方同时存在合计百分之一百。
-- 可修改参数在Ctor：两个加成均为万分比5000；通过正式AddNpcAttribAdditiveOptimise加入同一个加成区，双方相加。
-- 初始化只登记同步贡献；首次Update补入本入口差额，重复添加、重复更新和镜像接管不会重复增加。
-- 移除只撤回本入口已经写入的贡献；另一入口和其他属性Buff的加成继续保留。
-- 同步Npc黑板键：入口ID乘十为实例归属，加一／加二为实际攻击／击破万分比贡献，刀枪互不继承。
-- 旧版专用辅助7100891／7100894仅用于清理旧共享五十加成，本版不再添加它们；已有表行和资源登记保留。
-- 只修改本Buff业务；不访问角色私有字段、不改Char_7000、不改按键和动作、不恢复旧绝对属性。
-- 移除清理：刀5和枪5各自撤还实际攻破贡献，双持100%删一个剩50%；同步凭据独立核对，避免本地标记丢失时漏撤，不覆盖其他属性来源。
--------------------------------------------------------------------require文件--------------------------------------------------------------------
local Base = require("Buff/BuffBase/XBuffBase")
--------------------------------------------------------------------注册实例--------------------------------------------------------------------
---@class XBuffScript7100805 : XBuffBase
---@field _attackBuffId number 旧版专用攻击辅助Buff
---@field _breakBuffId number 旧版专用击破辅助Buff
---@field _attackBonusPermyriad number 本入口攻击加成，万分比
---@field _breakBonusPermyriad number 本入口击破加成，万分比
---@field _ownerBBKey number 本入口同步实例归属键
---@field _attackBBKey number 本入口实际攻击贡献键
---@field _breakBBKey number 本入口实际击破贡献键
---@field _hasContributionRecord boolean 是否具备本实例的同步贡献
---@field _dirty boolean 是否等待安全更新
---@field _hasControl boolean 是否持有控制权
---@field _terminated boolean 是否已经结束
---@field _isDebug boolean 中文日志开关
local XBuffScript7100805 = XDlcScriptManager.RegBuffScript(7100805, "XBuffScript7100805", Base)
--------------------------------------------------------------------生命周期--------------------------------------------------------------------
function XBuffScript7100805:Ctor()
    self._attackBuffId = 7100891
    self._breakBuffId = 7100894
    self._attackBonusPermyriad = 5000
    self._breakBonusPermyriad = 5000
    self._ownerBBKey = 0
    self._attackBBKey = 0
    self._breakBBKey = 0
    self._hasContributionRecord = false
    self._dirty = true
    self._hasControl = false
    self._terminated = false
    self._isDebug = XMain.IsDebug
    self._luaEventDict = {}
end

---@param isGainControl boolean 是否重新取得控制权
function XBuffScript7100805:ScriptInit(isGainControl)
    if self._terminated then
        return
    end
    Base.ScriptInit(self, isGainControl)
    if self._proxy:GetBuffLevel() ~= 1 then
        XLog.Error("[装备攻破五级] 入口只支持等级1，角色=" .. tostring(self._uuid) .. "，入口=" .. tostring(self._buffId))
        return
    end
    self._hasControl = true
    self._ownerBBKey = self._buffId * 10
    self._attackBBKey = self._ownerBBKey + 1
    self._breakBBKey = self._ownerBBKey + 2
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, self._ownerBBKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, self._attackBBKey)
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, self._breakBBKey)
    local hasOwner, ownerUUID = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey)
    if hasOwner and ownerUUID ~= 0 then
        if ownerUUID ~= self._buffUUID then
            XLog.Error("[装备攻破五级] 同步贡献属于其他实例，停止补加，角色=" .. tostring(self._uuid) .. "，入口=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID) .. "，记录实例=" .. ownerUUID)
            return
        end
        local hasAttack = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._attackBBKey)
        local hasBreak = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._breakBBKey)
        if not hasAttack or not hasBreak then
            XLog.Error("[装备攻破五级] 接管时同步贡献缺失，停止补加，角色=" .. tostring(self._uuid) .. "，入口=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID))
            return
        end
    else
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._attackBBKey, 0)
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._breakBBKey, 0)
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey, self._buffUUID)
    end
    self._hasContributionRecord = true
    self._dirty = true
    if self._isDebug then
        XLog.Debug("[装备攻破五级] 独立入口初始化，等待安全更新；角色=" .. tostring(self._uuid) .. "，入口=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID) .. "，攻击万分比=" .. self._attackBonusPermyriad .. "，击破万分比=" .. self._breakBonusPermyriad
            .. "，重新接管=" .. tostring(isGainControl))
    end
end

function XBuffScript7100805:InitEventCallBackRegister()
    Base.InitEventCallBackRegister(self)
    self._proxy:RegisterEventByTarget(EWorldEvent.NpcAddBuff, self._uuid)
end
--------------------------------------------------------------------事件回调--------------------------------------------------------------------
---@param casterNpcUUID number Buff施加者
---@param npcUUID number Buff宿主
---@param buffId number Buff配置编号
---@param buffKinds userdata Buff种类
---@param buffUUID number Buff运行实例
function XBuffScript7100805:OnNpcAddBuffEvent(casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if self._terminated then
        return
    end
    Base.OnNpcAddBuffEvent(self, casterNpcUUID, npcUUID, buffId, buffKinds, buffUUID)
    if npcUUID == self._uuid and (buffId == self._attackBuffId or buffId == self._breakBuffId) then
        self._dirty = true
    end
end
--------------------------------------------------------------------ILuaFightScript--------------------------------------------------------------------
---@param dt number 帧间隔
function XBuffScript7100805:Update(dt)
    Base.Update(self, dt)
    if self._terminated or not self._hasControl or not self._hasContributionRecord or not self._dirty then
        return
    end
    self._dirty = false
    -- 兼容本任务旧共享版：正式RemoveBuff撤还旧辅助自带的五十，不把它计入任一新入口的贡献。
    if self._proxy:CheckBuffByKind(self._uuid, self._attackBuffId) then
        self._proxy:RemoveBuff(self._uuid, self._attackBuffId)
    end
    if self._terminated or not self._hasControl then
        return
    end
    if self._proxy:CheckBuffByKind(self._uuid, self._breakBuffId) then
        self._proxy:RemoveBuff(self._uuid, self._breakBuffId)
    end
    if self._terminated or not self._hasControl then
        return
    end
    self:RefreshContribution()
end

function XBuffScript7100805:CancelControl()
    self._hasControl = false
    self._dirty = false
    Base.CancelControl(self)
end

function XBuffScript7100805:Terminate()
    if self._terminated then
        return
    end
    self._terminated = true
    self._dirty = false
    -- 析构以正式同步贡献为准，不依赖本地初始化/接管成功标记；无控制权时交给当前主控清理。
    if self._hasControl and self._ownerBBKey ~= 0 and self._proxy:CheckActorExist(self._uuid) then
        local hasOwner, ownerUUID = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey)
        if hasOwner and ownerUUID == self._buffUUID then
            local hasAttack, attackPercent = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._attackBBKey)
            local hasBreak, breakPercent = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._breakBBKey)
            -- 各属性独立撤还；一项凭据缺失不能使另一项已确认的加成残留，未知项不猜数值。
            if hasAttack then
                self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._attackBBKey, 0)
                if attackPercent ~= 0 then
                    self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.Attack, 0, -attackPercent)
                end
            else
                XLog.Error("[装备攻破五级] 移除时第一项属性贡献缺失，未猜测扣除量，角色=" .. tostring(self._uuid) .. "，Buff=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID) .. "，属性=" .. ENpcAttrib.Attack)
            end
            if self._hasControl then
                if hasBreak then
                    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._breakBBKey, 0)
                    if breakPercent ~= 0 then
                        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.BreakDmg, 0, -breakPercent)
                    end
                else
                    XLog.Error("[装备攻破五级] 移除时第二项属性贡献缺失，未猜测扣除量，角色=" .. tostring(self._uuid) .. "，Buff=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID) .. "，属性=" .. ENpcAttrib.BreakDmg)
                end
                if self._hasControl and hasAttack and hasBreak then
                    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._ownerBBKey, 0)
                    if self._isDebug then
                        XLog.Debug("[装备攻破五级] 入口结束，只撤实际贡献；角色=" .. tostring(self._uuid) .. "，Buff=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID) .. "，第一项撤还=" .. attackPercent .. "，第二项撤还=" .. breakPercent)
                    end
                end
            end
        else
            XLog.Error("[装备攻破五级] 移除时贡献归属缺失或不符，未撤其他实例加成，角色=" .. tostring(self._uuid) .. "，Buff=" .. tostring(self._buffId) .. "，实例=" .. tostring(self._buffUUID))
        end
    end
    self._hasControl = false
    self._hasContributionRecord = false
    local npcUUID = self._proxy:GetSelfBuffNpcUUID()
    if npcUUID ~= 0 then
        self._proxy:UnregisterEventByTarget(EWorldEvent.NpcAddBuff, npcUUID)
    end
    Base.Terminate(self)
end

--------------------------------------------------------------------自定义函数--------------------------------------------------------------------
function XBuffScript7100805:RefreshContribution()
    local hasAttack, attackPercent = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._attackBBKey)
    local hasBreak, breakPercent = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._breakBBKey)
    if not hasAttack or not hasBreak then
        self._hasContributionRecord = false
        XLog.Error("[装备攻破五级] 属性贡献记录缺失，停止补加，角色=" .. self._uuid .. "，入口=" .. self._buffId .. "，实例=" .. self._buffUUID)
        return
    end
    local attackDelta = self._attackBonusPermyriad - attackPercent
    if attackDelta ~= 0 then
        -- 先写贡献再调用正式接口，属性通知同步结束Buff时，结束回调能准确撤还本次加成。
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._attackBBKey, self._attackBonusPermyriad)
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.Attack, 0, attackDelta)
        if self._terminated or not self._hasControl then
            return
        end
    end
    local breakDelta = self._breakBonusPermyriad - breakPercent
    if breakDelta ~= 0 then
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._breakBBKey, self._breakBonusPermyriad)
        self._proxy:AddNpcAttribAdditiveOptimise(self._uuid, ENpcAttrib.BreakDmg, 0, breakDelta)
        if self._terminated or not self._hasControl then
            return
        end
    end
    if self._isDebug and (attackDelta ~= 0 or breakDelta ~= 0) then
        XLog.Debug("[装备攻破五级] 本入口独立贡献已更新；角色=" .. self._uuid .. "，入口=" .. self._buffId .. "，实例=" .. self._buffUUID .. "，攻击本次差额=" .. attackDelta .. "，击破本次差额=" .. breakDelta .. "；刀枪同时存在时各五十、合计一百")
    end
end

return XBuffScript7100805
