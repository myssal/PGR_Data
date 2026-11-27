-- XUiMainCamera：XUiNode 子类，承载主界面镜头逻辑（虚拟相机表/切换）。
-- 由 XUiMain 创建，parent = UiMain 实例，挂 UiMain 根 Transform；
-- 相机表在场景模型就绪后经模型事件（EVENT_MAINUI_SCENE_MODEL_CHANGED）重建，模型释放（挂载点 nil）时清引用；
-- 摄像机切换由事件（EVENT_MAINUI_CAMERA_CHANGE）或通用接口 SetCamera 收口，调用处不直接碰相机表；
-- 随机场景 rig 缺 Near 版 MainEnter/ChatEnter 机位时按旧 UiMain rig 标定合成（_SynthesizeMissingNearCameras）。
local XUiMainMenuType = require("XUi/XUiMain/Components/XUiMainMenuType")

local CameraIndex = {
    Main = 1,
    MainEnter = 2,
    MainChatEnter = 3,
    MainRightMidSecondEnter = 4,
    MainLeftCalendarEnter = 5,
}

-- 【改版屏蔽】二级菜单机位（终端/周历）在屏蔽态归一到主态机位：打开二级界面不再偏移镜头。
-- 收口在 UpdateCamera 一处，覆盖事件派发、重登/换场景时 OnUiSceneLoaded 的机位初选、直接 SetCamera 三路调用源；
-- 开关与面板让位动画、看板转向共用（见 XUiMainMenuType.MaskSecondMenuYield）。
local function _NormalizeMaskedCamera(cameraIndex)
    if not XUiMainMenuType.MaskSecondMenuYield then
        return cameraIndex
    end
    if cameraIndex == CameraIndex.MainRightMidSecondEnter or cameraIndex == CameraIndex.MainLeftCalendarEnter then
        return CameraIndex.Main
    end
    return cameraIndex
end

-- 旧 UiMain rig 的 Near 缺槽补位标定（UiNearRoot 本地系；随机 rig 与旧 rig 的 UiNearRoot 同原点、CamNearMain
-- 作者态标定一致 —— 实测均为 (-3.654, 1.062, 5.708) / yaw 173.213，坐标系可直接迁移）。开聊天时模型相机移到
-- ChatEnter 机位让位聊天面板（画面右侧 ~84%）；首开入场时切 MainEnter 机位（比 Main 后退 ~0.9m，配合入场推近混合）；
-- 终端/周历机位补位后，这两个菜单态恢复旧版"近景相机移过去"的运镜（旧版角色不转身，观感=机位 3/4 离轴角）。
-- 数值来源：旧 rig UiModel/UiMain/UiMain.prefab 用 binary2text 解出的各机位局部位姿（CamNearMainEnter/ChatEnter
-- 两条与上方既有值逐位吻合，可作提取口径校验）。
local NEAR_LOCAL_CALIBRATION = {
    [CameraIndex.MainEnter] = {
        Pos = CS.UnityEngine.Vector3(-3.762, 1.03, 6.623),
        Euler = CS.UnityEngine.Vector3(-2.084, 173.213, 0),
    },
    [CameraIndex.MainChatEnter] = {
        Pos = CS.UnityEngine.Vector3(-3.98, 1.055, 5.92),
        Euler = CS.UnityEngine.Vector3(-2.084, 158.233, 0),
    },
    -- 与主态机位等距、偏航 +23.787°（旧版"同距离改朝向"运镜）
    [CameraIndex.MainRightMidSecondEnter] = {
        Pos = CS.UnityEngine.Vector3(-2.135, 1.055, 5.556),
        Euler = CS.UnityEngine.Vector3(-2.084, 197.0, 0),
    },
    -- 与主态机位等距关系略近 ~0.5m、偏航 -16.252°
    [CameraIndex.MainLeftCalendarEnter] = {
        Pos = CS.UnityEngine.Vector3(-4.32, 1.07, 5.07),
        Euler = CS.UnityEngine.Vector3(-2.08, 156.961, 0),
    },
}

-- 合成相机命名（对齐 FindVirtualCamera 的既有查找名，便于按名排查与 rig 补位后的互认）
local NEAR_CAMERA_NAME = {
    [CameraIndex.MainEnter] = "CamNearMainEnter",
    [CameraIndex.MainChatEnter] = "CamNearMainChatEnter",
    [CameraIndex.MainRightMidSecondEnter] = "CamNearMainRightMidSecondEnter",
    [CameraIndex.MainLeftCalendarEnter] = "CamNearTolist",
}

