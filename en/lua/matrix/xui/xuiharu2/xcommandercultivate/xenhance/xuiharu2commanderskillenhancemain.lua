local XUiHaru2CommanderSkillEnhanceMainLv = require("XUi/XUiHaru2/XCommanderCultivate/XEnhance/XUiHaru2CommanderSkillEnhanceMainLv")
local XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill = require("XUi/XUiHaru2/XCommanderCultivate/XEnhance/XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill")
local XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail = require("XUi/XUiHaru2/XCommanderCultivate/XEnhance/XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail")

-- ======== AUTO FIELDS BEGIN ========
---@class XUiHaru2CommanderSkillEnhanceMain : XLuaUi
---@field BtnBack XUiComponent.XUiButtonExt
---@field BtnMainUi XUiComponent.XUiButtonExt
---@field BtnHelp XUiComponent.XUiButtonExt
---@field PanelLv UnityEngine.RectTransform
---@field DTNSkillEnhance XDynamicTableNormal
---@field GridEnhanceSkill DynamicGrid
---@field PanelBubbleBonusDetail UnityEngine.RectTransform
---@field _Control XCommanderControl
-- ======== AUTO FIELDS END ========
local XUiHaru2CommanderSkillEnhanceMain = XLuaUiManager.Register(XLuaUi, "UiHaru2CommanderSkillEnhanceMain")

function XUiHaru2CommanderSkillEnhanceMain:OnAwake()
    self:InitChildUis()
    self:InitUi()
    self:InitDynamicTable()
    self:RegisterComponentListeners()
end

function XUiHaru2CommanderSkillEnhanceMain:InitChildUis()
    ---@type XUiHaru2CommanderSkillEnhanceMainLv
    self._PanelLv = XUiHaru2CommanderSkillEnhanceMainLv.New(self.PanelLv, self)
    ---@type XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail
    self._PanelBubbleBonusDetail = XUiHaru2CommanderSkillEnhanceMainBubbleBonusDetail.New(self.PanelBubbleBonusDetail, self)
    self._PanelBubbleBonusDetail:Close()
end

function XUiHaru2CommanderSkillEnhanceMain:InitUi()
    self.GridEnhanceSkill.gameObject:SetActiveEx(false)

    -- 帮助按钮暂无功能，默认隐藏
    self.BtnHelp.gameObject:SetActiveEx(false)
end

function XUiHaru2CommanderSkillEnhanceMain:OnStart()
    self.BtnMainUi.gameObject:SetActiveEx(not XMVCA.XBigWorldGamePlay:IsInGame())
    self:Refresh()
end

function XUiHaru2CommanderSkillEnhanceMain:OnEnable()
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.Refresh, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.Refresh, self)
    XEventManager.AddEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.OnSkillUnlock, self)
end

function XUiHaru2CommanderSkillEnhanceMain:OnDisable()
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_DATA_UPDATE, self.Refresh, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_LEVEL_UPDATE, self.Refresh, self)
    XEventManager.RemoveEventListener(XEventId.EVENT_COMMANDER_SKILL_UNLOCK, self.OnSkillUnlock, self)
    self:StopEntryAnimationTimer()
end

function XUiHaru2CommanderSkillEnhanceMain:OnDestroy()
end

function XUiHaru2CommanderSkillEnhanceMain:RegisterComponentListeners()
    self.BtnBack:AddEventListener(Handler(self, self.OnBtnBackClick))
    self.BtnMainUi:AddEventListener(Handler(self, self.OnBtnMainUiClick))
    self.BtnHelp:AddEventListener(Handler(self, self.OnBtnHelpClick))
end

function XUiHaru2CommanderSkillEnhanceMain:OnBtnBackClick()
    self:Close()
end

function XUiHaru2CommanderSkillEnhanceMain:OnBtnMainUiClick()
    XLuaUiManager.RunMain(true)
end

function XUiHaru2CommanderSkillEnhanceMain:OnBtnHelpClick()
end

function XUiHaru2CommanderSkillEnhanceMain:InitDynamicTable()
    ---@type XDynamicTableNormal
    self._DynamicTable = XUiHelper.DynamicTableNormal(self, self.DTNSkillEnhance, XUiHaru2CommanderSkillEnhanceMainGridEnhanceSkill)
end

