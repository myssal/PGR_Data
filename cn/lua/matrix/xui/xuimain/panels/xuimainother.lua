local XSignBoardBase = require("XUi/XUiMain/XUiChildView/XSignBoardBase")
local XUiPanelSignBoard = require("XUi/XUiMain/XUiChildView/XUiPanelSignBoard")

local XUiMainPanelBase = require("XUi/XUiMain/XUiMainPanelBase")
---@class XUiMainOther:XUiMainPanelBase
local XUiMainOther = XClass(XUiMainPanelBase, "XUiMainOther")

local MenuType = require("XUi/XUiMain/Components/XUiMainMenuType")

function XUiMainOther:OnStart(rootUi)
    -- self.Transform = rootUi.PanelOther.gameObject.transform
    -- XTool.InitUiObject(self)
    self.RootUi = rootUi
    self.ModelParent = nil -- 当前场景模型挂载点（事件注入，nil=无模型）
    self.IsSignBoardEnabled = true -- 是否承载看板（皮肤预览大厅等纯 UI 预览界面置 false）
    -- 拍照界面同步场景的监听需跨本面板禁用期存活（同步发生在拍照界面，此时主界面可能不可见），故注册在 OnStart / 注销在 OnDestroy
    XEventManager.AddEventListener(XEventId.EVENT_PHOTO_SYNC_CHANGE_BACKGROUND, self.OnBackgrondChanged, self)
    -- 看板创建/销毁由场景模型事件驱动，不直接持有 UiModel 引用
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, self.OnSceneModelChanged, self)

    --RedPoint
end

-- 场景模型就绪/变化/释放：创建/销毁看板由事件驱动
function XUiMainOther:OnSceneModelChanged(modelParent)
    -- 合法空态：UiModel 不存在/已释放时挂载点为 nil，销毁看板并隐藏面板
    if not modelParent or XTool.UObjIsNil(modelParent) then
        self:ReleaseSignBoard()
        return
    end
    -- 事件是全局广播：皮肤预览大厅（UiSkinPreviewV7P0）与主界面各有一套 SkinNode/Other，
    -- 只认本 UI 自己 UiModel 的挂点，否则大厅会把角色模型加载到主界面挂点上（同屏两个模型）
    if modelParent ~= self:_GetOwnModelParent() then
        return
    end
    -- 挂载点变化（场景切换换新 UiModel 实例）时，即使看板已存在也必须重建，
    -- 否则 RoleModel 仍挂在已销毁的旧 UiModelParent 上
    if self.ModelParent and self.ModelParent ~= modelParent then
        self:ReleaseSignBoard()
    end
    self.ModelParent = modelParent
    self:SafeCreateSignBoard()
end

---本 UI 自己场景模型的挂载点；未加载场景的界面（皮肤预览大厅）返回 nil
function XUiMainOther:_GetOwnModelParent()
    local uiModel = self.RootUi.UiModel
    if not uiModel or XTool.UObjIsNil(uiModel) then
        return nil
    end
    return uiModel.UiModelParent
end

-- 拍照界面同步场景完成：销毁/延后销毁旧看板，等场景重载后重建
function XUiMainOther:OnBackgrondChanged()
    self:OnChangeSync()
end

function XUiMainOther:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE, self.OnMainRightMenuStatusChange, self)

    -- 挂载点可能被绕过 EVENT_MAINUI_SCENE_MODEL_CHANGED 的路径销毁（旧 UiMain 卸载、场景延迟卸载连带销毁），
    -- 此时看板已无存活前提，收敛到无模型空态，等场景事件重建
    if self.ModelParent and XTool.UObjIsNil(self.ModelParent) then
        XLog.Error("[XUiMainOther:OnEnable] 模型挂载点已销毁但看板仍存活，释放看板等待场景事件重建")
        self:ReleaseSignBoard()
        return
    end

    -- 合法空态：看板尚未创建（无模型挂载点或创建失败），等场景模型事件再建
    if not self.SignBoard then
        return
    end

    -- 单纯重显（从其它界面返回主界面）保留随机助理观感；空看板（首次创建 / 场景重载 / 换壳重建）
    -- 优先按上次展示记录还原角色+涂装，避免预览换场景/换肤替换看板时换人换涂装；无记录才走随机
    local needRandom = true
    if self.SignBoard.DisplayState == nil and self:_RestoreDisplayedCharacter() then
        needRandom = false
    end
    if needRandom then
        self.SignBoard:DoRandomAndChangeDisplayCharacter()
    end
    self.SignBoard:OnEnable()