---@class XUiMainCamera : XUiNode
local XUiMainCamera = XClass(XUiNode, "XUiMainCamera")

XUiMainCamera.CameraIndex = CameraIndex

function XUiMainCamera:OnStart(rootUi)
    self.RootUi = rootUi
    -- 场景模型就绪/释放驱动相机表重建（场景异步加载完成时机），跨 enable/disable 存活，注册在 OnStart / 注销在 OnDestroy
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, self.OnSceneModelChanged, self)
    -- 摄像机切换事件（调用处广播意图，统一收口到 SetCamera）
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_CAMERA_CHANGE, self.OnCameraChange, self)
end

-- 场景模型就绪：重建相机表并选初始相机；模型释放：清相机引用
function XUiMainCamera:OnSceneModelChanged(modelParent)
    if not modelParent or XTool.UObjIsNil(modelParent) then
        self:ClearSceneReference()
        return
    end
    self:OnUiSceneLoaded()
end

-- 摄像机切换事件入口
function XUiMainCamera:OnCameraChange(cameraIndex)
    self:SetCamera(cameraIndex)
end

-- 通用接口：切换相机（调用处可用事件或直接调本接口）
function XUiMainCamera:SetCamera(cameraIndex)
    self:UpdateCamera(cameraIndex)
end

-- 场景加载后重建相机表（场景卸载后旧引用失效）
function XUiMainCamera:InitSceneRoot()
    self.CameraFar = {
        [CameraIndex.Main] = self.RootUi:FindVirtualCamera("CamFarMain"),
        [CameraIndex.MainEnter] = self.RootUi:FindVirtualCamera("CamFarMainEnter"),
        [CameraIndex.MainChatEnter] = self.RootUi:FindVirtualCamera("CamFarMainChatEnter"),
        [CameraIndex.MainRightMidSecondEnter] = self.RootUi:FindVirtualCamera("CamFarMainRightMidSecondEnter"),
        [CameraIndex.MainLeftCalendarEnter] = self.RootUi:FindVirtualCamera("CamFarTolist"),
    }
    self.CameraNear = {
        [CameraIndex.Main] = self.RootUi:FindVirtualCamera("CamNearMain"),
        [CameraIndex.MainEnter] = self.RootUi:FindVirtualCamera("CamNearMainEnter"),
        [CameraIndex.MainChatEnter] = self.RootUi:FindVirtualCamera("CamNearMainChatEnter"),
        [CameraIndex.MainRightMidSecondEnter] = self.RootUi:FindVirtualCamera("CamNearMainRightMidSecondEnter"),
        [CameraIndex.MainLeftCalendarEnter] = self.RootUi:FindVirtualCamera("CamNearTolist"),
    }
    self:_SynthesizeMissingNearCameras()
    self:_ReapplyRoleCameraConfig()
end

-- 随机场景 rig（UiModelPhotograph 系）的 UiNearRoot 只配了 CamNearMain：切 MainEnter（首开入场）、
-- MainChatEnter（开聊天 EVENT_CHAT_OPEN）、MainRightMidSecondEnter（二级终端）、MainLeftCalendarEnter（周历）
-- 时全部 Near vcam 被 UpdateCamera 关掉而对应槽为空，角色（层 UiNear）只被近景相机渲染 → 近景相机
-- 无 vcam 可跟、停在进该态前的位姿，观感丢运镜。旧 rig 与随机 rig 坐标系一致，缺槽时克隆 CamNearMain
-- （管线/镜头/视差组件同源，视差率实测与旧 rig 各机位一致）按旧 rig 标定合成；机位切换/Brain 混合/复位
-- 全走既有 UpdateCamera 流程。rig 后续补配真机位后 FindVirtualCamera 命中即跳过，本合成自动失效
-- （含 RebindSkinNode 重扫路径）。
function XUiMainCamera:_SynthesizeMissingNearCameras()
    for cameraIndex, calibration in pairs(NEAR_LOCAL_CALIBRATION) do
        if XTool.UObjIsNil(self.CameraNear[cameraIndex]) then
            self:_SynthesizeNearCamera(cameraIndex, calibration.Pos, calibration.Euler)
        end
    end
end

