local Library = loadstring(game:HttpGet("https://raw.githubusercontent.com/Ser1771/Terim/refs/heads/main/TerismUI.lua"))()

local Window = Library:CreateWindow({
    Title = "Terism",
    Footer = "Soft Pastel Bento • v1.0.0",
    Icon = "command",
    Size = UDim2.fromOffset(940, 600),
    Center = true,
    AutoShow = true,
    Resizable = true,
    Snapping = true,
    ShowInspector = true,
    InspectorTitle = "Select a preset",
    InspectorSubtitle = "Start tuning today.",
    ShowFloatingToggle = true,
    Theme = "Light",
    ToggleKeybind = Enum.KeyCode.RightControl,
})

--// Right Inspector Pastel Bento Cards (matches "Select a course" panel) \\--
local PinkCard = Window:AddInspectorGroupbox({
    Name = "Combat Preset",
    Description = "Fast competitive tuning",
    Tint = "Pink",
    DisableCollapsing = true,
    PopOut = false,
})
PinkCard:AddButton({
    Text = "Activate Now ->",
    Primary = true,
    Callback = function()
        Library:Notify({ Title = "Combat Preset", Description = "Applied competitive settings.", Time = 3, Icon = "zap" })
    end,
})

local LavCard = Window:AddInspectorGroupbox({
    Name = "Smooth Visuals",
    Description = "Clean pastel overlays",
    Tint = "Lavender",
    DisableCollapsing = true,
    PopOut = false,
})
LavCard:AddButton({
    Text = "Apply Visuals ->",
    Primary = true,
    Callback = function()
        Library:SetTheme("Lavender")
    end,
})

local PeachCard = Window:AddInspectorGroupbox({
    Name = "Everyday Farm",
    Description = "Safe background automation",
    Tint = "Peach",
    DisableCollapsing = true,
    PopOut = false,
})
PeachCard:AddButton({
    Text = "Start Farm ->",
    Primary = true,
    Cooldown = 3,
    Callback = function()
        Library:Notify({ Title = "Farm", Description = "Automation started.", Time = 3, Icon = "play" })
    end,
})

--// Top Pill Tab 1: Dashboard \\--
local DashTab = Window:AddTab({
    Name = "Dashboard",
    Description = "Overview & primary Bento cards",
})

local ProgressBox = DashTab:AddGroupbox({
    Side = 1,
    Name = "Session Progress",
    Description = "Live activity bars",
})
ProgressBox:AddProgressBar("FinishedTasks", {
    Text = "Finished Tasks",
    Default = 65,
    Max = 100,
    Tint = "Lavender",
})
ProgressBox:AddProgressBar("OngoingTasks", {
    Text = "Ongoing Tasks",
    Default = 38,
    Max = 100,
    Tint = "Pink",
})
ProgressBox:AddDivider({ Text = "Controls", Icon = "sliders-horizontal" })

local MasterToggle = ProgressBox:AddToggle("Master", {
    Text = "Master Switch",
    Default = true,
    Tooltip = "Enables core module",
})
MasterToggle:AddKeyPicker("MasterBind", {
    Text = "Master Switch",
    Default = "F",
    Mode = "Toggle",
    SyncToggleState = true,
})
MasterToggle:AddColorPicker("AccentTint", {
    Title = "Highlight Color",
    Default = Color3.fromRGB(168, 178, 255),
})

local ControlsBox = DashTab:AddGroupbox({
    Side = 2,
    Name = "Quick Actions",
    Description = "Dropdowns, sliders & hold buttons",
})
ControlsBox:AddDropdown("Timeframe", {
    Text = "Timeframe",
    Values = { "Today", "Last Week", "Last Month", Library:DropdownDivider("Archive"), "This Year", "All Time" },
    Default = "Last Month",
    Searchable = true,
})
ControlsBox:AddSlider("Speed", {
    Text = "Multiplier",
    Min = 1,
    Max = 100,
    Default = 57,
    Suffix = "%",
})
ControlsBox:AddButton({
    Text = "Run Action",
    Primary = true,
    Badge = "NEW",
    Cooldown = 2.5,
    Callback = function()
        Library:Notify({ Title = "Terism", Description = "Action executed cleanly!", Time = 3, Closable = true })
    end,
})
ControlsBox:AddButton({
    Text = "Hold to Reset",
    Icon = "trash-2",
    HoldTime = 1.2,
    Risky = true,
    Callback = function()
        Library:ResetAll()
    end,
})

--// Top Pill Tab 2: Features (with SubTabs like "Week | Month | Year") \\--
local FeaturesTab = Window:AddTab({
    Name = "Features",
    SubTabs = true,
})
local SubCore = FeaturesTab:AddSubTab({ Name = "Core" })
local CoreBox = SubCore:AddLeftGroupbox("Automation")
CoreBox:AddToggle("AutoCollect", { Text = "Auto Collect", Default = false })
CoreBox:AddDropdown("Targets", {
    Text = "Targets",
    Values = { "Coins", "Gems", "Chests", "Drops", "Quests" },
    Default = { "Coins", "Chests" },
    Multi = true,
    DragSelect = true,
    Searchable = true,
})

local SubExtra = FeaturesTab:AddSubTab({ Name = "Extras" })
local ExtraBox = SubExtra:AddLeftGroupbox("Player Selector")
ExtraBox:AddDropdown("TargetPlayer", {
    Text = "Player",
    SpecialType = "Player",
    ExcludeLocalPlayer = true,
    Searchable = true,
})

--// Top Pill Tab 3: Appearance \\--
local ThemeTab = Window:AddTab({ Name = "Appearance" })
local ThemeBox = ThemeTab:AddLeftGroupbox("Theme & Mode")
ThemeBox:AddDropdown("ThemeSelect", {
    Text = "Theme Preset",
    Values = { "Light", "Dark", "Rose", "Lavender", "Peach" },
    Default = "Light",
    Callback = function(Val)
        Library:SetTheme(Val)
    end,
})
ThemeBox:AddSlider("DPIScale", {
    Text = "UI Scale",
    Min = 75,
    Max = 140,
    Default = 100,
    Suffix = "%",
    Callback = function(Val)
        Library:SetDPIScale(Val)
    end,
})
ThemeBox:AddButton({
    Text = "Unload Terism",
    Icon = "power",
    DoubleClick = true,
    Risky = true,
    Callback = function()
        Library:Unload()
    end,
})
