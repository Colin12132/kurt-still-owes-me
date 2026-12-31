-- Editable list of custom dealer flavor lines.

local addonName, ns = ...
ns = ns or {}

local Database = ns.Database
local FlavorLines = ns.FlavorLines
local Compat = ns.Compat

local Editor = {}
ns.FlavorEditor = Editor

local frame

local function lines()
  local db = Database.Get()
  db.flavorLines = FlavorLines.Migrate(db.flavorLines)
  return db.flavorLines
end

local function refresh()
  if not frame then
    return
  end
  local list = lines()
  for i = 1, math.max(#frame.rows, #list) do
    local row = frame.rows[i]
    if list[i] then
      if not row then
        row = CreateFrame("Frame", nil, frame)
        row:SetSize(420, 24)
        row:SetPoint("TOPLEFT", 16, -48 - (i - 1) * 28)
        local box = CreateFrame("EditBox", nil, row, "InputBoxTemplate")
        box:SetSize(300, 20)
        box:SetPoint("LEFT", 4, 0)
        box:SetAutoFocus(false)
        box:SetMaxLetters(FlavorLines.CHAT_LIMIT)
        row.box = box
        local save = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        save:SetSize(50, 20)
        save:SetPoint("LEFT", box, "RIGHT", 8, 0)
        save:SetText("Save")
        row.save = save
        local delete = CreateFrame("Button", nil, row, "UIPanelButtonTemplate")
        delete:SetSize(56, 20)
        delete:SetPoint("LEFT", save, "RIGHT", 4, 0)
        delete:SetText("Delete")
        row.delete = delete
        frame.rows[i] = row
      end
      row.index = i
      row.box:SetText(list[i])
      row.save:SetScript("OnClick", function()
        local updated, err = FlavorLines.Edit(lines(), row.index, row.box:GetText())
        Database.Get().flavorLines = updated
        if err then
          Compat.Print(err)
        end
        refresh()
      end)
      row.delete:SetScript("OnClick", function()
        Database.Get().flavorLines = FlavorLines.Delete(lines(), row.index)
        refresh()
      end)
      row:Show()
    elseif row then
      row:Hide()
    end
  end
  frame:SetHeight(math.max(180, 120 + #list * 28))
end

function Editor.Open()
  if frame then
    frame:Show()
    refresh()
    return frame
  end
  frame = CreateFrame("Frame", "KSOMFlavorEditor", UIParent, BackdropTemplateMixin and "BackdropTemplate" or nil)
  frame:SetSize(460, 280)
  frame:SetPoint("CENTER")
  frame:SetFrameStrata("DIALOG")
  frame:EnableMouse(true)
  frame:SetMovable(true)
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnDragStart", frame.StartMoving)
  frame:SetScript("OnDragStop", frame.StopMovingOrSizing)
  if frame.SetBackdrop then
    frame:SetBackdrop({
      bgFile = "Interface\\Buttons\\WHITE8X8",
      edgeFile = "Interface\\Buttons\\WHITE8X8",
      edgeSize = 1,
    })
    frame:SetBackdropColor(0.05, 0.07, 0.06, 0.96)
    frame:SetBackdropBorderColor(0.18, 0.55, 0.32, 1)
  end
  local title = frame:CreateFontString(nil, "OVERLAY", "GameFontNormal")
  title:SetPoint("TOPLEFT", 16, -14)
  local dealer = "Kurt"
  if ns.Settings and ns.Settings.DealerName then
    dealer = ns.Settings.DealerName(Database.Settings().dealerName)
  end
  title:SetText(dealer .. " flavor lines")
  frame.title = title

  local addBox = CreateFrame("EditBox", nil, frame, "InputBoxTemplate")
  addBox:SetSize(300, 20)
  addBox:SetPoint("BOTTOMLEFT", 20, 16)
  addBox:SetAutoFocus(false)
  addBox:SetMaxLetters(FlavorLines.CHAT_LIMIT)
  frame.addBox = addBox
  local addButton = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  addButton:SetSize(60, 22)
  addButton:SetPoint("LEFT", addBox, "RIGHT", 8, 0)
  addButton:SetText("Add")
  addButton:SetScript("OnClick", function()
    local updated, err = FlavorLines.Add(lines(), addBox:GetText())
    Database.Get().flavorLines = updated
    if err then
      Compat.Print(err)
    else
      addBox:SetText("")
    end
    refresh()
  end)
  local reset = CreateFrame("Button", nil, frame, "UIPanelButtonTemplate")
  reset:SetSize(120, 22)
  reset:SetPoint("LEFT", addButton, "RIGHT", 6, 0)
  reset:SetText("Reset to defaults")
  reset:SetScript("OnClick", function()
    Database.Get().flavorLines = FlavorLines.Reset()
    refresh()
  end)
  local close = CreateFrame("Button", nil, frame, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", 2, 2)
  frame.rows = {}
  tinsert(UISpecialFrames, frame:GetName())
  refresh()
  return frame
end

return Editor
