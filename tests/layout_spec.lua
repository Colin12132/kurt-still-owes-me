-- Automated tests for Kurt Still Owes Me dealer-window layout math.
-- Run from the repository root: lua tests/layout_spec.lua

local function scriptDir()
  local source = debug.getinfo(1, "S").source
  if source:sub(1, 1) == "@" then
    source = source:sub(2)
  end
  return source:match("^(.*)[/\\]") or "."
end

local ROOT = scriptDir() .. "/.."
local Layout = dofile(ROOT .. "/KurtStillOwesMe/UI/Layout.lua")

local passed = 0
local failed = 0
local failures = {}

local function fail(name, message)
  failed = failed + 1
  failures[#failures + 1] = name .. ": " .. message
  io.stderr:write("FAIL  " .. name .. " — " .. message .. "\n")
end

local function ok(name, condition, message)
  if condition then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, message or "assertion failed")
  end
end

local function eq(name, actual, expected)
  if actual == expected then
    passed = passed + 1
    io.stdout:write("PASS  " .. name .. "\n")
  else
    fail(name, "expected " .. tostring(expected) .. ", got " .. tostring(actual))
  end
end

-- Default window must fit the status line and the button rows.
do
  ok("default height leaves room for status and buttons", Layout.HasRoomForStatusAndButtons(Layout.DEFAULT_HEIGHT))
  ok("minimum height leaves room for status and buttons", Layout.HasRoomForStatusAndButtons(Layout.MIN_HEIGHT))
  ok("default list is taller than the minimum list", Layout.EstimatedListHeight(Layout.DEFAULT_HEIGHT) > Layout.MinListHeight())
  ok("default window is taller than the old overlapping 520px layout", Layout.DEFAULT_HEIGHT > 520)
  ok("minimum height leaves room for the in-frame tab row", Layout.MIN_HEIGHT == 490)
  ok("sim controls fit on one row at the default width", Layout.SimRowFits(Layout.DEFAULT_WIDTH, 1))
  ok("sim controls fit on one row at the minimum width", Layout.SimRowFits(Layout.MIN_WIDTH, 1))
  ok("sim controls fit at the largest text size", Layout.SimRowFits(Layout.DEFAULT_WIDTH, 1.5))
  ok("sim controls fit at the smallest UI scale width", Layout.SimRowFits(Layout.MIN_WIDTH, 1.5))
  ok("tabs sit just under the title bar", Layout.TAB_TITLE_GAP >= 4 and Layout.TAB_TITLE_GAP <= 6)
  ok("fallback tab offset follows the title bar", Layout.TAB_TOP == Layout.TITLE_BAR_HEIGHT + Layout.TAB_TITLE_GAP)
  ok("settings button sits inside the title bar", Layout.TITLE_BUTTON_SIZE >= 16 and Layout.TITLE_BUTTON_SIZE <= 18)
  ok("title bar height matches the gold BasicFrameTemplate bar", Layout.TITLE_BAR_HEIGHT == 21)
  local firstAnchor = Layout.TabBarAnchor(Layout.DEFAULT_HEIGHT)
  eq("tabs anchor to the title bar bottom", firstAnchor.relativePoint, "BOTTOMLEFT")
  eq("tabs keep a fixed gap under the title bar", firstAnchor.y, -Layout.TAB_TITLE_GAP)
  ok("tab anchors ignore window height", firstAnchor.usesWindowHeight == false)
  ok("tab anchors stay the same after a resize", Layout.SameTabAnchor(Layout.MIN_HEIGHT, Layout.DEFAULT_HEIGHT))
  ok("tab anchors stay the same after growing taller", Layout.SameTabAnchor(Layout.DEFAULT_HEIGHT, Layout.MAX_HEIGHT))
  ok("channel buttons stay wide enough for Say and Party", Layout.ChannelButtonWidth(Layout.MIN_WIDTH, 4) >= Layout.CHANNEL_BUTTON_MIN_WIDTH)
  ok("channel buttons fill the default window", Layout.ChannelButtonWidth(Layout.DEFAULT_WIDTH, 4) > Layout.CHANNEL_BUTTON_MIN_WIDTH)
  ok("Deathroll fits on a mode button", Layout.ButtonTextWidth(Layout.MODE_BUTTON_WIDTH) >= 70)
  ok("flavor label leaves room for High-Low and Deathroll", Layout.ModeRowFits(Layout.MIN_WIDTH, Layout.FlavorLabelMaxWidth(Layout.MIN_WIDTH)))
  local popupMinWidth, popupMinHeight = Layout.PopupMinSize(1)
  ok("pop-up minimum fits three rows", popupMinHeight >= Layout.POPUP_CHROME_HEIGHT + Layout.ROW_HEIGHT * 3)
  ok("pop-up minimum fits a nickname and roll", popupMinWidth >= 220)
  local grownWidth, grownHeight = Layout.PopupContentSize(8, 1)
  ok("pop-up grows with entrants", grownHeight > popupMinHeight)
  local cappedWidth, cappedHeight = Layout.PopupContentSize(40, 1)
  local twelveWidth, twelveHeight = Layout.PopupContentSize(12, 1)
  eq("pop-up height stops growing after the row cap", cappedHeight, twelveHeight)
  local bigWidth, bigHeight = Layout.PopupMinSize(1.5)
  ok("larger text raises the pop-up minimum", bigWidth > popupMinWidth and bigHeight > popupMinHeight)
  local maxWidth, maxHeight = Layout.PopupMaxSize(1920, 1080, 1)
  eq("pop-up max width is about half the screen", maxWidth, 960)
  eq("pop-up max height is about half the screen", maxHeight, 540)
  local clampedWidth, clampedHeight = Layout.ClampPopupSize(20, 20, 1, 1920, 1080, 1)
  ok("tiny pop-up size clamps up to the minimum", clampedWidth >= popupMinWidth and clampedHeight >= popupMinHeight)
  eq("row height grows with text size", Layout.RowHeight(1.5), 30)
  ok("unselected tabs stay compact", Layout.TAB_HEIGHT == 26)
  ok("the tab row is taller than an unselected tab", Layout.TAB_ROW_HEIGHT == Layout.TAB_HEIGHT + Layout.TAB_SELECTED_EXTRA)
  ok("selected tab highlight has extra row height", Layout.TAB_SELECTED_EXTRA >= 6)
  ok("neighboring tabs have even spacing", Layout.TAB_GAP >= 4 and Layout.TAB_GAP <= 8)
  eq("first tab inset matches the content inset", Layout.TAB_INSET, 12)
  ok("content sits 8 to 10 pixels below the tabs", Layout.TAB_CONTENT_GAP >= 8 and Layout.TAB_CONTENT_GAP <= 10)
  ok("bottom tab overlap constants are gone", Layout.TAB_ANCHOR_Y == nil and Layout.TAB_BOTTOM_INSET == nil and Layout.TAB_BOTTOM_OVERLAP == nil)
  local dealerWidth = Layout.TabButtonWidth(42)
  local statsWidth = Layout.TabButtonWidth(34)
  local kurtWidth = Layout.TabButtonWidth(62)
  local longBanWidth = Layout.TabButtonWidth(140)
  ok("dealer tab is at least the minimum width", dealerWidth >= Layout.TAB_MIN_WIDTH)
  ok("kurt list tab grows past the minimum width for its label", kurtWidth > Layout.TAB_MIN_WIDTH)
  ok("a custom ban list name grows the tab", longBanWidth > kurtWidth)
  ok("tabs fit at the minimum window width", Layout.TabsFit(Layout.MIN_WIDTH, { dealerWidth, statsWidth, kurtWidth }))
  ok("tabs still fit when the window is wider", Layout.TabsFit(Layout.DEFAULT_WIDTH, { dealerWidth, statsWidth, longBanWidth }))
  ok("content starts below the tab row", Layout.CONTENT_TOP == Layout.TAB_TOP + Layout.TAB_ROW_HEIGHT + Layout.TAB_CONTENT_GAP)
  ok("content starts lower than the title bar alone", Layout.CONTENT_TOP > 32)
  eq("header includes the in-frame tab row", Layout.HEADER_BOTTOM, 239)
  eq("unknown tab normalizes to dealer", Layout.NormalizeTab("bags"), "dealer")
  eq("stats tab stays selected", Layout.NormalizeTab("stats"), "stats")
  eq("kurt list tab stays selected", Layout.NormalizeTab("kurtlist"), "kurtlist")
  eq("gambler tab stays selected", Layout.NormalizeTab("gambler"), "gambler")
  local dealerOrder = Layout.TabOrder("dealer")
  eq("dealer role starts on dealer", dealerOrder[1], "dealer")
  eq("dealer role ends on gambler", dealerOrder[4], "gambler")
  local gamblerOrder = Layout.TabOrder("gambler")
  eq("gambler role starts on gambler", gamblerOrder[1], "gambler")
  eq("gambler role keeps stats second", gamblerOrder[2], "stats")
  eq("gambler role keeps kurt list third", gamblerOrder[3], "kurtlist")
  eq("gambler role ends on dealer", gamblerOrder[4], "dealer")
  local gamblerWidth = Layout.TabButtonWidth(52)
  ok("four role tabs fit at the minimum window width", Layout.TabsFit(Layout.MIN_WIDTH, { dealerWidth, statsWidth, kurtWidth, gamblerWidth }))
  ok("stats list has room at the default height", Layout.StatsListHeight(Layout.DEFAULT_HEIGHT) > 80)
  ok("stats list stretches down toward the bottom buttons", Layout.StatsListHeight(Layout.DEFAULT_HEIGHT) > 200)
  ok("default size is at least the minimum", Layout.DEFAULT_WIDTH >= Layout.MIN_WIDTH and Layout.DEFAULT_HEIGHT >= Layout.MIN_HEIGHT)
