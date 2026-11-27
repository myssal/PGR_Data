local XUiActivityEntryBase = require("XUi/XUiActivityCenter/Entry/XUiActivityEntryBase")
local XUiActivityTagComponent = require("XUi/XUiActivityCenter/Comp/XUiActivityTagComponent")

local XUiActivityEntryStageMemory = XClass(XUiActivityEntryBase, "XUiActivityEntryStageMemory")

function XUiActivityEntryStageMemory:_InitComponents()
    self:_AddComp("TitleTag", XUiActivityTagComponent, true, self.GroupTag)
end

return XUiActivityEntryStageMemory