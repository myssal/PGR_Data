-- XUiMainSkinRoleFacing：主界面看板角色朝向 System（纯 XClass，无 GO）。
-- 职责：菜单态切进终端时把看板角色补间到旧 rig 标定的终端观感朝向（面向实际渲染角色的机位后回摆旧版离轴角），离开终端补间回默认朝向；
-- 订阅 MenuState 广播的 EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE（与 XUiMainOther 同模式，无构造依赖）与场景挂载点变更事件
-- （换场景/换肤整壳后模型与相机表都是新实例，需按当前菜单态重新对齐）。
-- 背景：旧 UiMain 的相机组与其专属 UiModel rig 挂点同 prefab 配套标定（侧机位看角色角度固定）；
-- V7P0 相机与挂点来自随机场景 rig，二者相对角度漂移，进终端时角色背对/侧对镜头，故以运行时朝向补间对齐观感。
-- 机位取 Terminal 态实际渲染角色的相机：rig 配了近景 SecondEnter 机位用该机位，未配则用近景相机本体（角色层 UiNear 只被近景相机渲染）。
-- 经 self.Node 反向引用 SkinNode；看板/模型经 Node.Other.SignBoard 取，相机表经 Node.Parent.CameraNode 取。
local XUiMainSkinSystem = require("XUi/XUiMain/Components/XUiMainSkinSystem")

local XUiMainSkinRoleFacing = XClass(XUiMainSkinSystem, "XUiMainSkinRoleFacing")

local MenuType = require("XUi/XUiMain/Components/XUiMainMenuType")
local CameraIndex = require("XUi/XUiMain/Nodes/XUiMainCamera").CameraIndex

local TURN_DURATION = 0.33
-- 每帧补间 handler 的 CS 侧固定引用文件级缓存（Quaternion/Time 静态类跨 xlua 边界解析一次，免每帧重复）
local Quaternion = CS.UnityEngine.Quaternion
local UnityTime = CS.UnityEngine.Time
local Vector3Up = CS.UnityEngine.Vector3.up
local XUnityEx = CS.XUnityEx
-- 旧 rig（UiModel/UiMain/UiMain.prefab）标定的终端观感离轴角：旧版角色不转身（UiModelTransform 配表 UiMain 行 Rotation 恒 0），
-- 观感由挂点 yaw 352.5°(-7.5°) 与 Near 终端机位 CamNearMainRightMidSecondEnter（(-2.13,1.05,5.56)，相对挂点朝向 +13.2°）配套标定，
-- 即机位在角色朝向顺时针侧 20.7° 处看 3/4 侧脸；本 System 复刻该相对角——以「实际渲染角色的机位」为基准旋转角色，
-- 随机场景 rig 的机位方位差异被相对角吸收。
local OLD_RIG_TERMINAL_VIEW_OFFSET_YAW = 20.7
-- 资源就绪等待上限（帧）：重开恢复期菜单态事件早于模型/相机表就绪，未就绪时挂起等待而非丢弃
local WAIT_FRAME_LIMIT = 300

-- ============================================================
-- 生命周期
-- ============================================================

function XUiMainSkinRoleFacing:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE, self.OnRightMenuStatusChange, self)
    -- 场景挂载点变更（换场景/换肤整壳重建）后模型与相机表都是新实例，需按当前菜单态重新对齐
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, self.OnSceneModelChanged, self)
    -- 主动对齐初态：重开恢复的 SetRightMidType 广播早于本 System 订阅（面板构建先于 System 生命周期转发），资源晚就绪由 _TurnTo 挂起等待兜底
    local menuState = self.Node:GetSystem("MenuState")
    if menuState and menuState:IsShowTerminal() then
        self:FaceTerminalCamera()
    end
end

function XUiMainSkinRoleFacing:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE, self.OnRightMenuStatusChange, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, self.OnSceneModelChanged, self)
    -- 压栈失活随补间终止，转向残留会带进栈恢复画面（如弹窗盖住期间切菜单态），复位兜底
    self:_CancelTurn()
    self:_ResetModelRotation()