end

-- Size clamping
do
  local width, height = Layout.ClampSize(nil, nil)
  eq("missing width uses default", width, Layout.DEFAULT_WIDTH)
  eq("missing height uses default", height, Layout.DEFAULT_HEIGHT)

  width, height = Layout.ClampSize(100, 100)
  eq("tiny width clamps to minimum", width, Layout.MIN_WIDTH)
  eq("tiny height clamps to minimum", height, Layout.MIN_HEIGHT)

  width, height = Layout.ClampSize(2000, 2000, 1880, 1040)
  eq("huge width clamps to the screen maximum", width, 1880)
  eq("huge height clamps to the screen maximum", height, 1040)

  width, height = Layout.ClampSize(500.4, 600.6)
  eq("width rounds to nearest pixel", width, 500)
  eq("height rounds to nearest pixel", height, 601)

  width, height = Layout.ClampSize(700, 800, 500, 540)
  eq("screen max width is respected", width, 500)
  eq("screen max height is respected", height, 540)
end

-- Screen / UI scale: layout uses UIParent size, not raw monitor resolution.
do
  local maxWidth, maxHeight = Layout.MaxSizeForScreen(1920, 1080)
  eq("large UIParent uses the screen width minus the margin", maxWidth, 1880)
  eq("large UIParent uses the screen height minus the margin", maxHeight, 1040)

  maxWidth, maxHeight = Layout.MaxSizeForScreen(1920, 1080, 2)
  eq("frame scale shrinks the usable screen width", maxWidth, 920)
  eq("frame scale shrinks the usable screen height", maxHeight, 500)

  maxWidth, maxHeight = Layout.MaxSizeForScreen(400, 400)
  eq("small UIParent still allows minimum width", maxWidth, Layout.MIN_WIDTH)
  eq("small UIParent still allows minimum height", maxHeight, Layout.MIN_HEIGHT)

  maxWidth, maxHeight = Layout.MaxSizeForScreen(600, 500)
  eq("medium UIParent caps width with margin", maxWidth, 560)
  eq("medium UIParent caps height with the margin", maxHeight, Layout.MIN_HEIGHT)

  local width, height = Layout.ClampSize(Layout.DEFAULT_WIDTH, Layout.DEFAULT_HEIGHT, Layout.MaxSizeForScreen(600, 500))
  eq("default width shrinks on a small UIParent", width, 480)
  eq("default height shrinks on a small UIParent", height, Layout.MIN_HEIGHT)
