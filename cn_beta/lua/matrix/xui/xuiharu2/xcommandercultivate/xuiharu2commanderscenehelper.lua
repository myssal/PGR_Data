local XUiModelDisplayController = require("XUi/XUiCommon/XUiModelDisplay/XUiModelDisplayController")

---指挥官养成界面3D场景工具：加载指挥官模型 + 按页面切换虚拟相机（VirtualCameraRoot下激活目标、隐藏其余）
---@class XUiHaru2CommanderSceneHelper
local XUiHaru2CommanderSceneHelper = XClass(nil, "XUiHaru2CommanderSceneHelper")

---页面相机后缀（对应VirtualCameraRoot下的节点名VCamera+后缀）
XUiHaru2CommanderSceneHelper.CameraType = {
    BaseLv = "BaseLv",                   -- 基础等级页
    SpecialEnhance = "SpecialEnhance",   -- 特殊强化页
    Skill = "Skill",                     -- 技能相关界面（强化/详情）
    PtAssign = "PtAssign",               -- 加点界面
}

local VIRTUAL_CAMERA_PREFIX = "VCamera"

---@param uiModelGo UnityEngine.GameObject UI的3D场景根（XLuaUi.UiModelGo）
---@param control XCommanderControl 指挥官养成Control
function XUiHaru2CommanderSceneHelper:Ctor(uiModelGo, control)
    local root = uiModelGo.transform

    self._Control = control
    self._Root = root
    self._DisplayController = XUiModelDisplayController.New(root, true)
    self._PanelRoleModel = root:FindTransform("PanelRoleModel")
    self._NearCamera = root:FindTransform("UiNearCamera")

    self._CameraDict = {}

    local camRoot = root:Find("VirtualCameraRoot")

    if camRoot then
        for i = 0, camRoot.childCount - 1 do
            local child = camRoot:GetChild(i)

            self._CameraDict[child.name] = child
        end
    end
end

---加载指挥官模型：未初始化时读CommanderDefaultFashion默认形象，已初始化时读DIY当前保存的穿戴
function XUiHaru2CommanderSceneHelper:LoadCommanderModel()
    if XTool.UObjIsNil(self._PanelRoleModel) then
        return
    end

    local modelId

    if XMVCA.XBigWorldCommanderDIY:IsInitDiy() then
        modelId = XMVCA.XBigWorldCommanderDIY:LoadCurrentModel(self._DisplayController, self._NearCamera,
            self._PanelRoleModel, self._NearCamera)
    else
        local gender = XMVCA.XBigWorldCommanderDIY:GetCurrentGender()

        if not XTool.IsNumberValid(gender) then
            gender = XEnumConst.PlayerFashion.Gender.Male
        end

        local fashionId = self._Control:GetDefaultFashionIdByGenderIdFromCommanderDefaultFashion(gender)
        local partIds = self._Control:GetPartsByGenderIdFromCommanderDefaultFashion(gender)

        modelId = XMVCA.XBigWorldCommanderDIY:LoadTargetModel(fashionId, partIds, gender,
            self._DisplayController, self._NearCamera, self._PanelRoleModel, self._NearCamera)
    end

    self._ModelId = modelId
end

---指挥官形象变更后重载模型（先按记录的modelId销毁旧模型再走正常加载流程，避免新旧模型共存）
function XUiHaru2CommanderSceneHelper:ReloadCommanderModel()
    if XTool.UObjIsNil(self._PanelRoleModel) then
        return
    end

    if XTool.IsNumberValid(self._ModelId) and self._DisplayController:IsModelExist(self._ModelId) then
        self._DisplayController:DestroyModel(self._ModelId)
        self._ModelId = nil
    end

    self:LoadCommanderModel()
end

---按页面切换虚拟相机（激活目标，隐藏其余）
---@param suffix string 相机后缀 XUiHaru2CommanderSceneHelper.CameraType
function XUiHaru2CommanderSceneHelper:SwitchCamera(suffix)
    local targetName = VIRTUAL_CAMERA_PREFIX .. suffix

    for name, cam in pairs(self._CameraDict) do
        cam.gameObject:SetActiveEx(name == targetName)
    end
end

---播放入场镜头动画（Animation/Start）
function XUiHaru2CommanderSceneHelper:PlayStartAnimation(cb)
    local start = self._Root:Find("Animation/Start")

    if start then
        start:PlayTimelineAnimation(cb)
    elseif cb then
        cb()
    end
end

---进入技能界面镜头动画（控制VCameraSkill）
function XUiHaru2CommanderSceneHelper:PlayCameraSkillEnable(cb)
    self:_PlayCameraSwitchAnimation("VCameraSkillEnable", XUiHaru2CommanderSceneHelper.CameraType.Skill, cb)
end

---退出技能界面镜头动画（控制VCameraBaseLv）
function XUiHaru2CommanderSceneHelper:PlayCameraSkillDisable(cb)
    self:_PlayCameraSwitchAnimation("VCameraSkillDisable", XUiHaru2CommanderSceneHelper.CameraType.BaseLv, cb)
end

---进入加点界面镜头动画（控制VCameraPtAssign）
function XUiHaru2CommanderSceneHelper:PlayCameraPtAssignEnable(cb)
    self:_PlayCameraSwitchAnimation("VCameraPtAssignEnable", XUiHaru2CommanderSceneHelper.CameraType.PtAssign, cb)
end

---退出加点界面镜头动画（控制VCameraSpecialEnhance）
function XUiHaru2CommanderSceneHelper:PlayCameraPtAssignDisable(cb)
    self:_PlayCameraSwitchAnimation("VCameraPtAssignDisable", XUiHaru2CommanderSceneHelper.CameraType.SpecialEnhance, cb)
end

---播切换镜头动画：独占激活动画控制的相机（其余隐藏，否则旧相机优先级会盖住动画），再播Animation下的Timeline
---@param animName string Timeline节点名
---@param camSuffix string 动画控制的相机后缀
---@param cb function|nil 播放完成回调
function XUiHaru2CommanderSceneHelper:_PlayCameraSwitchAnimation(animName, camSuffix, cb)
    self:SwitchCamera(camSuffix)

    local anim = self._Root:Find("Animation/" .. animName)

    if anim then
        anim:PlayTimelineAnimation(cb)
    elseif cb then
        cb()
    end
end

return XUiHaru2CommanderSceneHelper