end

function XUiMainSkinRoleFacing:OnDestroy()
    self:_CancelTurn()
end

-- ============================================================
-- 菜单态响应
-- ============================================================

function XUiMainSkinRoleFacing:OnRightMenuStatusChange(rightMidType)
    if rightMidType == MenuType.Second then
        self:FaceTerminalCamera()
    else
        self:ResetFacing()
    end
end

---场景模型挂载点变更（换场景/换肤整壳/进战斗释放）：看板重建后是另一个模型实例、挂点也是新的，
---在途补间的起止点按旧模型旧挂点算出，继续写会落到错误空间，先终止再按当前菜单态重新对齐
---（新模型由摆位复位成配表默认朝向，非终端态无需额外复位）。
function XUiMainSkinRoleFacing:OnSceneModelChanged(modelParent)
    self:_CancelTurn()
    if not modelParent or XTool.UObjIsNil(modelParent) then
        return
    end
    local menuState = self.Node:GetSystem("MenuState")
    if menuState and menuState:IsShowTerminal() then
        self:FaceTerminalCamera()
    end
end

-- ============================================================
-- 朝向补间（XScheduleManagerPro 逐帧，FadeDark 同款配对管理）
-- ============================================================

-- 合法空态：看板未建（无模型挂载点）/模型未加载时无转向对象
function XUiMainSkinRoleFacing:_GetModelTransform()
    local other = self.Node.Other
    local signBoard = other and other.SignBoard
    local roleModel = signBoard and signBoard.RoleModel
    if not roleModel then
        return nil
    end
    local info = roleModel.RoleModelPool[roleModel.CurRoleName]
    local model = info and info.Model
    if XTool.UObjIsNil(model) then
        return nil
    end
    return model.transform
end

---Terminal 态实际渲染角色的机位：角色层 UiNear 只被近景相机渲染（Far 机位相机裁 Terrain/Room/UiFar，不含角色），
---故取基准须落在近景相机上：
---① rig 配了近景 SecondEnter 机位（如旧 rig UiModel/UiMain/UiMain.prefab）→ 用它（XUiMainCamera.UpdateCamera 会同帧激活）；
---② 随机场景 rig（UiModelPhotograph 系近景根只配 CamNearMain，_SynthesizeMissingNearCameras 只补 MainEnter/MainChatEnter）
---   未配该槽：全部近景 vcam 被关掉，近景相机无 vcam 可跟、停在进终端前的位姿（通常是主态机位），
---   而角色仍由它渲染，故直接取近景相机本体位姿——按 Far 机位（不在角色视野链上）转向会与玩家所见错位。
function XUiMainSkinRoleFacing:_GetTerminalCameraTransform()
    local cameraNode = self.Node.Parent.CameraNode
    if not cameraNode then
        return nil
    end
    local near = cameraNode.CameraNear and cameraNode.CameraNear[CameraIndex.MainRightMidSecondEnter]
    if near and not XTool.UObjIsNil(near) then
        return near
    end
    local uiModel = self.Node.Parent.UiModel
    if not XTool.UObjIsNil(uiModel) and not XTool.UObjIsNil(uiModel.UiNearCamera) then
        return uiModel.UiNearCamera.transform
    end
    return nil
end

---模型朝向终端机位（水平）后按旧 rig 标定离轴角回摆的挂点本地四元数：
---先 LookRotation 面向机位（模型→相机方向），再绕 Y 回摆 -20.7° 复刻旧版 3/4 侧脸观感
function XUiMainSkinRoleFacing:_CalcLookAtCamera(modelT, camT)
    -- 模型→相机的世界水平方向（注意朝向相机而非背向：dir 取 cam - model）
    local dir = camT.position - modelT.position
    dir.y = 0
    if dir.sqrMagnitude < 0.0001 then
        return nil
    end
    local worldRot = Quaternion.LookRotation(dir.normalized, Vector3Up)
    worldRot = worldRot * Quaternion.Euler(0, -OLD_RIG_TERMINAL_VIEW_OFFSET_YAW, 0)
    local parentRot = modelT.parent.rotation
    return Quaternion.Inverse(parentRot) * worldRot
