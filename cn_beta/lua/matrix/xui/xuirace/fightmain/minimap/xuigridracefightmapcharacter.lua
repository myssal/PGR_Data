-- ======== AUTO FIELDS BEGIN ========
---@class XUiGridRaceFightMapCharacter : XUiNode 小地图选手头像格
---@field GridMapCharacter XUiComponent.XUiButtonExt 头像按钮根
---@field RImgHead UnityEngine.UI.RawImage 头像
---@field TxtNum UnityEngine.UI.Text 赛道名
---@field ImgBg UnityEngine.UI.Image 队伍底板（换图：所属队 CharFightColorIcon 整图）
---@field ImgBg01 UnityEngine.UI.Image 队伍底板-叠层（换色：按所属队红/蓝染色）
---@field ImgBgArrow UnityEngine.UI.Image 队伍箭头（红/蓝染色）
---@field GoSelect UnityEngine.Transform 选中高亮节点
---@field PanelFirstProgress UnityEngine.RectTransform 领先者进度面板
---@field PanelFirstProgressTxtNum UnityEngine.UI.Text 领先者进度文本
---@field PanelLastProgress UnityEngine.RectTransform 落后者进度面板
---@field PanelLastProgressTxtNum UnityEngine.UI.Text 落后者进度文本
-- ======== AUTO FIELDS END ========
---@field Parent XUiRaceFightMiniMapView
---@field _Control XRaceControl
local XUiGridRaceFightMapCharacter = XClass(XUiNode, "XUiGridRaceFightMapCharacter")

function XUiGridRaceFightMapCharacter:InitComponents()
    --AddLuaEventListener(handler, target)：C# 池化回调，点击时以 self._OnBtnClick(self, groupIndex) 调用，零 GC；
    --节点销毁时 C# CallRelease 自动回收，无需 Lua 侧清理
    self.GridMapCharacter:AddLuaEventListener(self._OnBtnClick, self)
end

function XUiGridRaceFightMapCharacter:OnStart(...)
    self:InitComponents()
    self.GoSelect.gameObject:SetActive(false)
    self:HideProgress()
end

function XUiGridRaceFightMapCharacter:OnEnable()
    self:_SetEvent(true)
    self:_Refresh()
end

function XUiGridRaceFightMapCharacter:OnDisable()
    self:_SetEvent(false)
end

function XUiGridRaceFightMapCharacter:OnDestroy()
end

---region ui event

function XUiGridRaceFightMapCharacter:_OnBtnClick()
    self._Control:GetFightControl():SelectIndexWithNotify(self._Index)
end

---endregion

---region event

function XUiGridRaceFightMapCharacter:_SetEvent(flag)
    local EventId = XMVCA.XRace.EventIds
    if flag then
        self._Control:AddEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._Refresh, self)
    else
        self._Control:RemoveEventListener(EventId.EVENT_FIGHT_SELECTION_CHANGED, self._Refresh, self)
    end
end

---endregion

function XUiGridRaceFightMapCharacter:_Refresh()
    local selectedIndex = self._Control:GetFightControl():GetSelectedIndex()
    local isSelected = self._Index ~= nil and self._Index == selectedIndex
    self.GoSelect.gameObject:SetActive(isSelected)
    if isSelected then
        self.Transform:SetAsLastSibling()
    end
end

function XUiGridRaceFightMapCharacter:Update(id, index)
    self._Index = index
    self._Config = self._Control:GetRaceCharacterById(id)
    self.RImgHead:SetRawImage(self._Config.Icon)
    self.TxtNum.text = self._Control:GetRoadNameByIndex(index)
    self:_RefreshTeamColor(id)
    self:_Refresh()
end

---@param characterId number
function XUiGridRaceFightMapCharacter:_RefreshTeamColor(characterId)
    --队伍底板双份：ImgBg 换图（所属队 CharFightColorIcon 整图）/ ImgBg01+箭头换色（色号经根 Control GetTeamColorByCharacterId）
    local teamCfg = self._Control:GetConfigControl():GetRaceTeamByCharacterId(characterId)
    self.ImgBg:SetSprite(teamCfg.FightMainMapCharHead)
    local color = self._Control:GetTeamColorByCharacterId(characterId)
    self.ImgBg01.color = color
end

--region 小地图进度（对应 C# XRaceViewMapHead；节点名与 C# GetObject 一致，经 UiObject 自动绑定）

---显示领先者进度百分比
---@param progress number 0~1（超出按 1 截断）
function XUiGridRaceFightMapCharacter:ShowFirstProgress(progress)
    if not self.PanelFirstProgress then return end
    if not self.PanelFirstProgress.gameObject.activeSelf then
        self.PanelFirstProgress.gameObject:SetActive(true)
    end
    if self.PanelLastProgress and self.PanelLastProgress.gameObject.activeSelf then
        self.PanelLastProgress.gameObject:SetActive(false)
    end
    self:_SetFirstProgressText(progress)
end

---显示落后者进度百分比
---@param progress number 0~1（超出按 1 截断）
function XUiGridRaceFightMapCharacter:ShowLastProgress(progress)
    if not self.PanelLastProgress then return end
    if not self.PanelLastProgress.gameObject.activeSelf then
        self.PanelLastProgress.gameObject:SetActive(true)
    end
    if self.PanelFirstProgress and self.PanelFirstProgress.gameObject.activeSelf then
        self.PanelFirstProgress.gameObject:SetActive(false)
    end
    self:_SetLastProgressText(progress)
end

---隐藏进度面板
function XUiGridRaceFightMapCharacter:HideProgress()
    if self.PanelFirstProgress and self.PanelFirstProgress.gameObject.activeSelf then
        self.PanelFirstProgress.gameObject:SetActive(false)
    end
    if self.PanelLastProgress and self.PanelLastProgress.gameObject.activeSelf then
        self.PanelLastProgress.gameObject:SetActive(false)
    end
end

---@param progress number
function XUiGridRaceFightMapCharacter:_SetFirstProgressText(progress)
    if not self.PanelFirstProgressTxtNum then return end
    local percent = math.floor(math.min(progress, 1) * 100 + 0.5)
    if self._FirstPercent ~= percent then
        self._FirstPercent = percent
        self.PanelFirstProgressTxtNum.text = string.format("%d%%", percent)
    end
end

---@param progress number
function XUiGridRaceFightMapCharacter:_SetLastProgressText(progress)
    if not self.PanelLastProgressTxtNum then return end
    local percent = math.floor(math.min(progress, 1) * 100 + 0.5)
    if self._LastPercent ~= percent then
        self._LastPercent = percent
        self.PanelLastProgressTxtNum.text = string.format("%d%%", percent)
    end
end

--endregion

return XUiGridRaceFightMapCharacter
