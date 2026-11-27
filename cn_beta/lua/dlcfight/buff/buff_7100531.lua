-- 指挥官格挡词缀7100531：三级数值在本文件调整，通过角色运行实例修改两个格挡参数。
-- 整体流程：获得词缀 -> 获取宿主的7000脚本实例 -> 保存原始参数 -> 按当前等级写入参数。
-- 等级变化、角色重新初始化时重新计算；词缀移除或失去控制权时撤销本实例的影响。
-- 减伤字段：角色._BlockDmgRate，表示格挡后剩余承伤比例，原值0.2即减伤80%。
-- 消耗字段：角色._BlockEnergyDecsRate，表示格挡消耗率的百分数，原值200即200%。
-- 下表是减伤率相对提高百分比、消耗率降低百分比；不是直接写入角色的最终数值。
-- 一级原减伤80%相对提高20%后为96%，承伤系数写0.04；原消耗率200降低30%后写140。
-- 二级数值待定；三级为夸张验收值，正式提交前需恢复合理数值。
local LEVEL_CONFIG = {
    [1] = { reductionBonusPercent = 20, costReductionPercent = 30 }, -- 一级。
    [2] = { reductionBonusPercent = 40, costReductionPercent = 50 }, -- 二级，待定值。
    [3] = { reductionBonusPercent = 9999, costReductionPercent = 100 }, -- 三级，夸张验收值。
}

-- 接入约定：角色先初始化两个字段，再在普通格挡伤害及扣闪避值的原结算点读取它们。
-- 最终伤害的SetAfterDamageMagicContext也必须使用_BlockDmgRate，不能仍然固定乘0.2。
-- 本文件不改角色脚本、不自行补伤害或退还能量，不改变精防、10至400扣能上下限及0.5秒间隔。
-- 7.0角色尚未同步上述字段时只等待并记录日志；参数写入成功不代表格挡实机已经验收。
-- 角色脚本实例与本Buff的self不是同一个对象；读取实例使用GetActorScriptObject。
local CHARACTER_SCRIPT_ID = 7000
local CHARACTER_LOOKUP_INTERVAL_SECONDS = 1 -- 仅控制实例查询频率；已绑定实例的等级与参数逐次更新。

local Base = require("Buff/BuffBase/XBuffBase")
local XBuffScript7100531 = XDlcScriptManager.RegBuffScript(7100531, "XBuffScript7100531", Base)

local function IsFiniteNumber(value)
    return type(value) == "number" and value == value and value > -math.huge and value < math.huge
end

-- 保留公开读取接口；返回副本，避免调用者改坏本文件三级配置。
function XBuffScript7100531.GetLevelConfig(level)
    if not IsFiniteNumber(level) or level ~= math.floor(level) then
        return nil, "等级不是有效整数"
    end
    local config = LEVEL_CONFIG[level]
    if not config then
        return nil, "等级不在一至三级范围内"
    end
    return {
        reductionBonusPercent = config.reductionBonusPercent,
        costReductionPercent = config.costReductionPercent,
    }
end

-- 同号Buff短暂重叠时使用最高等级，统一保存一份原始参数，避免新旧实例相互叠乘或错误还原。
local function ApplyParameters(character, state)
    local selected
    for _, entry in pairs(state.entries) do
        if not selected or entry.level > selected.level then
            selected = entry
        end
    end
    if not selected then
        return
    end
    -- 角色重新初始化或其他逻辑改变字段后，以当前值作为新基准；正常等级变化仍沿用原始基准。
    if state.appliedDamageRate ~= nil and character._BlockDmgRate ~= state.appliedDamageRate then
        state.baseDamageRate = character._BlockDmgRate
    end
    if state.appliedEnergyRate ~= nil and character._BlockEnergyDecsRate ~= state.appliedEnergyRate then
        state.baseEnergyRate = character._BlockEnergyDecsRate
    end
    local reductionRate = (1 - state.baseDamageRate) * (1 + selected.config.reductionBonusPercent / 100)
    state.appliedDamageRate = 1 - math.min(1, math.max(0, reductionRate))
    state.appliedEnergyRate = math.max(0, state.baseEnergyRate * (1 - selected.config.costReductionPercent / 100))
    state.appliedLevel = selected.level
    character._BlockDmgRate = state.appliedDamageRate
    character._BlockEnergyDecsRate = state.appliedEnergyRate
end

function XBuffScript7100531:Ctor()
    self._hasControl = false
    self._character = nil
    self._parameterState = nil
    self._characterLookupDelay = 0
    self._lastConfigLog = nil
end

