local XUiHaru2CommanderCultureMainGridEnhanceProgress = require("XUi/XUiHaru2/XCommanderCultivate/XMain/XUiHaru2CommanderCultureMainGridEnhanceProgress")
local XUiHaru2CommanderGridAttr = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridAttr")
local XUiHaru2CommanderGridSpecialSkill = require("XUi/XUiHaru2/XCommanderCultivate/XUiHaru2CommanderGridSpecialSkill")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderCultureMainSpecialEnhance : XUiNode
---@field BtnPtInfo XUiComponent.XUiButton
---@field RImgChapterLogo UnityEngine.UI.RawImage
---@field ImgBar UnityEngine.UI.Image
---@field TxtEnhancPt UnityEngine.UI.Text
---@field TxtActive UnityEngine.UI.Text
---@field TxtNextPtValue UnityEngine.UI.Text
---@field TxtNextPtDesc UnityEngine.UI.Text
---@field BtnSwitch XUiComponent.XUiButton
---@field GridEnhanceProgress01 XUiComponent.XUiButton
---@field GridEnhanceProgress02 XUiComponent.XUiButton
---@field GridEnhanceProgress03 XUiComponent.XUiButton
---@field PanelPartSpecialAttrBoost UnityEngine.RectTransform
---@field PanelPartEnhance UnityEngine.RectTransform
---@field PanelSpecialAttr UnityEngine.RectTransform
---@field PanelGroupLock UnityEngine.RectTransform
---@field BtnAssign XUiComponent.XUiButton
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderCultureMainSpecialEnhance = XClass(XUiNode, "XUiHaru2CommanderCultureMainSpecialEnhance")

function XUiHaru2CommanderCultureMainSpecialEnhance:InitChildUis()
    ---@type XUiHaru2CommanderCultureMainGridEnhanceProgress[]
    self._GridProgress = {}
    ---@type XUiHaru2CommanderGridAttr[]
    self._GridSpecialAttrs = {}
    self._GridSpecialSkills = {}
end

---创建模块进度格（需在面板初始状态就位后调用：子节点GameObject激活时构造会自动Open，父面板未激活会触发框架_CheckUIActive报错）
function XUiHaru2CommanderCultureMainSpecialEnhance:InitProgressGrids()
    self._GridProgress = {
        XUiHaru2CommanderCultureMainGridEnhanceProgress.New(self.GridEnhanceProgress01, self, 1),
        XUiHaru2CommanderCultureMainGridEnhanceProgress.New(self.GridEnhanceProgress02, self, 2),
        XUiHaru2CommanderCultureMainGridEnhanceProgress.New(self.GridEnhanceProgress03, self, 3),
    }
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnStart()
    ---@type XCommanderVersionEntity
    self._VersionEntity = false
    self._IsShowAttrBoost = false
    self._GridProgressCount = 3

    self:InitChildUis()
    self:RegisterComponentListeners()

    -- 玩家每次进入界面时，默认显示部件强化面板
    self:SwitchPartPanel(false)

    self:InitProgressGrids()
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.Refresh, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.Refresh, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.Refresh, self)

    self:Refresh()
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.Refresh, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.Refresh, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_PEAK_UPDATE, self.Refresh, self)
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnDestroy()
end

function XUiHaru2CommanderCultureMainSpecialEnhance:RegisterComponentListeners()
    self.BtnPtInfo:AddEventListener(Handler(self, self.OnBtnPtInfoClick))
    self.BtnAssign:AddEventListener(Handler(self, self.OnBtnAssignClick))
    self.BtnSwitch:AddEventListener(Handler(self, self.OnBtnSwitchClick))
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnBtnPtInfoClick()
    if self._VersionEntity then
        self.Parent:ShowBubblePtDetail(self._VersionEntity)
    end
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnBtnAssignClick()
    self.Parent:OpenSubUi("UiHaru2CommanderPtAssign")
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnBtnSwitchClick()
    self:SwitchPartPanel(not self._IsShowAttrBoost)
end