function XUiMainCamera:_SynthesizeNearCamera(cameraIndex, localPos, localEuler)
    local template = self.CameraNear[CameraIndex.Main]
    if XTool.UObjIsNil(template) then
        return
    end
    -- 先摆位再克隆：XCameraGygoController.Awake 缓存克隆时刻的 localRotation 作为回弹基准，
    -- 克隆后改旋转会被 LateUpdate 每帧 Lerp 回模板姿态（Instantiate 拷贝当时位姿，含旋转）
    local templateT = template.transform
    local savedPos, savedRot = templateT.localPosition, templateT.localRotation
    templateT.localPosition = localPos
    templateT:SetLocalRotation(localEuler.x, localEuler.y, localEuler.z)
    local cloneGo = CS.UnityEngine.Object.Instantiate(template.gameObject)
    cloneGo.name = NEAR_CAMERA_NAME[cameraIndex]
    local cloneT = cloneGo.transform
    cloneT:SetParent(template.parent, false)
    templateT.localPosition = savedPos
    templateT.localRotation = savedRot
    cloneGo:SetActiveEx(false)
    self.CameraNear[cameraIndex] = cloneT
end

-- 合成相机需再吃一次按角色的机位配表（UiModelCamera）：同一场景模型事件里看板侧（Other，先注册）先执行、
-- 模型加载同步命中缓存时配表已应用完，本层相机表重建晚一步 → 新合成体会停在旧 rig 标定位姿；
-- 此处补一次应用，让配表有行的角色落到各自的机位设计值（旧 rig 上配表行本就覆盖作者态，行为对齐）。
-- 注：合成体克隆自 CamNearMain，其陀螺组件以克隆时刻旋转为回弹基准，故旋转仍以标定位姿为准（配表改位置/FOV 生效）。
function XUiMainCamera:_ReapplyRoleCameraConfig()
    local skinNode = self.RootUi.SkinNode
    local other = skinNode and skinNode.Other
    local signBoard = other and other.SignBoard
    local roleModel = signBoard and signBoard.RoleModel
    -- 合法空态：看板未建/模型未加载（模型加载路径 RoleModelLoaded 会自行应用一次）
    if not roleModel or not roleModel.CurRoleName then
        return
    end
    local info = roleModel.RoleModelPool[roleModel.CurRoleName]
    local model = info and info.Model
    if XTool.UObjIsNil(model) then
        return
    end
    XModelManager.SetRoleCamera(roleModel.CurRoleName, model.transform.parent.parent.parent, roleModel.RefName, roleModel.CurCharacterId)
end

-- 场景加载后按首次/菜单态选择相机
function XUiMainCamera:OnUiSceneLoaded()
    self:InitSceneRoot()

    if XLoginManager.IsFirstOpenMainUi() then
        self:UpdateCamera(CameraIndex.MainEnter)
        return
    end

    local camera = CameraIndex.Main
    local skinNode = self.RootUi.SkinNode
    local menuState = skinNode:GetSystem("MenuState")
    if menuState:IsShowTerminal() then
        camera = CameraIndex.MainRightMidSecondEnter
    elseif menuState:IsShowCalendar() then
        camera = CameraIndex.MainLeftCalendarEnter
    end
    self:UpdateCamera(camera)
end

function XUiMainCamera:UpdateCamera(camera)
    if not self.CameraFar or not self.CameraNear then
        return
    end
    -- 【改版屏蔽】二级菜单机位归一（屏蔽态下切终端/周历不动机位）
    camera = _NormalizeMaskedCamera(camera)
    for _, cameraIndex in pairs(CameraIndex) do
        local nearCamera = self.CameraNear[cameraIndex]
        if not XTool.UObjIsNil(nearCamera) then
            nearCamera.gameObject:SetActiveEx(cameraIndex == camera)
        end
        local farCamera = self.CameraFar[cameraIndex]
        if not XTool.UObjIsNil(farCamera) then
            farCamera.gameObject:SetActiveEx(cameraIndex == camera)
        end
    end
end

-- 清除场景相机引用，避免场景加载前使用
function XUiMainCamera:ClearSceneReference()
    self.CameraFar = nil
    self.CameraNear = nil
end

function XUiMainCamera:OnDestroy()
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, self.OnSceneModelChanged, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_CAMERA_CHANGE, self.OnCameraChange, self)
end

return XUiMainCamera
