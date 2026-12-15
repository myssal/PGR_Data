local Base = require("Skill/Common/XSkillBase")

---6019测试用启动技：动画资源复用，正式技能与帧仍走现有Skill链。
local XCommanderPTStart = XDlcScriptManager.RegSkillScript(6019001, "XCommanderPTStart", Base)

function XCommanderPTStart:CheckCastCondition(actionId, timingId)
    local state = self._proxy:Haru2GetPTState()
    -- SkillBeginBefore已把本次状态推进PreActivate；首段只在这两个状态允许。
    if not self._proxy:Haru2IsCommanderPT() or not self:CanRunPlayerInput() or
        (state ~= EHaru2PTState.Prepare and state ~= EHaru2PTState.PreActivate) then return false end
    return Base.CheckCastCondition(self, actionId, timingId)
end

---该测试技能只同步释放首段；失败由脚本明确结束，不推断其他技能的延迟行为。
function XCommanderPTStart:Exec()
    local releaseId = self._proxy:GetNpcSkillReleaseId(self._uuid, self.SkillId)
    local _, _, _, oldActionId, oldCastId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    Base.Exec(self)
    local hasAction, skillId, _, actionId, castId = self._proxy:TryGetNpcSkillLifecycle(self._uuid)
    if not hasAction or actionId == 0 or skillId ~= self.SkillId or (actionId == oldActionId and castId == oldCastId) then
        self._proxy:EndNpcSkillRelease(self._uuid, self.SkillId, releaseId, true)
    end
end

return XCommanderPTStart