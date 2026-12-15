---@class XDlcCharacterData
local XDlcCharacterData = XClass(nil, "XDlcCharacterData")

function XDlcCharacterData:Ctor(data)
    -- NpcId
    self._Id = nil
    self._CharacterId = nil
    self._Level = nil

    --region Relink数据
    -- 角色风格
    self._StyleType = nil
    -- 角色当前经验
    self._Exp = nil
    -- 已装备的装备
    ---@type table<number, XDlcRelinkEquipData>
    self._RelinkEquips = nil
    -- 装备评分（装分）
    self._RelinkEquLevel = nil
    -- 天赋评分
    self._RelinkTalentScore = nil
    -- 角色的天赋数据
    ---@type XDlcRelinkTalentTreeData
    self._TalentTreeData = nil
    -- 终盘Rank段位
    self._FinalRankingId = nil
    -- 终盘Rank段位分
    self._FinalRankingScore = nil
    --endregion

    self:SetData(data)
end

function XDlcCharacterData:SetData(data)
    self:_Init(data)
end

---@param other XDlcCharacterData
function XDlcCharacterData:Clone(other)
    self._Id = other._Id
    self._CharacterId = other._CharacterId
    self._StyleType = other._StyleType
    self._Exp = other._Exp
    self._Level = other._Level
    self._RelinkEquips = other._RelinkEquips and XTool.Clone(other._RelinkEquips) or nil
    self._RelinkEquLevel = other._RelinkEquLevel
    self._RelinkTalentScore = other._RelinkTalentScore
    self._TalentTreeData = other._TalentTreeData and XTool.Clone(other._TalentTreeData) or nil
    self._FinalRankingId = other._FinalRankingId
    self._FinalRankingScore = other._FinalRankingScore
end

function XDlcCharacterData:GetCharacterId()
    return self._CharacterId
end

function XDlcCharacterData:GetId()
    return self._Id
end

function XDlcCharacterData:GetStyleType()
    return self._StyleType
end

function XDlcCharacterData:GetExp()
    return self._Exp
end

function XDlcCharacterData:GetLevel()
    return self._Level
end

function XDlcCharacterData:GetRelinkEquips()
    return self._RelinkEquips
end

function XDlcCharacterData:GetRelinkEquipBySlot(slot)
    if not XTool.IsNumberValid(slot) then
        return nil
    end
    return self._RelinkEquips and self._RelinkEquips[slot] or nil
end

function XDlcCharacterData:GetRelinkEquipByEquipUid(equipUid)
    if not XTool.IsNumberValid(equipUid) or not self._RelinkEquips then
        return nil
    end
    for _, equip in pairs(self._RelinkEquips) do
        if equip.Uid == equipUid then
            return equip
        end
    end
    return nil
end

function XDlcCharacterData:GetRelinkEquLevel()
    return self._RelinkEquLevel or 0
end

function XDlcCharacterData:GetRelinkTalentScore()
    return self._RelinkTalentScore or 0
end

-- 总评分 = 装分 + 天赋评分
function XDlcCharacterData:GetRelinkTotalScore()
    return self:GetRelinkEquLevel() + self:GetRelinkTalentScore()
end

function XDlcCharacterData:GetTalentTreeData()
    return self._TalentTreeData
end

function XDlcCharacterData:GetFinalRankingId()
    return self._FinalRankingId or 0
end

function XDlcCharacterData:GetFinalRankingScore()
    return self._FinalRankingScore or 0
end

function XDlcCharacterData:_Init(data)
    if data then
        self._Id = data.Id
        self._CharacterId = data.Character.Id
        self._StyleType = data.Character.StyleType
        self._Exp = data.Character.Exp
        self._Level = data.Level
        self._RelinkEquips = data.RelinkEquips
        self._RelinkEquLevel = data.RelinkEquLevel
        self._RelinkTalentScore = data.RelinkTalentScore
        self._TalentTreeData = data.TalentTreeData
        self._FinalRankingId = data.FinalRankingId
        self._FinalRankingScore = data.FinalRankingScore
    end
end

return XDlcCharacterData