end

---补间到指定本地朝向（faceCamera=true 面向终端机位，false 复位默认朝向）。
---模型/相机未就绪（重开恢复期事件早于资源）时挂起等待，就绪后起补；等待超上限视为空态放弃。
---插值实现：XUnityEx.SlerpQuaternion 通用封装（C# 侧算 Slerp，分量经 out 参数映射 Lua 多返回值，
---out 槽位按 xlua 惯例传占位 0（同 XTool.GetLocalPosition））——
---写回走 SetLocalRotation(x,y,z,w)（四元数分量重载）：起点读 localRotation、目标为本地四元数，
---须同空间写回，世界写回在父级带旋转时补间终点会偏；Lua 直调 Quaternion.Slerp 每次返回新 userdata（实测 43B/帧）。
function XUiMainSkinRoleFacing:_TurnTo(faceCamera)
    self:_CancelTurn()
    local startRot, target
    local startX, startY, startZ, startW
    local targetX, targetY, targetZ, targetW
    local elapsed = 0
    local waited = 0

    local handler = function()
        local modelT = self:_GetModelTransform()
        if XTool.UObjIsNil(modelT) then
            if not target then
                waited = waited + 1
                if waited > WAIT_FRAME_LIMIT then
                    self:_CancelTurn()
                end
                return
            end
            -- 补间进行中模型被销毁（换角色等）：终止补间
            self:_CancelTurn()
            return
        end
        if not target then
            if faceCamera then
                local camT = self:_GetTerminalCameraTransform()
                if XTool.UObjIsNil(camT) then
                    waited = waited + 1
                    if waited > WAIT_FRAME_LIMIT then
                        self:_CancelTurn()
                    end
                    return
                end
                target = self:_CalcLookAtCamera(modelT, camT)
                if not target then
                    self:_CancelTurn()
                    return
                end
            else
                target = Quaternion.identity
            end
            startRot = modelT.localRotation
            startX, startY, startZ, startW = startRot.x, startRot.y, startRot.z, startRot.w
            targetX, targetY, targetZ, targetW = target.x, target.y, target.z, target.w
        end
        elapsed = elapsed + UnityTime.deltaTime
        local t = math.min(elapsed / TURN_DURATION, 1)
        local x, y, z, w = XUnityEx.SlerpQuaternion(startX, startY, startZ, startW, targetX, targetY, targetZ, targetW, t, 0, 0, 0, 0)
        modelT:SetLocalRotation(x, y, z, w)
        if t >= 1 then
            self:_CancelTurn()
        end
    end
    self._TurnHandler = handler
    XScheduleManagerPro.ScheduleForever(handler, self, 0, 0)
end

function XUiMainSkinRoleFacing:FaceTerminalCamera()
    -- 【改版屏蔽】二级界面不再切近景机位，终端朝向失去基准，整组不转（开关见 XUiMainMenuType.MaskSecondMenuYield）；
    -- 入口一处早退，覆盖 OnRightMenuStatusChange / OnEnable / OnSceneModelChanged 三条对齐路径
    if MenuType.MaskSecondMenuYield then
        return
    end
    self:_TurnTo(true)
end

function XUiMainSkinRoleFacing:ResetFacing()
    self:_TurnTo(false)
end

function XUiMainSkinRoleFacing:_CancelTurn()
    if self._TurnHandler then
        -- 按对象整体注销：热重载替换函数地址会使按 handler 注销失配（RoleAction 同款防御）
        XScheduleManagerPro.UnScheduleAllByHandlerObject(self)
        self._TurnHandler = nil
    end
end

-- 复位为补间外的直接归零（失活兜底路径用，非补间）
function XUiMainSkinRoleFacing:_ResetModelRotation()
    local modelT = self:_GetModelTransform()
    if modelT then
        modelT.localRotation = Quaternion.identity
    end
end

return XUiMainSkinRoleFacing