function XBuffScript7100531:LogParameters(reason, level, character)
    local message = "[指挥官格挡词缀7100531] " .. reason
        .. "，角色=" .. tostring(self._uuid) .. "，角色脚本=" .. tostring(CHARACTER_SCRIPT_ID)
        .. "，主Buff=7100531，实例=" .. tostring(self._buffUUID) .. "，等级=" .. tostring(level)
        .. "，承伤系数=" .. tostring(character and character._BlockDmgRate)
        .. "，格挡消耗率=" .. tostring(character and character._BlockEnergyDecsRate)
    if self._lastConfigLog ~= message then
        self._lastConfigLog = message
        XLog.Debug(message)
    end
end

function XBuffScript7100531:GetCurrentLevelConfig()
    if not self._hasControl then
        return nil, "本实例未初始化、已失去控制权或已结束"
    end
    local level = self._proxy:GetBuffLevel()
    local config, reason = XBuffScript7100531.GetLevelConfig(level)
    return config, reason, level
end

function XBuffScript7100531:ReleaseCharacterParameters(reason)
    local character, state = self._character, self._parameterState
    if character and state and character._CommanderBlock531Parameters == state then
        state.entries[self] = nil
        if next(state.entries) then
            -- 新旧词缀重叠时，移除一个实例后立即重新应用剩余实例的等级。
            ApplyParameters(character, state)
        else
            -- 仅还原仍等于本词缀写入值的字段，保留角色或其他逻辑后来写入的新值。
            if character._BlockDmgRate == state.appliedDamageRate then
                character._BlockDmgRate = state.baseDamageRate
            end
            if character._BlockEnergyDecsRate == state.appliedEnergyRate then
                character._BlockEnergyDecsRate = state.baseEnergyRate
            end
            character._CommanderBlock531Parameters = nil
        end
        self:LogParameters(reason, state.appliedLevel, character)
    end
    self._character = nil
    self._parameterState = nil
end

function XBuffScript7100531:SyncCharacterParameters()
    local config, reason, level = self:GetCurrentLevelConfig()
    if not config then
        self:ReleaseCharacterParameters("等级无效，撤销本实例参数")
        self._characterLookupDelay = 0
        self:LogParameters(reason, level)
        return
    end
    if self._characterLookupDelay <= 0 then
        self._characterLookupDelay = CHARACTER_LOOKUP_INTERVAL_SECONDS
        local template = self._proxy:GetNpcTemplate(self._uuid)
        local character
        if template and template.ScriptId == CHARACTER_SCRIPT_ID then
            character = self._proxy:GetActorScriptObject(EScriptType.Npc, self._uuid, CHARACTER_SCRIPT_ID)
        end
        if character ~= self._character then
            self:ReleaseCharacterParameters("角色实例变化，撤销旧实例参数")
            self._character = character
        end
    end
    local character = self._character
    if not character then
        self:LogParameters("等待指挥官角色脚本实例；尚未写入参数", level)
        return
    end
    if not IsFiniteNumber(character._BlockDmgRate) or character._BlockDmgRate < 0 or character._BlockDmgRate > 1
        or not IsFiniteNumber(character._BlockEnergyDecsRate) or character._BlockEnergyDecsRate < 0 then
        self:ReleaseCharacterParameters("角色格挡字段未就绪或数值非法，撤销本实例参数")
        self:LogParameters("等待角色初始化_BlockDmgRate和_BlockEnergyDecsRate；尚未写入参数", level, character)
        return
    end
    local state = character._CommanderBlock531Parameters
    if not state then
        state = {
            baseDamageRate = character._BlockDmgRate,
            baseEnergyRate = character._BlockEnergyDecsRate,
            entries = {},
        }
        character._CommanderBlock531Parameters = state
    end
    self._parameterState = state
    state.entries[self] = { level = level, config = config }
    ApplyParameters(character, state)
    self:LogParameters("角色参数已写入，有效等级=" .. tostring(state.appliedLevel), level, character)
end

function XBuffScript7100531:ScriptInit(isGainControl)
    self:ReleaseCharacterParameters("重新初始化，先撤销旧参数")
    Base.ScriptInit(self, isGainControl)
    self._hasControl = true
    self._characterLookupDelay = 0
    self._lastConfigLog = nil
    self:SyncCharacterParameters()
end

function XBuffScript7100531:Update(dt)
    Base.Update(self, dt)
    if not self._hasControl then
        return
    end
    self._characterLookupDelay = math.max(0, self._characterLookupDelay - dt)
    self:SyncCharacterParameters()
end

function XBuffScript7100531:CancelControl()
    self._hasControl = false
    self:ReleaseCharacterParameters("失去控制权，撤销本实例参数")
    Base.CancelControl(self)
end

function XBuffScript7100531:Terminate()
    self._hasControl = false
    self:ReleaseCharacterParameters("词缀结束，撤销本实例参数")
    Base.Terminate(self)
end

return XBuffScript7100531
