local XBigWorldAgency = require("XModule/XBigWorld/XBigWorldAgency")

---@class XSkyGardenAgency : XBigWorldAgency
---@field private _Model XSkyGardenModel
local XSkyGardenAgency = XClass(XBigWorldAgency, "XSkyGardenAgency")

---@type X3CCommand
local X3C_CMD = CS.X3CCommand

function XSkyGardenAgency:OnInit()
    XBigWorldAgency.OnInit(self)

    self:RegisterModule(ModuleId.XBigWorldAlbum)
    self:RegisterModule(ModuleId.XCommanderCollege)
    self:RegisterModule(ModuleId.XBigWorldBackpack)
    self:RegisterModule(ModuleId.XBigWorldMessage)
    self:RegisterModule(ModuleId.XBigWorldTeach)
    self:RegisterModule(ModuleId.XBigWorldSet)
    self:RegisterModule(ModuleId.XBigWorldLoading)
    self:RegisterModule(ModuleId.XBigWorldMap)

    self:RegisterModule(ModuleId.XSkyGardenCafe)
    self:RegisterModule(ModuleId.XSkyGardenShoppingStreet)
    self:RegisterModule(ModuleId.XSkyGardenDorm)
    self:RegisterModule(ModuleId.XSkyGardenDroneGame)
end

function XSkyGardenAgency:OnEnterFight()
    XMVCA.XFubenSkyGarden:ClearProgressTip()
    XMVCA.XBigWorldGamePlay:MarkSkyGardenEntryRedPoint()
    local graphicsQuality = CS.XQualityManager.Instance:GetCurQualitySettings()
    CS.XProfilingLuaUtils.PostValueI_1("SkyGarden", "QualitySetting", graphicsQuality)
end

function XSkyGardenAgency:OnExitFight()
end

function XSkyGardenAgency:OnInitX3C()
    local register = function(cmd, func, obj)
        XMVCA.X3CProxy:RegisterHandler(cmd, func, obj)
    end
    
    -- todo remove check 临时测试
    if X3C_CMD.CMD_SHOPSTREET_REQUEST_GAMEPLAY_DATA then
        register(X3C_CMD.CMD_SHOPSTREET_REQUEST_GAMEPLAY_DATA, XMVCA.XSkyGardenShoppingStreet.X3CSgRequestData, XMVCA.XSkyGardenShoppingStreet)
    end
    if X3C_CMD.CMD_SHOPSTREET_CUSTOMER_FINISH_TASK then
        register(X3C_CMD.CMD_SHOPSTREET_CUSTOMER_FINISH_TASK, XMVCA.XSkyGardenShoppingStreet.X3CSgCustomerFinishTask, XMVCA.XSkyGardenShoppingStreet)
    end


    --宿舍
    register(X3C_CMD.CMD_DORMITORY_GET_GAMEPLAY_DATA, XMVCA.XSkyGardenDorm.OnFightGetGamePlayData, XMVCA.XSkyGardenDorm)
    register(X3C_CMD.CMD_DORMITORY_PUSH_SPACE_DATA, XMVCA.XSkyGardenDorm.OnFightPushData, XMVCA.XSkyGardenDorm)
    register(X3C_CMD.CMD_DORMITORY_OPERATE_PHOTO_WALL, XMVCA.XSkyGardenDorm.OpenPhotoWall, XMVCA.XSkyGardenDorm)
    register(X3C_CMD.CMD_DORMITORY_OPERATE_FRAME_WALL, XMVCA.XSkyGardenDorm.OpenGiftWall, XMVCA.XSkyGardenDorm)
    register(X3C_CMD.CMD_DORMITORY_CHANGE_DORMITORY_SKIN, XMVCA.XSkyGardenDorm.OpenFashion, XMVCA.XSkyGardenDorm)

    --无人机
    register(X3C_CMD.CMD_UAV_CHAPTER_SELECT_VIEW_SWITCH_COMPLETE , XMVCA.XSkyGardenDroneGame.OnChapterSelectViewSwitchCompleteCmd, XMVCA.XSkyGardenDroneGame)
end

function XSkyGardenAgency:OnExit()
end

function XSkyGardenAgency:OnUpdatePlayerData(res)
    self:InitPerspective(res.FovData)
    XMVCA.XBigWorldInstance:InitLevelPlayData(res.LevelPlayDatas)
    XMVCA.XBigWorldCommanderDIY:UpdateData(res)
    XMVCA.XBigWorldCharacter:UpdateTeam(res.CurrentTeamId, res.TeamDict)
    XMVCA.XBigWorldCharacter:UpdateCharacter(res.CharacterWearFashionDict)
    XMVCA.XBigWorldQuest:UpdateData(res.TraceQuestIds, res.TraceQuestData ,res.InviteQuestInfo)
    XMVCA.XBigWorldQuest:UpdateEnvironmentOnDuty(res.EnvironmentQuestData)
    XMVCA.XBigWorldMessage:UpdateAllMessageData(res.BigWorldMessageDict)
    XMVCA.XBigWorldMap:UpdateTrackMapPin(res.MapTrackPinData)
    XMVCA.XBigWorldMap:UpdateTrackReadyQuestMapPin(res.TraceQuestData)
    XMVCA.XBigWorldMap:UpdateAllActivateTeleporter(res.TeleporterData)
    XMVCA.XBigWorldMap:UpdateUnlockLevelMap(res.EnteredLevelIds)
    XMVCA.XBigWorldTeach:UpdateTeachUnlockServerData(res.BigWorldHelpCourseList)
    XMVCA.XBigWorldNews:InitPopupNews(res.NewsPopupData)
    XMVCA.XBigWorldAlbum:UpdateBigWorldPhotographData(res.BigWorldPhotographData, true)
end

function XSkyGardenAgency:LoadGuide()
    XLuaBehaviorManager.LoadBehaviorTree(CS.BehaviorTree.XGamePlayType.SkyGarden)
    XDataCenter.GuideManager.SwitchGuideProxy(XDataCenter.GuideManager.ProxyType.SkyGarden)
end

function XSkyGardenAgency:UnloadGuide()
    XLuaBehaviorManager.UnloadBehaviorTree(CS.BehaviorTree.XGamePlayType.SkyGarden)
    XDataCenter.GuideManager.RevertGuideProxy()
end

function XSkyGardenAgency:GetOpenGuideActionList()
    return XMVCA.XBigWorldGamePlay:GetSkyGardenOpenGuideIdList()
end

function XSkyGardenAgency:GetDefaultInputMapId()
    return CS.XInputMapId.SkyGarden
end

function XSkyGardenAgency:RecordHudClick(btnIndex)
    local dict = {}
    dict["btn_index"] = btnIndex
    dict["role_level"] = XPlayer.GetLevel()
    CS.XRecord.Record(dict, "1100002", "SkyGardenUiOpen")
end

---@return XTableGuideText
function XSkyGardenAgency:GetBigWorldGuideTextTemplate(textId)
    return self._Model:GetGuideTextTemplate(textId)
end

---@return string
function XSkyGardenAgency:GetBigWorldGuideIcon(iconId)
    return self._Model:GetGuideIcon(iconId)
end

function XSkyGardenAgency:InitPerspective(perspectiveData)
    self._Model:InitPerspective(perspectiveData)
end

function XSkyGardenAgency:UpdatePerspective(groupId, perspectiveId)
    self._Model:UpdatePerspective(groupId, perspectiveId)
end

return XSkyGardenAgency