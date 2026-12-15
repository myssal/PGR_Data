local XGridCharacterV2P6 = require("XUi/XUiCharacterV2P6/Grid/XGridCharacterV2P6")
---@class XUiBattleRoomRoleGrid : XGridCharacterV2P6
local XUiBattleRoomRoleGrid = XClass(XGridCharacterV2P6, "XUiBattleRoomRoleGrid")

-- function XUiBattleRoomRoleGrid:Ctor(ui)
--     self.GameObject = ui.gameObject
--     self.Transform = ui.transform
--     XTool.InitUiObject(self)
-- end

---@param characterViewModel XCharacterViewModel
function XUiBattleRoomRoleGrid:SetCharacterViewModel(characterViewModel)
    if self.RoleHeadV2P0 then
        -- 非本人持有的角色(关卡/速通机器人、公会战助战等)按非自机口径显示默认涂装并恒定动态,
        -- 与同格静态回退 GetSmallHeadIcon(not IsBelongPlayer) 的归属判定对齐
        self.CommonRoleHead = XUiHelper.RefreshOrInitCommonRoleHead(self.RoleHeadV2P0, self, self.CommonRoleHead, characterViewModel.Id, nil, not characterViewModel.IsBelongPlayer)

        if self.RImgHeadIcon then
            self.RImgHeadIcon.gameObject:SetActiveEx(false)
        end
    else
        self.RImgHeadIcon:SetRawImage(characterViewModel:GetSmallHeadIcon())
    end
    
    if self.TxtLevel then
        self.TxtLevel.text = characterViewModel:GetLevel()
    end
    if self.RImgQuality then
        self.RImgQuality:SetRawImage(characterViewModel:GetQualityIcon())
    end
    -- 元素图标
    local obtainElementIcons = characterViewModel:GetObtainElementIcons()
    local elementIcon
    for i = 1, 3 do
        elementIcon = obtainElementIcons[i]
        local elementImg = self["RImgElement" .. i] or self["RImgCharElement" .. i]
        if elementImg then
            elementImg.gameObject:SetActiveEx(elementIcon ~= nil)
            if elementIcon then
                elementImg:SetRawImage(elementIcon)
            end
        end
    end
    
    -- 试玩标签：关卡编队配置里该机器人配了角标文本时，改由 PanelTrial 展示配置文本
    local sourceEntityId = characterViewModel:GetSourceEntityId()
    local robotLabel = self:_GetStageRobotLabel(sourceEntityId)
    local hasRobotLabel = not string.IsNilOrEmpty(robotLabel)
    if self.PanelTry then
        self.PanelTry.gameObject:SetActiveEx(XEntityHelper.GetIsRobot(sourceEntityId) and not hasRobotLabel)
    end
    if self.PanelTrial then
        self.PanelTrial.gameObject:SetActiveEx(hasRobotLabel)
    end
    if hasRobotLabel and self.TxtTrial then
        self.TxtTrial.text = robotLabel
    end
    
    if self.RImgTypeIcon then
        self.RImgTypeIcon:SetRawImage(characterViewModel:GetProfessionIcon())
    end
    -- 独域图标
    if self.PanelUniframe then
        local isUniframe = self.CharacterAgency:GetIsIsomer(characterViewModel:GetId())
        self.PanelUniframe.gameObject:SetActiveEx(isUniframe)
    end

    -- 初始品质
    if self.PanelInitQuality then
        self.PanelInitQuality.gameObject:SetActiveEx(true)
        local initQuality = self.CharacterAgency:GetCharacterInitialQuality(characterViewModel:GetId())
        local icon = self.CharacterAgency:GetModelCharacterQualityIconInit(initQuality)
        self.ImgInitQuality:SetSprite(icon)
    end

    -- 生命树
    if self.ImgTreeIcon then
        local isShowTreeControl = XTool.IsNumberValid(CS.XGame.ClientConfig:GetInt("CharacterPowerIconSmallVisible"))
        local powerConfig = XMVCA.XCharacter:GetCharacterPowerConfig(characterViewModel:GetId())
        self.ImgTreeIcon.gameObject:SetActiveEx(powerConfig and isShowTreeControl)
        if powerConfig then
            self.ImgTreeIcon:SetSprite(powerConfig.IconSmall)
        end
    end
end

---@param entity XCharacter
---@param team XTeam
---@param stageId number
function XUiBattleRoomRoleGrid:SetData(entity, team, stageId)
    self.Character = entity
    self.StageId = stageId
    local characterViewModel = entity:GetCharacterViewModel()
    self:SetCharacterViewModel(characterViewModel)
end

-- 取关卡编队配置中该机器人的角标文本：RobotLabels 与 RobotIds 下标对齐
---@param robotId number
---@return string
function XUiBattleRoomRoleGrid:_GetStageRobotLabel(robotId)
    if not XTool.IsNumberValid(self.StageId) or not XTool.IsNumberValid(robotId) then
        return nil
    end

    local isCfgExist, lineupConfig = XMVCA.XFuben:GetConfigStageLineupType(self.StageId)
    if not isCfgExist or lineupConfig == nil then
        return nil
    end

    local robotIds = lineupConfig.RobotIds
    local robotLabels = lineupConfig.RobotLabels
    if XTool.IsTableEmpty(robotIds) or XTool.IsTableEmpty(robotLabels) then
        return nil
    end

    for index, configRobotId in ipairs(robotIds) do
        if configRobotId == robotId then
            return robotLabels[index]
        end
    end

    return nil
end

-- 拟真常驻角色会覆盖掉试玩角色标签
function XUiBattleRoomRoleGrid:SetGuildFixedRobot(value)
    if self.PanelTryGuildFixedRobot then
        self.PanelTryGuildFixedRobot.gameObject:SetActiveEx(value)
    end
    if value then
        self.PanelTry.gameObject:SetActiveEx(false)
        if self.PanelTrial then
            self.PanelTrial.gameObject:SetActiveEx(false)
        end
    end
end

function XUiBattleRoomRoleGrid:SetSelectStatus(value)
    self.PanelSelected.gameObject:SetActiveEx(value)
end

function XUiBattleRoomRoleGrid:SetInTeamStatus(value)
    self.ImgInTeam.gameObject:SetActiveEx(value)
end

function XUiBattleRoomRoleGrid:SetInSameStatus(value)
    self.PanelSameRole.gameObject:SetActiveEx(value)
end

function XUiBattleRoomRoleGrid:SetLockStatus(value)
    self.ImgLock.gameObject:SetActiveEx(value)
end

function XUiBattleRoomRoleGrid:SetAbility(value)
    self.TxtPower.text = value
end

return XUiBattleRoomRoleGrid