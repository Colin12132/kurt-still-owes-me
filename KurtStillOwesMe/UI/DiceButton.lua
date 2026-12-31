-- Clickable dice control used by the wager pop-up and the Gambler tab.

local addonName, ns = ...
ns = ns or {}

local DiceButton = {}
ns.DiceButton = DiceButton

-- Retail group-loot dice. Do not use fileID 237284.
DiceButton.UP = "Interface\\Buttons\\UI-GroupLoot-Dice-Up"
DiceButton.DOWN = "Interface\\Buttons\\UI-GroupLoot-Dice-Down"
DiceButton.HIGHLIGHT = "Interface\\Buttons\\UI-GroupLoot-Dice-Highlight"

function DiceButton.Create(parent, onClick)
  local button = CreateFrame("Button", nil, parent)
  button:SetSize(32, 32)
  button:SetNormalTexture(DiceButton.UP)
  button:SetPushedTexture(DiceButton.DOWN)
  button:SetHighlightTexture(DiceButton.HIGHLIGHT)
  button:RegisterForClicks("LeftButtonUp")

  button.glow = button:CreateTexture(nil, "OVERLAY")
  button.glow:SetPoint("TOPLEFT", -3, 3)
  button.glow:SetPoint("BOTTOMRIGHT", 3, -3)
  button.glow:SetColorTexture(1, 0.82, 0.28, 0.35)
  button.glow:Hide()

  button.label = parent:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
  button.label:SetPoint("TOP", button, "BOTTOM", 0, -1)
  button.label:SetText("Roll")

  if button.CreateAnimationGroup then
    local spin = button:CreateAnimationGroup()
    local rotate = spin:CreateAnimation("Rotation")
    rotate:SetDegrees(18)
    rotate:SetDuration(0.08)
    rotate:SetOrder(1)
    local back = spin:CreateAnimation("Rotation")
    back:SetDegrees(-18)
    back:SetDuration(0.08)
    back:SetOrder(2)
    button.spin = spin
  end

  button:SetScript("OnClick", function(self)
    if self.spin then
      self.spin:Stop()
      self.spin:Play()
    end
    if onClick then
      onClick(self)
    end
  end)
  button:SetScript("OnEnter", function(self)
    if not GameTooltip then
      return
    end
    if ns.Sizing and ns.Sizing.ApplyTooltip then
      ns.Sizing.ApplyTooltip(GameTooltip)
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    local maxRoll = self.rollMax or "?"
    GameTooltip:SetText("Roll 1-" .. tostring(maxRoll))
    GameTooltip:Show()
  end)
  button:SetScript("OnLeave", function()
    if GameTooltip then
      GameTooltip:Hide()
    end
    if ns.Sizing and ns.Sizing.RestoreTooltip then
      ns.Sizing.RestoreTooltip(GameTooltip)
    end
  end)
  button:SetScript("OnShow", function(self)
    if self.label then
      self.label:Show()
    end
  end)
  button:SetScript("OnHide", function(self)
    if self.label then
      self.label:Hide()
    end
  end)
  return button
end

function DiceButton.SetReady(button, shown, enabled, maxRoll)
  if not button then
    return
  end
  button.rollMax = maxRoll
  button:SetShown(shown and true or false)
  if button.label then
    button.label:SetShown(shown and true or false)
  end
  if enabled then
    button:Enable()
  else
    button:Disable()
  end
  if button.glow then
    button.glow:SetShown(enabled and true or false)
  end
  local texture = button.GetNormalTexture and button:GetNormalTexture()
  if texture and texture.SetDesaturated then
    texture:SetDesaturated(not enabled)
  end
end

return DiceButton
