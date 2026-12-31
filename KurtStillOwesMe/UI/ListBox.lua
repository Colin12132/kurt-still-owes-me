-- Shared bordered list used by the Entrants box, Stats list, and Kurt List.
-- Matches the existing backdrop, row height, fonts, and scrollbar.

local addonName, ns = ...
ns = ns or {}

local Compat = ns.Compat
local Layout = ns.Layout

local ListBox = {}
ns.ListBox = ListBox

function ListBox.ApplyBackdrop(frame)
  if Compat and Compat.ApplyBackdrop then
    Compat.ApplyBackdrop(frame)
  end
end

function ListBox.CreateContainer(parent)
  local box = Compat.CreateBackdropFrame("Frame", nil, parent)
  ListBox.ApplyBackdrop(box)
  return box
end

function ListBox.CreateScroll(parent, initializer)
  local scrollBox = CreateFrame("Frame", nil, parent, "WowScrollBoxList")
  scrollBox:SetPoint("TOPLEFT", parent, "TOPLEFT", Layout.LIST_PADDING, -Layout.LIST_PADDING)
  scrollBox:SetPoint("BOTTOMRIGHT", parent, "BOTTOMRIGHT", -Layout.SCROLLBAR_GUTTER, Layout.LIST_PADDING)

  local scrollBar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
  scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 4, 0)
  scrollBar:SetPoint("BOTTOMLEFT", scrollBox, "BOTTOMRIGHT", 4, 0)

  local scrollView = CreateScrollBoxListLinearView()
  local textSize = ns.Sizing and ns.Sizing.TextSize and ns.Sizing.TextSize() or 1
  scrollView:SetElementExtent(Layout.RowHeight and Layout.RowHeight(textSize) or Layout.ROW_HEIGHT)
  scrollView:SetElementInitializer("Frame", initializer)
  ScrollUtil.InitScrollBoxListWithScrollBar(scrollBox, scrollBar, scrollView)
  return scrollBox, scrollBar, scrollView
end

function ListBox.MakeHeaderButton(parent, column, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(column.width or 80, 18)
  if onClick then
    button:SetScript("OnClick", onClick)
  end
  local label = button:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
  label:SetAllPoints()
  label:SetJustifyH(column.align or "LEFT")
  button.label = label
  button.columnKey = column.key
  return button
end

function ListBox.EnsureRowShade(row)
  if row.shade then
    return row.shade
  end
  local shade = row:CreateTexture(nil, "BACKGROUND")
  shade:SetAllPoints()
  row.shade = shade
  local hover = row:CreateTexture(nil, "HIGHLIGHT")
  hover:SetAllPoints()
  hover:SetColorTexture(1, 1, 1, 0.08)
  row.hover = hover
  return shade
end

function ListBox.PaintRow(row, index)
  local shade = ListBox.EnsureRowShade(row)
  if (tonumber(index) or 0) % 2 == 0 then
    shade:SetColorTexture(1, 1, 1, 0.04)
  else
    shade:SetColorTexture(0, 0, 0, 0.12)
  end
end

function ListBox.SetData(scrollBox, rows)
  if not scrollBox or not scrollBox.SetDataProvider or not CreateDataProvider then
    return false
  end
  local retain = ScrollBoxConstants and ScrollBoxConstants.RetainScrollPosition
  scrollBox:SetDataProvider(CreateDataProvider(rows or {}), retain)
  if scrollBox.FullUpdate then
    scrollBox:FullUpdate()
  end
  return true
end

return ListBox