function XUiHaru2CommanderSkillEnhanceMain:OnDynamicTableEvent(event, index, grid)
    if event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_ATINDEX then
        grid:Refresh(self._DynamicTable:GetData(index))
    elseif event == DYNAMIC_DELEGATE_EVENT.DYNAMIC_GRID_RELOAD_COMPLETED then
        -- 列表加载完成后播进场动画，只在打开时播一次
        if not self._EntryAnimPlayed then
            self._EntryAnimPlayed = true
            self:PlayEntryAnimations()
        end
    end
end


function XUiHaru2CommanderSkillEnhanceMain:Refresh()
    if not self._Control:IsDataValid() then
        return
    end

    self._PanelLv:Refresh()
    self:RefreshSkillEnhanceList(true)
end

function XUiHaru2CommanderSkillEnhanceMain:RefreshSkillEnhanceList(isAnchor)
    local skillEntitys = self._Control:GetSkillEntitys()
    local anchorIndex = 0

    -- 没有下级技能的基础技能不在本界面展示
    local showEntitys = {}

    if not XTool.IsTableEmpty(skillEntitys) then
        for _, skillEntity in ipairs(skillEntitys) do
            if skillEntity:IsUnlocked() and not XTool.IsTableEmpty(skillEntity:GetBonusSkillEntitys()) then
                table.insert(showEntitys, skillEntity)
            end
        end
    end

    -- 下一级（当前等级+1）解锁的加成技显示下级标签并作为锚点，直接比较等级，无需预计算
    local nextLevel = self._Control:GetBaseLevel() + 1

    if not XTool.IsTableEmpty(showEntitys) then
        for i, skillEntity in ipairs(showEntitys) do
            if anchorIndex <= 0 then
                local bonusEntitys = skillEntity:GetBonusSkillEntitys()

                for _, bonusEntity in pairs(bonusEntitys) do
                    if bonusEntity:GetState() == XEnumConst.Commander.BonusSkillState.Locked
                            and bonusEntity:GetUnlockLevel() == nextLevel then
                        anchorIndex = i
                        break
                    end
                end
            end
        end
    end

    self._DynamicTable:SetDataSource(showEntitys)

    -- 无锚点时回到顶部（anchorIndex为0时不作锚定，避免传入0导致列表位置异常）
    local startIndex = (isAnchor and anchorIndex > 0) and anchorIndex or 1

    self._DynamicTable:ReloadDataSync(startIndex)
end

---列表加载完成后：单定时器逐行错峰播进场动画，界面关闭即停止
function XUiHaru2CommanderSkillEnhanceMain:PlayEntryAnimations()
    self:StopEntryAnimationTimer()

    local grids = self._DynamicTable:GetGrids()

    if XTool.IsTableEmpty(grids) then
        return
    end

    local indexs = {}

    for index in pairs(grids) do
        table.insert(indexs, index)
    end

    table.sort(indexs)

    self._EntryAnimGrids = {}

    for _, index in ipairs(indexs) do
        local grid = grids[index]

        grid:SetEntryAnimationHide()
        table.insert(self._EntryAnimGrids, grid)
    end

    self._EntryAnimIndex = 0
    self:_OnEntryAnimTick()
    XScheduleManagerPro.Schedule(self._OnEntryAnimTick, self, XScheduleManager.SECOND * 0.06, 0, XScheduleManager.SECOND * 0.06)
end

function XUiHaru2CommanderSkillEnhanceMain:_OnEntryAnimTick()
    self._EntryAnimIndex = (self._EntryAnimIndex or 0) + 1

    local grid = self._EntryAnimGrids[self._EntryAnimIndex]

    if not grid then
        self:StopEntryAnimationTimer()
        return
    end

    grid:PlayEntryAnimation()
end

function XUiHaru2CommanderSkillEnhanceMain:StopEntryAnimationTimer()
    XScheduleManagerPro.UnSchedule(self._OnEntryAnimTick, self)
    self._EntryAnimGrids = nil
    self._EntryAnimIndex = nil
end

---加成技解锁成功：刷新列表（滚动锚定到下一个等级目标）
function XUiHaru2CommanderSkillEnhanceMain:OnSkillUnlock()
    self:Refresh()

    -- 左上平行四边形侧边提示
    XUiManager.PopupLeftTip(XUiHelper.GetText("CommanderBonusSkillActivateSuccess"))
end

---点击加成技节点，弹出加成技详情Tip
function XUiHaru2CommanderSkillEnhanceMain:OnBonusSkillClick(bonusEntity, anchorRect)
    if not bonusEntity then
        return
    end

    self._PanelBubbleBonusDetail:Open()
    self._PanelBubbleBonusDetail:Refresh(bonusEntity, anchorRect)
end

return XUiHaru2CommanderSkillEnhanceMain