end

---按上次展示记录还原看板角色与涂装，供场景重载/换壳重建/预览界面新开主界面实例共用：
---避免重建时走 DoRandomAndChangeDisplayCharacter（随机助理 + 随机涂装会真改服务端装配）。
---@return boolean true=已还原，false=无可用记录，调用方走随机
function XUiMainOther:_RestoreDisplayedCharacter()
    local charId, fashionId = XDataCenter.DisplayManager.GetSignBoardDisplayInfo()
    -- ChangeDisplay 等路径用 SetNextDisplayChar 指定了本次要展示的角色，优先消费该锁定值并清空
    local nextCharId = XDataCenter.DisplayManager.GetNextDisplayChar()
    if XTool.IsNumberValid(nextCharId) then
        charId = nextCharId
        fashionId = nil
    end
    if not XTool.IsNumberValid(charId) or not XMVCA.XCharacter:GetCharacter(charId) then
        return false
    end
    XDataCenter.DisplayManager.SetNextDisplayChar(nil)
    self.SignBoard:SetDisplayCharacterId(charId)
    self.SignBoard:RefreshCharModel(fashionId)
    if self.SignBoard.OpenType == XUiPanelSignBoard.SignBoardOpenType.MAIN then
        XEventManager.DispatchEvent(XEventId.EVENT_MAINUI_CHANGE_MODEL)
    end
    return true
end

-- 右侧菜单状态变化：二级菜单/周历显示时停播并禁用看板，回主界面恢复
function XUiMainOther:OnMainRightMenuStatusChange(rightMidType)
    if rightMidType == MenuType.Second or rightMidType == MenuType.Calendar then
        self:ForceStop()
        self:SetSignBoardEnable(false)
    else
        self:SetSignBoardEnable(true)
    end
end

function XUiMainOther:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_RIGHT_MENU_STATUS_CHANGE, self.OnMainRightMenuStatusChange, self)

    if self.SignBoard then
        self.SignBoard:OnDisable()
    end
end

function XUiMainOther:OnDestroy()
    if self.SignBoard then
        self.SignBoard:OnDestroy()
    end
    self.SignBoard = nil

    XEventManager.RemoveEventListener(XEventId.EVENT_PHOTO_SYNC_CHANGE_BACKGROUND, self.OnBackgrondChanged, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_MAINUI_SCENE_MODEL_CHANGED, self.OnSceneModelChanged, self)
end

function XUiMainOther:Stop()
    if not self.SignBoard then
        return
    end
    self.SignBoard:Stop()
end

---看板动作是否还在播：自然结束与玩家打断的判据。
---XSignBoardPlayer:Stop 先把 Status 置 IDLE 再派发 EVENT_ROLE_ACTION_UIANIM_END，所以打断回调里
---自然结束时这里为 false、玩家主动打断时为 true（详见 XSignBoardPlayer:Stop:362/364）
function XUiMainOther:IsSignBoardActionPlaying()
    if not self.SignBoard then
        return false
    end
    return self.SignBoard.SignBoardPlayer:IsPlaying()
end

function XUiMainOther:ForceStop()
    if not self.SignBoard then
        return
    end
    self.SignBoard:Stop(true)
end

---@param actionId number
function XUiMainOther:PlaySpecialSignBoardAction(actionId)
    if not self.SignBoard then
        return
    end

    self.SignBoard:PlaySpecialAction(actionId)
end

function XUiMainOther:SetSignBoardEnable(enable)
    if not self.SignBoard then
        return
    end
    self.SignBoard:SetEnable(enable)
end

---是否承载看板角色：关闭后不再建看板，已有看板连同其角色模型一并释放
function XUiMainOther:SetSignBoardEnabled(enabled)
    self.IsSignBoardEnabled = enabled
    if not enabled then
        self:ReleaseSignBoard()
    end
end

