local XUiGridLuaDramaReview = XClass(nil, "XUiGridLuaDramaReview")
local Axis = CS.UnityEngine.RectTransform.Axis
local ButtonState = CS.UiButtonState
local LayoutRebuilder = CS.UnityEngine.UI.LayoutRebuilder

function XUiGridLuaDramaReview:Ctor(ui, parent)
    self.GameObject = ui.gameObject
    self.Transform = ui.transform
    self.Parent = parent
    self.Index = -1
    XTool.InitUiObject(self)
    self._Layout = self.Transform:GetComponent("XAutoLayoutGroup")
    if not self._Layout or not self._Layout.enabled then error("剧情回顾条目缺少启用的布局组") end
    self._Me = self:CreateTextPair(self.TxtMe, self.TxtMeTalk)
    self._Npc = self:CreateTextPair(self.TxtNpc, self.TxtNpcTalk)
    self._VoiceCallback = function() self:OnVoiceClick() end
    self._KeywordCallback = function(arg) self:OnKeywordClick(arg) end
    self.BtnNpcVoice.CallBack = self._VoiceCallback
    self.TxtMeTalk.onLinkClick = self._KeywordCallback
    self.TxtNpcTalk.onLinkClick = self._KeywordCallback
    local sound = self.BtnNpcVoice:GetComponent("XUguiPlaySoundWithSource")
    if sound then sound.enabled = false end
end

function XUiGridLuaDramaReview:CreateTextPair(name, body)
    return {
        Name = name, Body = body, NameColor = name.color, BodyColor = body.color,
        WidthInset = self.Transform.rect.width - body.rectTransform.rect.width,
    }
end

function XUiGridLuaDramaReview:SetWidth(width)
    self.Transform:SetSizeWithCurrentAnchors(Axis.Horizontal, width)
    self:SetBodyWidth(self._Me, width)
    self:SetBodyWidth(self._Npc, width)
end

function XUiGridLuaDramaReview:SetBodyWidth(pair, width)
    pair.Body.rectTransform:SetSizeWithCurrentAnchors(Axis.Horizontal,
        math.max(pair.Body.fontSize, width - pair.WidthInset))
end

function XUiGridLuaDramaReview:SetPairActive(pair, active)
    pair.Name.gameObject:SetActiveEx(active)
    pair.Body.gameObject:SetActiveEx(active)
    if active then return end
    pair.Name.text = ""
    pair.Body.text = ""
end

function XUiGridLuaDramaReview:Refresh(item, index, latest)
    self.Index = index
    self._Item = item
    self:SetWidth(self.Parent:GetViewWidth())
    self:SetPairActive(self._Me, item.IsCommander)
    self:SetPairActive(self._Npc, not item.IsCommander)
    local pair = item.IsCommander and self._Me or self._Npc
    local roleName = item.RoleName or ""
    pair.Name.gameObject:SetActiveEx(roleName ~= "")
    pair.Name.text = roleName
    pair.Name.color = latest and self.Parent:GetHighlightColor() or pair.NameColor
    pair.Body.color = latest and self.Parent:GetHighlightColor() or pair.BodyColor
    pair.Body.text = item.Content or ""
    self.BtnNpcVoice.gameObject:SetActiveEx(item.CvId ~= 0)
    self.NpcNor.gameObject:SetActiveEx(item.CvId == 0)
    self:SetVoicePlaying(self.Parent:IsVoicePlaying(index))
    self:RefreshLayout()
end

function XUiGridLuaDramaReview:RefreshLayout()
    -- 重建实际参与布局的子节点，先让正文Fitter撑高，再交给Content统一排列。
    self._Layout:SetAllDirty()
    LayoutRebuilder.ForceRebuildLayoutImmediate(self.Transform)
end

function XUiGridLuaDramaReview:SetVoicePlaying(playing)
    local state = playing and ButtonState.Select or ButtonState.Normal
    if self.BtnNpcVoice.ButtonState ~= state then self.BtnNpcVoice:SetButtonState(state) end
end

function XUiGridLuaDramaReview:OnVoiceClick()
    if self._Item and self._Item.CvId ~= 0 then self.Parent:PlayVoice(self.Index, self.GameObject) end
end

function XUiGridLuaDramaReview:OnKeywordClick(arg)
    if self._Item then self.Parent:ShowKeyword(arg) end
end

function XUiGridLuaDramaReview:Clear()
    self._Item = nil
    self.Index = -1
    self._Me.Name.text = ""
    self._Me.Body.text = ""
    self._Npc.Name.text = ""
    self._Npc.Body.text = ""
    self:SetVoicePlaying(false)
end

function XUiGridLuaDramaReview:Dispose()
    self:Clear()
    self.BtnNpcVoice.CallBack = nil
    self.TxtMeTalk.onLinkClick = nil
    self.TxtNpcTalk.onLinkClick = nil
    self.Parent = nil
    self._VoiceCallback = nil
    self._KeywordCallback = nil
end

return XUiGridLuaDramaReview
