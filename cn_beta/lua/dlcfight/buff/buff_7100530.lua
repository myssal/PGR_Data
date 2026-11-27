-- 指挥官闪避上限词缀：按等级增加上限，回复速度仍由效果表负责。
-- 等级参数依次为一级、二级、三级，单位为闪避能量点；一、二级200，三级99999为夸张验收值。
-- 三级仅供验收，验收后须重新定值；回复率仍由表格配置。
-- 只接受整数等级1..3；0禁用，其它等级拒绝。生效后缓存实际增量，结束不按当前等级重新计算。
-- 控制权接管不重复增加；本实例增量通过角色同步黑板保存，恢复后只撤还本实例的同步收益。
local DODGE_ENERGY_MAX_BONUS_BY_LEVEL = { 200, 200, 99999 }
local ENABLE_DEBUG_LOG = true
local LEVEL_LOG_INTERVAL_SECONDS = 5 -- 非法或禁用等级的重复日志间隔，单位为秒。

local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100530 = XDlcScriptManager.RegBuffScript(7100530, "XBuffScript7100530", Base)

function XBuffScript7100530:Ctor()
    self._appliedMaxBonus = 0
    self._hasControl = false
    self._terminated = false
end

function XBuffScript7100530:Debug(message)
    if ENABLE_DEBUG_LOG then
        XLog.Debug("[闪避上限7100530] 角色=" .. tostring(self._uuid)
            .. "，Buff=7100530，实例=" .. tostring(self._buffUUID) .. "，" .. message)
    end
end

function XBuffScript7100530:GetValidLevel()
    local level = self._proxy:GetBuffLevel()
    if type(level) == "number" and level >= 1 and level <= 3 and level % 1 == 0 then
        return level
    end
    local now = self._proxy:GetFightTime()
    if not self._lastLevelLogTime or now - self._lastLevelLogTime >= LEVEL_LOG_INTERVAL_SECONDS then
        self._lastLevelLogTime = now
        self:Debug("等级校验未通过，等级=" .. tostring(level)
            .. "，原因=" .. (level == 0 and "零级禁用" or "仅接受整数等级1..3"))
    end
    return nil
end

function XBuffScript7100530:ScriptInit(isGainControl)
    Base.ScriptInit(self, isGainControl)
    if self._terminated then return end
    self._hasControl = true
    -- 负的运行时Buff编号隔离每个实例；不使用共享的词缀编号推测或覆盖其它实例收益。
    self._bonusBlackboardKey = -self._buffUUID
    self._proxy:RegisterBBSync(XVarDomain.Npc, self._uuid, self._bonusBlackboardKey)
    local exists, bonus = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._bonusBlackboardKey)
    local level = self:GetValidLevel()
    if exists then
        self._appliedMaxBonus = bonus
        self:Debug("读取本实例同步增量，不重复增加，当前等级=" .. tostring(level)
            .. "，实际增量=" .. tostring(bonus) .. "，接管控制=" .. tostring(isGainControl))
        return
    end
    if isGainControl then
        -- 旧版本没有同步记录时不能按新等级猜测，避免误撤其它属性来源；已有本地缓存仍可保留。
        self:Debug("接管控制未找到本实例同步记录，不重复增加，保留已知增量=" .. self._appliedMaxBonus)
        return
    end
    self._appliedMaxBonus = level and DODGE_ENERGY_MAX_BONUS_BY_LEVEL[level] or 0
    -- 先写增量记录再调用属性接口，阻止同步回调重入时重复生效。
    self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._bonusBlackboardKey, self._appliedMaxBonus)
    if self._appliedMaxBonus ~= 0 then
        local appliedBonus = self._appliedMaxBonus
        self._proxy:AddNpcAttribAdditive(self._uuid, ENpcAttrib.DodgeEnergy, appliedBonus, 0)
        -- 属性回调可能同步结束或失控；此时结束日志已记录，不再误报仍然生效。
        if not self._terminated and self._hasControl then
            self:Debug("上限加成生效，等级=" .. level .. "，属性=" .. ENpcAttrib.DodgeEnergy
                .. "，实际增量=" .. appliedBonus .. "，回复速度由效果表负责")
        end
    end
end

function XBuffScript7100530:CancelControl()
    if self._terminated or not self._hasControl then return end
    self._hasControl = false
    self:Debug("失去控制，保留本实例同步增量，不撤回镜像属性")
    Base.CancelControl(self)
end

function XBuffScript7100530:Terminate()
    if self._terminated then return end
    self._terminated = true
    if self._hasControl and self._bonusBlackboardKey then
        local exists, bonus = self._proxy:TryGetBBInt(XVarDomain.Npc, self._uuid, self._bonusBlackboardKey)
        bonus = exists and bonus or self._appliedMaxBonus
        self._appliedMaxBonus = 0
        -- 同步记录置零后再撤还；保留零值凭据，恢复或重复结束均不能再次撤还。
        self._proxy:SetBBInt(XVarDomain.Npc, self._uuid, self._bonusBlackboardKey, 0)
        if bonus ~= 0 then
            self._proxy:AddNpcAttribAdditive(self._uuid, ENpcAttrib.DodgeEnergy, -bonus, 0)
        end
        self:Debug("上限加成结束，只撤本实例收益，属性=" .. ENpcAttrib.DodgeEnergy .. "，撤还增量=" .. bonus)
    else
        self:Debug("脚本结束，当前没有控制权，不撤还同步属性")
    end
    self._hasControl = false
    Base.Terminate(self)
end

return XBuffScript7100530