function XUiHaru2CommanderCultureMainSpecialEnhance:OnGridProgressClick(index, anchorRect)
    if not self._VersionEntity then
        return
    end

    local moduleEntity = self._VersionEntity:GetModuleEntitys()[index]

    if moduleEntity then
        self.Parent:ShowBubblePartDetail(moduleEntity, anchorRect)
    end
end

---@param skillShow CommanderModuleSkillShow
function XUiHaru2CommanderCultureMainSpecialEnhance:OnSpecialSkillClick(skillShow, anchorRect)
    self.Parent:ShowBubbleSkillDetail(skillShow, anchorRect)
end

---切换部件强化面板/属性增幅面板（容器显隐时同步切换在用子节点的Open/Close，保证节点生命周期）
function XUiHaru2CommanderCultureMainSpecialEnhance:SwitchPartPanel(isShowAttrBoost)
    self._IsShowAttrBoost = isShowAttrBoost

    if isShowAttrBoost then
        self:_SetProgressGridsShow(false)
        self.PanelPartEnhance.gameObject:SetActiveEx(false)

        self.PanelPartSpecialAttrBoost.gameObject:SetActiveEx(true)
        self:RefreshSpecialAttrs()
    else
        -- 属性行是缓存节点，Close幂等，直接全部关闭
        for _, grid in ipairs(self._GridSpecialAttrs) do
            grid:Close()
        end
        for _, grid in ipairs(self._GridSpecialSkills) do
            grid:Close()
        end
        self.PanelPartSpecialAttrBoost.gameObject:SetActiveEx(false)

        self.PanelPartEnhance.gameObject:SetActiveEx(true)
        self:_SetProgressGridsShow(true)
    end
end

