-- 主界面二级菜单按钮 cell（远端条目渲染）：文案取 Title/SubTitle，图标按 SubMenuType 取 BtnIcon / StyleType（UiMainSubMenuDynamic.tab），直取根级 Icon 节点设置
local XUiGridMainSubMenu = XClass(nil, "XUiGridMainSubMenu")

local JumpType = {
    Web = 1,
    Game = 2,
}

function XUiGridMainSubMenu:Ctor(ui)
    self.GameObject = ui
    self.Transform = ui.transform
    self.Btn = ui.transform:GetComponent(typeof(CS.XUiComponent.XUiButton))
    self.Btn.CallBack = function() self:OnBtn() end
    self.Icon = self.Transform:Find("Icon"):GetComponent(typeof(CS.UnityEngine.UI.Image))
    self.NormalText = self.Transform:Find("BtnGroup/Normal/TexName"):GetComponent(typeof(CS.UnityEngine.UI.Text))
end

function XUiGridMainSubMenu:Refresh(data)
    self.Data = data

    local title = data.Title or ""
    local subtips = data.SubTitle or ""
    if XOverseaManager.IsJPRegion() then
        title = XUiHelper.ConvertLineBreakSymbol(title)
        subtips = XUiHelper.ConvertLineBreakSymbol(subtips)
    end
    self.Btn:SetNameByGroup(0, title)
    self.Btn:SetNameByGroup(1, subtips)

    self:RefreshIcon(data)

    local isShow
    if data.SubMenuType == XUiConfigs.SubMenuType.System then
        isShow = XRedPointManager.CheckConditions(data.RedPointCondition, data.RedPointParam)
    else
        isShow = XDataCenter.NoticeManager.CheckSubMenuRedPointIndividual(data.Id)
    end
    self.Btn:ShowReddot(isShow)
end

-- 未配图标（空值）=合法空态：保留模板默认图；StyleType 有值但表内缺 key 由 GetDynamicSubMenuIconPath 在源处报错
function XUiGridMainSubMenu:RefreshIcon(data)
    local imgPath
    if data.SubMenuType == XUiConfigs.SubMenuType.System then
        imgPath = data.BtnIcon
    elseif not string.IsNilOrEmpty(data.StyleType) then
        imgPath = XUiConfigs.GetDynamicSubMenuIconPath(data.StyleType)
    end
    if string.IsNilOrEmpty(imgPath) then
        return
    end
    self.Icon:SetSprite(imgPath)
end

function XUiGridMainSubMenu:OnBtn()
    local data = self.Data
    if not data then return end
    if data.SubMenuType == XUiConfigs.SubMenuType.System then
        self:OnHandleSystem(data)
    else
        self:OnHandleOperate(data)
    end
end

function XUiGridMainSubMenu:OnHandleOperate(data)
    if not data.JumpAddr then return end
    local jumType = tonumber(data.JumpType)
    self:RecordOperate(data, jumType)
    if jumType == JumpType.Web then
        CS.UnityEngine.Application.OpenURL(data.JumpAddr)
    elseif jumType == JumpType.Game then
        XFunctionManager.SkipInterface(tonumber(data.JumpAddr))
    end
    XDataCenter.NoticeManager.ChangeSubMenuReadStatus(data.Id)
    self.Btn:ShowReddot(false)
end

function XUiGridMainSubMenu:OnHandleSystem(data)
    self:RecordSystem(data)
    XFunctionManager.SkipInterface(data.SkipId)
    self.Btn:ShowReddot(XRedPointManager.CheckConditions(data.RedPointCondition, data.RedPointParam))
end

function XUiGridMainSubMenu:RecordSystem(data)
    local dict = {}
    dict["role_id"] = XPlayer.Id
    dict["role_level"] = XPlayer.GetLevel()
    dict["id"] = data.Id
    dict["skip_id"] = data.SkipId
    dict["title"] = data.Title
    CS.XRecord.Record(dict, "200016", "UiMainSystemSubMenu")
end

-- 运营条目（SubMenuType=Operate）：同用 200016，但字段取 JumpType/JumpAddr（条目无 SkipId）
-- jump_type 1=网页 2=游戏内跳转；8 个运营条目（官网主页/编队推荐/云游戏/官方壁纸/库街区/日志上传/新手攻略/备案查询）靠 id 或 title 区分
---@param data table 条目数据
---@param jumType number|nil 已解析的 JumpType
function XUiGridMainSubMenu:RecordOperate(data, jumType)
    local dict = {}
    dict["role_id"] = XPlayer.Id
    dict["role_level"] = XPlayer.GetLevel()
    dict["id"] = data.Id
    dict["jump_type"] = jumType
    dict["jump_addr"] = data.JumpAddr
    dict["title"] = data.Title
    CS.XRecord.Record(dict, "200016", "UiMainSystemSubMenu")
end

return XUiGridMainSubMenu
