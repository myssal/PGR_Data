local XUiGridSkyTowerChange = XClass(nil, "XUiGridSkyTowerChange")

local Inaccurate = XMVCA.XSkyTower.Inaccurate

function XUiGridSkyTowerChange:Ctor(ui)
    XTool.InitUiObjectByUi(self, ui)
end

function XUiGridSkyTowerChange:Refresh(title, speed, unit)
    if speed <= Inaccurate and speed >= -Inaccurate then
        speed = 0
    end
    if self.Title == title and self.Speed == speed and self.Unit == unit then
        return
    end
    if self.Title ~= title then
        self.TxtTitle.text = title
    end
    self.Title, self.Speed, self.Unit = title, speed, unit
    local isAdd = speed > 0
    if isAdd then
        self.TxtMinus.gameObject:SetActiveEx(false)
        self.TxtAdd.gameObject:SetActiveEx(true)
        self.TxtAdd.text = "+" .. speed .. unit
    else
        self.TxtMinus.gameObject:SetActiveEx(true)
        self.TxtAdd.gameObject:SetActiveEx(false)
        self.TxtMinus.text = speed .. unit
    end
end

---@class XUiGridSkyTowerStatistics : XUiNode
---@field _Control XSkyTowerControl
local XUiGridSkyTowerStatistics = XClass(XUiNode, "XUiGridSkyTowerStatistics")

function XUiGridSkyTowerStatistics:Ctor(ui)
    XTool.InitUiObjectByUi(self, ui)
    self.GridProduce = XUiGridSkyTowerChange.New(self.PanelCook)
    self.GridConsume = XUiGridSkyTowerChange.New(self.PanelSell)
    self.GridChange = XUiGridSkyTowerChange.New(self.PanelChange)
end

function XUiGridSkyTowerStatistics:OnStart()
    self._CanvasGroup = self.Transform:GetComponent(typeof(CS.UnityEngine.CanvasGroup))
end

function XUiGridSkyTowerStatistics:OnDisable()
    self:ResetGridEnableAnimation()
end

function XUiGridSkyTowerStatistics:DoBeforeGridEnableAnimPlay()
    if not self._IsGridEnableReset then
        self:StopAnimation("GridEnable", true, false)
    end
    self._IsGridEnableReset = false
    self._CanvasGroup.alpha = 0
end

function XUiGridSkyTowerStatistics:ResetGridEnableAnimation()
    if self._IsGridEnableReset then
        return
    end
    self:StopAnimation("GridEnable", true, false)
    self:ForceSkipToEndAnimation("GridEnable")
    self._IsGridEnableReset = self.GameObject.activeInHierarchy
end

--- 刷新产品产销统计
---@param productId number 产品Id
---@param workType number 区域类型
---@param data table 当前分区的产品统计
---@param titles string[] 统计标题
---@param unit string 单位
---@return void
function XUiGridSkyTowerStatistics:Refresh(productId, workType, data, titles, unit)
    if not XTool.IsNumberValid(productId) then
        self.GameObject:SetActiveEx(false)
        return
    end
    self:ResetGridEnableAnimation()
    if self.ProductId ~= productId or self.WorkType ~= workType then
        self.RImgIcon:SetRawImage(self._Control:GetProductIcon(workType, productId))
        self.ImgQualityBg:SetSprite(self._Control:GetProductQualityIcon(workType, productId))
        self.TxtName.text = self._Control:GetProductName(workType, productId)
    end
    self.ProductId = productId
    self.WorkType = workType
    self.Titles = titles
    self.Unit = unit
    self.EffectFlash.gameObject:SetActiveEx(false)
    self.PanelCount.gameObject:SetActiveEx(true)
    self.TxtInventory.gameObject:SetActiveEx(false)
    self:RefreshProfit(data, true)
end

-- 数据变更时只更新数值；图标、品质底板、名称及列表布局在切页/格子复用时刷新
---@param forceRefresh boolean|nil 格子复用时强制刷新标题和单位
function XUiGridSkyTowerStatistics:RefreshProfit(data, forceRefresh)
    local digital = XMVCA.XSkyTower.Digital.One
    local decimal = math.pow(10, digital)
    -- 按显示精度先转整数再相减，保证预期变化与产出、消耗显示一致，避免差值再次向下取整
    local produceSpeed = math.floor((data and data.TheoreticalProduceSpeed or 0) * decimal)
    if forceRefresh or self._ProduceSpeed ~= produceSpeed then
        self._ProduceSpeed = produceSpeed
        self.GridProduce:Refresh(self.Titles[1], produceSpeed / decimal, self.Unit)
    end
    local consumeSpeed = math.floor((data and data.TheoreticalConsumeSpeed or 0) * decimal)
    if forceRefresh or self._ConsumeSpeed ~= consumeSpeed then
        self._ConsumeSpeed = consumeSpeed
        self.GridConsume:Refresh(self.Titles[2], -consumeSpeed / decimal, self.Unit)
    end
    local changeSpeed = produceSpeed - consumeSpeed
    if forceRefresh or self._ChangeSpeed ~= changeSpeed then
        self._ChangeSpeed = changeSpeed
        self.GridChange:Refresh(self.Titles[3], changeSpeed / decimal, self.Unit)
    end
    local count = data and data.Count or 0
    if self.Count ~= count then
        self.Count = count
        self.TxtCount.text = count
    end
end

function XUiGridSkyTowerStatistics:ShowEffect()
    self.EffectFlash.gameObject:SetActiveEx(true)
end

return XUiGridSkyTowerStatistics