-- 工厂：按当前环境选用看板类。调用方只认 XSignBoardBase 契约方法/字段，不感知具体看板类；
-- 新增看板类继承 XSignBoardBase 并 override 抽象方法，再在此 return。
-- 环境判断用 XMVCA.XBigWorldGamePlay:IsInGame()（权威玩法标志）；
--   勿用 IsBigWorldOpen()（功能开关，Lua 侧恒 true）或 XSceneType.BigWorld（渲染层标志，非玩法权威）。
-- 当前仅主界面看板落地；大世界看板待实现，以 TODO 占位。
function XUiMainOther:_CreateSignBoard()
    if XMVCA.XBigWorldGamePlay:IsInGame() then
        -- TODO[BigworldSignBoard]: 大世界看板落地后改为
        -- local XUiBigworldSignBoard = require("XUi/XUiMain/XUiChildView/XUiBigworldSignBoard")
        -- return XUiBigworldSignBoard.New(self.PanelSignBoard, self.RootUi, XSignBoardBase.SignBoardOpenType.MAIN, nil, nil, self.ModelParent)
        XLog.Error("[XUiMainOther:_CreateSignBoard] 大世界环境下看板尚未实现，回退主界面看板 XUiPanelSignBoard")
    end
    return XUiPanelSignBoard.New(self.PanelSignBoard, self.RootUi, XSignBoardBase.SignBoardOpenType.MAIN, nil, nil, self.ModelParent)
end

function XUiMainOther:SafeCreateSignBoard()
    -- 纯 UI 预览界面（皮肤预览大厅）不承载看板角色
    if not self.IsSignBoardEnabled then
        return
    end
    -- 合法空态：无模型挂载点（UiModel 不存在/未加载）时不建看板
    if not self.ModelParent or XTool.UObjIsNil(self.ModelParent) then
        self:ReleaseSignBoard()
        return
    end
    if self.SignBoard then
        if self.SignBoard:IsPrepareDestory() then
            self.SignBoard:OnDestroy()
            self.SignBoard = nil
        else
            return
        end
    end
    -- 看板创建失败不中断事件分发链（主界面仍可打开）
    local ok = xpcall(function()
        ---@type XSignBoardBase
        self.SignBoard = self:_CreateSignBoard()
    end, function(e)
        XLog.Error("[XUiMainOther:SafeCreateSignBoard] 创建看板失败: " .. tostring(e))
    end)
    if not ok then
        return
    end
    -- 恢复看板面板显示（无模型空态时被隐藏过）
    if not XTool.UObjIsNil(self.PanelSignBoard) then
        self.PanelSignBoard.gameObject:SetActiveEx(true)
    end
    self:OnEnable()
end

function XUiMainOther:ReleaseSignBoard()
    if self.SignBoard then
        self.SignBoard:OnDestroy()
        self.SignBoard = nil
    end
    self.ModelParent = nil
    -- 合法空态：无模型时隐藏看板面板（不建空看板）
    if not XTool.UObjIsNil(self.PanelSignBoard) then
        self.PanelSignBoard.gameObject:SetActiveEx(false)
    end
end

function XUiMainOther:OnChangeSync()
    if self.SignBoard then
        if self.SignBoard.Enable then
            self.SignBoard:OnDestroy()
            self.SignBoard = nil
        else
            -- 如果现在在拍照界面 直接销毁self.SignBoard会把PlayingElement也销毁 从而影响拍照界面的逻辑 所以这里做了延后处理
            self.SignBoard:SetPrepareDestory()
        end
    end
end

function XUiMainOther:GetRoleModel()
    if self.SignBoard then
        return self.SignBoard.RoleModel
    end
    return nil
end

function XUiMainOther:ForceStopAnim()
    -- 合法空态：无模型时无看板可停
    if not self.SignBoard then
        return
    end
    local element = self.SignBoard.SignBoardPlayer.PlayerData.PlayingElement
    -- 模型侧停动画可能抛（模型被换/资源未就绪），异常不能穿到中断链上游：上游还要负责 Dark 淡出与事件派发
    local ok, err = xpcall(self.SignBoard.OnStop, debug.traceback, self.SignBoard, element, true)
    if not ok then
        XLog.Error("[XUiMainOther:ForceStopAnim] 看板 OnStop 异常（已兜住）: " .. tostring(err))
    end
end

---@return UnityEngine.Transform
function XUiMainOther:GetRoleModelTransform()
    if self.SignBoard and self.SignBoard.DisplayState and not XTool.UObjIsNil(self.SignBoard.DisplayState.Model) then
        return self.SignBoard.DisplayState.Model.transform
    end
    return nil
end

return XUiMainOther