---进度格显隐（只Open在用的前N个，N由RefreshModuleProgress按实际模块数记录；缓存中未在用的保持Close）
function XUiHaru2CommanderCultureMainSpecialEnhance:_SetProgressGridsShow(isShow)
    local count = isShow and (self._GridProgressCount or #self._GridProgress) or 0

    for i, grid in ipairs(self._GridProgress) do
        if i <= count then
            grid:Open()
        else
            grid:Close()
        end
    end
end

function XUiHaru2CommanderCultureMainSpecialEnhance:Refresh()
    if not self._Control:IsDataValid() then
        return
    end

    self._VersionEntity = self._Control:GetCurVersionEntity()

    self:RefreshUnlockState()

    if self._VersionEntity and self._VersionEntity:IsUnlock() then
        self:RefreshPtInfo()
        self:RefreshModuleProgress()

        if self._IsShowAttrBoost then
            self:RefreshSpecialAttrs()
        end
    else
        self:ResetPtInfo()
    end
end

---未解锁时的点数区重置（显示0级，不显示已激活强化点文本）
function XUiHaru2CommanderCultureMainSpecialEnhance:ResetPtInfo()
    self.TxtEnhancPt.text = "0"
    self.ImgBar.fillAmount = 0
    self.TxtActive.text = ""
end

function XUiHaru2CommanderCultureMainSpecialEnhance:RefreshUnlockState()
    local isUnlock = self._VersionEntity and self._VersionEntity:IsUnlock() or false

    self.PanelGroupLock.gameObject:SetActiveEx(not isUnlock)
    self.BtnAssign.gameObject:SetActiveEx(isUnlock)
    self.BtnAssign:ShowReddot(isUnlock and self._VersionEntity:GetRemainPoints() > 0)
end

function XUiHaru2CommanderCultureMainSpecialEnhance:RefreshPtInfo()
    local chapterLogo = self._VersionEntity:GetChapterLogo()

    if not string.IsNilOrEmpty(chapterLogo) then
        self.RImgChapterLogo:SetImage(chapterLogo)
    end

    local curExp, needExp = self._VersionEntity:GetPeakExpProgress()

    self.TxtEnhancPt.text = tostring(self._VersionEntity:GetTotalPoints())
    self.ImgBar.fillAmount = needExp > 0 and curExp / needExp or 0

    local isPeakMax = self._VersionEntity:IsPeakMax()
    if self.TxtNextPtDesc then
        self.TxtNextPtDesc.gameObject:SetActiveEx(not isPeakMax)
    end
    self.TxtNextPtValue.text = isPeakMax and XUiHelper.GetText("CommanderPtMax")
            or string.format("%d/%d", curExp, needExp)

    -- 巅峰满级时显示MAX，否则显示已激活强化点数量
    if isPeakMax then
        self.TxtActive.text = XUiHelper.GetText("CommanderPtMax")
    else
        self.TxtActive.text = XUiHelper.GetText("CommanderPtActiveCount", self._VersionEntity:GetTotalPoints())
    end
end

function XUiHaru2CommanderCultureMainSpecialEnhance:RefreshModuleProgress()
    local moduleEntitys = self._VersionEntity:GetModuleEntitys()
    local index = 0

    for i, grid in ipairs(self._GridProgress) do
        local moduleEntity = moduleEntitys[i]

        if moduleEntity then
            index = i
            grid:Refresh(moduleEntity)
        else
            grid:Close()
        end
    end

    -- 记录在用的进度格数量，供面板切换时只恢复在用的节点
    self._GridProgressCount = index
end

function XUiHaru2CommanderCultureMainSpecialEnhance:RefreshSpecialAttrs()
    local moduleEntitys = self._VersionEntity:GetModuleEntitys()
    local bonusShowList = self._Control:GetVersionModuleBonusShowList(self._VersionEntity:GetVersionId())
    local index = 0

    for _, bonusShow in ipairs(bonusShowList) do
        index = index + 1

        local grid = self._GridSpecialAttrs[index]

        if not grid then
            -- 克隆体挂到模板同级容器（面板根节点不是列表容器，直接挂会导致行重叠）
            local ui = index == 1 and self.PanelSpecialAttr or XUiHelper.Instantiate(self.PanelSpecialAttr, self.PanelSpecialAttr.parent)

            grid = XUiHaru2CommanderGridAttr.New(ui, self)
            self._GridSpecialAttrs[index] = grid
        end

        grid:Open()
        grid:Refresh(bonusShow.Name, bonusShow.Type, bonusShow.BaseValue + bonusShow.AddValue, bonusShow.AddValue)
    end

    for i = index + 1, #self._GridSpecialAttrs do
        self._GridSpecialAttrs[i]:Close()
    end

    self:RefreshSpecialSkills(moduleEntitys)
end

---特殊增幅技能图标（跨模块最多4个，统一使用GridSpecialSkill节点并放在属性列表末尾）
function XUiHaru2CommanderCultureMainSpecialEnhance:RefreshSpecialSkills(moduleEntitys)
    if not self.GridSpecialSkill then
        return
    end

    local skillShowList = {}

    if not XTool.IsTableEmpty(moduleEntitys) then
        for _, moduleEntity in ipairs(moduleEntitys) do
            local moduleSkills = moduleEntity:GetSkillShowList(moduleEntity:GetLevel())

            for _, skillShow in ipairs(moduleSkills) do
                if #skillShowList >= 4 then
                    break
                end

                if skillShow.State == XEnumConst.Commander.BonusSkillState.Unlocked then
                    table.insert(skillShowList, skillShow)
                end
            end
        end
    end

    self.GridSpecialSkill.gameObject:SetActiveEx(#skillShowList > 0)

    for i, skillShow in ipairs(skillShowList) do
        local grid = self._GridSpecialSkills[i]

        if not grid then
            local ui = i == 1 and self.GridSpecialSkill
                    or XUiHelper.Instantiate(self.GridSpecialSkill, self.GridSpecialSkill.parent)

            grid = XUiHaru2CommanderGridSpecialSkill.New(ui, self)
            self._GridSpecialSkills[i] = grid
        end

        grid:Open()
        grid:Refresh(skillShow)
        grid.Transform:SetAsLastSibling()
    end

    for i = #skillShowList + 1, #self._GridSpecialSkills do
        self._GridSpecialSkills[i]:Close()
    end
end

return XUiHaru2CommanderCultureMainSpecialEnhance
