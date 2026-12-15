local XUiGridDlcRelinkRankDetail = require("XUi/XUiDlcRelink/Rank/XUiGridDlcRelinkRankDetail")

---@class XUiDlcRelinkRankPopup : XLuaUi
---@field private _Control XDlcRelinkControl
local XUiDlcRelinkRankPopup = XLuaUiManager.Register(XLuaUi, "UiDlcRelinkRankPopup")

function XUiDlcRelinkRankPopup:OnAwake()
    self.GridRankDetail.gameObject:SetActiveEx(false)
    self:RegisterUiEvents()

    ---@type XUiGridDlcRelinkRankDetail[]
    self.RankGridList = {}
end

function XUiDlcRelinkRankPopup:OnEnable()
    self:RefreshRankList()
end

--region 段位卡片列表
function XUiDlcRelinkRankPopup:RefreshRankList()
    local rankIds = self._Control:GetFinalRankingSortedIds()
    local count = #rankIds
    for index = 1, count do
        local grid = self.RankGridList[index]
        if not grid then
            local go = XUiHelper.Instantiate(self.GridRankDetail, self.ListRank)
            ---@type XUiGridDlcRelinkRankDetail
            grid = XUiGridDlcRelinkRankDetail.New(go, self)
            self.RankGridList[index] = grid
        end
        grid:Open()
        grid:Refresh(rankIds[index])
    end
    -- 关闭多余卡片
    for index = count + 1, #self.RankGridList do
        local grid = self.RankGridList[index]
        if grid then
            grid:Close()
        end
    end
end
--endregion

--region 按钮事件
function XUiDlcRelinkRankPopup:RegisterUiEvents()
    self.BtnTanchuangClose:AddEventListener(handler(self, self.OnBtnCloseClick))
end

function XUiDlcRelinkRankPopup:OnBtnCloseClick()
    self:Close()
end
--endregion

return XUiDlcRelinkRankPopup
