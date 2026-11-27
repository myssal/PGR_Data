--=========================================================
-- CE 玩法主界面（常驻入口）
-- 运行时由现有 BtnTab 复制出 3 个页签，选择首发角色后进入 CE 关或木桩关。
-- 不修改 prefab 结构：页签数量、头像节点、首发标识均在运行时驱动。
-- 注意：prefab 根节点 UiObject 未收集这些节点，自动绑定(self.XXX)取不到，
--       统一改用 self:FindTransform(name) 递归查找 + 手动取组件。
--=========================================================
---@class XUiCeMain : XLuaUi
local XUiCeMain = XLuaUiManager.Register(XLuaUi, "UiCeMain")

-- CE测试入口开放时间
local CE_TIME_ID = 110
-- 黑色按钮进入原 CE 关，蓝色按钮进入独立木桩关
local CE_LEVEL_ID = 1000001
local TRAINING_LEVEL_ID = 1000006

-- 固定首发队伍配置：顺序始终为 3022/3021/3023，index 与 CurNpcPos 一一对应
-- Name       页签名称
-- AvatarName 头像名称文本
-- HeadIcon   头像资源路径（运行时动态设置，prefab 不预绑）
-- AvatarNode prefab 中对应头像 RawImage 节点名（保留 RImgAvata3 的原始拼写）
local TEAM_CONFIG = {
    {
        Name = "首发露西亚",
        AvatarName = "露西亚·誓焰",
        HeadIcon = "Assets/Product/Texture/Image/RoleCharacter/RoleHeadR6Luxiya3.png",
        AvatarNode = "RImgAvatar1",
    },
    {
        Name = "首发神威",
        AvatarName = "神威·不落日",
        HeadIcon = "Assets/Product/Texture/Image/RoleCharacter/RoleHeadR4Shenwei3.png",
        AvatarNode = "RImgAvatar2",
    },
    {
        Name = "首发伊什梅尔",
        AvatarName = "伊什梅尔·幻日",
        HeadIcon = "Assets/Product/Texture/Image/RoleCharacter/RoleHeadR3Cibeizhe3.png",
        AvatarNode = "RImgAvata3",
    },
}

function XUiCeMain:OnAwake()
    self._IsEntering = false
    self:_InitNodes()
    self:_InitAvatars()
    -- 进入按钮：以 gameObject 注册点击，不依赖自动绑定的按钮对象
    if self._BtnTongBlackGo then
        self:RegisterClickEvent(self._BtnTongBlackGo, self.OnClickEnterCe)
    end
    if self._BtnTongBlueGo then
        self._BtnTongBlueGo:SetActiveEx(true)
        self:RegisterClickEvent(self._BtnTongBlueGo, self.OnClickEnterTraining)
    end
    -- 返回按钮
    if self._BtnBackGo then
        self:RegisterClickEvent(self._BtnBackGo, self.OnClickBack)
    end
end

function XUiCeMain:OnStart()
    self:_InitTabs()
end

function XUiCeMain:OnEnable()
    self._IsEntering = false
    if self._BtnGroup then
        self._BtnGroup:SelectIndex(1)
    end
end

-- 递归查找并缓存关键节点（唯一名节点）
function XUiCeMain:_InitNodes()
    -- 页签容器与其 XUiButtonGroup 组件
    local panelBtnGroupTrans = self:FindTransform("PanelBtnGroup")
    self._PanelBtnGroupTrans = panelBtnGroupTrans
    if panelBtnGroupTrans then
        self._BtnGroup = panelBtnGroupTrans:GetComponent("XUiButtonGroup")
    end

    -- 页签母本 BtnTab（复制用），先隐藏
    self._BtnTabTrans = self:FindTransform("BtnTab")
    if self._BtnTabTrans then
        self._BtnTabTrans.gameObject:SetActiveEx(false)
    end

    -- 进入按钮
    local btnTongBlackTrans = self:FindTransform("BtnTongBlack")
    if btnTongBlackTrans then
        self._BtnTongBlackGo = btnTongBlackTrans.gameObject
    end
    local btnTongBlueTrans = self:FindTransform("BtnTongBlue")
    if btnTongBlueTrans then
        self._BtnTongBlueGo = btnTongBlueTrans.gameObject
    end

    -- 返回按钮
    local btnBackTrans = self:FindTransform("BtnBack")
    if btnBackTrans then
        self._BtnBackGo = btnBackTrans.gameObject
    end
