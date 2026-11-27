---@class XSignBoardCamAnimBase 看板镜头动画播放器骨架（模板方法基类）。
-- 两轴子类：XSignBoardCamAnim（借宿主相机，153 行普通动作）/ XSignBoardCamAnimStory（自带相机+昼夜/场景快照/自带角色演出，3 行 StoryCamera 动作，与卡池共用预制体）。
-- 本类只上提两类逐行相同的公共段（首批 9 方法）；生命周期骨架/钩子拆分见后续批次。
-- 子类契约字段（由各自 _Init/_InitModelRoot/_InitNode 赋值）：AnimPlayer/IsPlaying/_ModelPanel/IsCloseRoleShadow/EffectDic；
-- _Init 需重置基类契约字段（UnSchedule 定时器等子类自有资产在子类 _Init 内清理，须先 Super 再补）。
local XSignBoardCamAnimBase = XClass(nil, "XSignBoardCamAnimBase")

function XSignBoardCamAnimBase:Exist()
    return self.AnimPlayer and self.AnimPlayer:Exist()
end

function XSignBoardCamAnimBase:IsFinish()
    if self:Exist() then
        return self.AnimPlayer.time >= self.AnimPlayer.duration
    end
    return true
end

function XSignBoardCamAnimBase:IsAnimPlaying()
    return self.IsPlaying
end

function XSignBoardCamAnimBase:GetNodeTransform()
    if self.AnimPlayer then
        return self.AnimPlayer.transform
    end
end

function XSignBoardCamAnimBase:UnloadAnim()
    self:_Init()
end

function XSignBoardCamAnimBase:_ResetSceneAnim()
    if self:Exist() then
        self.AnimPlayer.gameObject:SetActiveEx(true)
        self.AnimPlayer.time = 0
        self.AnimPlayer:Evaluate()
    end
end

---@type UnityEngine.Transform
function XSignBoardCamAnimBase:CheckCamRootIsHaveCam(camRoot)
    if not camRoot then
        return
    end
    ---@type Cinemachine.CinemachineVirtualCamera
    local cam = camRoot:GetComponentInChildren(typeof(CS.Cinemachine.CinemachineVirtualCamera))
    if cam then
        return cam.transform
    end
end

function XSignBoardCamAnimBase:_SetEffectAnim(speed)
    local animater
    for _, effect in pairs(self.EffectDic) do
        animater = effect.childCount > 0 and effect:GetChild(0):GetComponent(typeof(CS.UnityEngine.Animator)) or nil
        if not XTool.UObjIsNil(animater) then
            animater.speed = speed
        end
    end
end

function XSignBoardCamAnimBase:_CheckCloseRoleShadow()
    if not self.IsCloseRoleShadow then
        return
    end
    self._ModelPanel:RemoveRoleShadow()
end

function XSignBoardCamAnimBase:_CheckResumeRoleShadow()
    if not self.IsCloseRoleShadow then
        return
    end
    self._ModelPanel:AddRoleShadow()
end

return XSignBoardCamAnimBase