end

-- Visible rows and scrollbar need
do
  eq("visible rows for a 12-row list", Layout.VisibleRows(Layout.LIST_PADDING * 2 + Layout.ROW_HEIGHT * 12), 12)
  eq("visible rows never drop below 1", Layout.VisibleRows(0), 1)
  ok("raid-sized list needs a scrollbar", Layout.NeedsScrollbar(40, 12))
  ok("short list does not need a scrollbar", not Layout.NeedsScrollbar(8, 12))
  ok("exactly full list does not need a scrollbar", not Layout.NeedsScrollbar(12, 12))
end

do
  local columns = {
    { key = "name", label = "Player", width = 100 },
    { key = "net", label = "Net", width = 50 },
  }
  local scaled = Layout.ScaleColumns(columns, 300)
  eq("scaled first column grows with the table", scaled[1].width, 200)
  eq("scaled last column fills the remaining width", scaled[2].width, 100)
  local narrow = Layout.ScaleColumns({
    { key = "name", label = "Player", width = 100, minWidth = 60 },
    { key = "net", label = "Net", width = 50, minWidth = 40 },
  }, 80)
  ok("narrow tables shrink toward the minimum widths", narrow[1].width < 100 and narrow[1].width >= 40)
  eq("narrow tables still fill the available width", narrow[1].width + narrow[2].width, 80)
  eq("wide date columns keep the full stamp", Layout.DisplayDate("2026-12-31 13:53", 118), "2026-12-31 13:53")
  eq("narrow date columns use a compact stamp", Layout.DisplayDate("2026-12-31 13:53", 80), "12-31 13:53")
  eq("wide roll columns keep the full range", Layout.DisplayRoll(1000000, 64), "1000000")
  eq("narrow roll columns compact one million", Layout.DisplayRoll(1000000, 40), "1M")
