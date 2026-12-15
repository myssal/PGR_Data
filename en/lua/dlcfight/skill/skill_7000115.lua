--v1
local Base = require("Skill/Common/XSkillBase")

---@class XSkillCommanderActionlessPTStart : XSkillBase
local XSkillCommanderActionlessPTStart = XDlcScriptManager.RegSkillScript(
    7000115, "XSkillCommanderActionlessPTStart", Base)

-- 【指挥官无动作 PT：技能系统入口】
-- 启动判断、PT 状态和表配 Magic 集中在 Char_7000.lua 的同名区块。
-- 本文件只连接 Skill 的 IsReady/Exec，并结束本技能自己的独立输出片段。
-- 技能表必须清空 ActionList1/2/3，ScriptID=7000115，保留 PT 启动 Tag 89。
function XSkillCommanderActionlessPTStart:GetRuntimeSkill()
    if not self._proxy:CheckNpc(self._uuid) then return end
    local level = self._proxy.Level
    local npc = level and level:GetActor(self._uuid)
    if not npc or not npc.SkillComponentNew then return end
    local found, skill = npc.SkillComponentNew:TryGetSkill(self.SkillId)
    if found then return skill end
end

function XSkillCommanderActionlessPTStart:GetCommander()
    if not self._proxy:CheckNpc(self._uuid) then return end
    local template = self._proxy:GetNpcTemplate(self._uuid)
    if not template or not template.ScriptId or template.ScriptId == 0 then
        return
    end
    -- 70102 的男女指挥官共用 Kind 7000。其他关卡沿用原有技能宿主配置。
    if self._proxy:GetCurrentLevelId() == 70102 then
        if template.Kind ~= 7000 then
            return
        end
    elseif template.Id ~= 7000 then
        return
    end
    local commander = self._proxy:GetActorScriptObject(EScriptType.Npc, self._uuid, template.ScriptId)
    if not commander or not commander.CanStartActionlessCommanderPT
        or not commander.GetActionlessCommanderPTStartContext or not commander.ActivateActionlessCommanderPT
        or not commander.CancelActionlessCommanderPT then return end
    return commander
end

function XSkillCommanderActionlessPTStart:IsReady()
    if not self.InputActive then return false end
    local checked, ready = pcall(function()
        local skill, commander = self:GetRuntimeSkill(), self:GetCommander()
        return skill ~= nil and commander ~= nil and commander:CanStartActionlessCommanderPT(skill)
    end)
    return checked and ready == true
end

function XSkillCommanderActionlessPTStart:FinishRuntimeOutput(skill, castId)
    if not skill or skill.CastId ~= castId then return end
    -- 无动作技能没有 Action End 回调；成功、拒绝或异常都要配对结束自身输出片段。
    -- OnOwnerEnd 只结束本技能片段，不 AbortAction，也不修改当前动画动作。
    local enumerator
    local finished, message = pcall(function()
        local fragments = skill.OutputFragmentCollection
        if not fragments then return end
        enumerator = fragments:GetEnumerator()
        while skill.CastId == castId and enumerator:MoveNext() do enumerator.Current:OnOwnerEnd() end
    end)
    if enumerator then pcall(function() enumerator:Dispose() end) end
    if not finished then print("[7000][无动作PT] 本次技能输出收尾失败：" .. tostring(message)) end
end

function XSkillCommanderActionlessPTStart:Exec()
    self.MainInputCache = nil
    local commander, skill, castId, context
    local executed, message = pcall(function()
        -- 先保存运行时技能；角色桥接缺失或抛错时，也要进入本次输出收尾。
        skill = self:GetRuntimeSkill()
        if not skill then return end
        castId = skill.CastId
        commander = self:GetCommander()
        if not commander then return end
        context = commander:GetActionlessCommanderPTStartContext(skill, castId)
        if not context then return end
        if self.InputActive then commander:ActivateActionlessCommanderPT(skill, castId, context)
        else commander:CancelActionlessCommanderPT(skill, castId, context) end
    end)
    if not executed then
        if commander and context then
            pcall(function() commander:CancelActionlessCommanderPT(skill, castId, context, true) end)
        end
        print("[7000][无动作PT] 启动执行异常：" .. tostring(message))
    end
    -- 同步事件可能结束旧 PT 并重入新批次；旧调用不得结束新批次的输出片段。
    self:FinishRuntimeOutput(skill, castId)
end

-- 输入与执行由现有技能组输出轨驱动；不进入基类的“缓存输入后尝试释放动作”分支。
function XSkillCommanderActionlessPTStart:OnInputEvent(eventArgs)
    self.MainInputCache = nil
end

function XSkillCommanderActionlessPTStart:Update(dt)
    self.MainInputCache = nil
end
-- 【指挥官无动作 PT：技能系统入口结束】

return XSkillCommanderActionlessPTStart
