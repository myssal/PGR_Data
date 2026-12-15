local PlayerPrefs = CS.Haru.Sqlite.Storage.PlayerPrefs

XSetManagerCreator = function()
    ---@class XSetManager
    local XSetManager = {}
    local SelfNumDefaultSize
    local NumStyle
    local MaxScreenOff
    local GlobalIllumination
    local SceneType
    XSetManager.DynamicJoystick = PlayerPrefs.GetInt(XPrefs.DynamicJoystick, XSetConfigs.DefaultDynamicJoystick)
    --region focus
    XSetManager.FocusType = PlayerPrefs.GetInt(XPrefs.FocusType, XSetConfigs.DefaultFocusType)
    XSetManager.FocusButton =
    {
        [XSetConfigs.FocusType.Auto] = 0,
        [XSetConfigs.FocusType.Manual] = PlayerPrefs.GetInt(XPrefs.FocusButton[XSetConfigs.FocusType.Manual], XSetConfigs.DefaultFocusButton),
        [XSetConfigs.FocusType.SemiAuto] = PlayerPrefs.GetInt(XPrefs.FocusButton[XSetConfigs.FocusType.SemiAuto], XSetConfigs.DefaultFocusButton)
    }
    -- focusButton有改动, 取回玩家历史设置，-1代表新号
    local focusBtnNoRecord = -1
    local focusBtnHistory = PlayerPrefs.GetInt(XPrefs.FocusButton.History, focusBtnNoRecord)
    if focusBtnHistory ~= focusBtnNoRecord then
        XSetManager.FocusButton[XSetConfigs.FocusType.Manual] = focusBtnHistory
        XSetManager.FocusButton[XSetConfigs.FocusType.SemiAuto] = focusBtnHistory
        PlayerPrefs.SetInt(XPrefs.FocusButton.History, focusBtnNoRecord)
    end
    --endregion focus
    
    --region focus dlcHunt
    XSetManager.FocusTypeDlcHunt = PlayerPrefs.GetInt(XPrefs.FocusTypeDlcHunt, XSetConfigs.DefaultFocusTypeDlcHunt)
    XSetManager.FocusButtonDlcHunt =
    {
        [XSetConfigs.FocusTypeDlcHunt.Auto] = PlayerPrefs.GetInt(XPrefs.FocusButtonDlcHunt[XSetConfigs.FocusTypeDlcHunt.Auto], XSetConfigs.DefaultFocusButtonDlcHunt),
        [XSetConfigs.FocusTypeDlcHunt.Manual] = PlayerPrefs.GetInt(XPrefs.FocusButtonDlcHunt[XSetConfigs.FocusTypeDlcHunt.Manual], XSetConfigs.DefaultFocusButtonDlcHunt),
        --[XSetConfigs.FocusTypeDlcHunt.SemiAuto] = PlayerPrefs.GetInt(XPrefs.FocusButtonDlcHunt[XSetConfigs.FocusTypeDlcHunt.SemiAuto], XSetConfigs.DefaultFocusButtonDlcHunt)
    }
    --endregion focus dlcHunt

    XSetManager.InviteButton = PlayerPrefs.GetInt(XPrefs.InviteButton, XSetConfigs.DefaultInviteButton)
    XSetManager.WeaponTransType = PlayerPrefs.GetInt(XPrefs.WeaponTransType, XSetConfigs.DefaultWeaponTransType)
    XSetManager.RechargeType = PlayerPrefs.GetInt(XPrefs.RechargeType, XSetConfigs.DefaultRechargeType)
    XSetManager.CaptionType = PlayerPrefs.GetInt(XPrefs.CaptionType, XSetConfigs.DefaultCaptionType)
    XSetManager.FightCameraVibration = PlayerPrefs.GetInt(XPrefs.FightCameraVibration, XSetConfigs.DefaultFightCameraVibration)
    
    function XSetManager.Init()
        GlobalIllumination = CS.XGlobalIllumination
        SceneType = CS.XSceneType
        SelfNumDefaultSize = CS.XGame.ClientConfig:GetInt("SelfNumDefault") or 0
        MaxScreenOff = CS.XGame.ClientConfig:GetFloat("SpecialScreenOff") or 0
        NumStyle = CS.XGame.ClientConfig:GetInt("NumStyle") or 1
        --region focus
        XSetManager.SetFocusType(XSetManager.FocusType)
        for _, focusType in pairs(XSetConfigs.FocusType) do
            XSetManager.SetFocusButtonActive(focusType, XSetManager.FocusButton[focusType] == 1)
        end
        --region focus
        --region focus dlcHunt
        XSetManager.SetFocusTypeDlcHunt(XSetManager.FocusTypeDlcHunt)
        for _, focusType in pairs(XSetConfigs.FocusTypeDlcHunt) do
            XSetManager.SetFocusButtonActiveDlcHunt(focusType, XSetManager.FocusButtonDlcHunt[focusType] == 1)
        end
        --region focus dlcHunt
        XSetManager.SetInviteButtonActive(XSetManager.InviteButton == 1)
        XSetManager.SetWeaponTransType(XSetManager.WeaponTransType)
        XSetManager.SetRechargeType(XSetManager.RechargeType)
        XSetManager.SetCaptionType(XSetManager.CaptionType)
        XSetManager.SetFightCameraVibration(XSetManager.FightCameraVibration)
        XEventManager.AddEventListener(XEventId.EVNET_FAIL_PAY, XSetManager.SetSceneUIType)
        XEventManager.AddEventListener(XEventId.EVENT_LOGIN_DATA_LOAD_COMPLETE, XSetManager.TryRecordDailySystemSetting)
    end

    --region focus
    function XSetManager.SetFocusType(type)
        if type == 0 then
            return
        end
        XSetManager.FocusType = type
        CS.XRLFightSettings.SetFocusType(type)
        PlayerPrefs.SetInt(XPrefs.FocusType, type)
        PlayerPrefs.Save()
        -- 如果不保存FocusButton，可能与设置显示不一致
    end

    function XSetManager.SetFocusButtonActive(focusType, value)
        if focusType == XSetManager.FocusType then
            CS.XRLFightSettings.SetFocusButtonActive(value)
        end
        XSetManager.FocusButton[focusType] = value and 1 or 0
        PlayerPrefs.SetInt(XPrefs.FocusButton[focusType], XSetManager.FocusButton[focusType])
        PlayerPrefs.Save()
    end
    --endregion focus
    
    --region focus dlcHunt
    function XSetManager.SetFocusTypeDlcHunt(type)
        if type == 0 then
            return
        end
        XSetManager.FocusTypeDlcHunt = type
        CS.StatusSyncFight.XRLFightSettingsDLC.SetFocusType(type)
        PlayerPrefs.SetInt(XPrefs.FocusTypeDlcHunt, type)
        PlayerPrefs.Save()
        -- 如果不保存FocusButton，可能与设置显示不一致
    end

    function XSetManager.SetFocusButtonActiveDlcHunt(focusType, value)
        if focusType == XSetManager.FocusTypeDlcHunt then
            CS.StatusSyncFight.XRLFightSettingsDLC.SetFocusButtonActive(value)
        end
        XSetManager.FocusButtonDlcHunt[focusType] = value and 1 or 0
        PlayerPrefs.SetInt(XPrefs.FocusButtonDlcHunt[focusType], XSetManager.FocusButtonDlcHunt[focusType])
        PlayerPrefs.Save()
    end
    --endregion focus dlcHunt

    function XSetManager.SetInviteButtonActive(value)
        XSetManager.InviteButton = value and 1 or 0
        PlayerPrefs.SetInt(XPrefs.InviteButton, XSetManager.InviteButton)
        PlayerPrefs.Save()
        
        -- 区域联机已经被屏蔽
        --if not value and XLuaUiManager.IsUiShow("UiArenaOnlineInvitation") then
        --    XDataCenter.ArenaOnlineManager.ClearPrivateChatData()
        --    XLuaUiManager.Close("UiArenaOnlineInvitation")
        --end
        if not value then
            XMVCA.XDlcRoom:ClearReceiveInvitation()
        end
    end

    function XSetManager.SetWeaponTransType(type)
        if type == 0 then
            return
        end
        XSetManager.WeaponTransType = type
        PlayerPrefs.SetInt(XPrefs.WeaponTransType, type)
        PlayerPrefs.Save()
    end

    function XSetManager.SetRechargeType(type)
        if type == 0 then
            return
        end
        XSetManager.RechargeType = type
        PlayerPrefs.SetInt(XPrefs.RechargeType, type)
        PlayerPrefs.Save()
    end
    
    function XSetManager.SetCaptionType(type)
        if type == 0 then
            return
        end
        XSetManager.CaptionType = type
        PlayerPrefs.SetInt(XPrefs.CaptionType, type)
        PlayerPrefs.Save()
    end

    function XSetManager.SetOwnFontSize(size)
        CS.XRLFightSettings.SetOwnFontSize(size)
    end

    function XSetManager.SetAllyDamage(value)
        CS.XRLFightSettings.SetAllyDamage(value)
    end

    function XSetManager.SetAllyEffect(value)
        CS.XRLFightSettings.SetAllyEffect(value)
    end

    function XSetManager.SetDefaultFontSize()
        local size = SelfNumDefaultSize
        CS.XRLFightSettings.SetDefaultFontSize(size)
    end
    
    function XSetManager.SetDefaultNumStyleByCache()
        local style = XSaveTool.GetData(XSetConfigs.NumStyleKey)
        if style == nil then
            style = NumStyle
        end
        
        CS.XRLFightSettings.SetNumStyle(style);
    end
    
    
    function XSetManager.InitFightCameraVibration()
        local size = XSetManager.FightCameraVibration
        CS.XRLFightSettings.SetFightCameraVibration(size)
    end

    function XSetManager.SetFightCameraVibration(value)
        XSetManager.FightCameraVibration = value
        PlayerPrefs.SetInt(XPrefs.FightCameraVibration, value)
        PlayerPrefs.Save()
        CS.XRLFightSettings.SetFightCameraVibration(value)
    end


    function XSetManager.SetOwnFontSizeByKey(key)
        local size = XSetConfigs.SelfNumSizes[key] or 0
        XSetManager.SetOwnFontSize(size)
    end

    function XSetManager.SetOwnFontSizeByCache()
        local tab = XSetManager.GetOwnFontSizeByCache()
        XSetManager.SetOwnFontSizeByTab(tab)
    end

    function XSetManager.SetNumStyle(value)
        CS.XRLFightSettings.SetNumStyle(value)
    end
    
    function XSetManager.GetOwnFontSizeByCache()
        local tab = XSaveTool.GetData(XSetConfigs.SelfNum)
        if tab == nil or tab == "" then
            tab = XSetConfigs.DamageNumSize.Middle
        end
        return tab
    end

    function XSetManager.SetAllyDamageByCache()
        local v = XSetManager.GetAllyDamageByCache()
        XSetManager.SetAllyDamage(v == XSetConfigs.FriendNumEnum.Open)
    end

    function XSetManager.GetAllyDamageByCache()
        local v = XSaveTool.GetData(XSetConfigs.FriendNum)
        if v == nil or v == "" then
            v = XSetConfigs.FriendNumEnum.Close
        end

        return v
    end

    function XSetManager.SetAllyEffectByCache()
        local v = XSetManager.GetAllyEffectByCache()
        XSetManager.SetAllyEffect(v == XSetConfigs.FriendEffectEnum.Open)
    end

    function XSetManager.GetAllyEffectByCache()
        local v = XSaveTool.GetData(XSetConfigs.FriendEffect)
        if v == nil or v == "" then
            v = XSetConfigs.FriendEffectEnum.Open
        end

        return v
    end

    function XSetManager.SetOwnFontSizeByTab(tab)
        local k = XSetConfigs.SelfNumKeyIndexConfig[tab]
        if k == 0 then
            XSetManager.SetOwnFontSize(0)
        else
            XSetManager.SetOwnFontSizeByKey(k)
        end
    end

    function XSetManager.SetCurSeleButton(tab)
        XSetManager.CurSeleBtn = tab
    end

    function XSetManager.GetCurSeleButton()
        return XSetManager.CurSeleBtn or 0
    end

    function XSetManager.SaveSelfNum(value)
        XSaveTool.SaveData(XSetConfigs.SelfNum, value)
    end
    
    function XSetManager.SaveNumStyle(value)
        XSaveTool.SaveData(XSetConfigs.NumStyleKey, value)
    end

    function XSetManager.SaveFriendNum(value)
        XSaveTool.SaveData(XSetConfigs.FriendNum, value)
    end

    function XSetManager.SaveFriendEffect(value)
        XSaveTool.SaveData(XSetConfigs.FriendEffect, value)
    end

    function XSetManager.SaveScreenOff(value)
        XSaveTool.SaveData(XSetConfigs.ScreenOff, value)
    end

    function XSetManager.GetScreenOff()
        return XSaveTool.GetData(XSetConfigs.ScreenOff) or 0
    end

    function XSetManager.SetScreenOff()
        local d = XSetManager.GetScreenOff()
        CS.XUiSafeAreaAdapter.SetSpecialScreenOff(d * MaxScreenOff)
    end

    function XSetManager.SetUiResolutionEventFlag(flag)
        CS.XUiSafeAreaAdapter.SetUiResolutionEventFlag(flag)
    end

    function XSetManager.SetSceneUIType()
        -- if GlobalIllumination.SceneType ~= SceneType.Ui then
        XSetManager.SetUiResolutionEventFlag(true)
        GlobalIllumination.SetSceneType(SceneType.Ui, true)
        -- end
    end

    function XSetManager.IsAdaptorScreen()
        if XSetManager.IsChange then
            XSetManager.IsChange = false
            return true
        end
        return false
    end

    function XSetManager.SetAdaptorScreenChange()
        XSetManager.IsChange = true
    end
    
    function XSetManager.GetInputMapIdList()
        local inputMapIdListConfig = XSetConfigs.GetInputMapIdList()
        local inputMapIdList = {}
        local timeId

        local stageType
        if CS.XFight.IsRunning then
            local stageId = CS.XFight.Instance.FightData.StageId
            if XTool.IsNumberValid(stageId) then
                stageType = XDataCenter.FubenManager.GetStageType(stageId)
            end
        end

        for _, inputMapId in ipairs(inputMapIdListConfig) do
            timeId = XSetConfigs.GetInputMapIdTimeId(inputMapId)
            if XFunctionManager.CheckInTimeByTimeId(timeId, false) or timeId == 0 then
                local stageTypes = XSetConfigs.GetInputMapIdTimeStageTypes(inputMapId)
                if XTool.IsTableEmpty(stageTypes) or table.indexof(stageTypes, stageType) then
                    table.insert(inputMapIdList, inputMapId)
                end
            end
        end

        -- 1、符合stagetype>不符合；2、ID从小到大
        table.sort(inputMapIdList, function(a, b)
            local aHasStageType = not XTool.IsTableEmpty(XSetConfigs.GetInputMapIdTimeStageTypes(a))
            local bHasStageType = not XTool.IsTableEmpty(XSetConfigs.GetInputMapIdTimeStageTypes(b))

            if aHasStageType ~= bHasStageType then
                return aHasStageType == true
            end
            return a < b
        end)

        return inputMapIdList
    end

    --- @desc 获取灵敏度值(战斗用)
    function XSetManager.GetSensitivityValue(id)
        local key = XPrefs.Sensitivity[id]
        if not key then
            XLog.Error( string.format("请检查XPrefs.Sensitivity是否定义【%s】", id))
            return 0
        end
        
        local defaultValue = CS.XGame.ClientConfig:GetFloat("SensitivityDefault"..id)
        local value = PlayerPrefs.GetFloat(key, defaultValue)
        value = tonumber(string.format("%.1f", value))
        return value
    end

    --- @desc 设置灵敏度(战斗用)
    function XSetManager.SetSensitivityValue(id, value)
        local key = XPrefs.Sensitivity[id]
        if not key then
            XLog.Error( string.format("请检查XPrefs.Sensitivity是否定义【%s】", id))
            return 0
        end

        value = tonumber(string.format("%.1f", value))
        PlayerPrefs.SetFloat(key, value)
        PlayerPrefs.Save()
    end
    
    --- @desc 获取灵敏度Id
    function XSetManager.GetSensitivityId()
        if not CS.XFight.Instance then return 0 end
        return CS.XFight.Instance.CameraMoveSensitivityKey
    end
    
    function XSetManager.OpenSensitivityUi()
        local isFight = true
        local panelIndex = 4
        local secondIndex = 1
        XLuaUiManager.Open("UiSet", isFight, panelIndex, secondIndex)
    end

    --- @desc 打开系统设置的【其他设置】面板(secondIndex 用于定位到面板内的具体设置项，不传则不定位)
    function XSetManager.OpenOtherSetUi(secondIndex)
        local isFight = false
        local panelIndex = 6 --XUiSet.lua 内的 PANEL_INDEX.Other(该表为文件局部，此处镜像其值)
        XLuaUiManager.Open("UiSet", isFight, panelIndex, secondIndex)
    end
    
    --- @desc 判断当前是否开启主线高帧率模式，非移动端返回nil
    function XSetManager.IsMainLineHighFrameRateEnable()
        if XDataCenter.UiPcManager.IsPc() then
            return nil
        end
        local XQualityManager = CS.XQualityManager.Instance
        local level = XQualityManager:GetCurQualitySettings()
        local cQuality = XQualityManager:GetQualitySettings(level)
        return cQuality:GetFrameRateLevel() >= 2
    end

    --- @desc 判断当前是否开启空花（大世界）高帧率模式，非移动端返回nil
    function XSetManager.IsBigWorldHighFrameRateEnable()
        if XDataCenter.UiPcManager.IsPc() then
            return nil
        end
        local XQualityManager = CS.XQualityManager.Instance
        local level = XQualityManager:GetCurQualitySettings()
        local cQuality = XQualityManager:GetQualitySettings(level)
        return cQuality:GetBigWorldFrameRateLevel() >= 2
    end

    --region   ------------------系统设置埋点 start-------------------
    function XSetManager.SystemSettingBuriedPoint(dict)
        dict = dict or {}
        dict["event_time"]  = XTime.TimestampToLocalDateTimeString(XTime.GetServerNowTimestamp())
        dict["role_id"]     = XPlayer.Id
        dict["role_level"]  = XPlayer.GetLevel()
        dict["server_id"]   = XServerManager.Id
        --主线高帧率（仅移动端，PC端为nil）
        dict["IsMainLineHighFrameRate"] = XDataCenter.SetManager.IsMainLineHighFrameRateEnable()
        --空花高帧率（仅移动端，PC端为nil）
        dict["IsSGHighFrameRate"] = XDataCenter.SetManager.IsBigWorldHighFrameRateEnable()
        dict["GraphicsDeviceName"] = CS.UnityEngine.SystemInfo.graphicsDeviceName
        dict["DeviceModel"] = CS.UnityEngine.SystemInfo.deviceModel
        
        if XMain.IsWindowsEditor then
            CS.XRecord.RecordTest(dict, "200009", "SystemSetting")
        else
            CS.XRecord.Record(dict, "200009", "SystemSetting")
        end
    end
    --endregion------------------系统设置埋点 finish------------------

    --- @desc 每日首次登录时上报系统设置埋点
    function XSetManager.TryRecordDailySystemSetting()
        local key = "SystemSettingDailyRecord_" .. XPlayer.Id
        if not XMVCA.XDailyReset:CheckDailyRedPoint(key) then
            return
        end
        XMVCA.XDailyReset:SaveDailyRedPoint(key)

        local dict = {}
        dict["IsDailyLoginRecord"] = true
        
        XSetManager.SystemSettingBuriedPoint(dict)
    end

    XSetManager.Init()
    return XSetManager
end