end

-- 缓存头像 RawImage / 名称文本 / 首发标识，并动态设置头图
function XUiCeMain:_InitAvatars()
    self._AvatarTransList = {}  -- 头像 RectTransform
    self._TagFirstList = {}     -- 首发标识节点 transform
    for index, cfg in ipairs(TEAM_CONFIG) do
        local avatarTrans = self:FindTransform(cfg.AvatarNode)
        self._AvatarTransList[index] = avatarTrans
        if avatarTrans then
            -- 头图运行时设置：取 RawImage 组件本身设图，避免 RectTransform 重载打无谓的错误日志
            local rawImage = avatarTrans:GetComponent("RawImage")
            if rawImage then
                rawImage:SetRawImage(cfg.HeadIcon)
            end
            -- 名称文本与首发标识为头像子节点，按父节点相对查找避免同名冲突
            local txtContent = XUiHelper.TryGetComponent(avatarTrans, "TxtContent", "Text")
            if txtContent then
                txtContent.text = cfg.AvatarName
            end
            self._TagFirstList[index] = avatarTrans:Find("TagFirstDeploy")
        end
    end
end

-- 运行时创建 3 个页签：复制 BtnTab 为 BtnTab1/2/3
function XUiCeMain:_InitTabs()
    if not self._BtnTabTrans or not self._PanelBtnGroupTrans or not self._BtnGroup then
        return
    end

    self._TabBtnList = {}
    for index, cfg in ipairs(TEAM_CONFIG) do
        -- 以 gameObject 为模板复制，父节点为页签容器
        local go = XUiHelper.Instantiate(self._BtnTabTrans.gameObject, self._PanelBtnGroupTrans)
        go:SetActiveEx(true)
        go.name = "BtnTab" .. index
        local btn = go:GetComponent("XUiButton")
        if btn then
            btn:SetNameByGroup(0, cfg.Name)
            self._TabBtnList[index] = btn
        end
    end
    self._BtnGroup:Init(self._TabBtnList, handler(self, self.OnSelectTeam))
end

-- 选择页签：仅切换首发标识显隐，不改变头像顺序、不重建队伍
function XUiCeMain:OnSelectTeam(index)
    self._CurrentTeamIndex = index
    for tagIndex, tag in pairs(self._TagFirstList) do
        if tag then
            tag.gameObject:SetActiveEx(tagIndex == index)
        end
    end
end

-- 返回按钮：关闭当前界面
function XUiCeMain:OnClickBack()
    self:Close()
end

-- 黑色按钮进入原 CE 关
function XUiCeMain:OnClickEnterCe()
    self:_TryEnterLevel(CE_LEVEL_ID)
end

-- 蓝色按钮进入独立木桩关
function XUiCeMain:OnClickEnterTraining()
    self:_TryEnterLevel(TRAINING_LEVEL_ID)
end

-- 进入按钮：将页签索引转换为首发选择，通过服务端正式流程进入指定关卡。
-- CE 主入口暂不使用黑幕，避免退出战斗后回到黑幕 UI 而不是 UiCeMain。
function XUiCeMain:_TryEnterLevel(levelId)
    if self._IsEntering then
        return
    end

    if not XFunctionManager.CheckInTimeByTimeId(CE_TIME_ID) then
        XUiManager.TipText("CommonActivityNotStart")
        return
    end

    local index = self._CurrentTeamIndex or 1
    local curNpcPos = index - 1
    self._IsEntering = true

    local success = CS.XBigWorldHelper.TryEnterHaru2CeLevel(levelId, curNpcPos)
    if not success then
        self._IsEntering = false
    end
end

return XUiCeMain