end

-- Entrant row display
do
  eq("waiting status text", Layout.StatusText({ status = "waiting" }), "waiting")
  eq("tie-break status text", Layout.StatusText({ status = "tie_waiting" }), "tie-break")
  eq("tie roll status text", Layout.StatusText({ status = "tie_rolled", tieRoll = 17 }), "tie 17")
  eq("recorded roll status text", Layout.StatusText({ status = "rolled", roll = 9000 }), "9000")
  eq("entered status text", Layout.StatusText({ status = "entered" }), "in")

  local r, g, b = Layout.StatusColor("rolled")
  ok("rolled status is green", r == 0.45 and g == 0.95 and b == 0.55)
  r, g, b = Layout.StatusColor("waiting")
  ok("waiting status is gold", r == 1.00 and g == 0.82 and b == 0.25)

  local rows = Layout.EntrantRows({
    { name = "Alice", status = "rolled", roll = 9000 },
    { name = "Bob", status = "waiting" },
  })
  eq("entrant row count", #rows, 2)
  eq("first entrant name", rows[1].name, "Alice")
  eq("first entrant status", rows[1].statusText, "9000")
  eq("second entrant status", rows[2].statusText, "waiting")
end

do
  ok("idle wager box is unlocked", not Layout.WagerBoxLocked("IDLE"))
  ok("complete wager box is unlocked", not Layout.WagerBoxLocked("COMPLETE"))
  ok("open round locks the wager box", Layout.WagerBoxLocked("ACCEPTING_ENTRIES"))
  ok("rolling locks the wager box", Layout.WagerBoxLocked("ROLLING"))
  eq("max letters fits the largest wager", Layout.WAGER_MAX_LETTERS, string.len(tostring(Layout.MAX_WAGER)))

  eq(
    "focused idle box keeps the typed wager",
    Layout.NextWagerBoxText({
      locked = false,
      hasFocus = true,
      currentText = "2500",
      defaultWager = 10000,
      syncedDefault = 10000,
    }),
    "2500"
  )
  eq(
    "refresh does not replace a typed wager with the default",
    Layout.NextWagerBoxText({
      locked = false,
      hasFocus = false,
      currentText = "2500",
      defaultWager = 10000,
      syncedDefault = 10000,
    }),
    "2500"
  )
  eq(
    "empty idle box shows the default wager",
    Layout.NextWagerBoxText({
      locked = false,
      hasFocus = false,
      currentText = "",
      defaultWager = 10000,
    }),
    "10000"
  )
  eq(
    "unchanged default can follow a settings change",
    Layout.NextWagerBoxText({
      locked = false,
      hasFocus = false,
      currentText = "10000",
      defaultWager = 20000,
      syncedDefault = 10000,
    }),
    "20000"
  )
  eq(
    "locked box shows the round wager",
    Layout.NextWagerBoxText({
      locked = true,
      hasFocus = true,
      currentText = "2500",
      roundWager = 10000,
      defaultWager = 5000,
    }),
    "10000"
  )
end

do
  ok("idle for fun option is unlocked", not Layout.RoundOptionLocked("IDLE"))
  ok("complete for fun option is unlocked", not Layout.RoundOptionLocked("COMPLETE"))
  ok("open round locks the for fun option", Layout.RoundOptionLocked("ACCEPTING_ENTRIES"))
  ok("rolling locks the for fun option", Layout.RoundOptionLocked("ROLLING"))
  ok("tiebreaker locks the for fun option", Layout.RoundOptionLocked("TIEBREAKER"))
  eq("gold box label", Layout.AmountBoxLabel(false), "Wager")
  eq("fun box label", Layout.AmountBoxLabel(true), "Roll to")
  eq("gold box suffix", Layout.AmountBoxSuffix(false), "gold")
  eq("fun box suffix", Layout.AmountBoxSuffix(true), "max")

  eq(
    "fun winner footer",
    Layout.FooterText({
      state = "COMPLETE",
      result = { forFun = true, winner = "Alice", loser = "Bob", payout = 0 },
    }, 2),
    "Alice wins bragging rights."
  )
  eq(
    "fun push footer",
    Layout.FooterText({
      state = "COMPLETE",
      result = { forFun = true, push = true },
    }, 2),
    "For Fun push — bragging rights stay put."
  )
  eq(
    "solo fun practice footer",
    Layout.FooterText({
      state = "COMPLETE",
      result = { practice = true, forFun = true },
    }, 1),
    "Solo For Fun practice. No gold, no debt."
  )
  eq(
    "fun entries footer",
    Layout.FooterText({ state = "ACCEPTING_ENTRIES", forFun = true, channel = "RAID" }, 3),
    "For Fun. 3 players have entered. Type 1 in RAID to join."
  )
  eq(
    "one waiting player uses singular footer grammar",
    Layout.FooterText({ state = "ROLLING", pending = { "Alice" } }, 1),
    "1 player still needs to roll."
  )
  eq(
    "one entered player uses singular footer grammar",
    Layout.FooterText({ state = "ACCEPTING_ENTRIES", channel = "RAID" }, 1),
    "1 player has entered. Type 1 in RAID to join."
  )
end

io.stdout:write(string.format("\n%d passed, %d failed\n", passed, failed))
if failed > 0 then
  os.exit(1)
end
