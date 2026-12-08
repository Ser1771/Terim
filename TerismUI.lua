--!nocheck
--[[
    Terism UI Library v1.0.0
    Soft Pastel Bento Roblox UI library (Light-first with live Dark mode).
    Auto-bundled from src/ via build.py — edit modules in src/ and rebuild.
]]

local __MODULES: { [string]: () -> any } = {}
local __CACHE: { [string]: any } = {}

local function __require(Name: string): any
    local Cached = __CACHE[Name]
    if Cached ~= nil then
        return Cached
    end
    local Loader = __MODULES[Name]
    assert(Loader, "[Terism] unknown module: " .. tostring(Name))
    local Result = Loader()
    __CACHE[Name] = Result
    return Result
end

__MODULES["core/Services"] = function()
    --[[
        core/Services
        Cloned service references and executor-environment shims.
        Every other module pulls services from here so cloneref is applied once.
    ]]

    local cloneref = (cloneref or clonereference or function(Instance)
        return Instance
    end)

    local function Service(Name: string): any
        return cloneref(game:GetService(Name))
    end

    local Services = {
        Players = Service("Players"),
        RunService = Service("RunService"),
        UserInputService = Service("UserInputService"),
        TweenService = Service("TweenService"),
        TextService = Service("TextService"),
        CoreGui = Service("CoreGui"),
        GuiService = Service("GuiService"),
        Lighting = Service("Lighting"),
        SoundService = Service("SoundService"),
        Teams = Service("Teams"),
        Stats = Service("Stats"),
        HttpService = Service("HttpService"),
        Workspace = Service("Workspace"),
    }

    Services.LocalPlayer = Services.Players.LocalPlayer or Services.Players.PlayerAdded:Wait()

    Services.gethui = gethui or function()
        return Services.CoreGui
    end
    Services.protectgui = protectgui or (syn and syn.protect_gui) or function() end
    Services.setclipboard = setclipboard or toclipboard
    Services.getclipboard = getclipboard
    Services.getgenv = getgenv or function()
        return shared
    end

    Services.IsStudio = Services.RunService:IsStudio()

    do
        local IsMobile = false
        if Services.IsStudio then
            IsMobile = Services.UserInputService.TouchEnabled and not Services.UserInputService.MouseEnabled
        else
            pcall(function()
                local Platform = Services.UserInputService:GetPlatform()
                IsMobile = Platform == Enum.Platform.Android or Platform == Enum.Platform.IOS
            end)
        end
        Services.IsMobile = IsMobile
    end

    return Services
end

__MODULES["core/Context"] = function()
    --[[
        core/Context
        The shared Library table. It only holds state; behaviour is attached by
        the modules that own it (theme, overlays, window, ...). Keeping state in a
        single place lets modules cooperate without circular requires.
    ]]

    local Services = __require("core/Services")

    local Library = {
        Name = "Terism",
        Version = "1.0.0",
        IsLightTheme = true,

        --// Element registries (SaveManager / ThemeManager compatible) \\--
        Toggles = {},
        Options = {},
        Labels = {},
        Buttons = {},

        --// Runtime state \\--
        Windows = {},
        Window = nil,
        KeyPickers = {},
        DependencyBoxes = {},
        Notifications = {},
        Signals = {},
        UnloadSignals = {},
        Scales = {},

        Toggled = false,
        Unloaded = false,
        IsPicking = false,

        --// Search \\--
        Searching = false,
        SearchText = "",

        --// Options \\--
        ToggleKeybind = Enum.KeyCode.RightControl,
        NotifySide = "Right",
        NotifyOnError = false,
        ShowCustomCursor = true,
        ForceCheckbox = false,
        ShowToggleFrameInKeybinds = true,
        UnlockMouseWhileOpen = true,

        DPIScale = 1,
        MinSize = Vector2.new(560, 380),

        Animations = {
            Enabled = true,
        },

        IsMobile = Services.IsMobile,

        --// Filled by modules \\--
        Scheme = nil,
        Registry = nil,
        ScreenGui = nil,
        Layers = nil,
        KeybindFrame = nil,
    }

    return Library
end

__MODULES["core/Maid"] = function()
    --[[
        core/Maid
        Tracks connections, instances, callbacks and destroyable objects so a
        component can release everything it created with a single :Clean().
    ]]

    local Maid = {}
    Maid.__index = Maid

    function Maid.new()
        return setmetatable({ _Tasks = {} }, Maid)
    end

    function Maid:Give(Task: any): any
        table.insert(self._Tasks, Task)
        return Task
    end

    function Maid:Connect(Signal: RBXScriptSignal, Callback: (...any) -> ()): RBXScriptConnection
        return self:Give(Signal:Connect(Callback))
    end

    function Maid:Clean()
        local Tasks = self._Tasks
        for Index = #Tasks, 1, -1 do
            local Task = Tasks[Index]
            Tasks[Index] = nil

            local Kind = typeof(Task)
            if Kind == "RBXScriptConnection" then
                Task:Disconnect()
            elseif Kind == "Instance" then
                Task:Destroy()
            elseif Kind == "function" then
                task.spawn(Task)
            elseif Kind == "thread" then
                pcall(task.cancel, Task)
            elseif Kind == "table" and typeof(Task.Destroy) == "function" then
                Task:Destroy()
            end
        end
    end

    Maid.Destroy = Maid.Clean

    return Maid
end

__MODULES["core/Util"] = function()
    --[[
        core/Util
        Pure helpers: validation, math, text, search matching, colours.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")

    local TextService = Services.TextService

    local Util = {}

    --// Tables \\--
    function Util.Validate(Table: any, Template: { [any]: any }): { [any]: any }
        if typeof(Table) ~= "table" then
            Table = {}
        end

        for Key, Default in Template do
            if Table[Key] == nil then
                Table[Key] = if typeof(Default) == "table" then table.clone(Default) else Default
            end
        end

        return Table
    end

    function Util.TableSize(Table: { [any]: any }): number
        local Count = 0
        for _ in Table do
            Count += 1
        end
        return Count
    end

    function Util.IsArray(Table: { [any]: any }): boolean
        local Count = 0
        for Key in Table do
            Count += 1
            if typeof(Key) ~= "number" then
                return false
            end
        end
        return Count == #Table
    end

    --// Math \\--
    function Util.Round(Value: number, Decimals: number?): number
        local Places = Decimals or 0
        if Places <= 0 then
            return math.floor(Value + 0.5)
        end
        local Factor = 10 ^ Places
        return math.floor(Value * Factor + 0.5) / Factor
    end

    function Util.FormatNumber(Value: number, Decimals: number?): string
        local Places = Decimals or 0
        if Places <= 0 then
            return tostring(math.floor(Value + 0.5))
        end
        return string.format("%." .. Places .. "f", Value)
    end

    --// Text \\--
    function Util.Trim(Text: string): string
        return (string.gsub(Text, "^%s*(.-)%s*$", "%1"))
    end

    function Util.StripTags(Text: string): string
        return (string.gsub(Text, "<[^>]->", ""))
    end

    function Util.Lower(Text: any): string
        if typeof(Text) ~= "string" then
            return ""
        end
        return string.lower(Util.StripTags(Text))
    end

    -- Letter-spaced uppercase label, used for section titles ("L I Q U I D").
    local THIN_SPACE = utf8.char(0x2009)
    function Util.Spaced(Text: string): string
        local Upper = string.upper(Util.StripTags(Text))
        local Out = {}
        for _, Code in utf8.codes(Upper) do
            table.insert(Out, utf8.char(Code))
        end
        return table.concat(Out, THIN_SPACE)
    end

    local BoundsParams = Instance.new("GetTextBoundsParams")
    function Util.TextBounds(Text: string, Font: Font, Size: number, Width: number?): Vector2
        local Ok, Result = pcall(function()
            BoundsParams.Text = Text
            BoundsParams.Font = Font
            BoundsParams.Size = Size
            BoundsParams.Width = Width or 1e5
            BoundsParams.RichText = true
            return TextService:GetTextBoundsAsync(BoundsParams)
        end)
        if Ok and typeof(Result) == "Vector2" then
            return Result
        end
        return TextService:GetTextSize(Util.StripTags(Text), Size, Enum.Font.GothamMedium, Vector2.new(Width or 1e5, 1e5))
    end

    --// Search \\--
    -- Returns (matched, score). Every whitespace separated token must appear,
    -- either as a substring (strong) or as an ordered subsequence (weak).
    function Util.Fuzzy(Text: any, Query: string): (boolean, number)
        local Haystack = Util.Lower(Text)
        if Query == "" then
            return true, 0
        end
        if Haystack == "" then
            return false, 0
        end

        local Score = 0
        for Token in string.gmatch(string.lower(Query), "%S+") do
            local Start = string.find(Haystack, Token, 1, true)
            if Start then
                Score += 100 - math.min(Start, 60) + #Token
            else
                local Cursor = 1
                for Index = 1, #Token do
                    local Found = string.find(Haystack, string.sub(Token, Index, Index), Cursor, true)
                    if not Found then
                        return false, 0
                    end
                    Cursor = Found + 1
                end
                Score += 10
            end
        end

        return true, Score
    end

    --// Colours \\--
    function Util.Luminance(Color: Color3): number
        return Color.R * 0.299 + Color.G * 0.587 + Color.B * 0.114
    end

    function Util.Contrast(Color: Color3): Color3
        return if Util.Luminance(Color) > 0.6 then Color3.fromRGB(14, 14, 16) else Color3.new(1, 1, 1)
    end

    function Util.Shift(Color: Color3, Amount: number): Color3
        local H, S, V = Color:ToHSV()
        return Color3.fromHSV(H, S, math.clamp(V + Amount, 0, 1))
    end

    function Util.Lighten(Color: Color3, Amount: number?): Color3
        return Util.Shift(Color, Amount or 0.08)
    end

    function Util.Darken(Color: Color3, Amount: number?): Color3
        return Util.Shift(Color, -(Amount or 0.08))
    end

    --// Players / Teams \\--
    function Util.GetPlayers(ExcludeLocal: boolean?): { string }
        local List = {}
        for _, Player in Services.Players:GetPlayers() do
            if ExcludeLocal and Player == Services.LocalPlayer then
                continue
            end
            table.insert(List, Player.Name)
        end
        table.sort(List, function(A, B)
            return string.lower(A) < string.lower(B)
        end)
        return List
    end

    function Util.GetTeams(): { string }
        local List = {}
        for _, Team in Services.Teams:GetTeams() do
            table.insert(List, Team.Name)
        end
        table.sort(List)
        return List
    end

    --// Callbacks \\--
    function Util.SafeCall(Callback: any, ...: any): ...any
        if typeof(Callback) ~= "function" then
            return
        end

        local Result = table.pack(xpcall(Callback, function(Message)
            return debug.traceback(tostring(Message), 2)
        end, ...))

        if not Result[1] then
            local Message = tostring(Result[2])
            warn("[Lucent] callback error:\n" .. Message)
            if Library.NotifyOnError and Library.Notify then
                Library:Notify({ Title = "Callback error", Description = string.split(Message, "\n")[1], Time = 6, Icon = "triangle-alert" })
            end
            return
        end

        return table.unpack(Result, 2, Result.n)
    end

    -- Coalesces repeated calls into a single deferred run per frame.
    function Util.Debounce(Callback: () -> ()): () -> ()
        local Queued = false
        return function()
            if Queued then
                return
            end
            Queued = true
            task.defer(function()
                Queued = false
                Callback()
            end)
        end
    end

    --// Key names \\--
    local ShortKeys = {
        LeftShift = "LShift", RightShift = "RShift",
        LeftControl = "LCtrl", RightControl = "RCtrl",
        LeftAlt = "LAlt", RightAlt = "RAlt",
        Return = "Enter", Backspace = "Back",
        PageUp = "PgUp", PageDown = "PgDn",
        LeftBracket = "[", RightBracket = "]",
        Semicolon = ";", Quote = "'", Comma = ",", Period = ".", Slash = "/", BackSlash = "\\",
        Minus = "-", Equals = "=", Backquote = "`",
        One = "1", Two = "2", Three = "3", Four = "4", Five = "5",
        Six = "6", Seven = "7", Eight = "8", Nine = "9", Zero = "0",
    }

    function Util.KeyName(Key: any): string
        if typeof(Key) == "EnumItem" then
            Key = Key.Name
        end
        if typeof(Key) ~= "string" then
            return "None"
        end
        return ShortKeys[Key] or Key
    end

    return Util
end

__MODULES["core/Input"] = function()
    --[[
        core/Input
        Input classification and a unified hover/press/click tracker that works
        for mouse and touch alike.
    ]]

    local Services = __require("core/Services")

    local UserInputService = Services.UserInputService

    local Input = {}

    function Input.IsClick(InputObject: InputObject, IncludeRight: boolean?): boolean
        local Type = InputObject.UserInputType
        return Type == Enum.UserInputType.MouseButton1
            or Type == Enum.UserInputType.Touch
            or (IncludeRight == true and Type == Enum.UserInputType.MouseButton2)
    end

    function Input.IsMove(InputObject: InputObject): boolean
        local Type = InputObject.UserInputType
        return Type == Enum.UserInputType.MouseMovement or Type == Enum.UserInputType.Touch
    end

    function Input.MousePosition(): Vector2
        return UserInputService:GetMouseLocation() - Services.GuiService:GetGuiInset()
    end

    -- Screen-space point (ignoring the top inset) inside a GuiObject.
    function Input.IsOver(Gui: GuiObject, Point: Vector2): boolean
        local Position, Size = Gui.AbsolutePosition, Gui.AbsoluteSize
        return Point.X >= Position.X and Point.X <= Position.X + Size.X
            and Point.Y >= Position.Y and Point.Y <= Position.Y + Size.Y
    end

    function Input.IsVisible(Gui: Instance?): boolean
        local Current = Gui
        while Current and Current:IsA("GuiBase2d") do
            if Current:IsA("GuiObject") and not Current.Visible then
                return false
            end
            if Current:IsA("LayerCollector") then
                return (Current :: any).Enabled ~= false
            end
            Current = Current.Parent
        end
        return Current ~= nil
    end

    --[[
        Track(Gui, Handlers, Maid)
          Handlers.Hover(isHovering)
          Handlers.Press(isPressed)
          Handlers.Click()          -- left click / tap
          Handlers.RightClick()
    ]]
    function Input.Track(Gui: GuiObject, Handlers: { [string]: any }, Maid: any)
        local Hovering, Pressed = false, false

        local function SetHover(Value: boolean)
            if Hovering == Value then
                return
            end
            Hovering = Value
            if Handlers.Hover then
                Handlers.Hover(Value)
            end
        end

        local function SetPress(Value: boolean)
            if Pressed == Value then
                return
            end
            Pressed = Value
            if Handlers.Press then
                Handlers.Press(Value)
            end
        end

        Maid:Connect(Gui.MouseEnter, function()
            SetHover(true)
        end)
        Maid:Connect(Gui.MouseLeave, function()
            SetHover(false)
            SetPress(false)
        end)
        Maid:Connect(Gui.InputBegan, function(InputObject: InputObject)
            if Input.IsClick(InputObject) then
                SetPress(true)
            end
        end)
        Maid:Connect(Gui.InputEnded, function(InputObject: InputObject)
            if Input.IsClick(InputObject) then
                SetPress(false)
                if InputObject.UserInputType == Enum.UserInputType.Touch then
                    SetHover(false)
                end
            end
        end)

        if Gui:IsA("GuiButton") then
            if Handlers.Click then
                Maid:Connect((Gui :: GuiButton).Activated, function()
                    Handlers.Click()
                end)
            end
            if Handlers.RightClick then
                Maid:Connect((Gui :: GuiButton).MouseButton2Click, function()
                    Handlers.RightClick()
                end)
            end
        end
    end

    return Input
end

__MODULES["theme/Theme"] = function()
    --[[
        theme/Theme
        Terism Soft Pastel Bento theme engine.
        Defaults to crisp Light Bento (pearl-lavender shell, pure white cards,
        deep jet-black active pills, and soft pastel lavender/pink/peach tints),
        with a first-class Dark Bento mode toggled live via Library:SetDarkMode()
        or the Sun/Moon pill on the left rail.
    ]]

    local Library = __require("core/Context")

    local Theme = {}

    local FONT_FAMILY = "rbxasset://fonts/families/GothamSSm.json"

    Theme.Defaults = {
        -- Core Surfaces (Light Bento)
        BackgroundColor = Color3.fromRGB(244, 243, 248), -- pearl-lavender window canvas
        CanvasTintA = Color3.fromRGB(240, 241, 250),     -- soft lavender corner tint
        CanvasTintB = Color3.fromRGB(248, 244, 244),     -- warm blush corner tint
        PanelColor = Color3.fromRGB(255, 255, 255),      -- pure crisp white bento cards
        MainColor = Color3.fromRGB(242, 242, 247),       -- soft cool gray control fill
        AccentColor = Color3.fromRGB(18, 18, 22),        -- obsidian jet-black active pills
        OutlineColor = Color3.fromRGB(228, 227, 236),    -- delicate hairline borders
        FontColor = Color3.fromRGB(20, 20, 24),          -- crisp charcoal typography
        MutedColor = Color3.fromRGB(130, 130, 142),      -- secondary captions
        Font = Font.new(FONT_FAMILY, Enum.FontWeight.Medium),

        -- Pastel Bento Card & Bar Tints (from visual reference)
        PastelLavenderA = Color3.fromRGB(218, 224, 255),
        PastelLavenderB = Color3.fromRGB(236, 238, 255),
        PastelPinkA = Color3.fromRGB(255, 202, 228),
        PastelPinkB = Color3.fromRGB(255, 228, 242),
        PastelPeachA = Color3.fromRGB(255, 210, 204),
        PastelPeachB = Color3.fromRGB(255, 232, 228),

        -- Semantic
        RedColor = Color3.fromRGB(232, 68, 86),
        DestructiveColor = Color3.fromRGB(225, 58, 76),
        DarkColor = Color3.fromRGB(14, 14, 18),
        WhiteColor = Color3.fromRGB(255, 255, 255),

        -- Opacities (clean solid/airy bento surfaces)
        WindowTransparency = 0.02,
        PanelTransparency = 0,
        ControlTransparency = 0,
        StrokeTransparency = 0.2,

        BackgroundImage = "",
        IsLight = true,
    }

    Theme.Presets = {
        Light = {},
        Dark = {
            BackgroundColor = Color3.fromRGB(16, 16, 20),
            CanvasTintA = Color3.fromRGB(20, 20, 28),
            CanvasTintB = Color3.fromRGB(24, 18, 22),
            PanelColor = Color3.fromRGB(25, 25, 31),
            MainColor = Color3.fromRGB(36, 36, 44),
            AccentColor = Color3.fromRGB(246, 246, 250),
            OutlineColor = Color3.fromRGB(48, 48, 58),
            FontColor = Color3.fromRGB(246, 246, 250),
            MutedColor = Color3.fromRGB(152, 152, 166),
            PastelLavenderA = Color3.fromRGB(64, 70, 118),
            PastelLavenderB = Color3.fromRGB(42, 46, 76),
            PastelPinkA = Color3.fromRGB(112, 58, 86),
            PastelPinkB = Color3.fromRGB(72, 38, 56),
            PastelPeachA = Color3.fromRGB(116, 66, 60),
            PastelPeachB = Color3.fromRGB(74, 44, 40),
            WindowTransparency = 0.03,
            PanelTransparency = 0,
            ControlTransparency = 0,
            StrokeTransparency = 0.25,
            IsLight = false,
        },
        Rose = {
            BackgroundColor = Color3.fromRGB(250, 242, 246),
            CanvasTintA = Color3.fromRGB(252, 236, 244),
            CanvasTintB = Color3.fromRGB(248, 244, 250),
            PanelColor = Color3.fromRGB(255, 255, 255),
            MainColor = Color3.fromRGB(247, 238, 243),
            AccentColor = Color3.fromRGB(224, 76, 134),
            OutlineColor = Color3.fromRGB(238, 220, 230),
            IsLight = true,
        },
        Lavender = {
            BackgroundColor = Color3.fromRGB(242, 243, 252),
            CanvasTintA = Color3.fromRGB(234, 236, 254),
            CanvasTintB = Color3.fromRGB(246, 242, 252),
            PanelColor = Color3.fromRGB(255, 255, 255),
            MainColor = Color3.fromRGB(238, 240, 250),
            AccentColor = Color3.fromRGB(98, 108, 235),
            OutlineColor = Color3.fromRGB(222, 225, 242),
            IsLight = true,
        },
        Peach = {
            BackgroundColor = Color3.fromRGB(252, 245, 242),
            CanvasTintA = Color3.fromRGB(254, 240, 234),
            CanvasTintB = Color3.fromRGB(252, 246, 244),
            PanelColor = Color3.fromRGB(255, 255, 255),
            MainColor = Color3.fromRGB(248, 240, 236),
            AccentColor = Color3.fromRGB(235, 110, 86),
            OutlineColor = Color3.fromRGB(240, 224, 218),
            IsLight = true,
        },
    }

    Library.Scheme = table.clone(Theme.Defaults)
    Library.Registry = {}
    Library.Themes = Theme.Presets
    Library.IsLightTheme = true

    local FontWeights = {
        FontBold = Enum.FontWeight.Bold,
        FontSemi = Enum.FontWeight.SemiBold,
        FontMedium = Enum.FontWeight.Medium,
        FontRegular = Enum.FontWeight.Regular,
        FontHeavy = Enum.FontWeight.Heavy,
    }

    local Aliases = {
        Red = "RedColor",
        Dark = "DarkColor",
        White = "WhiteColor",
    }

    function Theme.Get(Key: string): any
        local Weight = FontWeights[Key]
        if Weight then
            local Base: Font = Library.Scheme.Font
            return Font.new(Base.Family, Weight, Base.Style)
        end
        local Value = Library.Scheme[Key]
        if Value == nil and Aliases[Key] then
            Value = Library.Scheme[Aliases[Key]]
        end
        if Value == nil then
            Value = Theme.Defaults[Key] or (Aliases[Key] and Theme.Defaults[Aliases[Key]])
        end
        return Value
    end

    function Theme.Resolve(Value: any): any
        if typeof(Value) == "function" then
            return Value()
        end
        return Theme.Get(Value)
    end

    function Theme.Bind(Instance: Instance, Property: string, Value: any)
        local Entry = Library.Registry[Instance]
        if not Entry then
            Entry = {}
            Library.Registry[Instance] = Entry
        end
        Entry[Property] = Value
        local Resolved = Theme.Resolve(Value)
        if Resolved ~= nil then
            (Instance :: any)[Property] = Resolved
        end
    end

    function Theme.Unbind(Instance: Instance, Property: string?)
        local Entry = Library.Registry[Instance]
        if not Entry then
            return
        end
        if Property then
            Entry[Property] = nil
        else
            Library.Registry[Instance] = nil
        end
    end

    local Listeners = {}

    function Theme.OnUpdate(Callback: () -> ()): () -> ()
        Listeners[Callback] = true
        return function()
            Listeners[Callback] = nil
        end
    end

    function Theme.Refresh()
        Library.IsLightTheme = Library.Scheme.IsLight ~= false
        for Instance, Properties in Library.Registry do
            if Instance.Parent == nil then
                Library.Registry[Instance] = nil
                continue
            end
            for Property, Value in Properties do
                local Ok, Resolved = pcall(Theme.Resolve, Value)
                if Ok and Resolved ~= nil then
                    pcall(function()
                        (Instance :: any)[Property] = Resolved
                    end)
                end
            end
        end

        for Callback in Listeners do
            task.spawn(Callback)
        end
    end

    --// Public Library API \\--
    function Library:AddToRegistry(Instance: Instance, Properties: { [string]: any })
        for Property, Value in Properties do
            Theme.Bind(Instance, Property, Value)
        end
    end

    function Library:RemoveFromRegistry(Instance: Instance)
        Theme.Unbind(Instance)
    end

    function Library:UpdateColorsUsingRegistry()
        Theme.Refresh()
    end

    function Library:SetScheme(Values: { [string]: any })
        for Key, Value in Values do
            self.Scheme[Key] = Value
        end
        Theme.Refresh()
    end

    function Library:SetTheme(Preset: string | { [string]: any })
        local Values = if typeof(Preset) == "table" then Preset else Theme.Presets[Preset]
        assert(Values, "Unknown theme preset: " .. tostring(Preset))

        local Fresh = table.clone(Theme.Defaults)
        Fresh.Font = self.Scheme.Font
        Fresh.BackgroundImage = self.Scheme.BackgroundImage
        for Key, Value in Values do
            Fresh[Key] = Value
        end
        self.Scheme = Fresh
        Theme.Refresh()
    end

    function Library:SetDarkMode(Enabled: boolean)
        Library:SetTheme(if Enabled then "Dark" else "Light")
    end

    function Library:SetFont(FontFace: Font | Enum.Font | string)
        if typeof(FontFace) == "EnumItem" then
            FontFace = Font.fromEnum(FontFace :: Enum.Font)
        elseif typeof(FontFace) == "string" then
            FontFace = Font.new(FontFace :: string, Enum.FontWeight.Medium)
        end
        self.Scheme.Font = FontFace
        Theme.Refresh()
    end

    function Library:GetBetterColor(Color: Color3, Add: number): Color3
        local H, S, V = Color:ToHSV()
        local Delta = if Library.IsLightTheme then -(Add / 255) else (Add / 255)
        return Color3.fromHSV(H, S, math.clamp(V + Delta, 0, 1))
    end

    function Library:GetLighterColor(Color: Color3): Color3
        local H, S, V = Color:ToHSV()
        return Color3.fromHSV(H, math.max(0, S - 0.05), math.min(1, V + 0.08))
    end

    function Library:GetDarkerColor(Color: Color3): Color3
        local H, S, V = Color:ToHSV()
        return Color3.fromHSV(H, S, math.max(0, V - 0.1))
    end

    return Theme
end

__MODULES["anim/Animator"] = function()
    --[[
        anim/Animator
        Central tween presets and motion helpers. All animation goes through
        here so it can be globally disabled (Library.Animations.Enabled = false).
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")

    local TweenService = Services.TweenService
    local RunService = Services.RunService

    local Animator = {}

    Animator.Info = {
        Fast = TweenInfo.new(0.12, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
        Normal = TweenInfo.new(0.2, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        Smooth = TweenInfo.new(0.32, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        Spring = TweenInfo.new(0.42, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
        Slow = TweenInfo.new(0.5, Enum.EasingStyle.Quint, Enum.EasingDirection.Out),
        Linear = TweenInfo.new(0.2, Enum.EasingStyle.Linear),
    }

    -- Kept for scripts written against the original library.
    Library.TweenInfo = Animator.Info.Fast

    function Animator.Tween(Instance: Instance, Properties: { [string]: any }, Info: (TweenInfo | string)?): Tween?
        if not Library.Animations.Enabled then
            for Property, Value in Properties do
                (Instance :: any)[Property] = Value
            end
            return nil
        end

        local Resolved = if typeof(Info) == "TweenInfo" then Info else Animator.Info[Info or "Normal"] or Animator.Info.Normal
        local Tween = TweenService:Create(Instance, Resolved, Properties)
        Tween:Play()
        return Tween
    end

    -- Tween and yield until finished (or instantly when animations are off).
    function Animator.TweenWait(Instance: Instance, Properties: { [string]: any }, Info: (TweenInfo | string)?)
        local Tween = Animator.Tween(Instance, Properties, Info)
        if Tween then
            Tween.Completed:Wait()
        end
    end

    -- Press feedback through a UIScale child.
    function Animator.PressScale(Gui: GuiObject): UIScale
        local Scale = Gui:FindFirstChild("PressScale") :: UIScale?
        if not Scale then
            local NewScale = Instance.new("UIScale")
            NewScale.Name = "PressScale"
            NewScale.Parent = Gui
            Scale = NewScale
        end
        return Scale :: UIScale
    end

    function Animator.Press(Gui: GuiObject, Pressed: boolean, Amount: number?)
        Animator.Tween(Animator.PressScale(Gui), { Scale = if Pressed then (Amount or 0.96) else 1 }, if Pressed then "Fast" else "Spring")
    end

    -- Continuous rotation, returns a stop function.
    function Animator.Spin(Gui: GuiObject, Period: number?): () -> ()
        local Speed = 360 / (Period or 1)
        local Connection = RunService.RenderStepped:Connect(function(Delta)
            Gui.Rotation = (Gui.Rotation + Speed * Delta) % 360
        end)
        return function()
            Connection:Disconnect()
        end
    end

    return Animator
end

__MODULES["render/Create"] = function()
    --[[
        render/Create
        Instance factory. String / function values on theme-able properties are
        bound to the scheme through the registry, everything else is assigned.
        Array entries in the property table are parented as children.
    ]]

    local Theme = __require("theme/Theme")

    local Create = {}

    local Bindable = {
        BackgroundColor3 = true,
        TextColor3 = true,
        ImageColor3 = true,
        Color = true,
        PlaceholderColor3 = true,
        ScrollBarImageColor3 = true,
        TextStrokeColor3 = true,
        FontFace = true,
        BackgroundTransparency = true,
        ImageTransparency = true,
        TextTransparency = true,
        Transparency = true,
    }

    local TextDefaults = {
        BackgroundTransparency = 1,
        BorderSizePixel = 0,
        FontFace = "Font",
        TextColor3 = "FontColor",
        TextSize = 13,
        RichText = true,
    }

    local Templates = {
        Frame = { BorderSizePixel = 0 },
        CanvasGroup = { BorderSizePixel = 0 },
        ImageLabel = { BackgroundTransparency = 1, BorderSizePixel = 0 },
        ImageButton = { BackgroundTransparency = 1, BorderSizePixel = 0, AutoButtonColor = false },
        TextLabel = TextDefaults,
        TextButton = table.clone(TextDefaults),
        TextBox = table.clone(TextDefaults),
        ScrollingFrame = {
            BackgroundTransparency = 1,
            BorderSizePixel = 0,
            CanvasSize = UDim2.new(),
            AutomaticCanvasSize = Enum.AutomaticSize.Y,
            ScrollBarThickness = 3,
            ScrollBarImageColor3 = "FontColor",
            ScrollBarImageTransparency = 0.8,
            ScrollingDirection = Enum.ScrollingDirection.Y,
            ElasticBehavior = Enum.ElasticBehavior.Never,
        },
        UIListLayout = { SortOrder = Enum.SortOrder.LayoutOrder },
        UIGridLayout = { SortOrder = Enum.SortOrder.LayoutOrder },
        UIStroke = { ApplyStrokeMode = Enum.ApplyStrokeMode.Border },
    }
    Templates.TextButton.AutoButtonColor = false
    Templates.TextButton.Text = ""
    Templates.TextBox.ClearTextOnFocus = false
    Templates.TextBox.Text = ""
    Templates.TextBox.PlaceholderColor3 = function()
        local Color: Color3 = Theme.Get("FontColor")
        return Color:Lerp(Theme.Get("PanelColor"), 0.55)
    end

    function Create.Set(Instance: Instance, Property: string, Value: any)
        if Bindable[Property] and (typeof(Value) == "string" or typeof(Value) == "function") then
            Theme.Bind(Instance, Property, Value)
        else
            (Instance :: any)[Property] = Value
        end
    end

    function Create.New(ClassName: string, Properties: { [any]: any }?): any
        local Object = Instance.new(ClassName)
        local Props = Properties or {}

        local Template = Templates[ClassName]
        if Template then
            for Property, Value in Template do
                if Props[Property] == nil then
                    Create.Set(Object, Property, Value)
                end
            end
        end

        for Property, Value in Props do
            if typeof(Property) == "string" and Property ~= "Parent" then
                Create.Set(Object, Property, Value)
            end
        end

        for _, Child in ipairs(Props) do
            Child.Parent = Object
        end

        if Props.Parent then
            Object.Parent = Props.Parent
        end

        return Object
    end

    --// Decorators \\--
    function Create.Corner(Parent: Instance, Radius: number | string | nil): UICorner
        return Create.New("UICorner", {
            CornerRadius = if Radius == "full" then UDim.new(1, 0) else UDim.new(0, (Radius :: number?) or 8),
            Parent = Parent,
        })
    end

    function Create.Stroke(Parent: Instance, Color: any?, Transparency: any?, Thickness: number?): UIStroke
        return Create.New("UIStroke", {
            Color = Color or "OutlineColor",
            Transparency = Transparency or "StrokeTransparency",
            Thickness = Thickness or 1,
            Parent = Parent,
        })
    end

    function Create.Padding(Parent: Instance, Top: number, Right: number?, Bottom: number?, Left: number?): UIPadding
        local R = Right or Top
        return Create.New("UIPadding", {
            PaddingTop = UDim.new(0, Top),
            PaddingRight = UDim.new(0, R),
            PaddingBottom = UDim.new(0, Bottom or Top),
            PaddingLeft = UDim.new(0, Left or R),
            Parent = Parent,
        })
    end

    function Create.List(Parent: Instance, Direction: Enum.FillDirection?, Padding: number?, Extra: { [string]: any }?): UIListLayout
        local Props = Extra or {}
        Props.FillDirection = Direction or Enum.FillDirection.Vertical
        Props.Padding = UDim.new(0, Padding or 0)
        Props.Parent = Parent
        return Create.New("UIListLayout", Props)
    end

    return Create
end

__MODULES["render/Icons"] = function()
    --[[
        render/Icons
        Resolves icon names (lucide via an online module), asset ids, rbxthumb and
        rbxasset urls into image data. Falls back to a text glyph when the icon
        module is unavailable so core chrome is never blank.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")

    local Icons = {
        Module = nil,
    }

    local Fallbacks = {
        ["check"] = "✓",
        ["x"] = "✕",
        ["chevron-down"] = "⌄",
        ["chevron-up"] = "⌃",
        ["chevron-left"] = "‹",
        ["chevron-right"] = "›",
        ["search"] = "⌕",
        ["plus"] = "+",
        ["minus"] = "–",
        ["ellipsis"] = "•••",
        ["house"] = "⌂",
        ["copy"] = "⧉",
        ["maximize-2"] = "□",
        ["minimize-2"] = "▫",
        ["square"] = "□",
    }

    local function LoadModule()
        local HttpGet = (game :: any).HttpGet
        if typeof(HttpGet) ~= "function" or typeof(loadstring) ~= "function" then
            return
        end

        local Sources = {
            { Url = "https://raw.githubusercontent.com/notpoiu/Molto/refs/heads/main/source.lua", Provider = "lucide" },
            { Url = "https://raw.githubusercontent.com/notpoiu/lucide-roblox-direct/refs/heads/main/source.lua" },
        }

        for _, Source in Sources do
            local Ok, Module = pcall(function()
                return (loadstring(game:HttpGet(Source.Url)) :: any)()
            end)
            if Ok and typeof(Module) == "table" and typeof(Module.GetAsset) == "function" then
                if Source.Provider and typeof(Module.SetProvider) == "function" then
                    pcall(Module.SetProvider, Source.Provider)
                end
                Icons.Module = Module
                return
            end
        end
    end

    -- Loaded synchronously (like the original) so icons resolve on first use.
    LoadModule()

    local function IsAsset(Name: string): boolean
        return string.match(Name, "^rbxassetid://") ~= nil
            or string.match(Name, "^rbxasset://") ~= nil
            or string.match(Name, "^rbxthumb://") ~= nil
            or string.match(Name, "^rbxhttp://") ~= nil
            or string.match(Name, "^https?://") ~= nil
    end

    -- Returns icon data { Url, ImageRectOffset, ImageRectSize, IsImage } or nil.
    function Icons.Get(Name: any): { [string]: any }?
        if Name == nil or Name == "" then
            return nil
        end
        if typeof(Name) == "table" and Name.Url then
            return Name
        end
        if typeof(Name) == "number" or tonumber(Name) then
            return { Url = "rbxassetid://" .. tostring(Name), ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero, IsImage = true }
        end
        if typeof(Name) ~= "string" then
            return nil
        end
        if IsAsset(Name) then
            return { Url = Name, ImageRectOffset = Vector2.zero, ImageRectSize = Vector2.zero, IsImage = true }
        end

        local Module = Icons.Module
        if not Module then
            return nil
        end
        local Ok, Asset = pcall(Module.GetAsset, Name)
        if Ok and typeof(Asset) == "table" and Asset.Url then
            return {
                Url = Asset.Url,
                ImageRectOffset = Asset.ImageRectOffset or Vector2.zero,
                ImageRectSize = Asset.ImageRectSize or Vector2.zero,
                IsImage = false,
            }
        end
        return nil
    end

    -- True when the value refers to a picture (asset/thumbnail) rather than a glyph.
    function Icons.IsImage(Name: any): boolean
        local Data = Icons.Get(Name)
        return Data ~= nil and Data.IsImage == true
    end

    function Icons.Apply(Image: ImageLabel | ImageButton, Name: any)
        local Data = Icons.Get(Name)
        local Fallback = Image:FindFirstChild("Fallback") :: TextLabel?

        if Data then
            Image.Image = Data.Url
            Image.ImageRectOffset = Data.ImageRectOffset
            Image.ImageRectSize = Data.ImageRectSize
            if Fallback then
                Fallback.Visible = false
            end
            return
        end

        Image.Image = ""
        local Glyph = typeof(Name) == "string" and Fallbacks[Name] or nil
        if not Glyph then
            if Fallback then
                Fallback.Visible = false
            end
            return
        end

        if not Fallback then
            Fallback = Create.New("TextLabel", {
                Name = "Fallback",
                Size = UDim2.fromScale(1, 1),
                FontFace = "FontBold",
                TextScaled = true,
                TextColor3 = Image.ImageColor3,
                Parent = Image,
            })
            Image:GetPropertyChangedSignal("ImageColor3"):Connect(function()
                (Fallback :: TextLabel).TextColor3 = Image.ImageColor3
            end)
            Image:GetPropertyChangedSignal("ImageTransparency"):Connect(function()
                (Fallback :: TextLabel).TextTransparency = Image.ImageTransparency
            end)
        end
        local Label = Fallback :: TextLabel
        Label.Text = Glyph
        Label.TextTransparency = Image.ImageTransparency
        Label.Visible = true
    end

    function Icons.Create(Name: any, Properties: { [any]: any }?): ImageLabel
        local Props = Properties or {}
        if Props.ImageColor3 == nil then
            Props.ImageColor3 = "FontColor"
        end
        local Image = Create.New("ImageLabel", Props)
        Icons.Apply(Image, Name)
        return Image
    end

    --// Library compatibility \\--
    function Library:SetIconModule(Module: any)
        Icons.Module = Module
    end

    function Library:GetIcon(Name: string)
        return Icons.Get(Name)
    end

    function Library:GetCustomIcon(Name: string)
        return Icons.Get(Name)
    end

    return Icons
end

__MODULES["render/Primitives"] = function()
    --[[
        render/Primitives
        Terism Soft Pastel Bento building blocks:
          - Crisp white Bento cards with subtle hairline borders & large radii
          - Soft pastel gradient cards ("Lavender" | "Pink" | "Peach")
          - High-contrast jet-black / white pill buttons & circular icon buttons
          - Diffused airy drop shadows
    ]]

    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local Primitives = {}

    Primitives.Radius = {
        Window = 22,
        Panel = 18,
        Card = 16,
        Control = 11,
        Small = 8,
    }

    -- Delicate hairline border (replaces heavy glass rims)
    function Primitives.Rim(Parent: GuiObject, Strength: number?): UIStroke
        return New("UIStroke", {
            Color = "OutlineColor",
            Transparency = Strength or "StrokeTransparency",
            Thickness = 1,
            Parent = Parent,
        })
    end

    function Primitives.Sheen(_Parent: GuiObject, _Amount: number?): UIGradient?
        -- Bento surfaces stay clean & flat-matte unless pastel-tinted
        return nil
    end

    -- Applies a live-themed soft pastel gradient to a Bento card or progress fill
    function Primitives.ApplyPastel(Target: GuiObject, Tint: string, Cleanup: any?): UIGradient
        local KeyA = "Pastel" .. Tint .. "A"
        local KeyB = "Pastel" .. Tint .. "B"
        local Gradient = New("UIGradient", {
            Rotation = 135,
            Parent = Target,
        })
        local function Paint()
            local A: Color3 = Theme.Get(KeyA) or Theme.Get("PastelLavenderA")
            local B: Color3 = Theme.Get(KeyB) or Theme.Get("PastelLavenderB")
            Target.BackgroundColor3 = Color3.new(1, 1, 1)
            Gradient.Color = ColorSequence.new(A, B)
        end
        Paint()
        if Cleanup then
            Cleanup:Give(Theme.OnUpdate(Paint))
        else
            Theme.OnUpdate(Paint)
        end
        return Gradient
    end

    -- Crisp Bento card (named Glass for API compatibility with shared modules)
    function Primitives.Glass(Properties: { [any]: any }, Radius: number?): Frame
        local Props = Properties
        if Props.BackgroundColor3 == nil then
            Props.BackgroundColor3 = "PanelColor"
        end
        if Props.BackgroundTransparency == nil then
            Props.BackgroundTransparency = "PanelTransparency"
        end
        local ClassName = Props.ClassName or "Frame"
        Props.ClassName = nil
        local Frame = New(ClassName, Props)
        Create.Corner(Frame, Radius or Primitives.Radius.Panel)
        Primitives.Rim(Frame)
        return Frame
    end

    function Primitives.Shadow(Parent: GuiObject, Spread: number?, Transparency: number?): ImageLabel
        local Size = Spread or 48
        return New("ImageLabel", {
            Name = "Shadow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.new(0.5, 0, 0.5, 6),
            Size = UDim2.new(1, Size, 1, Size),
            Image = "rbxassetid://6015897843",
            ImageColor3 = Color3.fromRGB(30, 24, 42),
            ImageTransparency = Transparency or 0.78,
            ScaleType = Enum.ScaleType.Slice,
            SliceCenter = Rect.new(49, 49, 450, 450),
            ZIndex = 0,
            Parent = Parent,
        })
    end

    --[[
        IconButton { Icon, Size, IconSize, Parent, Round, Filled, Callback, LayoutOrder, Position, AnchorPoint }
        Crisp circular white/neutral button that turns jet-black when Active.
    ]]
    function Primitives.IconButton(Options: { [string]: any })
        local Size = Options.Size or 32
        local Filled = Options.Filled ~= false
        local Cleanup = Maid.new()

        local Button = New("TextButton", {
            Name = Options.Name or "IconButton",
            AnchorPoint = Options.AnchorPoint or Vector2.zero,
            Position = Options.Position or UDim2.new(),
            Size = UDim2.fromOffset(Size, Size),
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = if Filled then 0 else 1,
            LayoutOrder = Options.LayoutOrder or 0,
            ZIndex = Options.ZIndex or 1,
            Parent = Options.Parent,
        })
        Create.Corner(Button, if Options.Round == false then Primitives.Radius.Control else "full")
        local Stroke = if Filled then Create.Stroke(Button, "OutlineColor", "StrokeTransparency", 1) else nil

        local IconSize = Options.IconSize or math.floor(Size * 0.48)
        local Glyph = Icons.Create(Options.Icon, {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(IconSize, IconSize),
            ImageColor3 = "FontColor",
            ImageTransparency = 0.15,
            ZIndex = (Options.ZIndex or 1) + 1,
            Parent = Button,
        })

        local Object = {
            Button = Button,
            Icon = Glyph,
            Stroke = Stroke,
            Active = false,
            Maid = Cleanup,
        }

        local Hovered = false
        local function Paint()
            local Accent: Color3 = Theme.Get("AccentColor")
            local Panel: Color3 = Theme.Get("PanelColor")
            local Main: Color3 = Theme.Get("MainColor")
            local FontCol: Color3 = Theme.Get("FontColor")

            if Object.Active then
                Animator.Tween(Button, { BackgroundColor3 = Accent, BackgroundTransparency = 0 }, "Fast")
                Animator.Tween(Glyph, { ImageColor3 = Util.Contrast(Accent), ImageTransparency = 0 }, "Fast")
                if Stroke then
                    Animator.Tween(Stroke, { Color = Accent, Transparency = 0 }, "Fast")
                end
            elseif Filled then
                Animator.Tween(Button, {
                    BackgroundColor3 = if Hovered then Main else Panel,
                    BackgroundTransparency = 0,
                }, "Fast")
                Animator.Tween(Glyph, { ImageColor3 = FontCol, ImageTransparency = if Hovered then 0 else 0.18 }, "Fast")
                if Stroke then
                    Animator.Tween(Stroke, { Color = Theme.Get("OutlineColor"), Transparency = Theme.Get("StrokeTransparency") }, "Fast")
                end
            else
                Animator.Tween(Button, {
                    BackgroundColor3 = Main,
                    BackgroundTransparency = if Hovered then 0 else 1,
                }, "Fast")
                Animator.Tween(Glyph, { ImageColor3 = FontCol, ImageTransparency = if Hovered then 0 else 0.25 }, "Fast")
            end
        end

        Input.Track(Button, {
            Hover = function(Value)
                Hovered = Value
                Paint()
            end,
            Press = function(Value)
                Animator.Press(Button, Value, 0.9)
            end,
            Click = function()
                if Options.Callback then
                    Util.SafeCall(Options.Callback, Object)
                end
            end,
        }, Cleanup)
        Cleanup:Give(Theme.OnUpdate(Paint))
        Paint()

        function Object:SetIcon(Name: any)
            Icons.Apply(Glyph, Name)
        end

        function Object:SetActive(Value: boolean)
            Object.Active = Value == true
            Paint()
        end

        function Object:Destroy()
            Cleanup:Clean()
            Button:Destroy()
        end

        return Object
    end

    --[[
        PillButton { Text, Icon, Variant, Height, Width, Parent, Callback, LayoutOrder }
        Signature Terism pill button ("Join Now ->" jet-black primary or crisp white secondary).
    ]]
    function Primitives.PillButton(Options: { [string]: any })
        local Cleanup = Maid.new()
        local Height = Options.Height or 32

        local Button = New("TextButton", {
            AutomaticSize = if Options.Width then Enum.AutomaticSize.None else Enum.AutomaticSize.X,
            Size = UDim2.new(if Options.Width == "fill" then 1 else 0, if typeof(Options.Width) == "number" then Options.Width else 0, 0, Height),
            LayoutOrder = Options.LayoutOrder or 0,
            ZIndex = Options.ZIndex or 1,
            Parent = Options.Parent,
        })
        Create.Corner(Button, "full")
        Create.Padding(Button, 0, 15, 0, 15)
        local Stroke = Create.Stroke(Button)

        local Content = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(0, 1),
            ZIndex = Options.ZIndex or 1,
            Parent = Button,
        })
        Create.List(Content, Enum.FillDirection.Horizontal, 6, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
        })

        local Glyph = Icons.Create(Options.Icon, {
            Size = UDim2.fromOffset(14, 14),
            Visible = Options.Icon ~= nil,
            ZIndex = Options.ZIndex or 1,
            Parent = Content,
        })
        local Label = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromScale(0, 1),
            Text = Options.Text or "Button",
            FontFace = "FontSemi",
            TextSize = 12,
            LayoutOrder = 1,
            ZIndex = Options.ZIndex or 1,
            Parent = Content,
        })

        local Object = {
            Button = Button,
            Label = Label,
            Icon = Glyph,
            Variant = Options.Variant or "Primary",
            Disabled = false,
            Maid = Cleanup,
        }

        local Hovered = false
        local function Paint()
            local Variant = Object.Variant
            local Accent: Color3 = Theme.Get("AccentColor")
            local Fill: Color3 = Theme.Get("PanelColor")
            local Transparency = 0
            local Text: Color3 = Theme.Get("FontColor")
            local StrokeT: number = Theme.Get("StrokeTransparency")

            if Variant == "Primary" then
                Fill = Accent
                Text = Util.Contrast(Accent)
                StrokeT = 1
            elseif Variant == "Destructive" then
                Fill = Theme.Get("DestructiveColor")
                Text = Color3.new(1, 1, 1)
                StrokeT = 1
            elseif Variant == "Ghost" then
                Fill = Theme.Get("MainColor")
                Transparency = 1
                StrokeT = 1
            end

            if Hovered and not Object.Disabled then
                if Variant == "Ghost" then
                    Transparency = 0
                elseif Variant == "Primary" then
                    Fill = if Theme.Get("IsLight") then Util.Lighten(Fill, 0.1) else Util.Darken(Fill, 0.08)
                else
                    Fill = Theme.Get("MainColor")
                end
            end

            Animator.Tween(Button, { BackgroundColor3 = Fill, BackgroundTransparency = Transparency }, "Fast")
            Animator.Tween(Stroke, { Transparency = StrokeT }, "Fast")
            Animator.Tween(Label, { TextColor3 = Text, TextTransparency = if Object.Disabled then 0.55 else 0 }, "Fast")
            Animator.Tween(Glyph, { ImageColor3 = Text, ImageTransparency = if Object.Disabled then 0.55 else 0 }, "Fast")
        end

        Input.Track(Button, {
            Hover = function(Value)
                Hovered = Value
                Paint()
            end,
            Press = function(Value)
                if not Object.Disabled then
                    Animator.Press(Button, Value, 0.95)
                end
            end,
            Click = function()
                if not Object.Disabled and Options.Callback then
                    Util.SafeCall(Options.Callback, Object)
                end
            end,
        }, Cleanup)
        Cleanup:Give(Theme.OnUpdate(Paint))
        Paint()

        function Object:SetText(Text: string) Label.Text = Text end
        function Object:SetVariant(Variant: string) Object.Variant = Variant; Paint() end
        function Object:SetDisabled(Disabled: boolean) Object.Disabled = Disabled; Button.Active = not Disabled; Paint() end
        function Object:Destroy() Cleanup:Clean(); Button:Destroy() end

        return Object
    end

    return Primitives
end

__MODULES["render/Screen"] = function()
    --[[
        render/Screen
        Creates and mounts the root ScreenGui and its ordered Z-layers:
          Windows   (1)   - main window(s)
          Floats    (10)  - popped-out boxes, keybind menu, draggable widgets
          Popups    (20)  - dropdown menus, color pickers, context menus, settings popovers
          Dialogs   (30)  - modal dialogs
          Notify    (40)  - toast notifications
          Tooltips  (50)  - hover tooltips
          Cursor    (100) - custom cursor
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Theme = __require("theme/Theme")

    local New = Create.New

    local Screen = {}

    function Screen.ParentUI(Gui: Instance, SkipHidden: boolean?)
        if not SkipHidden then
            pcall(Services.protectgui, Gui)
        end

        local Ok = pcall(function()
            Gui.Parent = if SkipHidden then Services.CoreGui else Services.gethui()
        end)

        if not Ok or not Gui.Parent then
            Gui.Parent = Services.LocalPlayer:WaitForChild("PlayerGui")
        end
    end

    function Screen.SetAlwaysOnTop(Gui: ScreenGui, Enabled: boolean)
        if not Gui then
            return
        end
        pcall(function()
            if sethiddenproperty then
                sethiddenproperty(Gui, "OnTopOfCoreBlur", Enabled)
            elseif setscriptable then
                setscriptable(Gui, "OnTopOfCoreBlur", true);
                (Gui :: any).OnTopOfCoreBlur = Enabled
                setscriptable(Gui, "OnTopOfCoreBlur", false)
            end
        end)
    end

    local function MakeLayer(Name: string, ZIndex: number, Parent: Instance): Frame
        return New("Frame", {
            Name = Name,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = ZIndex,
            Active = false,
            Parent = Parent,
        })
    end

    function Screen.Init()
        if Library.ScreenGui then
            return Library.ScreenGui
        end

        local Gui = New("ScreenGui", {
            Name = "TerismUI",
            DisplayOrder = 998,
            ResetOnSpawn = false,
            IgnoreGuiInset = true,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        })
        Screen.ParentUI(Gui)

        -- Auto-prune destroyed instances from theme registry
        Gui.DescendantRemoving:Connect(function(Descendant)
            task.defer(function()
                if Descendant.Parent and Descendant:IsDescendantOf(Gui) then
                    return
                end
                Theme.Unbind(Descendant)
            end)
        end)

        local Modal = New("TextButton", {
            Name = "ModalBlocker",
            BackgroundTransparency = 1,
            Modal = false,
            Size = UDim2.fromOffset(0, 0),
            Text = "",
            ZIndex = -10,
            Parent = Gui,
        })

        local Layers = {
            Windows = MakeLayer("Windows", 1, Gui),
            Floats = MakeLayer("Floats", 10, Gui),
            Popups = MakeLayer("Popups", 20, Gui),
            Dialogs = MakeLayer("Dialogs", 30, Gui),
            Notify = MakeLayer("Notify", 40, Gui),
            Tooltips = MakeLayer("Tooltips", 50, Gui),
            Cursor = MakeLayer("Cursor", 100, Gui),
        }

        Library.ScreenGui = Gui
        Library.ModalElement = Modal
        Library.Layers = Layers
        Library.Floats = Layers.Floats
        Library.Overlay = Layers.Popups

        return Gui
    end

    function Screen.AddScale(Target: Instance, Offset: number?): UIScale
        local Scale = New("UIScale", {
            Scale = Library.DPIScale - (Offset or 0),
            Parent = Target,
        })
        table.insert(Library.Scales, { Instance = Scale, Offset = Offset or 0 })
        return Scale
    end

    function Screen.RemoveScale(Scale: UIScale)
        for Index = #Library.Scales, 1, -1 do
            if Library.Scales[Index].Instance == Scale then
                table.remove(Library.Scales, Index)
                break
            end
        end
    end

    function Library:SetDPIScale(Percent: number)
        local Factor = math.clamp(Percent / 100, 0.5, 2)
        Library.DPIScale = Factor
        for Index = #Library.Scales, 1, -1 do
            local Entry = Library.Scales[Index]
            if Entry.Instance and Entry.Instance.Parent then
                Entry.Instance.Scale = math.max(0.25, Factor - Entry.Offset)
            else
                table.remove(Library.Scales, Index)
            end
        end
    end

    return Screen
end

__MODULES["overlay/Popup"] = function()
    --[[
        overlay/Popup
        Stack-aware floating popup manager for dropdowns, color pickers, keypicker
        mode menus and settings popovers. Handles viewport clamping, anchor
        tracking, nested popups, outside-click dismissal, and glass entrance.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New
    local UserInputService = Services.UserInputService

    local Popup = {}

    local Stack: { any } = {}
    local GlobalBound = false

    local function Top(): any?
        return Stack[#Stack]
    end

    function Popup.Current(): any?
        return Top()
    end

    function Popup.CloseAll(Until: any?, Predicate: ((any) -> boolean)?)
        while #Stack > 0 do
            local Menu = Stack[#Stack]
            if Menu == Until then
                break
            end
            if Predicate and not Predicate(Menu) then
                break
            end
            Menu:Close()
        end
    end

    local function BindGlobalClose()
        if GlobalBound then
            return
        end
        GlobalBound = true

        local Conn = UserInputService.InputBegan:Connect(function(InputObj: InputObject)
            if Library.Unloaded or #Stack == 0 then
                return
            end
            if not Input.IsClick(InputObj, true) then
                return
            end

            local Point = Vector2.new(InputObj.Position.X, InputObj.Position.Y)
            Popup.CloseAll(nil, function(Menu)
                if Input.IsOver(Menu.Frame, Point) then
                    return false
                end
                if Menu.Anchor and Input.IsOver(Menu.Anchor, Point) then
                    return false
                end
                return true
            end)
        end)
        table.insert(Library.Signals, Conn)
    end

    --[[
        Popup.Create {
            Anchor: GuiObject,
            Size: UDim2 | () -> UDim2,
            Offset: Vector2 | () -> Vector2,
            Placement: "bottom" | "right" | "top" | "left",
            Scrollable: boolean?,
            AutoHeight: boolean?,
            Radius: number?,
            OnToggle: ((active: boolean) -> ())?,
        }
    ]]
    function Popup.Create(Options: { [string]: any })
        Screen.Init()
        BindGlobalClose()

        local Cleanup = Maid.new()
        local Anchor: GuiObject = Options.Anchor
        local Scrollable = Options.Scrollable == true
        local AutoHeight = Options.AutoHeight == true
        local Placement = Options.Placement or "bottom"
        local Radius = Options.Radius or Primitives.Radius.Card

        local Frame: GuiObject
        if Scrollable then
            Frame = New("ScrollingFrame", {
                Name = "PopupScroll",
                BackgroundColor3 = "PanelColor",
                BackgroundTransparency = 0,
                ClipsDescendants = true,
                Visible = false,
                AutomaticCanvasSize = Enum.AutomaticSize.None,
                AutomaticSize = if AutoHeight then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
                ScrollBarThickness = 3,
                ZIndex = 1,
                Parent = Library.Layers.Popups,
            })
        else
            Frame = New("Frame", {
                Name = "PopupFrame",
                BackgroundColor3 = "PanelColor",
                BackgroundTransparency = 0,
                ClipsDescendants = true,
                AutomaticSize = if AutoHeight then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
                Visible = false,
                ZIndex = 1,
                Parent = Library.Layers.Popups,
            })
        end

        Create.Corner(Frame, Radius)
        Primitives.Rim(Frame, 0.7)
        Primitives.Sheen(Frame, 0.12)
        local Scale = Screen.AddScale(Frame)

        local ListLayout = if Options.List then Create.List(Frame, Enum.FillDirection.Vertical, Options.Padding or 2) else nil

        local Menu = {
            Anchor = Anchor,
            Frame = Frame,
            Menu = Frame, -- alias for compatibility
            List = ListLayout,
            Active = false,
            Destroyed = false,
            Size = Options.Size or UDim2.fromOffset(180, 0),
            Offset = Options.Offset,
            Placement = Placement,
            OnToggle = Options.OnToggle,
            ParentPopup = nil,
            _TrackMaid = Maid.new(),
            Maid = Cleanup,
        }

        local function ResolveSize(): UDim2
            if typeof(Menu.Size) == "function" then
                return Menu.Size()
            end
            return Menu.Size
        end

        local function PositionFrame()
            if not Anchor or not Anchor.Parent then
                return
            end
            local ScaleFactor = Library.DPIScale
            local AnchorPos = Anchor.AbsolutePosition
            local AnchorSize = Anchor.AbsoluteSize
            local Inset = Services.GuiService:GetGuiInset()

            local Viewport = if Services.Workspace.CurrentCamera
                then Services.Workspace.CurrentCamera.ViewportSize
                else Vector2.new(1920, 1080)

            local Extra = if typeof(Menu.Offset) == "function"
                then Menu.Offset()
                elseif typeof(Menu.Offset) == "Vector2" then Menu.Offset
                else Vector2.zero

            local X, Y
            if Menu.Placement == "right" then
                X = AnchorPos.X + AnchorSize.X + 6 + Extra.X
                Y = AnchorPos.Y + Inset.Y + Extra.Y
            elseif Menu.Placement == "left" then
                X = AnchorPos.X - Frame.AbsoluteSize.X - 6 + Extra.X
                Y = AnchorPos.Y + Inset.Y + Extra.Y
            elseif Menu.Placement == "top" then
                X = AnchorPos.X + Extra.X
                Y = AnchorPos.Y + Inset.Y - Frame.AbsoluteSize.Y - 6 + Extra.Y
            else
                X = AnchorPos.X + Extra.X
                Y = AnchorPos.Y + Inset.Y + AnchorSize.Y + 6 + Extra.Y
            end

            local FrameW = math.max(Frame.AbsoluteSize.X, ResolveSize().X.Offset * ScaleFactor)
            local FrameH = math.max(Frame.AbsoluteSize.Y, ResolveSize().Y.Offset * ScaleFactor)
            local Margin = 8

            -- Flip vertically if overflowing bottom
            if Menu.Placement == "bottom" and Y + FrameH > Viewport.Y - Margin then
                local AboveY = AnchorPos.Y + Inset.Y - FrameH - 6
                if AboveY >= Margin then
                    Y = AboveY
                end
            end
            -- Flip horizontally if overflowing right
            if Menu.Placement == "right" and X + FrameW > Viewport.X - Margin then
                local LeftX = AnchorPos.X - FrameW - 6
                if LeftX >= Margin then
                    X = LeftX
                end
            end

            X = math.clamp(X, Margin, math.max(Margin, Viewport.X - FrameW - Margin))
            Y = math.clamp(Y, Margin, math.max(Margin, Viewport.Y - FrameH - Margin))

            Frame.Position = UDim2.fromOffset(math.floor(X), math.floor(Y))
        end

        function Menu:Reposition()
            PositionFrame()
        end

        function Menu:SetSize(NewSize: UDim2 | () -> UDim2)
            Menu.Size = NewSize
            local Target = ResolveSize()
            if AutoHeight then
                Frame.Size = UDim2.new(Target.X.Scale, Target.X.Offset, 0, 0)
            else
                Frame.Size = Target
            end
            if Menu.Active then
                PositionFrame()
            end
        end

        function Menu:Open()
            if Menu.Destroyed or Menu.Active then
                return
            end

            -- Find if anchor is inside an already open popup (nested)
            local NestedParent = nil
            for Index = #Stack, 1, -1 do
                local Existing = Stack[Index]
                if Anchor and Anchor:IsDescendantOf(Existing.Frame) then
                    NestedParent = Existing
                    break
                end
            end

            Popup.CloseAll(NestedParent)

            Menu.ParentPopup = NestedParent
            Menu.Active = true
            table.insert(Stack, Menu)

            Frame.ZIndex = if NestedParent then NestedParent.Frame.ZIndex + 5 else 1
            local Target = ResolveSize()
            Frame.Size = if AutoHeight then UDim2.new(Target.X.Scale, Target.X.Offset, 0, 0) else Target
            Frame.Visible = true
            PositionFrame()

            if Library.Animations.Enabled then
                local AnimScale = Scale.Scale
                Scale.Scale = AnimScale * 0.94
                Animator.Tween(Scale, { Scale = AnimScale }, "Fast")
            end

            Menu._TrackMaid:Clean()
            if Anchor then
                Menu._TrackMaid:Connect(Anchor:GetPropertyChangedSignal("AbsolutePosition"), PositionFrame)
                Menu._TrackMaid:Connect(Anchor:GetPropertyChangedSignal("AbsoluteSize"), PositionFrame)
                Menu._TrackMaid:Connect(Anchor.AncestryChanged, function()
                    if not Anchor:IsDescendantOf(game) then
                        Menu:Close()
                    end
                end)
            end

            if Menu.OnToggle then
                Util.SafeCall(Menu.OnToggle, true)
            end
        end

        function Menu:Close()
            if not Menu.Active then
                return
            end

            -- Close any children opened on top of us first
            local Idx = table.find(Stack, Menu)
            if Idx then
                while #Stack > Idx do
                    Stack[#Stack]:Close()
                end
                table.remove(Stack, Idx)
            end

            Menu.Active = false
            Menu.ParentPopup = nil
            Menu._TrackMaid:Clean()
            Frame.Visible = false

            if Menu.OnToggle then
                Util.SafeCall(Menu.OnToggle, false)
            end
        end

        function Menu:Toggle()
            if Menu.Active then
                Menu:Close()
            else
                Menu:Open()
            end
        end

        function Menu:Destroy()
            if Menu.Destroyed then
                return
            end
            Menu.Destroyed = true
            Menu:Close()
            Menu._TrackMaid:Clean()
            Cleanup:Clean()
            Screen.RemoveScale(Scale)
            Frame:Destroy()
        end

        return Menu
    end

    return Popup
end

__MODULES["overlay/Tooltip"] = function()
    --[[
        overlay/Tooltip
        Shared frosted-glass hover tooltip with viewport clamping and smooth fade.
        Supports separate text for normal and disabled states.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Theme = __require("theme/Theme")
    local Maid = __require("core/Maid")

    local New = Create.New
    local RunService = Services.RunService

    local Tooltip = {}

    local Bubble: Frame?
    local Label: TextLabel?
    local ActiveTarget: GuiObject?
    local RenderConn: RBXScriptConnection?

    local function EnsureBubble()
        if Bubble then
            return
        end
        Screen.Init()

        Bubble = Primitives.Glass({
            Name = "Tooltip",
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0.08,
            Size = UDim2.fromOffset(0, 0),
            Visible = false,
            ZIndex = 2,
            Parent = Library.Layers.Tooltips,
        }, Primitives.Radius.Small)

        Screen.AddScale(Bubble :: Frame)
        Create.Padding(Bubble :: Frame, 5, 9, 5, 9)

        Label = New("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            Text = "",
            TextSize = 12,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            TextYAlignment = Enum.TextYAlignment.Center,
            ZIndex = 3,
            Parent = Bubble,
        })
    end

    local function PositionAtMouse()
        if not Bubble or not Bubble.Visible then
            return
        end
        local MousePos = Services.UserInputService:GetMouseLocation()
        local Viewport = if Services.Workspace.CurrentCamera
            then Services.Workspace.CurrentCamera.ViewportSize
            else Vector2.new(1920, 1080)

        local OffsetX = if Library.ShowCustomCursor then 12 else 16
        local OffsetY = if Library.ShowCustomCursor then 12 else 14
        local Size = Bubble.AbsoluteSize

        local X = MousePos.X + OffsetX
        local Y = MousePos.Y + OffsetY
        if X + Size.X > Viewport.X - 8 then
            X = MousePos.X - Size.X - 10
        end
        if Y + Size.Y > Viewport.Y - 8 then
            Y = MousePos.Y - Size.Y - 10
        end

        Bubble.Position = UDim2.fromOffset(math.max(6, math.floor(X)), math.max(6, math.floor(Y)))
    end

    function Tooltip.Hide()
        ActiveTarget = nil
        if RenderConn then
            RenderConn:Disconnect()
            RenderConn = nil
        end
        if Bubble then
            Bubble.Visible = false
        end
    end

    function Tooltip.Show(Target: GuiObject, Text: string)
        EnsureBubble()
        if not Bubble or not Label then
            return
        end

        ActiveTarget = Target
        Label.Text = Text

        local Font: Font = Theme.Get("Font")
        local Bounds = Util.TextBounds(Text, Font, 12, 260)
        Bubble.Size = UDim2.fromOffset(math.ceil(Bounds.X) + 18, math.ceil(Bounds.Y) + 10)
        Bubble.Visible = true
        PositionAtMouse()

        if Library.Animations.Enabled then
            Label.TextTransparency = 0.6
            Animator.Tween(Label, { TextTransparency = 0 }, "Fast")
        end

        if RenderConn then
            RenderConn:Disconnect()
        end
        RenderConn = RunService.RenderStepped:Connect(function()
            if Library.Unloaded or not Target.Parent or not Input.IsVisible(Target) or not Input.IsOver(Target, Input.MousePosition()) then
                Tooltip.Hide()
                return
            end
            PositionAtMouse()
        end)
    end

    function Tooltip.Attach(Target: GuiObject, Text: string?, DisabledText: string?)
        local Cleanup = Maid.new()
        local Handle = {
            Text = Text,
            DisabledText = DisabledText,
            Disabled = false,
            Destroyed = false,
        }

        local function Resolve(): string?
            local Str = if Handle.Disabled then Handle.DisabledText else Handle.Text
            if typeof(Str) == "string" and Str ~= "" then
                return Str
            end
            return nil
        end

        Cleanup:Connect(Target.MouseEnter, function()
            if Handle.Destroyed or Library.ActiveDialog then
                return
            end
            local Str = Resolve()
            if Str then
                Tooltip.Show(Target, Str)
            end
        end)

        Cleanup:Connect(Target.MouseLeave, function()
            if ActiveTarget == Target then
                Tooltip.Hide()
            end
        end)

        function Handle:SetText(NewText: string?, NewDisabled: string?)
            Handle.Text = NewText
            if NewDisabled ~= nil then
                Handle.DisabledText = NewDisabled
            end
            if ActiveTarget == Target then
                local Str = Resolve()
                if Str then
                    Tooltip.Show(Target, Str)
                else
                    Tooltip.Hide()
                end
            end
        end

        function Handle:Destroy()
            if Handle.Destroyed then
                return
            end
            Handle.Destroyed = true
            if ActiveTarget == Target then
                Tooltip.Hide()
            end
            Cleanup:Clean()
        end

        return Handle
    end

    function Library:AddTooltip(InfoStr: string?, DisabledInfoStr: string?, HoverInstance: GuiObject)
        return Tooltip.Attach(HoverInstance, InfoStr, DisabledInfoStr)
    end

    return Tooltip
end

__MODULES["overlay/Cursor"] = function()
    --[[
        overlay/Cursor
        Optional custom crosshair / icon cursor while the window is open on desktop.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Screen = __require("render/Screen")

    local New = Create.New
    local RunService = Services.RunService
    local UserInputService = Services.UserInputService

    local Cursor = {}

    local Root: Frame?
    local Cross: Frame?
    local InnerLines: { Frame } = {}
    local CustomImage: ImageLabel?
    local BindingName = "LucentCursor_" .. tostring(math.random(10000, 99999))
    local Active = false
    local SavedMouseIcon = true

    local function Ensure()
        if Root then
            return
        end
        Screen.Init()

        Root = New("Frame", {
            Name = "Cursor",
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(1, 1),
            Visible = false,
            ZIndex = 10,
            Parent = Library.Layers.Cursor,
        })

        Cross = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(13, 13),
            Parent = Root,
        })

        -- Horizontal & vertical outer + inner strokes
        New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = "DarkColor",
            BackgroundTransparency = 0.25,
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, 0, 0, 3),
            ZIndex = 1,
            Parent = Cross,
        })
        table.insert(InnerLines, New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = "WhiteColor",
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(1, -2, 0, 1),
            ZIndex = 2,
            Parent = Cross,
        }))

        New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = "DarkColor",
            BackgroundTransparency = 0.25,
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(0, 3, 1, 0),
            ZIndex = 1,
            Parent = Cross,
        })
        table.insert(InnerLines, New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = "WhiteColor",
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.new(0, 1, 1, -2),
            ZIndex = 2,
            Parent = Cross,
        }))

        CustomImage = Icons.Create(nil, {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(20, 20),
            ImageColor3 = Color3.new(1, 1, 1),
            Visible = false,
            ZIndex = 3,
            Parent = Root,
        })
    end

    function Cursor.SetEnabled(Enabled: boolean)
        if Library.IsMobile then
            return
        end
        Ensure()

        if Enabled and not Active then
            Active = true
            SavedMouseIcon = UserInputService.MouseIconEnabled
            pcall(RunService.UnbindFromRenderStep, RunService, BindingName)
            RunService:BindToRenderStep(BindingName, Enum.RenderPriority.Last.Value, function()
                if Library.Unloaded or not Active then
                    Cursor.SetEnabled(false)
                    return
                end
                local Show = Library.ShowCustomCursor == true
                UserInputService.MouseIconEnabled = not Show
                if Root then
                    local Pos = UserInputService:GetMouseLocation()
                    Root.Position = UDim2.fromOffset(Pos.X, Pos.Y)
                    Root.Visible = Show
                end
            end)
        elseif not Enabled and Active then
            Active = false
            pcall(RunService.UnbindFromRenderStep, RunService, BindingName)
            UserInputService.MouseIconEnabled = SavedMouseIcon
            if Root then
                Root.Visible = false
            end
        end
    end

    --// Public Cursor API \\--
    Library.Cursor = {}

    function Library.Cursor:ChangeCrossColor(Color: Color3)
        Ensure()
        for _, Line in InnerLines do
            Line.BackgroundColor3 = Color
        end
    end

    function Library.Cursor:ResetCross()
        Ensure()
        for _, Line in InnerLines do
            Create.Set(Line, "BackgroundColor3", "WhiteColor")
        end
    end

    function Library.Cursor:ChangeIcon(Icon: any)
        Ensure()
        if not Icon or Icon == "" then
            self:ResetIcon()
            return
        end
        if Cross and CustomImage then
            Cross.Visible = false
            Icons.Apply(CustomImage, Icon)
            CustomImage.Visible = true
        end
    end

    function Library.Cursor:ChangeIconColor(Color: Color3)
        Ensure()
        if CustomImage then
            CustomImage.ImageColor3 = Color
        end
    end

    function Library.Cursor:ChangeIconSize(Size: UDim2)
        Ensure()
        if CustomImage then
            CustomImage.Size = Size
        end
    end

    function Library.Cursor:ResetIcon()
        Ensure()
        if Cross and CustomImage then
            Cross.Visible = true
            CustomImage.Visible = false
            CustomImage.Size = UDim2.fromOffset(20, 20)
            CustomImage.ImageColor3 = Color3.new(1, 1, 1)
        end
    end

    function Library.Cursor:ResetCursor()
        self:ResetCross()
        self:ResetIcon()
    end

    return Cursor
end

__MODULES["overlay/Notify"] = function()
    --[[
        overlay/Notify
        Frosted-glass toast notifications modeled on the floating mini-cards in the
        visual reference. Supports all 4 screen corners, timed countdown bar, step
        progress, instance-bound lifetimes, persistent toasts, close buttons, icons
        and sound cues.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Animator = __require("anim/Animator")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New
    local SoundService = Services.SoundService

    local Notify = {}

    local Area: Frame?
    local Order: { any } = {}

    local function ParseSide(): (boolean, boolean)
        local Side = string.lower(tostring(Library.NotifySide or "Right"))
        return string.find(Side, "left") ~= nil, string.find(Side, "bottom") ~= nil
    end

    local function EnsureArea()
        if Area then
            return
        end
        Screen.Init()

        local IsLeft, IsBottom = ParseSide()
        Area = New("Frame", {
            Name = "Notifications",
            AnchorPoint = Vector2.new(if IsLeft then 0 else 1, if IsBottom then 1 else 0),
            BackgroundTransparency = 1,
            Position = UDim2.new(if IsLeft then 0 else 1, if IsLeft then 14 else -14, if IsBottom then 1 else 0, if IsBottom then -14 else 14),
            Size = UDim2.new(0, 320, 1, -28),
            ZIndex = 1,
            Parent = Library.Layers.Notify,
        })
        Screen.AddScale(Area :: Frame)
    end

    local function Reflow(Snap: boolean?)
        local IsLeft, IsBottom = ParseSide()
        local XScale = if IsLeft then 0 else 1
        local YScale = if IsBottom then 1 else 0
        local Sign = if IsBottom then -1 else 1
        local OffsetY = 0

        for _, Toast in Order do
            local Wrapper: Frame = Toast._Wrapper
            if not Wrapper or not Wrapper.Parent then
                continue
            end
            local Target = UDim2.new(XScale, 0, YScale, OffsetY * Sign)
            if Snap or not Toast._Positioned then
                Wrapper.Position = Target
                Toast._Positioned = true
            else
                Animator.Tween(Wrapper, { Position = Target }, "Normal")
            end
            local Height = Wrapper.AbsoluteSize.Y / Library.DPIScale
            OffsetY += math.max(Height, 44) + 10
        end
    end

    function Library:SetNotifySide(Side: string)
        Library.NotifySide = Side
        EnsureArea()
        if not Area then
            return
        end

        local IsLeft, IsBottom = ParseSide()
        local Anchor = Vector2.new(if IsLeft then 0 else 1, if IsBottom then 1 else 0)
        Area.AnchorPoint = Anchor
        Area.Position = UDim2.new(Anchor.X, if IsLeft then 14 else -14, Anchor.Y, if IsBottom then -14 else 14)

        for _, Toast in Order do
            if Toast._Wrapper and Toast._Wrapper.Parent then
                Toast._Wrapper.AnchorPoint = Anchor
            end
        end
        Reflow(true)
    end

    function Library:Notify(...: any)
        EnsureArea()

        local First = select(1, ...)
        local Info: { [string]: any }
        if typeof(First) == "table" then
            Info = {
                Title = if First.Title ~= nil then tostring(First.Title) else nil,
                TitleColor = First.TitleColor,
                Description = if First.Description ~= nil then tostring(First.Description) else nil,
                DescriptionColor = First.DescriptionColor,
                Time = First.Time or 5,
                SoundId = First.SoundId,
                Volume = tonumber(First.Volume) or 1,
                Steps = First.Steps,
                Persist = First.Persist == true,
                Callback = if typeof(First.Callback) == "function" then First.Callback else nil,
                Closable = First.Closable == true,
                Icon = First.Icon,
                BigIcon = First.BigIcon,
                IconColor = First.IconColor,
            }
        else
            Info = {
                Description = tostring(First),
                Time = select(2, ...) or 5,
                SoundId = select(3, ...),
                Volume = tonumber(select(4, ...)) or 1,
            }
        end

        local Cleanup = Maid.new()
        local IsLeft, IsBottom = ParseSide()
        local Anchor = Vector2.new(if IsLeft then 0 else 1, if IsBottom then 1 else 0)

        local Wrapper = New("Frame", {
            Name = "ToastSlot",
            AnchorPoint = Anchor,
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(300, 0),
            Parent = Area,
        })

        local Card = Primitives.Glass({
            Name = "ToastCard",
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Position = UDim2.new(if IsLeft then -1 else 1, if IsLeft then -20 else 20, 0, 0),
            Size = UDim2.new(1, 0, 0, 0),
            ClipsDescendants = true,
            ZIndex = 2,
            Parent = Wrapper,
        }, Primitives.Radius.Card)

        local Body = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            ZIndex = 3,
            Parent = Card,
        })
        Create.Padding(Body, 11, 13, 11, 13)
        Create.List(Body, Enum.FillDirection.Vertical, 8)

        local TopRow = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 0),
            ZIndex = 3,
            Parent = Body,
        })
        Create.List(TopRow, Enum.FillDirection.Horizontal, 10, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        if Info.BigIcon then
            local Thumb = New("Frame", {
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = 0.3,
                Size = UDim2.fromOffset(36, 36),
                ClipsDescendants = true,
                LayoutOrder = 0,
                ZIndex = 3,
                Parent = TopRow,
            })
            Create.Corner(Thumb, Primitives.Radius.Control)
            Icons.Create(Info.BigIcon, {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = if Icons.IsImage(Info.BigIcon) then UDim2.fromScale(1, 1) else UDim2.fromOffset(20, 20),
                ImageColor3 = Info.IconColor or (if Icons.IsImage(Info.BigIcon) then Color3.new(1, 1, 1) else "AccentColor"),
                ScaleType = Enum.ScaleType.Crop,
                ZIndex = 4,
                Parent = Thumb,
            })
        end

        local TextCol = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, (if Info.BigIcon then -46 else 0) - (if Info.Closable then 24 else 0), 0, 0),
            LayoutOrder = 1,
            ZIndex = 3,
            Parent = TopRow,
        })
        Create.List(TextCol, Enum.FillDirection.Vertical, 3)

        local TitleLabel: TextLabel?
        if Info.Title then
            local TitleRow = New("Frame", {
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 0),
                ZIndex = 3,
                Parent = TextCol,
            })
            Create.List(TitleRow, Enum.FillDirection.Horizontal, 6, {
                VerticalAlignment = Enum.VerticalAlignment.Center,
            })

            if Info.Icon then
                Icons.Create(Info.Icon, {
                    Size = UDim2.fromOffset(14, 14),
                    ImageColor3 = Info.IconColor or "AccentColor",
                    ZIndex = 4,
                    Parent = TitleRow,
                })
            end

            TitleLabel = New("TextLabel", {
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.new(1, if Info.Icon then -20 else 0, 0, 0),
                Text = Info.Title,
                FontFace = "FontBold",
                TextColor3 = Info.TitleColor or "FontColor",
                TextSize = 13,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 4,
                Parent = TitleRow,
            })
        end

        local DescLabel: TextLabel?
        if Info.Description then
            DescLabel = New("TextLabel", {
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.new(1, 0, 0, 0),
                Text = Info.Description,
                FontFace = "FontRegular",
                TextColor3 = Info.DescriptionColor or "FontColor",
                TextTransparency = if Info.DescriptionColor then 0 else 0.25,
                TextSize = 12,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 4,
                Parent = TextCol,
            })
        end

        local ShowBar = (not Info.Persist and typeof(Info.Time) ~= "Instance") or typeof(Info.Steps) == "number"
        local BarTrack = New("Frame", {
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = 0.35,
            Size = UDim2.new(1, 0, 0, 3),
            Visible = ShowBar,
            LayoutOrder = 2,
            ZIndex = 3,
            Parent = Body,
        })
        Create.Corner(BarTrack, "full")

        local BarFill = New("Frame", {
            BackgroundColor3 = "AccentColor",
            Size = UDim2.fromScale(if typeof(Info.Steps) == "number" then 0 else 1, 1),
            ZIndex = 4,
            Parent = BarTrack,
        })
        Create.Corner(BarFill, "full")

        local Toast = {
            _Wrapper = Wrapper,
            _Positioned = false,
            Holder = Card,
            Destroyed = false,
            Steps = Info.Steps,
            Maid = Cleanup,
        }

        if Info.Closable then
            local CloseBtn = Primitives.IconButton({
                Icon = "x",
                Size = 20,
                IconSize = 11,
                Filled = false,
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.new(1, -8, 0, 8),
                ZIndex = 5,
                Parent = Card,
                Callback = function()
                    Toast:Destroy("user")
                end,
            })
            Cleanup:Give(CloseBtn)
        end

        function Toast:Resize()
            Reflow(true)
        end

        function Toast:ChangeTitle(Text: string)
            if TitleLabel then
                TitleLabel.Text = tostring(Text)
                task.defer(Reflow, false)
            end
        end

        function Toast:ChangeDescription(Text: string)
            if DescLabel then
                DescLabel.Text = tostring(Text)
                task.defer(Reflow, false)
            end
        end

        function Toast:ChangeStep(Step: number)
            if typeof(Toast.Steps) == "number" and Toast.Steps > 0 then
                local Ratio = math.clamp((Step or 0) / Toast.Steps, 0, 1)
                Animator.Tween(BarFill, { Size = UDim2.fromScale(Ratio, 1) }, "Fast")
            end
        end

        function Toast:Destroy(Reason: string?)
            if Toast.Destroyed then
                return
            end
            Toast.Destroyed = true

            local Idx = table.find(Order, Toast)
            if Idx then
                table.remove(Order, Idx)
            end
            Library.Notifications[Wrapper] = nil

            if Info.Callback then
                Util.SafeCall(Info.Callback, Reason or "script")
            end

            Reflow(false)

            local Left = ParseSide()
            Animator.Tween(Card, { Position = UDim2.new(if Left then -1 else 1, if Left then -20 else 20, 0, 0) }, "Normal")
            task.delay(0.24, function()
                Cleanup:Clean()
                Wrapper:Destroy()
            end)
        end

        -- Optional sound cue
        if Info.SoundId then
            local SoundId = if typeof(Info.SoundId) == "number" then ("rbxassetid://" .. tostring(Info.SoundId)) else tostring(Info.SoundId)
            local Sound = New("Sound", {
                SoundId = SoundId,
                Volume = Info.Volume,
                PlayOnRemove = true,
                Parent = SoundService,
            })
            Sound:Destroy()
        end

        table.insert(Order, Toast)
        Library.Notifications[Wrapper] = Toast

        Cleanup:Connect(Wrapper:GetPropertyChangedSignal("AbsoluteSize"), function()
            Reflow(false)
        end)

        Reflow(true)
        Animator.Tween(Card, { Position = UDim2.fromOffset(0, 0) }, "Smooth")

        -- Lifetime handling
        if not Info.Persist then
            if typeof(Info.Time) == "Instance" then
                Cleanup:Connect((Info.Time :: Instance).Destroying, function()
                    Toast:Destroy("instance")
                end)
            elseif typeof(Info.Time) == "number" and Info.Time > 0 then
                if typeof(Info.Steps) ~= "number" then
                    Animator.Tween(BarFill, { Size = UDim2.fromScale(0, 1) }, TweenInfo.new(Info.Time, Enum.EasingStyle.Linear))
                end
                task.delay(Info.Time, function()
                    if not Toast.Destroyed then
                        Toast:Destroy("timer")
                    end
                end)
            end
        end

        return Toast
    end

    function Notify.ClearAll()
        for Index = #Order, 1, -1 do
            Order[Index]:Destroy("unload")
        end
    end

    return Notify
end

__MODULES["overlay/Dialog"] = function()
    --[[
        overlay/Dialog
        Modal frosted-glass dialog with dimmed backdrop, optional custom element
        body (via BaseContainer metatable), and action footer buttons with
        variants and optional countdown wait-timers.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Animator = __require("anim/Animator")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local Dialog = {}
    Dialog.ContainerMeta = nil -- assigned by containers/BaseContainer

    local DefaultDialog = {
        Title = "Dialog",
        Description = "",
        Icon = nil,
        TitleColor = nil,
        DescriptionColor = nil,
        AutoDismiss = true,
        OutsideClickDismiss = true,
        FooterButtons = {},
    }

    function Dialog.Create(Idx: any, Info: { [string]: any }?)
        Screen.Init()
        local Config = Util.Validate(Info, DefaultDialog)
        local Cleanup = Maid.new()

        local Backdrop = New("TextButton", {
            Name = "DialogBackdrop",
            BackgroundColor3 = "DarkColor",
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            AutoButtonColor = false,
            ZIndex = 1,
            Parent = Library.Layers.Dialogs,
        })
        Animator.Tween(Backdrop, { BackgroundTransparency = 0.45 }, "Normal")

        local Card = Primitives.Glass({
            Name = "DialogCard",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(400, 0),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            ZIndex = 2,
            Parent = Backdrop,
        }, Primitives.Radius.Window)

        local CardScale = Screen.AddScale(Card)
        if Library.Animations.Enabled then
            local Base = CardScale.Scale
            CardScale.Scale = Base * 0.92
            Animator.Tween(CardScale, { Scale = Base }, "Spring")
        end

        local Inner = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            ZIndex = 3,
            Parent = Card,
        })
        Create.Padding(Inner, 18, 20, 18, 20)
        Create.List(Inner, Enum.FillDirection.Vertical, 12)

        -- Header
        local Header = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            LayoutOrder = 1,
            ZIndex = 3,
            Parent = Inner,
        })
        Create.List(Header, Enum.FillDirection.Vertical, 6)

        local TitleRow = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            ZIndex = 3,
            Parent = Header,
        })
        Create.List(TitleRow, Enum.FillDirection.Horizontal, 8, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        if Config.Icon then
            Icons.Create(Config.Icon, {
                Size = UDim2.fromOffset(18, 18),
                ImageColor3 = Config.TitleColor or "AccentColor",
                ZIndex = 4,
                Parent = TitleRow,
            })
        end

        local TitleLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.new(1, if Config.Icon then -26 else 0, 0, 0),
            Text = Config.Title,
            FontFace = "FontBold",
            TextColor3 = Config.TitleColor or "FontColor",
            TextSize = 16,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 4,
            Parent = TitleRow,
        })

        local DescLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = Config.Description or "",
            FontFace = "FontRegular",
            TextColor3 = Config.DescriptionColor or "FontColor",
            TextTransparency = if Config.DescriptionColor then 0 else 0.25,
            TextSize = 13,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = Config.Description ~= nil and Config.Description ~= "",
            ZIndex = 4,
            Parent = Header,
        })

        -- Body for child elements
        local Body = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            Visible = false,
            LayoutOrder = 2,
            ZIndex = 3,
            Parent = Inner,
        })
        Create.List(Body, Enum.FillDirection.Vertical, 8)

        local Divider = New("Frame", {
            BackgroundColor3 = "OutlineColor",
            BackgroundTransparency = 0.55,
            Size = UDim2.new(1, 0, 0, 1),
            Visible = false,
            LayoutOrder = 3,
            ZIndex = 3,
            Parent = Inner,
        })

        local Footer = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            Visible = false,
            LayoutOrder = 4,
            ZIndex = 3,
            Parent = Inner,
        })
        Create.List(Footer, Enum.FillDirection.Horizontal, 8, {
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Wraps = true,
        })

        local FooterMap: { [any]: any } = {}

        local Handle = {
            Idx = Idx,
            Destroyed = false,
            Elements = {},
            DependencyBoxes = {},
            Container = Body,
            Holder = Card,
            OutsideClickDismiss = Config.OutsideClickDismiss,
            Maid = Cleanup,
        }

        function Handle:Resize()
            Body.Visible = #Handle.Elements > 0
            local HasButtons = next(FooterMap) ~= nil
            Footer.Visible = HasButtons
            Divider.Visible = HasButtons
        end

        function Handle:SetTitle(Text: string)
            TitleLabel.Text = tostring(Text)
        end

        function Handle:SetDescription(Text: string)
            DescLabel.Text = tostring(Text)
            DescLabel.Visible = Text ~= ""
        end

        function Handle:RemoveFooterButton(ButtonIdx: any)
            local Existing = FooterMap[ButtonIdx]
            if Existing then
                Existing:Destroy()
                FooterMap[ButtonIdx] = nil
                Handle:Resize()
            end
        end

        function Handle:SetButtonDisabled(ButtonIdx: any, Disabled: boolean)
            local Existing = FooterMap[ButtonIdx]
            if Existing then
                Existing:SetDisabled(Disabled)
            end
        end

        function Handle:SetButtonOrder(ButtonIdx: any, Order: number)
            local Existing = FooterMap[ButtonIdx]
            if Existing and Existing.Button then
                Existing.Button.LayoutOrder = Order
            end
        end

        function Handle:AddFooterButton(ButtonIdx: any, ButtonInfo: { [string]: any })
            Handle:RemoveFooterButton(ButtonIdx)
            local WaitTime = tonumber(ButtonInfo.WaitTime) or 0

            local Btn = Primitives.PillButton({
                Text = ButtonInfo.Title or tostring(ButtonIdx),
                Icon = ButtonInfo.Icon,
                Variant = ButtonInfo.Variant or "Primary",
                Height = 30,
                LayoutOrder = ButtonInfo.Order or 0,
                ZIndex = 4,
                Parent = Footer,
                Callback = function()
                    if ButtonInfo.Callback then
                        Util.SafeCall(ButtonInfo.Callback, Handle)
                    end
                    if Config.AutoDismiss then
                        Handle:Dismiss()
                    end
                end,
            })

            if WaitTime > 0 then
                Btn:SetDisabled(true)
                local Bar = New("Frame", {
                    AnchorPoint = Vector2.new(0, 1),
                    Position = UDim2.fromScale(0, 1),
                    Size = UDim2.new(0, 0, 0, 2),
                    BackgroundColor3 = "AccentColor",
                    ZIndex = 5,
                    Parent = Btn.Button,
                })
                Animator.Tween(Bar, { Size = UDim2.new(1, 0, 0, 2) }, TweenInfo.new(WaitTime, Enum.EasingStyle.Linear))
                task.delay(WaitTime, function()
                    if Handle.Destroyed or not Btn.Button.Parent then
                        return
                    end
                    Btn:SetDisabled(false)
                    Animator.Tween(Bar, { BackgroundTransparency = 1 }, "Fast")
                end)
            end

            FooterMap[ButtonIdx] = Btn
            Handle:Resize()
            return Btn
        end

        function Handle:Dismiss()
            if Handle.Destroyed then
                return
            end
            Handle.Destroyed = true
            if Library.ActiveDialog == Handle then
                Library.ActiveDialog = nil
            end
            if Idx ~= nil and Library.Dialogues then
                Library.Dialogues[Idx] = nil
            end

            for Index = #Handle.Elements, 1, -1 do
                local Elem = Handle.Elements[Index]
                if Elem and Elem.Destroy then
                    Elem:Destroy()
                end
            end
            table.clear(Handle.Elements)

            for _, Btn in FooterMap do
                Btn:Destroy()
            end
            table.clear(FooterMap)

            Animator.Tween(Backdrop, { BackgroundTransparency = 1 }, "Fast")
            Animator.Tween(CardScale, { Scale = CardScale.Scale * 0.94 }, "Fast")
            task.delay(0.16, function()
                Cleanup:Clean()
                Screen.RemoveScale(CardScale)
                Backdrop:Destroy()
            end)
        end

        Handle.Destroy = Handle.Dismiss

        Cleanup:Connect(Backdrop.MouseButton1Click, function()
            if Handle.OutsideClickDismiss then
                Handle:Dismiss()
            end
        end)

        if Dialog.ContainerMeta then
            setmetatable(Handle, Dialog.ContainerMeta)
        end

        for ButtonIdx, ButtonInfo in Config.FooterButtons do
            local Key = if typeof(ButtonIdx) == "number" and ButtonInfo.Id then ButtonInfo.Id else ButtonIdx
            Handle:AddFooterButton(Key, ButtonInfo)
        end

        Handle:Resize()
        Library.Dialogues = Library.Dialogues or {}
        if Idx ~= nil then
            Library.Dialogues[Idx] = Handle
        end
        Library.ActiveDialog = Handle

        return Handle
    end

    function Library:AddDialog(Idx: any, Info: { [string]: any }?)
        return Dialog.Create(Idx, Info)
    end

    return Dialog
end

__MODULES["overlay/Loading"] = function()
    --[[
        overlay/Loading
        Frosted-glass startup / splash window with spinning loader, stepped
        progress bar, optional settings sidebar and error screen.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Animator = __require("anim/Animator")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local Loading = {}
    Loading.ContainerMeta = nil -- assigned by containers/BaseContainer

    local DefaultLoading = {
        Title = "Terism",
        Icon = nil,
        IconSize = UDim2.fromOffset(26, 26),
        LoadingIcon = "loader-2",
        LoadingIconColor = nil,
        LoadingIconTweenTime = 1,
        CurrentStep = 0,
        TotalSteps = 10,
        ShowSidebar = false,
        AlwaysOnTop = true,
        WindowWidth = 440,
        WindowHeight = 270,
        ContentWidth = 440,
        SidebarWidth = 240,
    }

    function Library:CreateLoading(LoadingInfo: { [string]: any }?)
        if Library.ActiveLoading and not Library.ActiveLoading.Destroyed then
            return Library.ActiveLoading
        end

        local Config = Util.Validate(LoadingInfo, DefaultLoading)
        local Cleanup = Maid.new()

        local Gui = New("ScreenGui", {
            Name = "TerismLoading",
            DisplayOrder = 999,
            ResetOnSpawn = false,
            IgnoreGuiInset = true,
            ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
        })
        Screen.ParentUI(Gui)
        Screen.SetAlwaysOnTop(Gui, Config.AlwaysOnTop)

        local InitialW = if Config.ShowSidebar then (Config.ContentWidth + Config.SidebarWidth) else Config.WindowWidth
        local Main = Primitives.Glass({
            Name = "LoadingWindow",
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(InitialW, Config.WindowHeight),
            BackgroundColor3 = "BackgroundColor",
            BackgroundTransparency = "WindowTransparency",
            ClipsDescendants = true,
            ZIndex = 2,
            Parent = Gui,
        }, Primitives.Radius.Window)

        local Scale = Screen.AddScale(Main, if Library.IsMobile then 0.15 else 0)

        local Content = New("Frame", {
            Name = "Content",
            BackgroundTransparency = 1,
            Size = UDim2.new(0, if Config.ShowSidebar then Config.ContentWidth else Config.WindowWidth, 1, 0),
            ZIndex = 2,
            Parent = Main,
        })

        -- Top bar
        local TopBar = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 48),
            ZIndex = 3,
            Parent = Content,
        })
        Create.Padding(TopBar, 0, 16, 0, 16)
        Create.List(TopBar, Enum.FillDirection.Horizontal, 10, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        if Config.Icon then
            local IconBox = New("Frame", {
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = 0.3,
                Size = Config.IconSize,
                ClipsDescendants = true,
                ZIndex = 3,
                Parent = TopBar,
            })
            Create.Corner(IconBox, Primitives.Radius.Small)
            Icons.Create(Config.Icon, {
                Size = UDim2.fromScale(1, 1),
                ImageColor3 = if Icons.IsImage(Config.Icon) then Color3.new(1, 1, 1) else "AccentColor",
                ZIndex = 4,
                Parent = IconBox,
            })
        end

        New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromScale(0, 1),
            Text = Util.Spaced(Config.Title),
            FontFace = "FontBold",
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 4,
            Parent = TopBar,
        })

        New("Frame", {
            BackgroundColor3 = "OutlineColor",
            BackgroundTransparency = 0.55,
            Position = UDim2.fromOffset(0, 48),
            Size = UDim2.new(1, 0, 0, 1),
            ZIndex = 3,
            Parent = Content,
        })

        -- Center loading body
        local Inner = New("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 49),
            Size = UDim2.new(1, 0, 1, -49),
            ZIndex = 3,
            Parent = Content,
        })
        Create.Padding(Inner, 20, 28, 20, 28)
        Create.List(Inner, Enum.FillDirection.Vertical, 12, {
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        local Spinner = Icons.Create(Config.LoadingIcon, {
            Size = UDim2.fromOffset(48, 48),
            ImageColor3 = Config.LoadingIconColor or "AccentColor",
            ZIndex = 4,
            Parent = Inner,
        })

        local StopSpin: (() -> ())?
        local function StartSpin(Period: number)
            if StopSpin then
                StopSpin()
                StopSpin = nil
            end
            if Period > 0 then
                StopSpin = Animator.Spin(Spinner, Period)
            else
                Spinner.Rotation = 0
            end
        end
        StartSpin(Config.LoadingIconTweenTime)

        local MessageLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = "Loading...",
            FontFace = "FontSemi",
            TextSize = 15,
            TextWrapped = true,
            ZIndex = 4,
            Parent = Inner,
        })

        local DescLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = "",
            FontFace = "FontRegular",
            TextTransparency = 0.35,
            TextSize = 12,
            TextWrapped = true,
            ZIndex = 4,
            Parent = Inner,
        })

        local BarTrack = New("Frame", {
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = 0.35,
            Size = UDim2.new(0.8, 0, 0, 8),
            ClipsDescendants = true,
            ZIndex = 4,
            Parent = Inner,
        })
        Create.Corner(BarTrack, "full")

        local BarFill = New("Frame", {
            BackgroundColor3 = "AccentColor",
            Size = UDim2.fromScale(0, 1),
            ZIndex = 5,
            Parent = BarTrack,
        })
        Create.Corner(BarFill, "full")

        local StepLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = string.format("%d / %d", Config.CurrentStep, Config.TotalSteps),
            FontFace = "FontMedium",
            TextTransparency = 0.4,
            TextSize = 11,
            ZIndex = 4,
            Parent = Inner,
        })

        -- Error page
        local ErrorFrame = New("Frame", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(0, 49),
            Size = UDim2.new(1, 0, 1, -49),
            Visible = false,
            ZIndex = 3,
            Parent = Content,
        })
        Create.Padding(ErrorFrame, 18, 20, 18, 20)
        Create.List(ErrorFrame, Enum.FillDirection.Vertical, 10)

        New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = "Error",
            FontFace = "FontBold",
            TextColor3 = "RedColor",
            TextSize = 16,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 4,
            Parent = ErrorFrame,
        })

        local ErrorLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = "",
            FontFace = "FontRegular",
            TextTransparency = 0.15,
            TextSize = 13,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 4,
            Parent = ErrorFrame,
        })

        local ErrorButtons = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            LayoutOrder = 5,
            ZIndex = 4,
            Parent = ErrorFrame,
        })
        Create.List(ErrorButtons, Enum.FillDirection.Horizontal, 8, {
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            Wraps = true,
        })

        -- Optional Sidebar
        local SidebarFrame = New("Frame", {
            Name = "Sidebar",
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0.25,
            Position = UDim2.fromOffset(Config.ContentWidth, 0),
            Size = UDim2.new(0, if Config.ShowSidebar then Config.SidebarWidth else 0, 1, 0),
            ClipsDescendants = true,
            Visible = Config.ShowSidebar,
            ZIndex = 2,
            Parent = Main,
        })
        New("Frame", {
            BackgroundColor3 = "OutlineColor",
            BackgroundTransparency = 0.55,
            Size = UDim2.new(0, 1, 1, 0),
            ZIndex = 3,
            Parent = SidebarFrame,
        })

        local SidebarScroll = New("ScrollingFrame", {
            Size = UDim2.fromScale(1, 1),
            ZIndex = 3,
            Parent = SidebarFrame,
        })
        Create.Padding(SidebarScroll, 12, 12, 12, 12)
        Create.List(SidebarScroll, Enum.FillDirection.Vertical, 8)

        local SidebarObj = {
            Container = SidebarScroll,
            Elements = {},
            DependencyBoxes = {},
            Resize = function() end,
        }
        if Loading.ContainerMeta then
            setmetatable(SidebarObj, Loading.ContainerMeta)
        end

        local Handle = {
            ScreenGui = Gui,
            Sidebar = SidebarObj,
            CurrentStep = Config.CurrentStep,
            TotalSteps = Config.TotalSteps,
            ShowSidebar = Config.ShowSidebar,
            WindowWidth = Config.WindowWidth,
            WindowHeight = Config.WindowHeight,
            ContentWidth = Config.ContentWidth,
            SidebarWidth = Config.SidebarWidth,
            IsError = false,
            Destroyed = false,
        }

        function Handle:UpdateLayout()
            local ShowSide = Handle.ShowSidebar and not Handle.IsError
            local TotalW = if ShowSide then (Handle.ContentWidth + Handle.SidebarWidth) else Handle.WindowWidth
            if ShowSide then
                SidebarFrame.Visible = true
            end
            Animator.Tween(Main, { Size = UDim2.fromOffset(TotalW, Handle.WindowHeight) }, "Normal")
            Animator.Tween(Content, { Size = UDim2.new(0, if ShowSide then Handle.ContentWidth else Handle.WindowWidth, 1, 0) }, "Normal")
            Animator.Tween(SidebarFrame, {
                Position = UDim2.fromOffset(Handle.ContentWidth, 0),
                Size = UDim2.new(0, if ShowSide then Handle.SidebarWidth else 0, 1, 0),
            }, "Normal")
            if not ShowSide then
                task.delay(0.22, function()
                    if not Handle.ShowSidebar or Handle.IsError then
                        SidebarFrame.Visible = false
                    end
                end)
            end
        end

        function Handle:SetMessage(Text: string)
            MessageLabel.Text = tostring(Text)
        end

        function Handle:SetDescription(Text: string)
            DescLabel.Text = tostring(Text)
        end

        function Handle:SetLoadingIcon(Icon: any)
            Icons.Apply(Spinner, Icon)
        end

        function Handle:SetLoadingIconTweenTime(Period: number)
            StartSpin(Period)
        end

        function Handle:SetLoadingIconColor(Color: Color3)
            Spinner.ImageColor3 = Color
        end

        function Handle:SetCurrentStep(Step: number)
            Handle.CurrentStep = math.clamp(Step, 0, math.max(1, Handle.TotalSteps))
            local Ratio = Handle.CurrentStep / math.max(1, Handle.TotalSteps)
            Animator.Tween(BarFill, { Size = UDim2.fromScale(Ratio, 1) }, "Fast")
            StepLabel.Text = string.format("%d / %d", Handle.CurrentStep, Handle.TotalSteps)
        end

        function Handle:SetTotalSteps(Total: number)
            Handle.TotalSteps = math.max(1, Total)
            Handle:SetCurrentStep(Handle.CurrentStep)
        end

        function Handle:SetWindowHeight(H: number)
            Handle.WindowHeight = H
            Handle:UpdateLayout()
        end

        function Handle:SetWindowWidth(W: number)
            Handle.WindowWidth = W
            Handle:UpdateLayout()
        end

        function Handle:SetContentWidth(W: number)
            Handle.ContentWidth = W
            Handle:UpdateLayout()
        end

        function Handle:SetSidebarWidth(W: number)
            Handle.SidebarWidth = W
            Handle:UpdateLayout()
        end

        function Handle:ShowSidebarPage(Enabled: boolean)
            Handle.ShowSidebar = Enabled == true
            Handle:UpdateLayout()
        end

        function Handle:ShowErrorPage(Enabled: boolean)
            Handle.IsError = Enabled == true
            Inner.Visible = not Handle.IsError
            ErrorFrame.Visible = Handle.IsError
            Handle:UpdateLayout()
        end

        function Handle:SetErrorMessage(Text: string)
            ErrorLabel.Text = tostring(Text)
        end

        function Handle:SetErrorButtons(Buttons: { [any]: any })
            for _, Child in ErrorButtons:GetChildren() do
                if Child:IsA("GuiObject") then
                    Child:Destroy()
                end
            end
            for Idx, BtnInfo in Buttons do
                Primitives.PillButton({
                    Text = BtnInfo.Title or tostring(Idx),
                    Variant = BtnInfo.Variant or "Primary",
                    Height = 28,
                    ZIndex = 5,
                    Parent = ErrorButtons,
                    Callback = function()
                        if BtnInfo.Callback then
                            Util.SafeCall(BtnInfo.Callback, Handle)
                        end
                    end,
                })
            end
        end

        function Handle:Destroy()
            if Handle.Destroyed then
                return
            end
            Handle.Destroyed = true
            if StopSpin then
                StopSpin()
                StopSpin = nil
            end
            Cleanup:Clean()
            Screen.RemoveScale(Scale)
            Gui:Destroy()
            if Library.ActiveLoading == Handle then
                Library.ActiveLoading = nil
            end
            if Library.Toggle and not Library.Toggled and not Library.Unloaded then
                Library:Toggle(true)
            end
        end

        Handle.Continue = Handle.Destroy

        Handle:SetCurrentStep(Handle.CurrentStep)
        if Library.Toggle and Library.Toggled and not Library.Unloaded then
            Library:Toggle(false)
        end

        Library.ActiveLoading = Handle
        return Handle
    end

    return Loading
end

__MODULES["elements/KeyPicker"] = function()
    --[[
        elements/KeyPicker
        Keybind addon attachable to Toggles, Labels and Buttons.
        Supports keyboard keys, mouse buttons (MB1/MB2/MB3), modifier combos,
        whitelist/blacklist filters, modes (Toggle / Hold / Always / Press),
        SyncToggleState, right-click mode menu and live KeybindList sync.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Popup = __require("overlay/Popup")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New
    local UserInputService = Services.UserInputService

    local KeyPicker = {}

    local DefaultInfo = {
        Text = "KeyPicker",
        Default = "None",
        DefaultModifiers = {},
        Blacklisted = {},
        BlacklistedModifiers = {},
        Whitelisted = {},
        WhitelistedModifiers = {},
        Mode = "Toggle",
        Modes = { "Always", "Toggle", "Hold" },
        SyncToggleState = false,
        NoUI = false,
        WaitForCallback = false,
        Callback = function() end,
        ChangedCallback = function() end,
        Changed = function() end,
        Clicked = function() end,
    }

    local SpecialKeys = {
        MB1 = Enum.UserInputType.MouseButton1,
        MB2 = Enum.UserInputType.MouseButton2,
        MB3 = Enum.UserInputType.MouseButton3,
    }

    local SpecialByInput = {
        [Enum.UserInputType.MouseButton1] = "MB1",
        [Enum.UserInputType.MouseButton2] = "MB2",
        [Enum.UserInputType.MouseButton3] = "MB3",
    }

    local Modifiers = {
        LAlt = Enum.KeyCode.LeftAlt,
        RAlt = Enum.KeyCode.RightAlt,
        LCtrl = Enum.KeyCode.LeftControl,
        RCtrl = Enum.KeyCode.RightControl,
        LShift = Enum.KeyCode.LeftShift,
        RShift = Enum.KeyCode.RightShift,
        Tab = Enum.KeyCode.Tab,
        CapsLock = Enum.KeyCode.CapsLock,
    }

    local ModifierByKey = {}
    for Name, Code in Modifiers do
        ModifierByKey[Code] = Name
    end

    local function AreModifiersHeld(Required: { string }?): boolean
        if not Required or #Required == 0 then
            return true
        end
        for _, Name in Required do
            local Code = Modifiers[Name]
            if Code and not UserInputService:IsKeyDown(Code) then
                return false
            end
        end
        return true
    end

    local function VerifyModifiers(List: any): { string }
        if typeof(List) ~= "table" then
            return {}
        end
        local Out = {}
        for _, Name in List do
            if Modifiers[Name] and not table.find(Out, Name) then
                table.insert(Out, Name)
            end
        end
        return Out
    end

    local function ConvertModifiers(List: { string }): { Enum.KeyCode }
        local Out = {}
        for _, Name in List do
            if Modifiers[Name] then
                table.insert(Out, Modifiers[Name])
            end
        end
        return Out
    end

    local function NotifyKeybindMenu()
        if Library.KeybindMenu and Library.KeybindMenu.Refresh then
            Library.KeybindMenu:Refresh()
        end
    end

    function KeyPicker.Create(ParentObj: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, DefaultInfo)
        local Cleanup = Maid.new()

        local IsButton = ParentObj.Type == "Button" or ParentObj.Type == "SubButton"
        if IsButton then
            Config.Mode = "Press"
        end
        if Config.Mode == "Press" then
            Config.SyncToggleState = false
            Config.Modes = { "Press" }
        elseif Config.SyncToggleState then
            Config.Modes = { "Toggle", "Hold" }
            if not table.find(Config.Modes, Config.Mode) then
                Config.Mode = "Toggle"
            end
        end

        local Picker = {
            Type = "KeyPicker",
            Idx = Idx,
            Parent = ParentObj,
            Text = Config.Text,
            Value = Config.Default,
            Default = Config.Default,
            Modifiers = VerifyModifiers(Config.DefaultModifiers),
            DefaultModifiers = VerifyModifiers(Config.DefaultModifiers),
            DisplayValue = Config.Default,
            Mode = Config.Mode,
            Modes = Config.Modes,
            SyncToggleState = Config.SyncToggleState,
            NoUI = Config.NoUI == true,
            MenuVisible = Config.NoUI ~= true,
            Toggled = false,
            Picking = false,
            Destroyed = false,
            Blacklisted = Config.Blacklisted,
            BlacklistedModifiers = Config.BlacklistedModifiers,
            Whitelisted = Config.Whitelisted,
            WhitelistedModifiers = Config.WhitelistedModifiers,
            Callback = Config.Callback,
            ChangedCallback = Config.ChangedCallback,
            Changed = Config.Changed,
            Clicked = Config.Clicked,
            Maid = Cleanup,
        }

        local Host: GuiObject = ParentObj.AddonHost or ParentObj.Holder
        local Pill = New("TextButton", {
            Name = "KeyPicker",
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = "ControlTransparency",
            Size = UDim2.fromOffset(0, 22),
            LayoutOrder = 10,
            ZIndex = (Host.ZIndex or 1) + 1,
            Parent = Host,
        })
        Create.Corner(Pill, Primitives.Radius.Small)
        Create.Padding(Pill, 0, 8, 0, 8)
        local PillStroke = Create.Stroke(Pill)

        local PillLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromScale(0, 1),
            Text = Util.KeyName(Picker.Value),
            FontFace = "FontSemi",
            TextSize = 11,
            TextTransparency = 0.15,
            ZIndex = Pill.ZIndex + 1,
            Parent = Pill,
        })

        -- Right-click Mode Context Menu
        local ModePopup = Popup.Create({
            Anchor = Pill,
            Size = UDim2.fromOffset(96, 0),
            Placement = "right",
            AutoHeight = true,
            List = true,
            Padding = 2,
            Radius = Primitives.Radius.Control,
        })
        Create.Padding(ModePopup.Frame, 4, 4, 4, 4)

        local ModeRows: { [string]: { Button: TextButton, Label: TextLabel } } = {}

        local function PaintModes()
            for ModeName, Row in ModeRows do
                local Selected = Picker.Mode == ModeName
                Animator.Tween(Row.Button, {
                    BackgroundTransparency = if Selected then 0.25 else 1,
                }, "Fast")
                Animator.Tween(Row.Label, {
                    TextTransparency = if Selected then 0 else 0.35,
                }, "Fast")
            end
        end

        for _, ModeName in Config.Modes do
            local RowBtn = New("TextButton", {
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 24),
                ZIndex = 2,
                Parent = ModePopup.Frame,
            })
            Create.Corner(RowBtn, Primitives.Radius.Small)
            Create.Padding(RowBtn, 0, 8, 0, 8)

            local RowLabel = New("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                Text = ModeName,
                FontFace = "FontMedium",
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 3,
                Parent = RowBtn,
            })

            Input.Track(RowBtn, {
                Hover = function(H)
                    if Picker.Mode ~= ModeName then
                        Animator.Tween(RowBtn, { BackgroundTransparency = if H then 0.55 else 1 }, "Fast")
                    end
                end,
                Click = function()
                    Picker.Mode = ModeName
                    PaintModes()
                    ModePopup:Close()
                    Picker:Update()
                end,
            }, Cleanup)

            ModeRows[ModeName] = { Button = RowBtn, Label = RowLabel }
        end

        -- Clear / Remove bind item
        local ClearBtn = New("TextButton", {
            BackgroundColor3 = "DestructiveColor",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 24),
            LayoutOrder = 99,
            ZIndex = 2,
            Parent = ModePopup.Frame,
        })
        Create.Corner(ClearBtn, Primitives.Radius.Small)
        Create.Padding(ClearBtn, 0, 8, 0, 8)

        local ClearLabel = New("TextLabel", {
            Size = UDim2.fromScale(1, 1),
            Text = "Clear",
            FontFace = "FontMedium",
            TextColor3 = "RedColor",
            TextTransparency = 0.2,
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 3,
            Parent = ClearBtn,
        })

        Input.Track(ClearBtn, {
            Hover = function(H)
                Animator.Tween(ClearBtn, { BackgroundTransparency = if H then 0.75 else 1 }, "Fast")
            end,
            Click = function()
                ModePopup:Close()
                Picker:SetValue({ "None", Picker.Mode, {} })
            end,
        }, Cleanup)

        local Hovered = false
        local function PaintPill()
            local Disabled = ParentObj.Disabled == true
            local Base: number = Theme.Get("ControlTransparency")
            Animator.Tween(Pill, {
                BackgroundTransparency = if Picker.Picking then 0.1 elseif Disabled then 0.7 elseif Hovered then math.max(Base - 0.2, 0) else Base,
                BackgroundColor3 = if Picker.Picking then Theme.Get("AccentColor") else Theme.Get("MainColor"),
            }, "Fast")
            Animator.Tween(PillLabel, {
                TextColor3 = if Picker.Picking then Util.Contrast(Theme.Get("AccentColor")) else Theme.Get("FontColor"),
                TextTransparency = if Disabled then 0.65 elseif Hovered or Picker.Picking then 0 else 0.15,
            }, "Fast")
            Animator.Tween(PillStroke, {
                Color = if Picker.Picking then Theme.Get("AccentColor") else Theme.Get("OutlineColor"),
            }, "Fast")
        end

        local function FormatDisplay(): string
            local KeyText = Util.KeyName(Picker.Value)
            if #Picker.Modifiers > 0 and Picker.Value ~= "None" then
                return table.concat(Picker.Modifiers, "+") .. "+" .. KeyText
            end
            return KeyText
        end

        function Picker:Display(Override: string?)
            PillLabel.Text = Override or Picker.DisplayValue
        end

        function Picker:GetState(): boolean
            if Picker.Mode == "Always" then
                return true
            elseif Picker.Mode == "Hold" then
                if Picker.Value == "None" or Picker.Picking then
                    return false
                end
                if not AreModifiersHeld(Picker.Modifiers) or UserInputService:GetFocusedTextBox() then
                    return false
                end
                local MouseBtn = SpecialKeys[Picker.Value]
                if MouseBtn then
                    if Library.Toggled then
                        return false
                    end
                    return UserInputService:IsMouseButtonPressed(MouseBtn)
                end
                local Ok, Code = pcall(function()
                    return (Enum.KeyCode :: any)[Picker.Value]
                end)
                return Ok and Code ~= nil and UserInputService:IsKeyDown(Code)
            end
            return Picker.Toggled
        end

        function Picker:Update()
            if Picker.Destroyed then
                return
            end
            local Disabled = ParentObj.Disabled == true
            if Disabled and Picker.Picking then
                Picker.Picking = false
                Library.IsPicking = false
            end
            if Disabled and ModePopup.Active then
                ModePopup:Close()
            end

            Picker.DisplayValue = FormatDisplay()
            Picker:Display()
            PaintPill()
            PaintModes()

            local State = Picker:GetState()
            if Picker.SyncToggleState and ParentObj.Type == "Toggle" and ParentObj.Value ~= State then
                ParentObj:SetValue(State)
            end

            NotifyKeybindMenu()
        end

        function Picker:DoClick()
            if Picker.Picking or ParentObj.Disabled then
                return
            end
            if Picker.Mode == "Press" then
                if Picker.Toggled and Config.WaitForCallback then
                    return
                end
                Picker.Toggled = true
            end

            Util.SafeCall(Picker.Callback, Picker.Toggled)
            Util.SafeCall(Picker.Clicked, Picker.Toggled)
            if IsButton and ParentObj.Func then
                Util.SafeCall(ParentObj.Func, Picker.Toggled)
            end
            if Library.ToggleKeybind == Picker and Library.Toggle then
                Library:Toggle()
            end

            if Picker.Mode == "Press" then
                Picker.Toggled = false
            end
        end

        function Picker:SetValue(Data: { any })
            local Key, Mode, Mods = Data[1], Data[2], Data[3]
            if Key == nil or Key == "" then
                Key = "None"
            elseif typeof(Key) == "EnumItem" then
                Key = Key.Name
            end

            local KeyCode: any = nil
            if Key ~= "None" then
                if SpecialKeys[Key] then
                    KeyCode = SpecialKeys[Key]
                else
                    local Ok, Code = pcall(function()
                        return (Enum.KeyCode :: any)[Key]
                    end)
                    if Ok and Code then
                        KeyCode = Code
                    else
                        Key = "Unknown"
                    end
                end
            end

            Picker.Value = Key
            if typeof(Mods) == "table" then
                Picker.Modifiers = VerifyModifiers(Mods)
            end
            if Mode and ModeRows[Mode] then
                Picker.Mode = Mode
            end

            Picker:Update()
            local Converted = ConvertModifiers(Picker.Modifiers)
            Util.SafeCall(Picker.ChangedCallback, KeyCode, Converted)
            Util.SafeCall(Picker.Changed, KeyCode, Converted)
        end

        function Picker:SetText(Text: string)
            Picker.Text = tostring(Text)
            NotifyKeybindMenu()
        end

        function Picker:SetMenuVisibility(Visible: boolean)
            Picker.MenuVisible = Visible == true
            NotifyKeybindMenu()
        end

        function Picker:OnChanged(Callback: (...any) -> ())
            Picker.Changed = Callback
        end

        function Picker:OnClick(Callback: (...any) -> ())
            Picker.Clicked = Callback
        end

        -- Picking flow
        local function IsAllowed(InputObj: InputObject): boolean
            if InputObj.KeyCode == Enum.KeyCode.Escape then
                return true
            end
            local IsMod = InputObj.UserInputType == Enum.UserInputType.Keyboard and ModifierByKey[InputObj.KeyCode] ~= nil
            local Name = SpecialByInput[InputObj.UserInputType]
                or (if InputObj.UserInputType == Enum.UserInputType.Keyboard then (ModifierByKey[InputObj.KeyCode] or InputObj.KeyCode.Name) else nil)
            if not Name then
                return false
            end
            if IsMod then
                if #Picker.WhitelistedModifiers > 0 and not table.find(Picker.WhitelistedModifiers, Name) then
                    return false
                end
                if table.find(Picker.BlacklistedModifiers, Name) then
                    return false
                end
            else
                if #Picker.Whitelisted > 0 and not table.find(Picker.Whitelisted, Name) then
                    return false
                end
                if table.find(Picker.Blacklisted, Name) then
                    return false
                end
            end
            return true
        end

        local function BeginPick()
            if Picker.Picking or Library.IsPicking or ParentObj.Disabled then
                return
            end
            Picker.Picking = true
            Library.IsPicking = true
            ParentObj.AnyKeyPickerPicking = true
            Picker:Display("...")
            PaintPill()

            task.spawn(function()
                local ActiveMods: { string } = {}
                local Chosen: InputObject? = nil

                while Picker.Picking and not Picker.Destroyed and not Library.Unloaded do
                    local InputObj = UserInputService.InputBegan:Wait()
                    if UserInputService:GetFocusedTextBox() then
                        break
                    end
                    if IsAllowed(InputObj) then
                        Chosen = InputObj
                        break
                    end
                end

                while Chosen and Chosen.UserInputType == Enum.UserInputType.Keyboard and ModifierByKey[Chosen.KeyCode] do
                    local ModName = ModifierByKey[Chosen.KeyCode]
                    local Preview = if #ActiveMods > 0 then (table.concat(ActiveMods, "+") .. "+" .. ModName .. "+...") else (ModName .. "+...")
                    Picker:Display(Preview)

                    local NextObj: InputObject? = nil
                    local Released = false
                    local C1 = UserInputService.InputBegan:Connect(function(Obj)
                        if not UserInputService:GetFocusedTextBox() and IsAllowed(Obj) then
                            NextObj = Obj
                        end
                    end)
                    local C2 = UserInputService.InputEnded:Connect(function(Obj)
                        if Obj.KeyCode == (Chosen :: InputObject).KeyCode then
                            Released = true
                        end
                    end)

                    repeat
                        task.wait()
                    until Released or NextObj or Library.Unloaded or Picker.Destroyed

                    C1:Disconnect()
                    C2:Disconnect()

                    if Released or Library.Unloaded or Picker.Destroyed then
                        break
                    end
                    if NextObj then
                        if not table.find(ActiveMods, ModName) then
                            table.insert(ActiveMods, ModName)
                        end
                        Chosen = NextObj
                        if (Chosen :: InputObject).KeyCode == Enum.KeyCode.Escape then
                            break
                        end
                    end
                end

                if Chosen and not Picker.Destroyed then
                    local Key = "None"
                    if SpecialByInput[Chosen.UserInputType] then
                        Key = SpecialByInput[Chosen.UserInputType]
                    elseif Chosen.UserInputType == Enum.UserInputType.Keyboard then
                        Key = if Chosen.KeyCode == Enum.KeyCode.Escape then "None" else Chosen.KeyCode.Name
                    end
                    if Key == "None" then
                        ActiveMods = {}
                    end
                    Picker.Toggled = if ParentObj.Type == "Toggle" then ParentObj.Value else false
                    Picker:SetValue({ Key, Picker.Mode, ActiveMods })
                end

                task.wait(0.05)
                Picker.Picking = false
                Library.IsPicking = false
                ParentObj.AnyKeyPickerPicking = false
                Picker:Update()
            end)
        end

        Input.Track(Pill, {
            Hover = function(H)
                Hovered = H
                PaintPill()
            end,
            Press = function(P)
                if not ParentObj.Disabled then
                    Animator.Press(Pill, P, 0.93)
                end
            end,
            Click = BeginPick,
            RightClick = function()
                if not ParentObj.Disabled then
                    ModePopup:Toggle()
                end
            end,
        }, Cleanup)

        -- Global trigger listener
        Cleanup:Connect(UserInputService.InputBegan, function(InputObj: InputObject)
            if Library.Unloaded or Picker.Destroyed or ParentObj.Disabled then
                return
            end
            if Picker.Picking or Library.IsPicking or Picker.Mode == "Always" or Picker.Value == "None" or Picker.Value == "Unknown" then
                return
            end
            if UserInputService:GetFocusedTextBox() then
                return
            end
            if SpecialByInput[InputObj.UserInputType] and Library.Toggled then
                return
            end

            local Matches = SpecialByInput[InputObj.UserInputType] == Picker.Value
                or (InputObj.UserInputType == Enum.UserInputType.Keyboard and InputObj.KeyCode.Name == Picker.Value)

            if not Matches or not AreModifiersHeld(Picker.Modifiers) then
                return
            end

            if Picker.Mode == "Toggle" then
                Picker.Toggled = not Picker.Toggled
                Picker:DoClick()
                Picker:Update()
            elseif Picker.Mode == "Press" then
                Picker:DoClick()
            elseif Picker.Mode == "Hold" then
                Picker:Update()
                local EndConn: RBXScriptConnection?
                EndConn = UserInputService.InputEnded:Connect(function()
                    if not Picker:GetState() then
                        if EndConn then
                            EndConn:Disconnect()
                            EndConn = nil
                        end
                        Picker:Update()
                    end
                end)
            end
        end)

        Cleanup:Give(Theme.OnUpdate(PaintPill))

        function Picker:Destroy()
            if Picker.Destroyed then
                return
            end
            Picker.Destroyed = true
            Cleanup:Clean()
            ModePopup:Destroy()
            Pill:Destroy()

            local ListIdx = table.find(Library.KeyPickers, Picker)
            if ListIdx then
                table.remove(Library.KeyPickers, ListIdx)
            end
            if Idx ~= nil then
                Library.Options[Idx] = nil
            end
            if ParentObj.Addons then
                local AddonIdx = table.find(ParentObj.Addons, Picker)
                if AddonIdx then
                    table.remove(ParentObj.Addons, AddonIdx)
                end
            end
            NotifyKeybindMenu()
        end

        ParentObj.Addons = ParentObj.Addons or {}
        table.insert(ParentObj.Addons, Picker)
        table.insert(Library.KeyPickers, Picker)
        if Idx ~= nil then
            Library.Options[Idx] = Picker
        end

        Picker:Update()
        return ParentObj
    end

    return KeyPicker
end

__MODULES["elements/ColorPicker"] = function()
    --[[
        elements/ColorPicker
        Frosted-glass color swatch + HSV/Alpha popover picker with live Hex & RGB
        editing, copy/paste actions and right-click context menu.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Popup = __require("overlay/Popup")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New
    local RunService = Services.RunService

    local ColorPicker = {}

    local DefaultInfo = {
        Default = Color3.new(1, 1, 1),
        Title = nil,
        Transparency = nil,
        Callback = function() end,
        Changed = function() end,
    }

    local SAT_MAP_ID = "rbxassetid://4155801252"
    local CHECKER_ID = "rbxassetid://139785960036434"

    local HueKeypoints = {}
    for Step = 0, 6 do
        table.insert(HueKeypoints, ColorSequenceKeypoint.new(Step / 6, Color3.fromHSV(Step / 6, 1, 1)))
    end
    local HueSequence = ColorSequence.new(HueKeypoints)

    function ColorPicker.Create(ParentObj: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, DefaultInfo)
        local Cleanup = Maid.new()

        local HasAlpha = Config.Transparency ~= nil
        local H, S, V = Config.Default:ToHSV()

        local Picker = {
            Type = "ColorPicker",
            Idx = Idx,
            Parent = ParentObj,
            Title = Config.Title,
            Value = Config.Default,
            Default = Config.Default,
            Transparency = Config.Transparency or 0,
            Hue = H,
            Sat = S,
            Vib = V,
            Callback = Config.Callback,
            Changed = Config.Changed,
            Destroyed = false,
            Maid = Cleanup,
        }

        local Host: GuiObject = ParentObj.AddonHost or ParentObj.Holder
        local Swatch = New("TextButton", {
            Name = "ColorSwatch",
            BackgroundColor3 = Picker.Value,
            Size = UDim2.fromOffset(22, 22),
            LayoutOrder = 10,
            ClipsDescendants = true,
            ZIndex = (Host.ZIndex or 1) + 1,
            Parent = Host,
        })
        Create.Corner(Swatch, Primitives.Radius.Small)
        local SwatchStroke = Create.Stroke(Swatch, Util.Darken(Picker.Value, 0.25), 0.2, 1)

        local SwatchChecker = New("ImageLabel", {
            Image = CHECKER_ID,
            ScaleType = Enum.ScaleType.Tile,
            TileSize = UDim2.fromOffset(8, 8),
            ImageTransparency = 1 - Picker.Transparency,
            Size = UDim2.fromScale(1, 1),
            ZIndex = Swatch.ZIndex + 1,
            Parent = Swatch,
        })

        -- Main Color Popover
        local MapSize = if Library.IsMobile then 150 else 188
        local BarW = 16
        local PopWidth = MapSize + BarW + 8 + 20 + (if HasAlpha then BarW + 8 else 0)

        local ColorPopup = Popup.Create({
            Anchor = Swatch,
            Size = UDim2.fromOffset(PopWidth, 0),
            Placement = "bottom",
            AutoHeight = true,
            Radius = Primitives.Radius.Card,
        })

        local Body = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            ZIndex = 2,
            Parent = ColorPopup.Frame,
        })
        Create.Padding(Body, 10, 10, 10, 10)
        Create.List(Body, Enum.FillDirection.Vertical, 8)

        if typeof(Picker.Title) == "string" and Picker.Title ~= "" then
            New("TextLabel", {
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.fromScale(1, 0),
                Text = Picker.Title,
                FontFace = "FontSemi",
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 3,
                Parent = Body,
            })
        end

        local PickerRow = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, MapSize),
            ZIndex = 2,
            Parent = Body,
        })
        Create.List(PickerRow, Enum.FillDirection.Horizontal, 8)

        -- Saturation / Value Square
        local SatMap = New("ImageButton", {
            BackgroundColor3 = Color3.fromHSV(Picker.Hue, 1, 1),
            Image = SAT_MAP_ID,
            Size = UDim2.fromOffset(MapSize, MapSize),
            ClipsDescendants = true,
            ZIndex = 3,
            Parent = PickerRow,
        })
        Create.Corner(SatMap, Primitives.Radius.Small)

        local SatCursor = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Color3.new(1, 1, 1),
            Size = UDim2.fromOffset(10, 10),
            Position = UDim2.fromScale(Picker.Sat, 1 - Picker.Vib),
            ZIndex = 4,
            Parent = SatMap,
        })
        Create.Corner(SatCursor, "full")
        Create.Stroke(SatCursor, Color3.new(0, 0, 0), 0.15, 1.5)

        -- Hue Bar
        local HueBar = New("TextButton", {
            BackgroundColor3 = Color3.new(1, 1, 1),
            Size = UDim2.fromOffset(BarW, MapSize),
            Text = "",
            ZIndex = 3,
            Parent = PickerRow,
        })
        Create.Corner(HueBar, Primitives.Radius.Small)
        New("UIGradient", {
            Color = HueSequence,
            Rotation = 90,
            Parent = HueBar,
        })

        local HueCursor = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            BackgroundColor3 = Color3.new(1, 1, 1),
            Size = UDim2.new(1, 4, 0, 4),
            Position = UDim2.fromScale(0.5, Picker.Hue),
            ZIndex = 4,
            Parent = HueBar,
        })
        Create.Corner(HueCursor, "full")
        Create.Stroke(HueCursor, Color3.new(0, 0, 0), 0.2, 1)

        -- Optional Alpha Bar
        local AlphaBar: ImageButton?
        local AlphaOverlay: Frame?
        local AlphaCursor: Frame?
        if HasAlpha then
            AlphaBar = New("ImageButton", {
                Image = CHECKER_ID,
                ScaleType = Enum.ScaleType.Tile,
                TileSize = UDim2.fromOffset(8, 8),
                Size = UDim2.fromOffset(BarW, MapSize),
                ClipsDescendants = true,
                ZIndex = 3,
                Parent = PickerRow,
            })
            Create.Corner(AlphaBar :: ImageButton, Primitives.Radius.Small)

            AlphaOverlay = New("Frame", {
                BackgroundColor3 = Picker.Value,
                Size = UDim2.fromScale(1, 1),
                ZIndex = 4,
                Parent = AlphaBar,
            })
            New("UIGradient", {
                Rotation = 90,
                Transparency = NumberSequence.new({
                    NumberSequenceKeypoint.new(0, 0),
                    NumberSequenceKeypoint.new(1, 1),
                }),
                Parent = AlphaOverlay,
            })

            AlphaCursor = New("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                BackgroundColor3 = Color3.new(1, 1, 1),
                Size = UDim2.new(1, 4, 0, 4),
                Position = UDim2.fromScale(0.5, Picker.Transparency),
                ZIndex = 5,
                Parent = AlphaBar,
            })
            Create.Corner(AlphaCursor :: Frame, "full")
            Create.Stroke(AlphaCursor :: Frame, Color3.new(0, 0, 0), 0.2, 1)
        end

        -- Hex & RGB input row
        local InputRow = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 24),
            ZIndex = 2,
            Parent = Body,
        })
        Create.List(InputRow, Enum.FillDirection.Horizontal, 6, { HorizontalFlex = Enum.UIFlexAlignment.Fill })

        local function MakeBox(Placeholder: string): TextBox
            local Box = New("TextBox", {
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = "ControlTransparency",
                Size = UDim2.fromScale(1, 1),
                PlaceholderText = Placeholder,
                FontFace = "FontMedium",
                TextSize = 11,
                ZIndex = 3,
                Parent = InputRow,
            })
            Create.Corner(Box, Primitives.Radius.Small)
            local Stroke = Create.Stroke(Box)
            Cleanup:Connect(Box.Focused, function()
                Animator.Tween(Stroke, { Color = Theme.Get("AccentColor"), Transparency = 0.15 }, "Fast")
            end)
            Cleanup:Connect(Box.FocusLost, function()
                Animator.Tween(Stroke, { Color = Theme.Get("OutlineColor"), Transparency = Theme.Get("StrokeTransparency") }, "Fast")
            end)
            return Box
        end

        local HexBox = MakeBox("#FFFFFF")
        local RgbBox = MakeBox("255, 255, 255")

        -- Copy / Paste action buttons
        local ActionRow = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 24),
            ZIndex = 2,
            Parent = Body,
        })
        Create.List(ActionRow, Enum.FillDirection.Horizontal, 6, { HorizontalFlex = Enum.UIFlexAlignment.Fill })

        local CopyBtn = Primitives.PillButton({
            Text = "Copy",
            Variant = "Secondary",
            Height = 24,
            Width = "fill",
            ZIndex = 3,
            Parent = ActionRow,
            Callback = function(Self)
                Library.CopiedColor = { Picker.Value, Picker.Transparency }
                Self:SetText("Copied!")
                task.delay(0.9, function()
                    if not Picker.Destroyed then
                        Self:SetText("Copy")
                    end
                end)
            end,
        })
        local PasteBtn = Primitives.PillButton({
            Text = "Paste",
            Variant = "Secondary",
            Height = 24,
            Width = "fill",
            ZIndex = 3,
            Parent = ActionRow,
            Callback = function(Self)
                if Library.CopiedColor then
                    Picker:SetValueRGB(Library.CopiedColor[1], Library.CopiedColor[2])
                    Self:SetText("Pasted!")
                else
                    Self:SetText("Empty")
                end
                task.delay(0.9, function()
                    if not Picker.Destroyed then
                        Self:SetText("Paste")
                    end
                end)
            end,
        })
        Cleanup:Give(CopyBtn)
        Cleanup:Give(PasteBtn)

        -- Right-click Context Menu
        local ContextPopup = Popup.Create({
            Anchor = Swatch,
            Size = UDim2.fromOffset(112, 0),
            Placement = "right",
            AutoHeight = true,
            List = true,
            Padding = 2,
            Radius = Primitives.Radius.Control,
        })
        Create.Padding(ContextPopup.Frame, 4, 4, 4, 4)

        local function AddContextItem(Text: string, Callback: () -> ())
            local Row = New("TextButton", {
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 24),
                ZIndex = 2,
                Parent = ContextPopup.Frame,
            })
            Create.Corner(Row, Primitives.Radius.Small)
            Create.Padding(Row, 0, 8, 0, 8)
            New("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                Text = Text,
                FontFace = "FontMedium",
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 3,
                Parent = Row,
            })
            Input.Track(Row, {
                Hover = function(H)
                    Animator.Tween(Row, { BackgroundTransparency = if H then 0.45 else 1 }, "Fast")
                end,
                Click = function()
                    ContextPopup:Close()
                    Util.SafeCall(Callback)
                end,
            }, Cleanup)
        end

        AddContextItem("Copy Color", function()
            Library.CopiedColor = { Picker.Value, Picker.Transparency }
        end)
        AddContextItem("Paste Color", function()
            if Library.CopiedColor then
                Picker:SetValueRGB(Library.CopiedColor[1], Library.CopiedColor[2])
            end
        end)
        if Services.setclipboard then
            AddContextItem("Copy Hex", function()
                Services.setclipboard("#" .. Picker.Value:ToHex())
            end)
            AddContextItem("Copy RGB", function()
                Services.setclipboard(string.format("%d, %d, %d",
                    math.floor(Picker.Value.R * 255 + 0.5),
                    math.floor(Picker.Value.G * 255 + 0.5),
                    math.floor(Picker.Value.B * 255 + 0.5)))
            end)
        end

        function Picker:Display()
            Picker.Value = Color3.fromHSV(Picker.Hue, Picker.Sat, Picker.Vib)
            SatMap.BackgroundColor3 = Color3.fromHSV(Picker.Hue, 1, 1)
            SatCursor.Position = UDim2.fromScale(Picker.Sat, 1 - Picker.Vib)
            HueCursor.Position = UDim2.fromScale(0.5, Picker.Hue)

            if AlphaOverlay and AlphaCursor then
                AlphaOverlay.BackgroundColor3 = Picker.Value
                AlphaCursor.Position = UDim2.fromScale(0.5, Picker.Transparency)
            end

            local Disabled = ParentObj.Disabled == true
            Swatch.Active = not Disabled
            Swatch.BackgroundTransparency = if Disabled then 0.5 else 0
            Swatch.BackgroundColor3 = Picker.Value
            SwatchStroke.Color = Util.Darken(Picker.Value, 0.22)
            SwatchChecker.ImageTransparency = math.clamp((1 - Picker.Transparency) + (if Disabled then 0.5 else 0), 0, 1)

            HexBox.Text = "#" .. string.upper(Picker.Value:ToHex())
            RgbBox.Text = string.format("%d, %d, %d",
                math.floor(Picker.Value.R * 255 + 0.5),
                math.floor(Picker.Value.G * 255 + 0.5),
                math.floor(Picker.Value.B * 255 + 0.5))
        end

        function Picker:Update(Silent: boolean?)
            if Picker.Destroyed then
                return
            end
            Picker:Display()
            if ParentObj.Disabled then
                ColorPopup:Close()
                ContextPopup:Close()
                return
            end
            if not Silent then
                Util.SafeCall(Picker.Callback, Picker.Value)
                Util.SafeCall(Picker.Changed, Picker.Value)
            end
        end

        function Picker:SetValueRGB(Color: Color3, Transparency: number?)
            Picker.Hue, Picker.Sat, Picker.Vib = Color:ToHSV()
            if HasAlpha and Transparency ~= nil then
                Picker.Transparency = math.clamp(Transparency, 0, 1)
            end
            Picker:Update()
        end

        function Picker:SetValue(HSV: any, Transparency: number?)
            if typeof(HSV) == "Color3" then
                Picker:SetValueRGB(HSV, Transparency)
                return
            end
            if typeof(HSV) == "table" then
                Picker.Hue = math.clamp(HSV[1] or 0, 0, 1)
                Picker.Sat = math.clamp(HSV[2] or 0, 0, 1)
                Picker.Vib = math.clamp(HSV[3] or 0, 0, 1)
                if HasAlpha and Transparency ~= nil then
                    Picker.Transparency = math.clamp(Transparency, 0, 1)
                end
                Picker:Update()
            end
        end

        function Picker:OnChanged(Callback: (Color3) -> ())
            Picker.Changed = Callback
        end

        -- Drag helper for SatMap, HueBar, AlphaBar
        local function BindDrag(Target: GuiObject, OnPoint: (Vector2) -> ())
            Cleanup:Connect(Target.InputBegan, function(InputObj: InputObject)
                if not Input.IsClick(InputObj) or Picker.Destroyed then
                    return
                end
                local Dragging = true
                local EndConn: RBXScriptConnection?
                EndConn = InputObj.Changed:Connect(function()
                    if InputObj.UserInputState == Enum.UserInputState.End then
                        Dragging = false
                        if EndConn then
                            EndConn:Disconnect()
                            EndConn = nil
                        end
                    end
                end)
                while Dragging and not Picker.Destroyed and Target.Parent do
                    OnPoint(Input.MousePosition())
                    RunService.RenderStepped:Wait()
                end
            end)
        end

        BindDrag(SatMap, function(MousePos)
            local Pos, Size = SatMap.AbsolutePosition, SatMap.AbsoluteSize
            if Size.X <= 0 or Size.Y <= 0 then
                return
            end
            local NewS = math.clamp((MousePos.X - Pos.X) / Size.X, 0, 1)
            local NewV = 1 - math.clamp((MousePos.Y - Pos.Y) / Size.Y, 0, 1)
            if NewS ~= Picker.Sat or NewV ~= Picker.Vib then
                Picker.Sat, Picker.Vib = NewS, NewV
                Picker:Update()
            end
        end)

        BindDrag(HueBar, function(MousePos)
            local Pos, Size = HueBar.AbsolutePosition, HueBar.AbsoluteSize
            if Size.Y <= 0 then
                return
            end
            local NewH = math.clamp((MousePos.Y - Pos.Y) / Size.Y, 0, 1)
            if NewH ~= Picker.Hue then
                Picker.Hue = NewH
                Picker:Update()
            end
        end)

        if AlphaBar then
            BindDrag(AlphaBar, function(MousePos)
                local Pos, Size = (AlphaBar :: ImageButton).AbsolutePosition, (AlphaBar :: ImageButton).AbsoluteSize
                if Size.Y <= 0 then
                    return
                end
                local NewA = math.clamp((MousePos.Y - Pos.Y) / Size.Y, 0, 1)
                if NewA ~= Picker.Transparency then
                    Picker.Transparency = NewA
                    Picker:Update()
                end
            end)
        end

        Cleanup:Connect(HexBox.FocusLost, function(Enter)
            if not Enter then
                Picker:Display()
                return
            end
            local Ok, Color = pcall(Color3.fromHex, HexBox.Text)
            if Ok and typeof(Color) == "Color3" then
                Picker:SetValueRGB(Color)
            else
                Picker:Display()
            end
        end)

        Cleanup:Connect(RgbBox.FocusLost, function(Enter)
            if not Enter then
                Picker:Display()
                return
            end
            local R, G, B = string.match(RgbBox.Text, "(%d+)%s*,%s*(%d+)%s*,%s*(%d+)")
            if R and G and B then
                Picker:SetValueRGB(Color3.fromRGB(math.clamp(tonumber(R) or 0, 0, 255), math.clamp(tonumber(G) or 0, 0, 255), math.clamp(tonumber(B) or 0, 0, 255)))
            else
                Picker:Display()
            end
        end)

        Input.Track(Swatch, {
            Press = function(P)
                if not ParentObj.Disabled then
                    Animator.Press(Swatch, P, 0.9)
                end
            end,
            Click = function()
                if not ParentObj.Disabled then
                    ColorPopup:Toggle()
                end
            end,
            RightClick = function()
                if not ParentObj.Disabled then
                    ContextPopup:Toggle()
                end
            end,
        }, Cleanup)

        function Picker:Destroy()
            if Picker.Destroyed then
                return
            end
            Picker.Destroyed = true
            Cleanup:Clean()
            ColorPopup:Destroy()
            ContextPopup:Destroy()
            Swatch:Destroy()
            if Idx ~= nil then
                Library.Options[Idx] = nil
            end
            if ParentObj.Addons then
                local AddonIdx = table.find(ParentObj.Addons, Picker)
                if AddonIdx then
                    table.remove(ParentObj.Addons, AddonIdx)
                end
            end
        end

        ParentObj.Addons = ParentObj.Addons or {}
        table.insert(ParentObj.Addons, Picker)
        if Idx ~= nil then
            Library.Options[Idx] = Picker
        end

        Picker:Update(true)
        return ParentObj
    end

    return ColorPicker
end

__MODULES["elements/Settings"] = function()
    --[[
        elements/Settings
        Gear icon addon that opens a frosted-glass popover container capable of
        hosting any child elements (toggles, sliders, dropdowns, etc.).
    ]]

    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Popup = __require("overlay/Popup")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local Settings = {}
    Settings.ContainerMeta = nil -- assigned by containers/BaseContainer

    function Settings.Create(ParentObj: any, Info: { [string]: any }?)
        if ParentObj.Settings and not ParentObj.Settings.Destroyed then
            return ParentObj.Settings
        end

        local Config = Util.Validate(Info, { Width = 240 })
        local Cleanup = Maid.new()

        local Host: GuiObject = ParentObj.AddonHost or ParentObj.Holder
        local GearBtn = Primitives.IconButton({
            Icon = "settings",
            Size = 22,
            IconSize = 13,
            Round = false,
            LayoutOrder = 20,
            ZIndex = (Host.ZIndex or 1) + 1,
            Parent = Host,
        })
        Cleanup:Give(GearBtn)

        local Pop = Popup.Create({
            Anchor = GearBtn.Button,
            Size = UDim2.fromOffset(Config.Width or 240, 0),
            Placement = "bottom",
            AutoHeight = true,
            Radius = Primitives.Radius.Card,
            OnToggle = function(Active)
                GearBtn:SetActive(Active)
            end,
        })

        local Body = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            ZIndex = 2,
            Parent = Pop.Frame,
        })
        Create.Padding(Body, 10, 10, 10, 10)
        Create.List(Body, Enum.FillDirection.Vertical, 8)

        local Handle = {
            Type = "Settings",
            Parent = ParentObj,
            Container = Body,
            Holder = Body,
            Menu = Pop,
            Elements = {},
            DependencyBoxes = {},
            Width = Config.Width or 240,
            Destroyed = false,
            Maid = Cleanup,
        }

        function Handle:Resize()
            if Pop.Active then
                Pop:Reposition()
            end
        end

        function Handle:SetWidth(Width: number?)
            Handle.Width = Width or 240
            Pop:SetSize(UDim2.fromOffset(Handle.Width, 0))
        end

        function Handle:Open()
            if not ParentObj.Disabled then
                Pop:Open()
            end
        end

        function Handle:Close()
            Pop:Close()
        end

        function Handle:Toggle()
            if Pop.Active then
                Handle:Close()
            else
                Handle:Open()
            end
        end

        function Handle:Update()
            local Disabled = ParentObj.Disabled == true
            GearBtn.Button.Active = not Disabled
            if Disabled then
                Handle:Close()
            end
        end

        function Handle:Destroy()
            if Handle.Destroyed then
                return
            end
            Handle.Destroyed = true
            for Index = #Handle.Elements, 1, -1 do
                local Elem = Handle.Elements[Index]
                if Elem and Elem.Destroy then
                    Elem:Destroy()
                end
            end
            table.clear(Handle.Elements)
            Cleanup:Clean()
            Pop:Destroy()
            if ParentObj.Settings == Handle then
                ParentObj.Settings = nil
            end
        end

        GearBtn.Button.Activated:Connect(function()
            Handle:Toggle()
        end)

        if Settings.ContainerMeta then
            setmetatable(Handle, Settings.ContainerMeta)
        end

        ParentObj.Addons = ParentObj.Addons or {}
        table.insert(ParentObj.Addons, Handle)
        ParentObj.Settings = Handle

        return Handle
    end

    return Settings
end

__MODULES["elements/Addons"] = function()
    --[[
        elements/Addons
        Shared metatable giving Toggles, Labels, Buttons, Inputs and Dropdowns
        fluent :AddKeyPicker / :AddColorPicker / :AddSettings methods.
    ]]

    local KeyPicker = __require("elements/KeyPicker")
    local ColorPicker = __require("elements/ColorPicker")
    local Settings = __require("elements/Settings")

    local Addons = {}

    local Methods = {}

    function Methods:AddKeyPicker(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then
            return self
        end
        return KeyPicker.Create(self, Idx, Info)
    end

    function Methods:AddColorPicker(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then
            return self
        end
        return ColorPicker.Create(self, Idx, Info)
    end

    function Methods:AddSettings(Info: { [string]: any }?)
        if self.Destroyed then
            return nil
        end
        return Settings.Create(self, Info)
    end

    Addons.Meta = { __index = Methods }
    Addons.Methods = Methods

    function Addons.UpdateAll(Parent: any)
        if not Parent or not Parent.Addons then
            return
        end
        for _, Addon in Parent.Addons do
            if Addon.Update then
                Addon:Update()
            end
        end
    end

    function Addons.DestroyAll(Parent: any)
        if not Parent or not Parent.Addons then
            return
        end
        for Index = #Parent.Addons, 1, -1 do
            local Addon = Parent.Addons[Index]
            if Addon and Addon.Destroy then
                Addon:Destroy()
            end
        end
        table.clear(Parent.Addons)
    end

    return Addons
end

__MODULES["elements/Toggle"] = function()
    --[[
        elements/Toggle
        Frosted liquid-glass Switch (pill track + spring knob) and Checkbox
        (rounded glass square + check icon). Both share identical API and support
        addons (KeyPicker, ColorPicker, Settings), Risky styling, Disabled state,
        Tooltips and DependencyBox updates.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Tooltip = __require("overlay/Tooltip")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Addons = __require("elements/Addons")

    local New = Create.New

    local Toggle = {}

    local DefaultInfo = {
        Text = "Toggle",
        Default = false,
        Callback = function() end,
        Changed = function() end,
        Risky = false,
        Disabled = false,
        Visible = true,
        Tooltip = nil,
        DisabledTooltip = nil,
    }

    local function CreateToggle(Groupbox: any, Idx: any, Info: { [string]: any }?, Variant: "Switch" | "Checkbox")
        local Config = Util.Validate(Info, DefaultInfo)
        local Cleanup = Maid.new()

        local Row = New("TextButton", {
            Name = "Toggle_" .. tostring(Idx),
            Active = not Config.Disabled,
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 28),
            Visible = Config.Visible,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })
        Create.Corner(Row, Primitives.Radius.Small)
        Create.Padding(Row, 0, 6, 0, 6)

        local Label = New("TextLabel", {
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(if Variant == "Checkbox" then 28 else 0, 0),
            Size = UDim2.new(1, if Variant == "Checkbox" then -28 else -44, 1, 0),
            Text = Config.Text,
            FontFace = "FontMedium",
            TextColor3 = if Config.Risky then "RedColor" else "FontColor",
            TextSize = 13,
            TextTransparency = 0.25,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = Row.ZIndex + 1,
            Parent = Row,
        })

        -- Right-aligned addon host (sits to the left of the switch, or on the right for checkbox)
        local AddonHost = New("Frame", {
            Name = "Addons",
            AnchorPoint = Vector2.new(1, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            Position = UDim2.new(1, if Variant == "Switch" then -44 else 0, 0.5, 0),
            Size = UDim2.fromOffset(0, 22),
            ZIndex = Row.ZIndex + 1,
            Parent = Row,
        })
        Create.List(AddonHost, Enum.FillDirection.Horizontal, 5, {
            HorizontalAlignment = Enum.HorizontalAlignment.Right,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        local SwitchTrack: Frame?
        local SwitchStroke: UIStroke?
        local Knob: Frame?
        local BoxFrame: Frame?
        local BoxStroke: UIStroke?
        local CheckIcon: ImageLabel?

        if Variant == "Switch" then
            SwitchTrack = New("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                Position = UDim2.fromScale(1, 0.5),
                Size = UDim2.fromOffset(36, 20),
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = "ControlTransparency",
                ZIndex = Row.ZIndex + 1,
                Parent = Row,
            })
            Create.Corner(SwitchTrack :: Frame, "full")
            Create.Padding(SwitchTrack :: Frame, 2, 2, 2, 2)
            SwitchStroke = Create.Stroke(SwitchTrack :: Frame)

            Knob = New("Frame", {
                BackgroundColor3 = "FontColor",
                Size = UDim2.fromOffset(16, 16),
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.fromScale(0, 0.5),
                ZIndex = Row.ZIndex + 2,
                Parent = SwitchTrack,
            })
            Create.Corner(Knob :: Frame, "full")
        else
            BoxFrame = New("Frame", {
                AnchorPoint = Vector2.new(0, 0.5),
                Position = UDim2.fromScale(0, 0.5),
                Size = UDim2.fromOffset(18, 18),
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = "ControlTransparency",
                ZIndex = Row.ZIndex + 1,
                Parent = Row,
            })
            Create.Corner(BoxFrame :: Frame, Primitives.Radius.Small)
            BoxStroke = Create.Stroke(BoxFrame :: Frame)

            CheckIcon = Icons.Create("check", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(12, 12),
                ImageTransparency = 1,
                ZIndex = Row.ZIndex + 2,
                Parent = BoxFrame,
            })
        end

        local Obj = {
            Type = "Toggle",
            Variant = Variant,
            Idx = Idx,
            Parent = Groupbox,
            Holder = Row,
            TextLabel = Label,
            AddonHost = AddonHost,
            Text = Config.Text,
            Value = Config.Default == true,
            Default = Config.Default == true,
            Risky = Config.Risky == true,
            Disabled = Config.Disabled == true,
            Visible = Config.Visible ~= false,
            Tooltip = Config.Tooltip,
            DisabledTooltip = Config.DisabledTooltip,
            TooltipTable = nil,
            Callback = Config.Callback,
            Changed = Config.Changed,
            Addons = {},
            AnyKeyPickerPicking = false,
            Destroyed = false,
            Maid = Cleanup,
        }

        local Hovered = false
        function Obj:Display()
            if Obj.Destroyed or Library.Unloaded then
                return
            end

            local On = Obj.Value
            local Disabled = Obj.Disabled
            local Accent: Color3 = Theme.Get("AccentColor")
            local Main: Color3 = Theme.Get("MainColor")
            local Outline: Color3 = Theme.Get("OutlineColor")
            local ControlT: number = Theme.Get("ControlTransparency")

            Animator.Tween(Row, {
                BackgroundTransparency = if Hovered and not Disabled then 0.72 else 1,
            }, "Fast")
            Animator.Tween(Label, {
                TextTransparency = if Disabled then 0.65 elseif On or Hovered then 0 else 0.28,
            }, "Fast")

            if Variant == "Switch" and SwitchTrack and SwitchStroke and Knob then
                local TargetPos = if On then UDim2.fromScale(1, 0.5) else UDim2.fromScale(0, 0.5)
                local TargetAnchor = if On then Vector2.new(1, 0.5) else Vector2.new(0, 0.5)
                Animator.Tween(SwitchTrack, {
                    BackgroundColor3 = if On then Accent else Main,
                    BackgroundTransparency = if Disabled then 0.7 elseif On then 0.05 else ControlT,
                }, "Fast")
                Animator.Tween(SwitchStroke, {
                    Color = if On then Accent else Outline,
                    Transparency = if Disabled then 0.75 elseif On then 0.25 else Theme.Get("StrokeTransparency"),
                }, "Fast")
                Animator.Tween(Knob, {
                    AnchorPoint = TargetAnchor,
                    Position = TargetPos,
                    BackgroundColor3 = if On then Util.Contrast(Accent) else Theme.Get("FontColor"),
                    BackgroundTransparency = if Disabled then 0.5 else 0,
                }, "Spring")
            elseif BoxFrame and BoxStroke and CheckIcon then
                Animator.Tween(BoxFrame, {
                    BackgroundColor3 = if On then Accent else Main,
                    BackgroundTransparency = if Disabled then 0.7 elseif On then 0.05 else ControlT,
                }, "Fast")
                Animator.Tween(BoxStroke, {
                    Color = if On then Accent else Outline,
                    Transparency = if Disabled then 0.75 elseif On then 0.2 else Theme.Get("StrokeTransparency"),
                }, "Fast")
                Animator.Tween(CheckIcon, {
                    ImageColor3 = Util.Contrast(Accent),
                    ImageTransparency = if On then (if Disabled then 0.5 else 0) else 1,
                }, "Fast")
            end
        end

        function Obj:UpdateColors()
            Obj:Display()
        end

        function Obj:OnChanged(Callback: (boolean) -> ())
            Obj.Changed = Callback
        end

        function Obj:SetValue(Value: boolean)
            local NewVal = Value == true
            Obj.Value = NewVal
            Obj:Display()

            for _, Addon in Obj.Addons do
                if Addon.Type == "KeyPicker" and Addon.SyncToggleState then
                    Addon.Toggled = NewVal
                    Addon:Update()
                end
            end

            if not Obj.Disabled and Library.UpdateDependencyBoxes then
                Library:UpdateDependencyBoxes()
            end

            if not Obj.Disabled and not Obj.AnyKeyPickerPicking then
                Util.SafeCall(Obj.Callback, NewVal)
                Util.SafeCall(Obj.Changed, NewVal)
            end
        end

        function Obj:SetDisabled(Disabled: boolean)
            Obj.Disabled = Disabled == true
            Row.Active = not Obj.Disabled
            if Obj.TooltipTable then
                Obj.TooltipTable.Disabled = Obj.Disabled
            end
            Addons.UpdateAll(Obj)
            Obj:Display()
            if Library.UpdateDependencyBoxes then
                Library:UpdateDependencyBoxes()
            end
        end

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            Row.Visible = Obj.Visible
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Obj:SetText(Text: string)
            Obj.Text = tostring(Text)
            Label.Text = Obj.Text
        end

        function Obj:Destroy()
            if Obj.Destroyed then
                return
            end
            Obj.Destroyed = true
            Addons.DestroyAll(Obj)
            if Obj.TooltipTable then
                Obj.TooltipTable:Destroy()
            end
            Cleanup:Clean()
            Row:Destroy()

            local ElemIdx = table.find(Groupbox.Elements, Obj)
            if ElemIdx then
                table.remove(Groupbox.Elements, ElemIdx)
            end
            if Idx ~= nil then
                Library.Toggles[Idx] = nil
            end
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        Input.Track(Row, {
            Hover = function(H)
                Hovered = H
                Obj:Display()
            end,
            Press = function(P)
                if not Obj.Disabled then
                    if SwitchTrack then
                        Animator.Press(SwitchTrack, P, 0.92)
                    elseif BoxFrame then
                        Animator.Press(BoxFrame, P, 0.9)
                    end
                end
            end,
            Click = function()
                if not Obj.Disabled then
                    Obj:SetValue(not Obj.Value)
                end
            end,
        }, Cleanup)

        Cleanup:Give(Theme.OnUpdate(function()
            Obj:Display()
        end))

        if typeof(Obj.Tooltip) == "string" or typeof(Obj.DisabledTooltip) == "string" then
            Obj.TooltipTable = Tooltip.Attach(Row, Obj.Tooltip, Obj.DisabledTooltip)
            Obj.TooltipTable.Disabled = Obj.Disabled
        end

        setmetatable(Obj, Addons.Meta)
        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then
            Library.Toggles[Idx] = Obj
        end

        Obj:Display()
        if Groupbox.Resize then
            Groupbox:Resize()
        end

        return Obj
    end

    function Toggle.Create(Groupbox: any, Idx: any, Info: { [string]: any }?)
        if Library.ForceCheckbox then
            return CreateToggle(Groupbox, Idx, Info, "Checkbox")
        end
        return CreateToggle(Groupbox, Idx, Info, "Switch")
    end

    function Toggle.CreateCheckbox(Groupbox: any, Idx: any, Info: { [string]: any }?)
        return CreateToggle(Groupbox, Idx, Info, "Checkbox")
    end

    return Toggle
end

__MODULES["elements/Button"] = function()
    --[[
        elements/Button
        Frosted glass action button supporting:
          - Icon + optional frosted Badge pill (SetBadge)
          - DoubleClick confirmation with customizable ConfirmText
          - HoldTime (hold-to-trigger with smooth animated fill bar)
          - Cooldown / Timeout (post-click countdown label + draining bar)
          - Loading state (SetLoading with spinning loader icon)
          - Risky styling, Disabled state, Tooltips
          - SubButton (split row via Button:AddButton)
          - KeyPicker ("Press") & Settings addons
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Tooltip = __require("overlay/Tooltip")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Addons = __require("elements/Addons")

    local New = Create.New
    local RunService = Services.RunService

    local Button = {}

    local function ParseArgs(...: any): { [string]: any }
        local First, Second = select(1, ...), select(2, ...)
        local Info: { [string]: any } = {}
        if typeof(First) == "table" or typeof(Second) == "table" then
            local Params = if typeof(First) == "table" then First else Second
            Info.Text = Params.Text or ""
            Info.Func = Params.Func or Params.Callback or function() end
            Info.DoubleClick = Params.DoubleClick == true
            Info.ConfirmText = Params.ConfirmText or "Confirm?"
            Info.HoldTime = tonumber(Params.HoldTime) or 0
            Info.Cooldown = tonumber(Params.Cooldown or Params.Timeout) or 0
            Info.Badge = Params.Badge
            Info.Primary = Params.Primary == true or Params.Variant == "Primary"
            Info.Icon = Params.Icon or Params.IconName
            Info.Tooltip = Params.Tooltip
            Info.DisabledTooltip = Params.DisabledTooltip
            Info.Risky = Params.Risky == true
            Info.Disabled = Params.Disabled == true
            Info.Visible = if typeof(Params.Visible) == "boolean" then Params.Visible else true
            Info.Idx = if typeof(Second) == "table" then First else nil
        else
            Info.Text = First or ""
            Info.Func = Second or function() end
            Info.DoubleClick = false
            Info.ConfirmText = "Confirm?"
            Info.HoldTime = 0
            Info.Cooldown = 0
            Info.Visible = true
            Info.Idx = select(3, ...)
        end
        return Info
    end

    local function BuildOne(Groupbox: any, Holder: Frame, Info: { [string]: any }, IsSub: boolean)
        local Cleanup = Maid.new()

        local Base = New("TextButton", {
            Name = if IsSub then "SubButton" else "Button",
            Active = not Info.Disabled,
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = "ControlTransparency",
            LayoutOrder = if IsSub then 2 else 0,
            Size = UDim2.fromScale(1, 1),
            ClipsDescendants = true,
            Visible = Info.Visible ~= false,
            ZIndex = (Holder.ZIndex or 1) + 1,
            Parent = Holder,
        })
        Create.Corner(Base, "full")
        local Stroke = Create.Stroke(Base)

        -- Progress fill overlay (used by HoldTime and Cooldown)
        local ProgressFill = New("Frame", {
            Name = "ProgressFill",
            BackgroundColor3 = if Info.Risky then "DestructiveColor" else "AccentColor",
            BackgroundTransparency = 0.72,
            Size = UDim2.fromScale(0, 1),
            Visible = false,
            ZIndex = Base.ZIndex + 1,
            Parent = Base,
        })

        -- Bottom hairline progress bar (crisp indicator during Hold / Cooldown)
        local ProgressLine = New("Frame", {
            Name = "ProgressLine",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            BackgroundColor3 = if Info.Risky then "RedColor" else "AccentColor",
            Size = UDim2.new(0, 0, 0, 2),
            Visible = false,
            ZIndex = Base.ZIndex + 3,
            Parent = Base,
        })

        local Content = New("Frame", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromScale(0, 1),
            ZIndex = Base.ZIndex + 2,
            Parent = Base,
        })
        Create.List(Content, Enum.FillDirection.Horizontal, 6, {
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        local IconImg = Icons.Create(Info.Icon, {
            Size = UDim2.fromOffset(14, 14),
            Visible = Info.Icon ~= nil,
            ImageColor3 = if Info.Risky then "RedColor" else "FontColor",
            ZIndex = Base.ZIndex + 2,
            Parent = Content,
        })

        local SpinnerImg = Icons.Create("loader-2", {
            Size = UDim2.fromOffset(14, 14),
            Visible = false,
            ImageColor3 = "AccentColor",
            ZIndex = Base.ZIndex + 2,
            Parent = Content,
        })

        local Label = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromScale(0, 1),
            Text = Info.Text,
            FontFace = "FontSemi",
            TextColor3 = if Info.Risky then "RedColor" else "FontColor",
            TextSize = 12,
            Visible = Info.Text ~= "",
            LayoutOrder = 1,
            ZIndex = Base.ZIndex + 2,
            Parent = Content,
        })

        -- Optional frosted pill badge (e.g. "HOLD", "NEW", "3s")
        local DefaultBadge = Info.Badge
        if DefaultBadge == nil and Info.HoldTime > 0 then
            DefaultBadge = string.format("HOLD %.1fs", Info.HoldTime)
        end

        local BadgePill = New("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            Position = UDim2.new(1, -6, 0.5, 0),
            Size = UDim2.fromOffset(0, 16),
            BackgroundColor3 = "BackgroundColor",
            BackgroundTransparency = 0.45,
            Visible = DefaultBadge ~= nil and DefaultBadge ~= "",
            ZIndex = Base.ZIndex + 2,
            Parent = Base,
        })
        Create.Corner(BadgePill, "full")
        Create.Padding(BadgePill, 0, 6, 0, 6)
        local BadgeLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromScale(0, 1),
            Text = tostring(DefaultBadge or ""),
            FontFace = "FontBold",
            TextSize = 9,
            TextTransparency = 0.2,
            ZIndex = Base.ZIndex + 3,
            Parent = BadgePill,
        })

        local Obj = {
            Type = if IsSub then "SubButton" else "Button",
            Idx = Info.Idx,
            Parent = Groupbox,
            Holder = Holder,
            Base = Base,
            Label = Label,
            TextLabel = Label,
            AddonHost = Holder,
            Text = Info.Text,
            Func = Info.Func,
            DoubleClick = Info.DoubleClick == true,
            ConfirmText = Info.ConfirmText,
            HoldTime = Info.HoldTime,
            Cooldown = Info.Cooldown,
            Badge = DefaultBadge,
            Primary = Info.Primary == true,
            Icon = Info.Icon,
            Risky = Info.Risky == true,
            Disabled = Info.Disabled == true,
            Loading = false,
            OnCooldown = false,
            Visible = Info.Visible ~= false,
            Tooltip = Info.Tooltip,
            DisabledTooltip = Info.DisabledTooltip,
            TooltipTable = nil,
            Addons = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        local Hovered = false
        local Confirming = false
        local Holding = false
        local StopSpin: (() -> ())?

        local function IsBlocked(): boolean
            return Obj.Disabled or Obj.Loading or Obj.OnCooldown
        end

        function Obj:UpdateColors()
            if Obj.Destroyed or Library.Unloaded then
                return
            end
            local Blocked = IsBlocked()
            local Accent: Color3 = Theme.Get("AccentColor")
            local IsDarkPill = Obj.Primary or Confirming
            local Fill: Color3 = if IsDarkPill
                then Accent
                elseif Hovered or Holding then Theme.Get("OutlineColor")
                else Theme.Get("MainColor")
            if IsDarkPill and Hovered and not Blocked then
                Fill = if Theme.Get("IsLight") then Util.Lighten(Accent, 0.1) else Util.Darken(Accent, 0.08)
            end
            local TextCol: Color3 = if IsDarkPill
                then Util.Contrast(Accent)
                elseif Obj.Risky then Theme.Get("RedColor")
                else Theme.Get("FontColor")

            Animator.Tween(Base, {
                BackgroundColor3 = Fill,
                BackgroundTransparency = if Blocked then 0.45 else 0,
            }, "Fast")
            Animator.Tween(Stroke, {
                Color = if IsDarkPill or Holding then Accent else Theme.Get("OutlineColor"),
                Transparency = if IsDarkPill then 1 elseif Blocked then 0.6 else Theme.Get("StrokeTransparency"),
            }, "Fast")
            Animator.Tween(Label, {
                TextColor3 = TextCol,
                TextTransparency = if Blocked then 0.55 elseif Hovered or Confirming or Holding then 0 else 0.12,
            }, "Fast")
            Animator.Tween(IconImg, {
                ImageColor3 = TextCol,
                ImageTransparency = if Blocked then 0.55 elseif Hovered or Confirming or Holding then 0 else 0.12,
            }, "Fast")
            ProgressFill.BackgroundColor3 = if Obj.Risky then Theme.Get("DestructiveColor") else Theme.Get("AccentColor")
            ProgressLine.BackgroundColor3 = if Obj.Risky then Theme.Get("RedColor") else Theme.Get("AccentColor")
        end

        local function StartCooldown()
            if Obj.Cooldown <= 0 then
                return
            end
            Obj.OnCooldown = true
            Base.Active = false
            ProgressFill.Visible = true
            ProgressLine.Visible = true
            ProgressFill.Size = UDim2.fromScale(1, 1)
            ProgressLine.Size = UDim2.new(1, 0, 0, 2)
            Obj:UpdateColors()

            local Start = os.clock()
            local Duration = Obj.Cooldown
            task.spawn(function()
                while Obj.OnCooldown and not Obj.Destroyed do
                    local Elapsed = os.clock() - Start
                    local Remaining = Duration - Elapsed
                    if Remaining <= 0 then
                        break
                    end
                    local Ratio = math.clamp(Remaining / Duration, 0, 1)
                    ProgressFill.Size = UDim2.fromScale(Ratio, 1)
                    ProgressLine.Size = UDim2.new(Ratio, 0, 0, 2)
                    Label.Text = string.format("%s (%.1fs)", Obj.Text, Remaining)
                    RunService.RenderStepped:Wait()
                end
                if Obj.Destroyed then
                    return
                end
                Obj.OnCooldown = false
                Base.Active = not Obj.Disabled
                ProgressFill.Visible = false
                ProgressLine.Visible = false
                Label.Text = Obj.Text
                Obj:UpdateColors()
            end)
        end

        local function TriggerAction()
            StartCooldown()
            Util.SafeCall(Obj.Func, Obj)
        end

        local ConfirmToken = 0
        local function HandleClick()
            if IsBlocked() or Obj.HoldTime > 0 then
                return
            end
            if Obj.DoubleClick then
                if not Confirming then
                    Confirming = true
                    ConfirmToken += 1
                    local Token = ConfirmToken
                    Label.Text = Obj.ConfirmText
                    Label.Visible = true
                    IconImg.Visible = false
                    Obj:UpdateColors()
                    task.delay(1.4, function()
                        if Token == ConfirmToken and Confirming and not Obj.Destroyed then
                            Confirming = false
                            Label.Text = Obj.Text
                            Label.Visible = Obj.Text ~= ""
                            IconImg.Visible = Obj.Icon ~= nil
                            Obj:UpdateColors()
                        end
                    end)
                    return
                end
                Confirming = false
                ConfirmToken += 1
                Label.Text = Obj.Text
                Label.Visible = Obj.Text ~= ""
                IconImg.Visible = Obj.Icon ~= nil
                Obj:UpdateColors()
            end
            TriggerAction()
        end

        -- Hold-to-confirm logic
        local HoldToken = 0
        local function BeginHold()
            if IsBlocked() or Obj.HoldTime <= 0 or Holding then
                return
            end
            Holding = true
            HoldToken += 1
            local Token = HoldToken
            ProgressFill.Visible = true
            ProgressLine.Visible = true
            ProgressFill.Size = UDim2.fromScale(0, 1)
            ProgressLine.Size = UDim2.new(0, 0, 0, 2)
            Obj:UpdateColors()

            local Start = os.clock()
            local Duration = Obj.HoldTime
            task.spawn(function()
                while Holding and Token == HoldToken and not Obj.Destroyed do
                    local Ratio = math.clamp((os.clock() - Start) / Duration, 0, 1)
                    ProgressFill.Size = UDim2.fromScale(Ratio, 1)
                    ProgressLine.Size = UDim2.new(Ratio, 0, 0, 2)
                    if Ratio >= 1 then
                        Holding = false
                        ProgressFill.Visible = false
                        ProgressLine.Visible = false
                        Obj:UpdateColors()
                        TriggerAction()
                        return
                    end
                    RunService.RenderStepped:Wait()
                end
            end)
        end

        local function CancelHold()
            if not Holding then
                return
            end
            Holding = false
            HoldToken += 1
            Animator.Tween(ProgressFill, { Size = UDim2.fromScale(0, 1) }, "Fast")
            Animator.Tween(ProgressLine, { Size = UDim2.new(0, 0, 0, 2) }, "Fast")
            task.delay(0.14, function()
                if not Holding and not Obj.OnCooldown and not Obj.Destroyed then
                    ProgressFill.Visible = false
                    ProgressLine.Visible = false
                end
            end)
            Obj:UpdateColors()
        end

        Input.Track(Base, {
            Hover = function(H)
                Hovered = H
                if not H then
                    CancelHold()
                end
                Obj:UpdateColors()
            end,
            Press = function(P)
                if not IsBlocked() then
                    Animator.Press(Base, P, 0.96)
                    if Obj.HoldTime > 0 then
                        if P then BeginHold() else CancelHold() end
                    end
                elseif not P then
                    CancelHold()
                end
            end,
            Click = HandleClick,
        }, Cleanup)

        Cleanup:Give(Theme.OnUpdate(function()
            Obj:UpdateColors()
        end))

        function Obj:SetDisabled(Disabled: boolean)
            Obj.Disabled = Disabled == true
            Base.Active = not IsBlocked()
            if Obj.TooltipTable then
                Obj.TooltipTable.Disabled = Obj.Disabled
            end
            Addons.UpdateAll(Obj)
            Obj:UpdateColors()
        end

        function Obj:SetLoading(Loading: boolean, LoadingText: string?)
            Obj.Loading = Loading == true
            Base.Active = not IsBlocked()
            if StopSpin then
                StopSpin()
                StopSpin = nil
            end
            if Obj.Loading then
                IconImg.Visible = false
                SpinnerImg.Visible = true
                StopSpin = Animator.Spin(SpinnerImg, 0.9)
                if LoadingText then
                    Label.Text = LoadingText
                end
            else
                SpinnerImg.Visible = false
                IconImg.Visible = Obj.Icon ~= nil
                Label.Text = Obj.Text
            end
            Obj:UpdateColors()
        end

        function Obj:SetBadge(Text: string?)
            Obj.Badge = Text
            local Show = typeof(Text) == "string" and Text ~= ""
            BadgeLabel.Text = Text or ""
            BadgePill.Visible = Show
        end

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            if IsSub then
                Base.Visible = Obj.Visible
            else
                Holder.Visible = Obj.Visible
            end
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Obj:SetText(Text: string)
            Obj.Text = tostring(Text)
            if not Confirming and not Obj.Loading and not Obj.OnCooldown then
                Label.Text = Obj.Text
                Label.Visible = Obj.Text ~= ""
            end
        end

        function Obj:SetIcon(Icon: any)
            Obj.Icon = Icon
            Icons.Apply(IconImg, Icon)
            IconImg.Visible = Icon ~= nil and not Confirming and not Obj.Loading
        end

        function Obj:Trigger()
            if not IsBlocked() then
                TriggerAction()
            end
        end

        Cleanup:Give(function()
            if StopSpin then
                StopSpin()
                StopSpin = nil
            end
        end)

        if typeof(Obj.Tooltip) == "string" or typeof(Obj.DisabledTooltip) == "string" then
            Obj.TooltipTable = Tooltip.Attach(Base, Obj.Tooltip, Obj.DisabledTooltip)
            Obj.TooltipTable.Disabled = Obj.Disabled
        end

        Obj.AddKeyPicker = Addons.Methods.AddKeyPicker
        Obj.AddSettings = Addons.Methods.AddSettings

        if Info.Idx ~= nil then
            Library.Buttons[Info.Idx] = Obj
        else
            table.insert(Library.Buttons, Obj)
        end

        Obj:UpdateColors()
        return Obj
    end

    function Button.Create(Groupbox: any, ...: any)
        local Info = ParseArgs(...)

        local Holder = New("Frame", {
            Name = "ButtonRow",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 32),
            Visible = Info.Visible ~= false,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })
        Create.List(Holder, Enum.FillDirection.Horizontal, 6, {
            HorizontalFlex = Enum.UIFlexAlignment.Fill,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        local Primary = BuildOne(Groupbox, Holder, Info, false)

        function Primary:AddButton(...: any)
            local SubInfo = ParseArgs(...)
            local Sub = BuildOne(Groupbox, Holder, SubInfo, true)
            Primary.SubButton = Sub

            function Sub:Destroy()
                if Sub.Destroyed then return end
                Sub.Destroyed = true
                Addons.DestroyAll(Sub)
                if Sub.TooltipTable then Sub.TooltipTable:Destroy() end
                Sub.Maid:Clean()
                Sub.Base:Destroy()
                if SubInfo.Idx ~= nil then Library.Buttons[SubInfo.Idx] = nil end
            end

            return Sub
        end

        function Primary:Destroy()
            if Primary.Destroyed then return end
            Primary.Destroyed = true
            if Primary.SubButton then Primary.SubButton:Destroy() end
            Addons.DestroyAll(Primary)
            if Primary.TooltipTable then Primary.TooltipTable:Destroy() end
            Primary.Maid:Clean()
            Holder:Destroy()

            local ElemIdx = table.find(Groupbox.Elements, Primary)
            if ElemIdx then table.remove(Groupbox.Elements, ElemIdx) end
            if Info.Idx ~= nil then Library.Buttons[Info.Idx] = nil end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        table.insert(Groupbox.Elements, Primary)
        if Groupbox.Resize then Groupbox:Resize() end

        return Primary
    end

    return Button
end

__MODULES["elements/Slider"] = function()
    --[[
        elements/Slider
        Liquid-glass horizontal slider inspired by the pill scrubber bar in the
        visual reference: clean track, bright accent fill, circular thumb that
        expands on hover/drag, value pill and optional right-click (or mobile
        double-tap) inline numeric editor.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Tooltip = __require("overlay/Tooltip")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New
    local RunService = Services.RunService

    local Slider = {}

    local DefaultInfo = {
        Text = "Slider",
        Default = 0,
        Min = 0,
        Max = 100,
        Rounding = 0,
        Prefix = "",
        Suffix = "",
        Compact = false,
        HideMax = false,
        FormatDisplayValue = nil,
        AllowRightClickInput = true,
        Callback = function() end,
        Changed = function() end,
        Disabled = false,
        Visible = true,
        Tooltip = nil,
        DisabledTooltip = nil,
    }

    function Slider.Create(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, DefaultInfo)
        local Cleanup = Maid.new()

        local Compact = Config.Compact == true
        local Holder = New("Frame", {
            Name = "Slider_" .. tostring(Idx),
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, if Compact then 26 else 44),
            Visible = Config.Visible ~= false,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })

        local HeaderRow: Frame?
        local TitleLabel: TextLabel?
        local ValueLabel: TextLabel

        if not Compact then
            HeaderRow = New("Frame", {
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, 18),
                ZIndex = Holder.ZIndex + 1,
                Parent = Holder,
            })
            TitleLabel = New("TextLabel", {
                Size = UDim2.new(0.65, 0, 1, 0),
                Text = Config.Text,
                FontFace = "FontMedium",
                TextSize = 13,
                TextTransparency = 0.15,
                TextTruncate = Enum.TextTruncate.AtEnd,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = Holder.ZIndex + 1,
                Parent = HeaderRow,
            })
            ValueLabel = New("TextLabel", {
                AnchorPoint = Vector2.new(1, 0),
                Position = UDim2.fromScale(1, 0),
                Size = UDim2.new(0.35, 0, 1, 0),
                Text = "",
                FontFace = "FontSemi",
                TextSize = 12,
                TextTransparency = 0.3,
                TextXAlignment = Enum.TextXAlignment.Right,
                ZIndex = Holder.ZIndex + 1,
                Parent = HeaderRow,
            })
        end

        -- Hitbox for comfortable dragging
        local Hitbox = New("TextButton", {
            Active = not Config.Disabled,
            AnchorPoint = Vector2.new(0, 1),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, if Compact then 24 else 22),
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })

        local Track = New("Frame", {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromScale(0, 0.5),
            Size = UDim2.new(1, 0, 0, if Compact then 18 else 6),
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = "ControlTransparency",
            ClipsDescendants = Compact,
            ZIndex = Hitbox.ZIndex + 1,
            Parent = Hitbox,
        })
        Create.Corner(Track, if Compact then Primitives.Radius.Small else "full")
        if Compact then
            Create.Stroke(Track)
        end

        local Fill = New("Frame", {
            BackgroundColor3 = "AccentColor",
            Size = UDim2.fromScale(0, 1),
            ZIndex = Track.ZIndex + 1,
            Parent = Track,
        })
        Create.Corner(Fill, if Compact then Primitives.Radius.Small else "full")

        local Thumb: Frame?
        if not Compact then
            Thumb = New("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0, 0.5),
                Size = UDim2.fromOffset(12, 12),
                BackgroundColor3 = "AccentColor",
                ZIndex = Track.ZIndex + 2,
                Parent = Track,
            })
            Create.Corner(Thumb :: Frame, "full")
            Create.Stroke(Thumb :: Frame, "BackgroundColor", 0.2, 1.5)
        else
            ValueLabel = New("TextLabel", {
                Size = UDim2.fromScale(1, 1),
                Text = "",
                FontFace = "FontSemi",
                TextSize = 11,
                ZIndex = Track.ZIndex + 2,
                Parent = Track,
            })
        end

        local EditBox: TextBox?
        if Config.AllowRightClickInput then
            EditBox = New("TextBox", {
                AnchorPoint = Vector2.new(1, 0),
                Position = if Compact then UDim2.fromScale(1, 0) else UDim2.fromScale(1, 0),
                Size = if Compact then UDim2.fromScale(1, 1) else UDim2.fromOffset(68, 18),
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = 0.15,
                FontFace = "FontSemi",
                TextSize = 11,
                Visible = false,
                ZIndex = Holder.ZIndex + 5,
                Parent = if Compact then Track else HeaderRow,
            })
            Create.Corner(EditBox :: TextBox, Primitives.Radius.Small)
            Create.Stroke(EditBox :: TextBox, "AccentColor", 0.2)
        end

        local Clamped = Util.Round(math.clamp(Config.Default, Config.Min, Config.Max), Config.Rounding)
        local Obj = {
            Type = "Slider",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            Text = Config.Text,
            Value = Clamped,
            Default = Clamped,
            Min = Config.Min,
            Max = Config.Max,
            Rounding = Config.Rounding,
            Prefix = Config.Prefix,
            Suffix = Config.Suffix,
            Compact = Compact,
            HideMax = Config.HideMax == true,
            FormatDisplayValue = Config.FormatDisplayValue,
            Disabled = Config.Disabled == true,
            Visible = Config.Visible ~= false,
            Tooltip = Config.Tooltip,
            DisabledTooltip = Config.DisabledTooltip,
            TooltipTable = nil,
            Callback = Config.Callback,
            Changed = Config.Changed,
            Destroyed = false,
            Maid = Cleanup,
        }

        local Hovered = false
        local Dragging = false

        local function FormatText(): string
            if typeof(Obj.FormatDisplayValue) == "function" then
                local Custom = Obj.FormatDisplayValue(Obj, Obj.Value)
                if Custom ~= nil then
                    return tostring(Custom)
                end
            end
            local ValStr = Util.FormatNumber(Obj.Value, Obj.Rounding)
            if Compact then
                return string.format("%s: %s%s%s", Obj.Text, Obj.Prefix, ValStr, Obj.Suffix)
            elseif Obj.HideMax then
                return string.format("%s%s%s", Obj.Prefix, ValStr, Obj.Suffix)
            end
            local MaxStr = Util.FormatNumber(Obj.Max, Obj.Rounding)
            return string.format("%s%s%s / %s%s%s", Obj.Prefix, ValStr, Obj.Suffix, Obj.Prefix, MaxStr, Obj.Suffix)
        end

        function Obj:Display()
            if Obj.Destroyed or Library.Unloaded then
                return
            end
            local Span = math.max(Obj.Max - Obj.Min, 1e-6)
            local Ratio = math.clamp((Obj.Value - Obj.Min) / Span, 0, 1)

            ValueLabel.Text = FormatText()
            Fill.Size = UDim2.fromScale(Ratio, 1)
            if Thumb then
                Thumb.Position = UDim2.fromScale(Ratio, 0.5)
                local ThumbSize = if Dragging then 15 elseif Hovered then 14 else 11
                Animator.Tween(Thumb, {
                    Size = UDim2.fromOffset(ThumbSize, ThumbSize),
                    BackgroundColor3 = if Obj.Disabled then Theme.Get("OutlineColor") else Theme.Get("AccentColor"),
                }, "Fast")
            end

            Fill.BackgroundColor3 = if Obj.Disabled then Theme.Get("OutlineColor") else Theme.Get("AccentColor")
            if TitleLabel then
                TitleLabel.TextTransparency = if Obj.Disabled then 0.65 elseif Hovered or Dragging then 0 else 0.18
            end
            ValueLabel.TextTransparency = if Obj.Disabled then 0.65 elseif Hovered or Dragging then 0 else 0.3
        end

        function Obj:UpdateColors()
            Obj:Display()
        end

        function Obj:OnChanged(Callback: (number) -> ())
            Obj.Changed = Callback
        end

        function Obj:SetValue(Raw: any)
            local Num = tonumber(Raw)
            if not Num then
                return
            end
            Num = Util.Round(math.clamp(Num, Obj.Min, Obj.Max), Obj.Rounding)
            if Num == Obj.Value then
                Obj:Display()
                return
            end
            Obj.Value = Num
            Obj:Display()
            if not Obj.Disabled then
                Util.SafeCall(Obj.Callback, Obj.Value)
                Util.SafeCall(Obj.Changed, Obj.Value)
            end
        end

        function Obj:SetMin(NewMin: number)
            assert(NewMin < Obj.Max, "Min must be less than Max")
            Obj.Min = NewMin
            Obj:SetValue(math.clamp(Obj.Value, Obj.Min, Obj.Max))
            Obj:Display()
        end

        function Obj:SetMax(NewMax: number)
            assert(NewMax > Obj.Min, "Max must be greater than Min")
            Obj.Max = NewMax
            Obj:SetValue(math.clamp(Obj.Value, Obj.Min, Obj.Max))
            Obj:Display()
        end

        function Obj:SetDisabled(Disabled: boolean)
            Obj.Disabled = Disabled == true
            Hitbox.Active = not Obj.Disabled
            if Obj.TooltipTable then
                Obj.TooltipTable.Disabled = Obj.Disabled
            end
            Obj:Display()
        end

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            Holder.Visible = Obj.Visible
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Obj:SetText(Text: string)
            Obj.Text = tostring(Text)
            if TitleLabel then
                TitleLabel.Text = Obj.Text
            else
                Obj:Display()
            end
        end

        function Obj:SetPrefix(Prefix: string)
            Obj.Prefix = tostring(Prefix)
            Obj:Display()
        end

        function Obj:SetSuffix(Suffix: string)
            Obj.Suffix = tostring(Suffix)
            Obj:Display()
        end

        function Obj:Destroy()
            if Obj.Destroyed then
                return
            end
            Obj.Destroyed = true
            if Obj.TooltipTable then
                Obj.TooltipTable:Destroy()
            end
            Cleanup:Clean()
            Holder:Destroy()

            local ElemIdx = table.find(Groupbox.Elements, Obj)
            if ElemIdx then
                table.remove(Groupbox.Elements, ElemIdx)
            end
            if Idx ~= nil then
                Library.Options[Idx] = nil
            end
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        if EditBox then
            Cleanup:Connect(EditBox.FocusLost, function()
                (EditBox :: TextBox).Visible = false
                ValueLabel.Visible = true
                local Num = tonumber((EditBox :: TextBox).Text)
                if Num then
                    Obj:SetValue(Num)
                end
            end)
        end

        local function OpenInlineEdit()
            if not EditBox or Obj.Disabled then
                return
            end
            EditBox.Text = tostring(Obj.Value)
            EditBox.Visible = true
            ValueLabel.Visible = false
            task.defer(function()
                if EditBox and EditBox.Parent then
                    EditBox:CaptureFocus()
                end
            end)
        end

        local LastTap = 0
        Cleanup:Connect(Hitbox.InputBegan, function(InputObj: InputObject)
            if Obj.Disabled then
                return
            end
            if InputObj.UserInputType == Enum.UserInputType.MouseButton2 then
                OpenInlineEdit()
                return
            end
            if not Input.IsClick(InputObj) then
                return
            end
            if Library.IsMobile and InputObj.UserInputType == Enum.UserInputType.Touch then
                local Now = os.clock()
                if Now - LastTap < 0.3 then
                    LastTap = 0
                    OpenInlineEdit()
                    return
                end
                LastTap = Now
            end

            Dragging = true
            Obj:Display()

            local EndConn: RBXScriptConnection?
            EndConn = InputObj.Changed:Connect(function()
                if InputObj.UserInputState == Enum.UserInputState.End then
                    Dragging = false
                    if EndConn then
                        EndConn:Disconnect()
                        EndConn = nil
                    end
                    Obj:Display()
                end
            end)

            while Dragging and not Obj.Destroyed and Track.Parent do
                local MouseX = Input.MousePosition().X
                local TrackX, TrackW = Track.AbsolutePosition.X, Track.AbsoluteSize.X
                if TrackW > 0 then
                    local Ratio = math.clamp((MouseX - TrackX) / TrackW, 0, 1)
                    local Raw = Obj.Min + (Obj.Max - Obj.Min) * Ratio
                    Obj:SetValue(Raw)
                end
                RunService.RenderStepped:Wait()
            end
        end)

        Input.Track(Hitbox, {
            Hover = function(H)
                Hovered = H
                Obj:Display()
            end,
        }, Cleanup)

        Cleanup:Give(Theme.OnUpdate(function()
            Obj:Display()
        end))

        if typeof(Obj.Tooltip) == "string" or typeof(Obj.DisabledTooltip) == "string" then
            Obj.TooltipTable = Tooltip.Attach(Hitbox, Obj.Tooltip, Obj.DisabledTooltip)
            Obj.TooltipTable.Disabled = Obj.Disabled
        end

        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then
            Library.Options[Idx] = Obj
        end

        Obj:Display()
        if Groupbox.Resize then
            Groupbox:Resize()
        end

        return Obj
    end

    return Slider
end

__MODULES["elements/Input"] = function()
    --[[
        elements/Input
        Frosted glass text field with animated accent focus stroke, optional
        numeric filtering, MaxLength, AllowEmpty/EmptyReset, VerifyValue, Finished
        mode and Settings addon.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Tooltip = __require("overlay/Tooltip")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Addons = __require("elements/Addons")

    local New = Create.New

    local InputElement = {}

    local DefaultInfo = {
        Text = "Input",
        Default = "",
        Finished = false,
        Numeric = false,
        ClearTextOnFocus = true,
        ClearTextOnBlur = false,
        Placeholder = "",
        AllowEmpty = true,
        EmptyReset = "---",
        MaxLength = nil,
        VerifyValue = nil,
        Callback = function() end,
        Changed = function() end,
        Disabled = false,
        Visible = true,
        Tooltip = nil,
        DisabledTooltip = nil,
    }

    function InputElement.Create(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, DefaultInfo)
        if typeof(Config.VerifyValue) == "function" then
            Config.Finished = true
        end
        local Cleanup = Maid.new()

        local HasTitle = typeof(Config.Text) == "string" and Config.Text ~= ""
        local Holder = New("Frame", {
            Name = "Input_" .. tostring(Idx),
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, if HasTitle then 50 else 30),
            Visible = Config.Visible ~= false,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })

        local Label = New("TextLabel", {
            Size = UDim2.new(1, 0, 0, 16),
            Text = Config.Text or "",
            FontFace = "FontMedium",
            TextSize = 13,
            TextTransparency = 0.15,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = HasTitle,
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })

        local FieldRow = New("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 30),
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })
        Create.List(FieldRow, Enum.FillDirection.Horizontal, 6, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        local Box = New("TextBox", {
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = "ControlTransparency",
            ClearTextOnFocus = not Config.Disabled and Config.ClearTextOnFocus,
            PlaceholderText = Config.Placeholder or "",
            Size = UDim2.fromScale(1, 1),
            Text = tostring(Config.Default or ""),
            TextEditable = not Config.Disabled,
            FontFace = "FontRegular",
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ClipsDescendants = true,
            ZIndex = FieldRow.ZIndex + 1,
            Parent = FieldRow,
        })
        New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = Box })
        Create.Corner(Box, Primitives.Radius.Control)
        Create.Padding(Box, 0, 10, 0, 10)
        local Stroke = Create.Stroke(Box)

        local Obj = {
            Type = "Input",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            Label = Label,
            Container = Box,
            AddonHost = FieldRow,
            Text = Config.Text,
            Value = tostring(Config.Default or ""),
            Default = tostring(Config.Default or ""),
            Finished = Config.Finished == true,
            Numeric = Config.Numeric == true,
            ClearTextOnFocus = Config.ClearTextOnFocus == true,
            ClearTextOnBlur = Config.ClearTextOnBlur == true,
            Placeholder = Config.Placeholder or "",
            AllowEmpty = Config.AllowEmpty ~= false,
            EmptyReset = Config.EmptyReset or "---",
            MaxLength = Config.MaxLength,
            VerifyValue = Config.VerifyValue,
            Disabled = Config.Disabled == true,
            Visible = Config.Visible ~= false,
            Tooltip = Config.Tooltip,
            DisabledTooltip = Config.DisabledTooltip,
            TooltipTable = nil,
            Callback = Config.Callback,
            Changed = Config.Changed,
            Addons = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        local Focused = false
        function Obj:UpdateColors()
            if Obj.Destroyed or Library.Unloaded then
                return
            end
            local Disabled = Obj.Disabled
            Label.TextTransparency = if Disabled then 0.65 else 0.15
            Box.TextTransparency = if Disabled then 0.65 else 0
            Animator.Tween(Box, {
                BackgroundTransparency = if Disabled then 0.72 elseif Focused then math.max(Theme.Get("ControlTransparency") - 0.18, 0) else Theme.Get("ControlTransparency"),
            }, "Fast")
            Animator.Tween(Stroke, {
                Color = if Focused and not Disabled then Theme.Get("AccentColor") else Theme.Get("OutlineColor"),
                Transparency = if Disabled then 0.75 elseif Focused then 0.15 else Theme.Get("StrokeTransparency"),
            }, "Fast")
        end

        function Obj:OnChanged(Callback: (string) -> ())
            Obj.Changed = Callback
        end

        function Obj:SetValue(Raw: any)
            local Text = tostring(Raw or "")
            if not Obj.AllowEmpty and Util.Trim(Text) == "" then
                Text = Obj.EmptyReset
            end
            if typeof(Obj.MaxLength) == "number" and #Text > Obj.MaxLength then
                Text = string.sub(Text, 1, Obj.MaxLength)
            end
            if Obj.Numeric and #Text > 0 and tonumber(Text) == nil then
                Text = Obj.Value
            end
            if typeof(Obj.VerifyValue) == "function" and Text ~= Obj.EmptyReset and Obj.VerifyValue(Text) ~= true then
                Text = Obj.EmptyReset
            end

            Obj.Value = Text
            if Box.Text ~= Text then
                Box.Text = Text
            end

            if not Obj.Disabled then
                Util.SafeCall(Obj.Callback, Obj.Value)
                Util.SafeCall(Obj.Changed, Obj.Value)
            end
        end

        function Obj:SetDisabled(Disabled: boolean)
            Obj.Disabled = Disabled == true
            Box.TextEditable = not Obj.Disabled
            Box.ClearTextOnFocus = not Obj.Disabled and Obj.ClearTextOnFocus
            if Obj.TooltipTable then
                Obj.TooltipTable.Disabled = Obj.Disabled
            end
            Addons.UpdateAll(Obj)
            Obj:UpdateColors()
        end

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            Holder.Visible = Obj.Visible
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Obj:SetText(Text: string)
            Obj.Text = tostring(Text)
            Label.Text = Obj.Text
            local Show = Obj.Text ~= ""
            Label.Visible = Show
            Holder.Size = UDim2.new(1, 0, 0, if Show then 50 else 30)
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Obj:Destroy()
            if Obj.Destroyed then
                return
            end
            Obj.Destroyed = true
            Addons.DestroyAll(Obj)
            if Obj.TooltipTable then
                Obj.TooltipTable:Destroy()
            end
            Cleanup:Clean()
            Holder:Destroy()

            local ElemIdx = table.find(Groupbox.Elements, Obj)
            if ElemIdx then
                table.remove(Groupbox.Elements, ElemIdx)
            end
            if Idx ~= nil then
                Library.Options[Idx] = nil
            end
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        Cleanup:Connect(Box.Focused, function()
            Focused = true
            Obj:UpdateColors()
        end)

        Cleanup:Connect(Box.FocusLost, function(Enter)
            Focused = false
            Obj:UpdateColors()
            if Obj.Finished then
                if Enter then
                    Obj:SetValue(Box.Text)
                elseif Obj.ClearTextOnBlur then
                    Box.Text = Obj.Value
                end
            end
        end)

        if not Obj.Finished then
            Cleanup:Connect(Box:GetPropertyChangedSignal("Text"), function()
                if Box.Text ~= Obj.Value then
                    Obj:SetValue(Box.Text)
                end
            end)
        end

        Cleanup:Give(Theme.OnUpdate(function()
            Obj:UpdateColors()
        end))

        if typeof(Obj.Tooltip) == "string" or typeof(Obj.DisabledTooltip) == "string" then
            Obj.TooltipTable = Tooltip.Attach(Box, Obj.Tooltip, Obj.DisabledTooltip)
            Obj.TooltipTable.Disabled = Obj.Disabled
        end

        Obj.AddSettings = Addons.Methods.AddSettings
        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then
            Library.Options[Idx] = Obj
        end

        Obj:UpdateColors()
        if Groupbox.Resize then
            Groupbox:Resize()
        end

        return Obj
    end

    return InputElement
end

__MODULES["elements/Dropdown"] = function()
    --[[
        elements/Dropdown
        Frosted-glass single & multi-select dropdown with virtualized row pooling,
        fuzzy search, drag-to-select (multi), player/team live lists with avatars,
        value images, disabled options, dividers and Settings addon.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Popup = __require("overlay/Popup")
    local Tooltip = __require("overlay/Tooltip")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Addons = __require("elements/Addons")

    local New = Create.New
    local UserInputService = Services.UserInputService

    local Dropdown = {}

    local DefaultInfo = {
        Text = nil,
        Values = {},
        DisabledValues = {},
        ValueImages = {},
        Default = nil,
        Multi = false,
        AllowNull = false,
        Searchable = false,
        DragSelect = false,
        MaxVisibleDropdownItems = 8,
        Expandable = true,
        KeepDisabledValuePosition = false,
        AutoWidth = false,
        SpecialType = nil,
        ExcludeLocalPlayer = false,
        EnablePlayerImages = true,
        FormatValue = nil,
        FormatDisplayValue = nil,
        FormatListValue = nil,
        Callback = function() end,
        Changed = function() end,
        Disabled = false,
        Visible = true,
        Tooltip = nil,
        DisabledTooltip = nil,
    }

    local function IsDivider(Value: any): boolean
        return typeof(Value) == "table" and Value.DropdownDivider == true
    end

    function Library:DropdownDivider(Title: string?)
        return { DropdownDivider = true, Title = Title }
    end

    function Dropdown.Create(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, DefaultInfo)
        local Cleanup = Maid.new()

        if Config.SpecialType == "Player" then
            Config.Values = Util.GetPlayers(Config.ExcludeLocalPlayer)
            Config.AllowNull = true
        elseif Config.SpecialType == "Team" then
            Config.Values = Util.GetTeams()
            Config.AllowNull = true
        end

        local HasTitle = typeof(Config.Text) == "string" and Config.Text ~= ""
        local Holder = New("Frame", {
            Name = "Dropdown_" .. tostring(Idx),
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, if HasTitle then 50 else 30),
            Visible = Config.Visible ~= false,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })

        local Label = New("TextLabel", {
            Size = UDim2.new(1, 0, 0, 16),
            Text = Config.Text or "",
            FontFace = "FontMedium",
            TextSize = 13,
            TextTransparency = 0.15,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = HasTitle,
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })

        local FieldRow = New("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            BackgroundTransparency = 1,
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 30),
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })
        Create.List(FieldRow, Enum.FillDirection.Horizontal, 6, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        local Trigger = New("TextButton", {
            Active = not Config.Disabled,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromScale(1, 1),
            ClipsDescendants = true,
            ZIndex = FieldRow.ZIndex + 1,
            Parent = FieldRow,
        })
        New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = Trigger })
        Create.Corner(Trigger, "full")
        Create.Padding(Trigger, 0, 12, 0, 12)
        local TriggerStroke = Create.Stroke(Trigger)

        local DisplayIcon = Icons.Create(nil, {
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.fromScale(0, 0.5),
            Size = UDim2.fromOffset(16, 16),
            Visible = false,
            ZIndex = Trigger.ZIndex + 1,
            Parent = Trigger,
        })
        Create.Corner(DisplayIcon, 4)

        local DisplayLabel = New("TextLabel", {
            Size = UDim2.new(1, -20, 1, 0),
            Text = "---",
            FontFace = "FontRegular",
            TextSize = 13,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = Trigger.ZIndex + 1,
            Parent = Trigger,
        })

        local SearchBox: TextBox?
        if Config.Searchable then
            SearchBox = New("TextBox", {
                BackgroundTransparency = 1,
                PlaceholderText = "Search...",
                Size = UDim2.new(1, -20, 1, 0),
                FontFace = "FontRegular",
                TextSize = 13,
                TextXAlignment = Enum.TextXAlignment.Left,
                Visible = false,
                ZIndex = Trigger.ZIndex + 2,
                Parent = Trigger,
            })
        end

        local Chevron = Icons.Create("chevron-down", {
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.fromScale(1, 0.5),
            Size = UDim2.fromOffset(14, 14),
            ImageTransparency = 0.3,
            ZIndex = Trigger.ZIndex + 1,
            Parent = Trigger,
        })

        local Obj = {
            Type = "Dropdown",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            Label = Label,
            Container = Trigger,
            AddonHost = FieldRow,
            Text = Config.Text,
            Value = if Config.Multi then {} else nil,
            Values = Config.Values,
            DefaultValues = Config.Values,
            DisabledValues = Config.DisabledValues,
            ValueImages = Config.ValueImages,
            Multi = Config.Multi == true,
            AllowNull = Config.AllowNull == true,
            DragSelect = Config.Multi == true and not Library.IsMobile and Config.DragSelect == true,
            KeepDisabledValuePosition = Config.KeepDisabledValuePosition == true,
            AutoWidth = Config.AutoWidth == true,
            SpecialType = Config.SpecialType,
            ExcludeLocalPlayer = Config.ExcludeLocalPlayer == true,
            EnablePlayerImages = Config.EnablePlayerImages ~= false,
            FormatValue = Config.FormatValue,
            FormatDisplayValue = Config.FormatDisplayValue,
            FormatListValue = Config.FormatListValue,
            Disabled = Config.Disabled == true,
            Visible = Config.Visible ~= false,
            Tooltip = Config.Tooltip,
            DisabledTooltip = Config.DisabledTooltip,
            TooltipTable = nil,
            Callback = Config.Callback,
            Changed = Config.Changed,
            Addons = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        local ItemHeight = 28
        local MaxVisible = math.max(1, Config.MaxVisibleDropdownItems or 8)
        local Expanded = false
        local Expandable = Config.Expandable ~= false
        local ShowToolbar = Expandable or Obj.Multi
        local ToolbarH = if ShowToolbar then 28 else 0
        local Pool: { any } = {}
        local Entries: { any } = {}

        local function ActiveVisibleLimit(): number
            if not Expanded then
                return MaxVisible
            end
            local VP = if Services.Workspace.CurrentCamera then Services.Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
            local MaxByScreen = math.max(MaxVisible, math.floor((VP.Y * 0.62 / Library.DPIScale - ToolbarH - 12) / ItemHeight))
            return math.min(math.max(MaxVisible * 2, 16), MaxByScreen)
        end

        local function ResolveImage(Key: any, Raw: any): any
            if Obj.ValueImages then
                local Img = Obj.ValueImages[Key]
                if Img == nil and Raw ~= nil then
                    Img = Obj.ValueImages[Raw]
                end
                if Img ~= nil then
                    return Img
                end
            end
            if Obj.SpecialType == "Player" and Obj.EnablePlayerImages then
                local Player = Services.Players:FindFirstChild(tostring(Raw or Key))
                if Player and Player:IsA("Player") then
                    return string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", Player.UserId)
                end
            end
            return nil
        end

        local MenuPopup: any
        local Hovered = false

        local function PaintTrigger()
            if Obj.Destroyed or Library.Unloaded then
                return
            end
            local Open = MenuPopup and MenuPopup.Active
            local Disabled = Obj.Disabled
            local BaseT: number = Theme.Get("ControlTransparency")
            Label.TextTransparency = if Disabled then 0.65 else 0.15
            DisplayLabel.TextTransparency = if Disabled then 0.65 elseif Open and SearchBox then 1 else 0
            Animator.Tween(Trigger, {
                BackgroundTransparency = if Disabled then 0.72 elseif Open or Hovered then math.max(BaseT - 0.18, 0) else BaseT,
            }, "Fast")
            Animator.Tween(TriggerStroke, {
                Color = if Open and not Disabled then Theme.Get("AccentColor") else Theme.Get("OutlineColor"),
                Transparency = if Disabled then 0.75 elseif Open then 0.15 else Theme.Get("StrokeTransparency"),
            }, "Fast")
            Animator.Tween(Chevron, {
                Rotation = if Open then 180 else 0,
                ImageTransparency = if Disabled then 0.65 elseif Open or Hovered then 0 else 0.3,
            }, "Fast")
        end

        local function GetListWidth(): number
            local Width = math.max(150, Trigger.AbsoluteSize.X / Library.DPIScale)
            if not Obj.AutoWidth and not Expanded then
                return Width
            end
            local Font: Font = Theme.Get("Font")
            for _, Entry in Entries do
                if not Entry.IsDivider then
                    local Bounds = Util.TextBounds(Entry.Formatted, Font, 12)
                    Width = math.max(Width, math.ceil(Bounds.X) + (if Entry.Image then 64 else 44))
                end
            end
            if Expanded then
                Width = math.max(Width, math.floor(Trigger.AbsoluteSize.X / Library.DPIScale) + 80)
            end
            return math.min(Width, 460)
        end

        MenuPopup = Popup.Create({
            Anchor = Trigger,
            Size = function()
                local Limit = ActiveVisibleLimit()
                local ListH = math.clamp(#Entries * ItemHeight + 8, ItemHeight + 8, Limit * ItemHeight + 8)
                return UDim2.fromOffset(GetListWidth(), ListH + ToolbarH)
            end,
            Placement = "bottom",
            Scrollable = false,
            Radius = Primitives.Radius.Card,
            OnToggle = function(Active)
                if SearchBox then
                    SearchBox.Visible = Active
                    if Active then
                        SearchBox.Text = ""
                        task.defer(function()
                            if SearchBox and SearchBox.Visible then
                                SearchBox:CaptureFocus()
                            end
                        end)
                    else
                        SearchBox:ReleaseFocus()
                    end
                end
                PaintTrigger()
            end,
        })
        Obj.Menu = MenuPopup

        -- Pinned Toolbar (item count + Multi All/Clear + Expand toggle)
        local ToolbarCountLabel: TextLabel?
        local ExpandBtn: any = nil
        if ShowToolbar then
            local Toolbar = New("Frame", {
                Name = "Toolbar",
                BackgroundTransparency = 1,
                Size = UDim2.new(1, 0, 0, ToolbarH),
                ZIndex = 3,
                Parent = MenuPopup.Frame,
            })
            Create.Padding(Toolbar, 0, 6, 0, 10)

            ToolbarCountLabel = New("TextLabel", {
                Size = UDim2.new(0.55, 0, 1, 0),
                Text = "",
                FontFace = "FontMedium",
                TextTransparency = 0.4,
                TextSize = 10,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 4,
                Parent = Toolbar,
            })

            local ToolActions = New("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1,
                Position = UDim2.fromScale(1, 0.5),
                Size = UDim2.fromOffset(0, 20),
                ZIndex = 4,
                Parent = Toolbar,
            })
            Create.List(ToolActions, Enum.FillDirection.Horizontal, 4, {
                VerticalAlignment = Enum.VerticalAlignment.Center,
            })

            if Obj.Multi then
                local function MakeMiniAction(Caption: string, Order: number, OnClick: () -> ())
                    local Btn = New("TextButton", {
                        AutomaticSize = Enum.AutomaticSize.X,
                        BackgroundColor3 = "MainColor",
                        BackgroundTransparency = 0.45,
                        Size = UDim2.fromOffset(0, 18),
                        LayoutOrder = Order,
                        ZIndex = 5,
                        Parent = ToolActions,
                    })
                    Create.Corner(Btn, Primitives.Radius.Small)
                    Create.Padding(Btn, 0, 6, 0, 6)
                    New("TextLabel", {
                        AutomaticSize = Enum.AutomaticSize.X,
                        Size = UDim2.fromScale(0, 1),
                        Text = Caption,
                        FontFace = "FontSemi",
                        TextSize = 10,
                        TextTransparency = 0.15,
                        ZIndex = 6,
                        Parent = Btn,
                    })
                    Input.Track(Btn, {
                        Hover = function(H)
                            Animator.Tween(Btn, { BackgroundTransparency = if H then 0.2 else 0.45 }, "Fast")
                        end,
                        Click = OnClick,
                    }, Cleanup)
                end

                MakeMiniAction("All", 1, function()
                    for _, E in Entries do
                        if not E.IsDivider and not E.IsDisabled then
                            Obj.Value[E.Value] = true
                        end
                    end
                    Obj:Display()
                    Obj:RefreshPool()
                    if not Obj.Disabled then
                        if Library.UpdateDependencyBoxes then Library:UpdateDependencyBoxes() end
                        Util.SafeCall(Obj.Callback, Obj.Value)
                        Util.SafeCall(Obj.Changed, Obj.Value)
                    end
                end)

                MakeMiniAction("Clear", 2, function()
                    if not Obj.AllowNull then
                        return
                    end
                    table.clear(Obj.Value)
                    Obj:Display()
                    Obj:RefreshPool()
                    if not Obj.Disabled then
                        if Library.UpdateDependencyBoxes then Library:UpdateDependencyBoxes() end
                        Util.SafeCall(Obj.Callback, Obj.Value)
                        Util.SafeCall(Obj.Changed, Obj.Value)
                    end
                end)
            end

            if Expandable then
                ExpandBtn = Primitives.IconButton({
                    Icon = "maximize-2",
                    Size = 20,
                    IconSize = 11,
                    Filled = false,
                    LayoutOrder = 10,
                    ZIndex = 5,
                    Parent = ToolActions,
                    Callback = function()
                        Obj:ToggleExpanded()
                    end,
                })
                Cleanup:Give(ExpandBtn)
            end

            New("Frame", {
                BackgroundColor3 = "OutlineColor",
                BackgroundTransparency = 0.6,
                Position = UDim2.fromOffset(0, ToolbarH - 1),
                Size = UDim2.new(1, 0, 0, 1),
                ZIndex = 3,
                Parent = MenuPopup.Frame,
            })
        end

        local ListScroll: ScrollingFrame = New("ScrollingFrame", {
            Name = "ListScroll",
            Position = UDim2.fromOffset(0, ToolbarH),
            Size = UDim2.new(1, 0, 1, -ToolbarH),
            AutomaticCanvasSize = Enum.AutomaticSize.None,
            CanvasSize = UDim2.new(),
            ScrollBarThickness = 3,
            ZIndex = 2,
            Parent = MenuPopup.Frame,
        })

        local function ValueExists(Val: any): boolean
            if IsDivider(Val) then
                return false
            end
            if Util.IsArray(Obj.Values) then
                for _, Existing in Obj.Values do
                    if Existing == Val then
                        return true
                    end
                end
                return false
            end
            return Obj.Values[Val] ~= nil
        end

        function Obj:GetActiveValues(ReturnCount: boolean?)
            local Out = {}
            if Obj.Multi then
                for Key, Active in Obj.Value do
                    if Active then
                        table.insert(Out, Key)
                    end
                end
            elseif Obj.Value ~= nil then
                table.insert(Out, Obj.Value)
            end
            return if ReturnCount then #Out else Out
        end

        function Obj:Display()
            if Obj.Destroyed or Library.Unloaded then
                return
            end
            local IsDict = not Util.IsArray(Obj.Values)
            local Formatter = Obj.FormatDisplayValue or Obj.FormatValue
            local FirstImg: any = nil
            local Text = ""

            if Obj.Multi then
                local Parts = {}
                for Key, Raw in Obj.Values do
                    if IsDivider(Raw) then
                        continue
                    end
                    local Val = if IsDict then Key else Raw
                    if Obj.Value[Val] then
                        if FirstImg == nil then
                            FirstImg = ResolveImage(Val, Raw)
                        end
                        table.insert(Parts, tostring(if Formatter then Formatter(Raw) else Raw))
                    end
                end
                Text = table.concat(Parts, ", ")
            elseif Obj.Value ~= nil then
                local Raw = if IsDict then Obj.Values[Obj.Value] else Obj.Value
                FirstImg = ResolveImage(Obj.Value, Raw)
                Text = tostring(if Formatter then Formatter(Raw) else Raw)
            end

            DisplayLabel.Text = if Text == "" then "---" else Text
            if FirstImg ~= nil then
                Icons.Apply(DisplayIcon, FirstImg)
                DisplayIcon.Visible = true
                DisplayIcon.ImageColor3 = if Icons.IsImage(FirstImg) then Color3.new(1, 1, 1) else Theme.Get("FontColor")
                DisplayLabel.Position = UDim2.fromOffset(22, 0)
                DisplayLabel.Size = UDim2.new(1, -42, 1, 0)
            else
                DisplayIcon.Visible = false
                DisplayLabel.Position = UDim2.fromOffset(0, 0)
                DisplayLabel.Size = UDim2.new(1, -20, 1, 0)
            end
        end

        local function RecomputeEntries()
            table.clear(Entries)
            local IsDict = not Util.IsArray(Obj.Values)
            local Formatter = Obj.FormatListValue or Obj.FormatValue
            local Query = if SearchBox then Util.Trim(SearchBox.Text) else ""
            local IsSearching = Query ~= ""

            local Keys = {}
            for Key in Obj.Values do
                table.insert(Keys, Key)
            end
            if not IsDict then
                table.sort(Keys)
            end

            local ActiveList = {}
            local DisabledList = {}
            local OrderNum = 0

            for _, Key in Keys do
                local Raw = Obj.Values[Key]
                if IsDivider(Raw) then
                    if not IsSearching and not IsDict then
                        table.insert(ActiveList, { IsDivider = true, Title = Raw.Title, Order = OrderNum })
                    end
                    continue
                end

                local Val = if IsDict then Key else Raw
                local Formatted = tostring(if Formatter then Formatter(Raw) else Raw)
                local Score = 0
                if IsSearching then
                    local Matched, S = Util.Fuzzy(Formatted, Query)
                    if not Matched then
                        continue
                    end
                    Score = S
                end

                local IsDis = table.find(Obj.DisabledValues, Val) ~= nil
                    or (Raw ~= Val and table.find(Obj.DisabledValues, Raw) ~= nil)

                OrderNum += 1
                local Entry = {
                    Value = Val,
                    Raw = Raw,
                    Formatted = Formatted,
                    IsDisabled = IsDis,
                    Image = ResolveImage(Val, Raw),
                    Score = Score,
                    Order = OrderNum,
                }

                if IsDis and not Obj.KeepDisabledValuePosition then
                    table.insert(DisabledList, Entry)
                else
                    table.insert(ActiveList, Entry)
                end
            end

            if IsSearching then
                table.sort(ActiveList, function(A, B)
                    if A.Score ~= B.Score then
                        return A.Score > B.Score
                    end
                    return A.Order < B.Order
                end)
            end

            for _, Entry in ActiveList do
                table.insert(Entries, Entry)
            end
            for _, Entry in DisabledList do
                table.insert(Entries, Entry)
            end
        end

        -- Drag-select state (multi mode)
        local Dragging = false
        local DragStartIdx: number? = nil
        local DragInitial: { [any]: boolean } = {}
        local DragMaid = Maid.new()

        local function StopDrag()
            Dragging = false
            DragStartIdx = nil
            table.clear(DragInitial)
            DragMaid:Clean()
        end

        local function UpdateToolbarCount()
            if not ToolbarCountLabel then
                return
            end
            local Selectable = 0
            for _, E in Entries do
                if not E.IsDivider then
                    Selectable += 1
                end
            end
            if Obj.Multi then
                ToolbarCountLabel.Text = string.format("%d / %d selected", Obj:GetActiveValues(true), Selectable)
            else
                ToolbarCountLabel.Text = string.format("%d %s", Selectable, if Selectable == 1 then "option" else "options")
            end
        end

        local function UpdatePool()
            local Total = #Entries
            local PoolCount = #Pool
            if PoolCount == 0 then
                return
            end
            local ScrollY = ListScroll.CanvasPosition.Y / Library.DPIScale
            local First = if Total <= PoolCount then 1 else math.clamp(math.floor(ScrollY / ItemHeight) + 1, 1, Total - PoolCount + 1)
            UpdateToolbarCount()

            for Slot, Row in Pool do
                local Index = First + Slot - 1
                local Entry = Entries[Index]
                Row.Entry = Entry
                Row.Index = Index

                if not Entry then
                    Row.Frame.Visible = false
                    continue
                end

                Row.Frame.Visible = true
                Row.Frame.Position = UDim2.fromOffset(4, 4 + (Index - 1) * ItemHeight)
                Row.Frame.Size = UDim2.new(1, -8, 0, ItemHeight - 2)

                if Entry.IsDivider then
                    Row.Button.Visible = false
                    Row.Divider.Visible = true
                    Row.DividerLabel.Text = if Entry.Title then Util.Spaced(tostring(Entry.Title)) else ""
                    Row.DividerLabel.Visible = Entry.Title ~= nil and Entry.Title ~= ""
                else
                    Row.Divider.Visible = false
                    Row.Button.Visible = true
                    Row.Label.Text = Entry.Formatted
                    if Entry.Image then
                        Icons.Apply(Row.Icon, Entry.Image)
                        Row.Icon.Visible = true
                        Row.Icon.ImageColor3 = if Icons.IsImage(Entry.Image) then Color3.new(1, 1, 1) else Theme.Get("FontColor")
                        Row.Label.Position = UDim2.fromOffset(24, 0)
                        Row.Label.Size = UDim2.new(1, -44, 1, 0)
                    else
                        Row.Icon.Visible = false
                        Row.Label.Position = UDim2.fromOffset(0, 0)
                        Row.Label.Size = UDim2.new(1, -20, 1, 0)
                    end
                    Row:Paint()
                end
            end
        end

        local function FireChanged()
            if not Obj.Disabled then
                if Library.UpdateDependencyBoxes then
                    Library:UpdateDependencyBoxes()
                end
                Util.SafeCall(Obj.Callback, Obj.Value)
                Util.SafeCall(Obj.Changed, Obj.Value)
            end
        end

        local function ApplyDragRange(TargetIdx: number)
            if not DragStartIdx then
                return
            end
            local Lo = math.min(DragStartIdx, TargetIdx)
            local Hi = math.max(DragStartIdx, TargetIdx)
            for Index, Entry in Entries do
                if Entry.IsDivider or Entry.IsDisabled then
                    continue
                end
                local Initial = DragInitial[Entry.Value] == true
                local NextState = if Index >= Lo and Index <= Hi then not Initial else Initial
                Obj.Value[Entry.Value] = if NextState then true else nil
            end
            if not Obj.AllowNull and Obj:GetActiveValues(true) == 0 then
                local StartEntry = Entries[DragStartIdx]
                if StartEntry and not StartEntry.IsDivider then
                    Obj.Value[StartEntry.Value] = true
                end
            end
            UpdatePool()
        end

        local function EnsurePool()
            local Needed = ActiveVisibleLimit() + 2
            if #Pool >= Needed then
                return
            end
            for _ = #Pool + 1, Needed do
                local SlotFrame = New("Frame", {
                    BackgroundTransparency = 1,
                    Visible = false,
                    ZIndex = 2,
                    Parent = ListScroll,
                })

                local RowBtn = New("TextButton", {
                    BackgroundColor3 = "MainColor",
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    ZIndex = 2,
                    Parent = SlotFrame,
                })
                Create.Corner(RowBtn, Primitives.Radius.Small)
                Create.Padding(RowBtn, 0, 8, 0, 8)

                local RowIcon = Icons.Create(nil, {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.fromScale(0, 0.5),
                    Size = UDim2.fromOffset(16, 16),
                    Visible = false,
                    ZIndex = 3,
                    Parent = RowBtn,
                })
                Create.Corner(RowIcon, 4)

                local RowLabel = New("TextLabel", {
                    Size = UDim2.new(1, -20, 1, 0),
                    Text = "",
                    FontFace = "FontMedium",
                    TextSize = 12,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 3,
                    Parent = RowBtn,
                })

                local Check = Icons.Create("check", {
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.fromScale(1, 0.5),
                    Size = UDim2.fromOffset(13, 13),
                    ImageColor3 = "AccentColor",
                    ImageTransparency = 1,
                    ZIndex = 3,
                    Parent = RowBtn,
                })

                -- Divider visuals
                local DivFrame = New("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.fromScale(1, 1),
                    Visible = false,
                    ZIndex = 2,
                    Parent = SlotFrame,
                })
                Create.Padding(DivFrame, 0, 8, 0, 8)
                Create.List(DivFrame, Enum.FillDirection.Horizontal, 6, { VerticalAlignment = Enum.VerticalAlignment.Center })
                local Line1 = New("Frame", { BackgroundColor3 = "OutlineColor", BackgroundTransparency = 0.55, Size = UDim2.new(0.5, 0, 0, 1), Parent = DivFrame })
                New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = Line1 })
                local DivLabel = New("TextLabel", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), TextSize = 10, TextTransparency = 0.45, FontFace = "FontSemi", LayoutOrder = 1, Parent = DivFrame })
                local Line2 = New("Frame", { BackgroundColor3 = "OutlineColor", BackgroundTransparency = 0.55, Size = UDim2.new(0.5, 0, 0, 1), LayoutOrder = 2, Parent = DivFrame })
                New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = Line2 })

                local RowHovered = false
                local Row = {
                    Frame = SlotFrame,
                    Button = RowBtn,
                    Icon = RowIcon,
                    Label = RowLabel,
                    Check = Check,
                    Divider = DivFrame,
                    DividerLabel = DivLabel,
                    Entry = nil,
                    Index = nil,
                }

                function Row:Paint()
                    local Entry = Row.Entry
                    if not Entry or Entry.IsDivider then
                        return
                    end
                    local Selected = if Obj.Multi then Obj.Value[Entry.Value] == true else Obj.Value == Entry.Value
                    RowBtn.BackgroundTransparency = if Selected then 0.25 elseif RowHovered and not Entry.IsDisabled then 0.55 else 1
                    RowLabel.TextTransparency = if Entry.IsDisabled then 0.65 elseif Selected or RowHovered then 0 else 0.25
                    Check.ImageTransparency = if Selected then 0 else 1
                    Check.ImageColor3 = Theme.Get("AccentColor")
                end

                Input.Track(RowBtn, {
                    Hover = function(H)
                        RowHovered = H
                        Row:Paint()
                    end,
                    Click = function()
                        local Entry = Row.Entry
                        if not Entry or Entry.IsDivider or Entry.IsDisabled or Dragging then
                            return
                        end
                        if Obj.Multi then
                            local WasSelected = Obj.Value[Entry.Value] == true
                            if WasSelected and not Obj.AllowNull and Obj:GetActiveValues(true) <= 1 then
                                return
                            end
                            Obj.Value[Entry.Value] = if WasSelected then nil else true
                        else
                            if Obj.Value == Entry.Value then
                                if not Obj.AllowNull then
                                    MenuPopup:Close()
                                    return
                                end
                                Obj.Value = nil
                            else
                                Obj.Value = Entry.Value
                            end
                            MenuPopup:Close()
                        end
                        Obj:Display()
                        UpdatePool()
                        FireChanged()
                    end,
                }, Cleanup)

                Cleanup:Connect(RowBtn.InputBegan, function(InputObj: InputObject)
                    if not (Obj.Multi and Obj.DragSelect) or not Input.IsClick(InputObj) then
                        return
                    end
                    local Entry = Row.Entry
                    if not Entry or Entry.IsDivider or Entry.IsDisabled then
                        return
                    end

                    Dragging = true
                    DragStartIdx = Row.Index
                    table.clear(DragInitial)
                    for _, E in Entries do
                        if not E.IsDivider then
                            DragInitial[E.Value] = Obj.Value[E.Value] == true
                        end
                    end
                    ApplyDragRange(Row.Index :: number)

                    DragMaid:Clean()
                    DragMaid:Connect(UserInputService.InputChanged, function(ChangeObj: InputObject)
                        if not Input.IsMove(ChangeObj) then
                            return
                        end
                        local Point = Input.MousePosition()
                        for _, Other in Pool do
                            if Other.Entry and Other.Frame.Visible and Input.IsOver(Other.Button, Point) then
                                ApplyDragRange(Other.Index)
                                break
                            end
                        end
                    end)
                    DragMaid:Connect(UserInputService.InputEnded, function(EndObj: InputObject)
                        if EndObj.UserInputType == InputObj.UserInputType then
                            StopDrag()
                            Obj:Display()
                            FireChanged()
                        end
                    end)
                end)

                table.insert(Pool, Row)
            end
        end

        function Obj:RecalculateListSize()
            local ContentH = #Entries * ItemHeight + 8
            ListScroll.CanvasSize = UDim2.fromOffset(0, ContentH)
            local Limit = ActiveVisibleLimit()
            local ViewH = math.clamp(ContentH, ItemHeight + 8, Limit * ItemHeight + 8) + ToolbarH
            MenuPopup:SetSize(UDim2.fromOffset(GetListWidth(), ViewH))
        end

        function Obj:SetExpanded(State: boolean)
            if not Expandable then
                return
            end
            Expanded = State == true
            if ExpandBtn then
                ExpandBtn:SetIcon(if Expanded then "minimize-2" else "maximize-2")
                ExpandBtn:SetActive(Expanded)
            end
            EnsurePool()
            Obj:RecalculateListSize()
            UpdatePool()
        end

        function Obj:ToggleExpanded()
            Obj:SetExpanded(not Expanded)
        end

        function Obj:RefreshPool()
            UpdatePool()
        end

        function Obj:BuildDropdownList()
            StopDrag()
            RecomputeEntries()
            ListScroll.CanvasPosition = Vector2.zero
            Obj:RecalculateListSize()
            UpdatePool()
        end

        function Obj:UpdateColors()
            PaintTrigger()
            UpdatePool()
        end

        function Obj:OnChanged(Callback: (any) -> ())
            Obj.Changed = Callback
        end

        function Obj:SetValue(Value: any)
            if Obj.Multi then
                if typeof(Value) == "string" then
                    Value = if Value == "" then {} else { [Value] = true }
                end
                local Next = {}
                for Key, Active in (Value or {}) do
                    if typeof(Active) ~= "boolean" then
                        if ValueExists(Active) then
                            Next[Active] = true
                        end
                    elseif Active and ValueExists(Key) then
                        Next[Key] = true
                    end
                end
                Obj.Value = Next
            else
                if Value == nil then
                    Obj.Value = nil
                elseif ValueExists(Value) then
                    Obj.Value = Value
                end
            end

            Obj:Display()
            UpdatePool()
            FireChanged()
        end

        function Obj:SetValues(Values: { [any]: any })
            Obj.Values = Values or {}
            local Changed = false
            if Obj.Multi then
                for Val in Obj.Value do
                    if not ValueExists(Val) then
                        Obj.Value[Val] = nil
                        Changed = true
                    end
                end
            elseif Obj.Value ~= nil and not ValueExists(Obj.Value) then
                Obj.Value = nil
                Changed = true
            end
            Obj:BuildDropdownList()
            Obj:Display()
            if Changed then
                FireChanged()
            end
        end

        function Obj:AddValues(Values: any)
            local IsDict = not Util.IsArray(Obj.Values)
            if IsDict then
                if typeof(Values) == "string" then
                    Obj.Values[Values] = Values
                elseif typeof(Values) == "table" then
                    for K, V in Values do
                        Obj.Values[if typeof(K) == "number" then V else K] = V
                    end
                end
            else
                if typeof(Values) == "table" then
                    for _, V in Values do
                        table.insert(Obj.Values, V)
                    end
                elseif Values ~= nil then
                    table.insert(Obj.Values, Values)
                end
            end
            Obj:BuildDropdownList()
        end

        function Obj:SetDisabledValues(Values: { any })
            Obj.DisabledValues = Values or {}
            Obj:BuildDropdownList()
        end

        function Obj:AddDisabledValues(Values: any)
            if typeof(Values) == "table" then
                for _, V in Values do
                    table.insert(Obj.DisabledValues, V)
                end
            elseif Values ~= nil then
                table.insert(Obj.DisabledValues, Values)
            end
            Obj:BuildDropdownList()
        end

        function Obj:SetValueImages(Images: { [any]: any })
            Obj.ValueImages = Images or {}
            Obj:BuildDropdownList()
            Obj:Display()
        end

        function Obj:AddValueImages(Images: { [any]: any })
            for K, V in Images do
                Obj.ValueImages[K] = V
            end
            Obj:BuildDropdownList()
            Obj:Display()
        end

        function Obj:SetDisabled(Disabled: boolean)
            Obj.Disabled = Disabled == true
            Trigger.Active = not Obj.Disabled
            if Obj.Disabled then
                MenuPopup:Close()
            end
            if Obj.TooltipTable then
                Obj.TooltipTable.Disabled = Obj.Disabled
            end
            Addons.UpdateAll(Obj)
            PaintTrigger()
            if Library.UpdateDependencyBoxes then
                Library:UpdateDependencyBoxes()
            end
        end

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            Holder.Visible = Obj.Visible
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Obj:SetText(Text: string?)
            Obj.Text = Text
            local Show = typeof(Text) == "string" and Text ~= ""
            Label.Text = Text or ""
            Label.Visible = Show
            Holder.Size = UDim2.new(1, 0, 0, if Show then 50 else 30)
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Obj:SetDragSelect(Enabled: boolean)
            Obj.DragSelect = Obj.Multi and not Library.IsMobile and Enabled == true
        end

        function Obj:Destroy()
            if Obj.Destroyed then
                return
            end
            Obj.Destroyed = true
            StopDrag()
            Addons.DestroyAll(Obj)
            if Obj.TooltipTable then
                Obj.TooltipTable:Destroy()
            end
            Cleanup:Clean()
            MenuPopup:Destroy()
            Holder:Destroy()

            local ElemIdx = table.find(Groupbox.Elements, Obj)
            if ElemIdx then
                table.remove(Groupbox.Elements, ElemIdx)
            end
            if Idx ~= nil then
                Library.Options[Idx] = nil
            end
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        -- Resolve default selection
        if Config.Default ~= nil then
            local IsDict = not Util.IsArray(Obj.Values)
            local function Pick(Candidate: any)
                if IsDict then
                    return if Obj.Values[Candidate] ~= nil then Candidate else nil
                end
                if typeof(Candidate) == "number" and Obj.Values[Candidate] ~= nil and not IsDivider(Obj.Values[Candidate]) then
                    return Obj.Values[Candidate]
                end
                for _, V in Obj.Values do
                    if V == Candidate then
                        return V
                    end
                end
                return nil
            end

            if Obj.Multi and typeof(Config.Default) == "table" then
                for _, C in Config.Default do
                    local Resolved = Pick(C)
                    if Resolved ~= nil then
                        Obj.Value[Resolved] = true
                    end
                end
            else
                local Resolved = Pick(Config.Default)
                if Resolved ~= nil then
                    if Obj.Multi then
                        Obj.Value[Resolved] = true
                    else
                        Obj.Value = Resolved
                    end
                end
            end
        end
        Obj.Default = Config.Default

        Input.Track(Trigger, {
            Hover = function(H)
                Hovered = H
                PaintTrigger()
            end,
            Click = function()
                if Obj.Disabled then
                    return
                end
                EnsurePool()
                Obj:BuildDropdownList()
                MenuPopup:Toggle()
            end,
        }, Cleanup)

        Cleanup:Connect(ListScroll:GetPropertyChangedSignal("CanvasPosition"), UpdatePool)

        if SearchBox then
            Cleanup:Connect(SearchBox:GetPropertyChangedSignal("Text"), function()
                Obj:BuildDropdownList()
            end)
        end

        Cleanup:Give(Theme.OnUpdate(function()
            Obj:UpdateColors()
        end))

        if typeof(Obj.Tooltip) == "string" or typeof(Obj.DisabledTooltip) == "string" then
            Obj.TooltipTable = Tooltip.Attach(Trigger, Obj.Tooltip, Obj.DisabledTooltip)
            Obj.TooltipTable.Disabled = Obj.Disabled
        end

        Obj.AddSettings = Addons.Methods.AddSettings
        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then
            Library.Options[Idx] = Obj
        end

        Obj:Display()
        Obj:BuildDropdownList()
        PaintTrigger()
        if Groupbox.Resize then
            Groupbox:Resize()
        end

        return Obj
    end

    -- Live Player / Team auto-refresh
    local function RefreshSpecial(Kind: string)
        if Library.Unloaded then
            return
        end
        for _, Opt in Library.Options do
            if Opt.Type == "Dropdown" and Opt.SpecialType == Kind and not Opt.Destroyed then
                if Kind == "Player" then
                    Opt:SetValues(Util.GetPlayers(Opt.ExcludeLocalPlayer))
                else
                    Opt:SetValues(Util.GetTeams())
                end
            end
        end
    end

    table.insert(Library.Signals, Services.Players.PlayerAdded:Connect(function() RefreshSpecial("Player") end))
    table.insert(Library.Signals, Services.Players.PlayerRemoving:Connect(function() RefreshSpecial("Player") end))
    table.insert(Library.Signals, Services.Teams.ChildAdded:Connect(function() RefreshSpecial("Team") end))
    table.insert(Library.Signals, Services.Teams.ChildRemoved:Connect(function() RefreshSpecial("Team") end))

    return Dropdown
end

__MODULES["elements/Label"] = function()
    --[[
        elements/Label
        Text labels (single-line with right-aligned addons or auto-wrapping
        paragraphs) and tapered liquid-glass dividers with edge-fading UIGradients,
        optional frosted caption pill, icon and accent tint.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Addons = __require("elements/Addons")

    local New = Create.New

    local Label = {}

    function Label.Create(Groupbox: any, ...: any)
        local First, Second = select(1, ...), select(2, ...)
        local Data: { [string]: any } = {}
        if typeof(First) == "table" or typeof(Second) == "table" then
            local Params = if typeof(First) == "table" then First else Second
            Data.Text = Params.Text or ""
            Data.DoesWrap = Params.DoesWrap == true
            Data.Size = Params.Size or 13
            Data.Visible = if typeof(Params.Visible) == "boolean" then Params.Visible else true
            Data.Idx = if typeof(Second) == "table" then First else nil
        else
            Data.Text = First or ""
            Data.DoesWrap = Second == true
            Data.Size = 13
            Data.Visible = true
            Data.Idx = select(3, ...)
        end

        local Cleanup = Maid.new()

        local Holder = New("Frame", {
            Name = "Label",
            AutomaticSize = if Data.DoesWrap then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, if Data.DoesWrap then 0 else 24),
            Visible = Data.Visible,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })

        local TextLabel = New("TextLabel", {
            AutomaticSize = if Data.DoesWrap then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
            Size = if Data.DoesWrap then UDim2.fromScale(1, 0) else UDim2.fromScale(1, 1),
            Text = Data.Text,
            FontFace = "FontRegular",
            TextSize = Data.Size,
            TextTransparency = 0.15,
            TextWrapped = Data.DoesWrap,
            TextXAlignment = if Groupbox.IsKeyTab then Enum.TextXAlignment.Center else Enum.TextXAlignment.Left,
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })

        local AddonHost: Frame?
        if not Data.DoesWrap then
            AddonHost = New("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1,
                Position = UDim2.fromScale(1, 0.5),
                Size = UDim2.fromOffset(0, 22),
                ZIndex = Holder.ZIndex + 1,
                Parent = Holder,
            })
            Create.List(AddonHost :: Frame, Enum.FillDirection.Horizontal, 5, {
                HorizontalAlignment = Enum.HorizontalAlignment.Right,
                VerticalAlignment = Enum.VerticalAlignment.Center,
            })
        end

        local Obj = {
            Type = "Label",
            Idx = Data.Idx,
            Parent = Groupbox,
            Holder = Holder,
            TextLabel = TextLabel,
            AddonHost = AddonHost,
            Text = Data.Text,
            DoesWrap = Data.DoesWrap,
            Visible = Data.Visible,
            Addons = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        function Obj:SetText(Text: string)
            Obj.Text = tostring(Text)
            TextLabel.Text = Obj.Text
            if Groupbox.Resize then Groupbox:Resize() end
        end

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            Holder.Visible = Obj.Visible
            if Groupbox.Resize then Groupbox:Resize() end
        end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Addons.DestroyAll(Obj)
            Cleanup:Clean()
            Holder:Destroy()

            local ElemIdx = table.find(Groupbox.Elements, Obj)
            if ElemIdx then table.remove(Groupbox.Elements, ElemIdx) end
            if Data.Idx ~= nil then Library.Labels[Data.Idx] = nil end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        if not Data.DoesWrap then
            setmetatable(Obj, Addons.Meta)
        end

        table.insert(Groupbox.Elements, Obj)
        if Data.Idx ~= nil then
            Library.Labels[Data.Idx] = Obj
        else
            table.insert(Library.Labels, Obj)
        end

        if Groupbox.Resize then Groupbox:Resize() end
        return Obj
    end

    -- Tapered gradient line: fades softly at the edges so dividers feel like liquid glass.
    local function MakeGradientLine(Parent: Instance, ColorKey: string, Mode: "full" | "left" | "right", Order: number, Z: number): Frame
        local Line = New("Frame", {
            BackgroundColor3 = ColorKey,
            BackgroundTransparency = 0,
            Size = UDim2.new(0.5, 0, 0, 1),
            LayoutOrder = Order,
            ZIndex = Z,
            Parent = Parent,
        })
        New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = Line })

        local Seq
        if Mode == "left" then
            Seq = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.65, 0.55),
                NumberSequenceKeypoint.new(1, 0.3),
            })
        elseif Mode == "right" then
            Seq = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 0.3),
                NumberSequenceKeypoint.new(0.35, 0.55),
                NumberSequenceKeypoint.new(1, 1),
            })
        else
            Seq = NumberSequence.new({
                NumberSequenceKeypoint.new(0, 1),
                NumberSequenceKeypoint.new(0.18, 0.45),
                NumberSequenceKeypoint.new(0.5, 0.25),
                NumberSequenceKeypoint.new(0.82, 0.45),
                NumberSequenceKeypoint.new(1, 1),
            })
        end

        New("UIGradient", { Transparency = Seq, Parent = Line })
        return Line
    end

    function Label.CreateDivider(Groupbox: any, ...: any)
        local First = select(1, ...)
        local Text: string?
        local Icon: any = nil
        local Accent = false
        local MarginTop, MarginBottom = 6, 6

        if typeof(First) == "table" then
            Text = First.Text
            Icon = First.Icon
            Accent = First.Accent == true
            MarginTop = First.MarginTop or First.Margin or 6
            MarginBottom = First.MarginBottom or First.Margin or 6
        elseif typeof(First) == "string" then
            Text = First
        end

        local HasCaption = (typeof(Text) == "string" and Text ~= "") or Icon ~= nil
        local ColorKey = if Accent then "AccentColor" else "FontColor"

        local Holder = New("Frame", {
            Name = "Divider",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, (if HasCaption then 22 else 8) + MarginTop + MarginBottom),
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })
        Create.Padding(Holder, MarginTop, 0, MarginBottom, 0)

        local Inner = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            ZIndex = Holder.ZIndex,
            Parent = Holder,
        })
        Create.List(Inner, Enum.FillDirection.Horizontal, 8, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        if HasCaption then
            MakeGradientLine(Inner, ColorKey, "left", 0, Holder.ZIndex)

            local Pill = New("Frame", {
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = 0.55,
                Size = UDim2.fromOffset(0, 20),
                LayoutOrder = 1,
                ZIndex = Holder.ZIndex + 1,
                Parent = Inner,
            })
            Create.Corner(Pill, "full")
            Create.Padding(Pill, 0, 9, 0, 9)
            Create.Stroke(Pill, ColorKey, 0.78, 1)
            Create.List(Pill, Enum.FillDirection.Horizontal, 5, {
                VerticalAlignment = Enum.VerticalAlignment.Center,
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
            })

            if Icon then
                Icons.Create(Icon, {
                    Size = UDim2.fromOffset(11, 11),
                    ImageColor3 = if Accent then "AccentColor" else "FontColor",
                    ImageTransparency = 0.25,
                    ZIndex = Holder.ZIndex + 2,
                    Parent = Pill,
                })
            end

            if typeof(Text) == "string" and Text ~= "" then
                New("TextLabel", {
                    AutomaticSize = Enum.AutomaticSize.X,
                    Size = UDim2.fromScale(0, 1),
                    Text = Util.Spaced(Text),
                    FontFace = "FontBold",
                    TextColor3 = if Accent then "AccentColor" else "FontColor",
                    TextSize = 9,
                    TextTransparency = 0.25,
                    LayoutOrder = 1,
                    ZIndex = Holder.ZIndex + 2,
                    Parent = Pill,
                })
            end

            MakeGradientLine(Inner, ColorKey, "right", 2, Holder.ZIndex)
        else
            local Full = MakeGradientLine(Inner, ColorKey, "full", 0, Holder.ZIndex)
            Full.Size = UDim2.new(1, 0, 0, 1)
        end

        local Obj = {
            Type = "Divider",
            Parent = Groupbox,
            Holder = Holder,
            Text = Text,
            Visible = true,
            Destroyed = false,
        }

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            Holder.Visible = Obj.Visible
            if Groupbox.Resize then Groupbox:Resize() end
        end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Holder:Destroy()
            local ElemIdx = table.find(Groupbox.Elements, Obj)
            if ElemIdx then table.remove(Groupbox.Elements, ElemIdx) end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        table.insert(Groupbox.Elements, Obj)
        if Groupbox.Resize then Groupbox:Resize() end
        return Obj
    end

    return Label
end

__MODULES["elements/Media"] = function()
    --[[
        elements/Media
        Rich media and custom embedding elements:
          - AddViewport      (3D model/part preview with orbit, zoom & pinch)
          - AddImage         (rounded glass image card)
          - AddVideo         (VideoFrame with play/pause/volume/loop)
          - AddUIPassthrough (embed any custom Roblox GuiBase2d)
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New
    local UserInputService = Services.UserInputService

    local Media = {}

    local function WrapCard(Groupbox: any, Height: number, Visible: boolean): (Frame, Frame)
        local Holder = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, Height),
            Visible = Visible,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })

        local Card = New("Frame", {
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = "ControlTransparency",
            Size = UDim2.fromScale(1, 1),
            ClipsDescendants = true,
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })
        Create.Corner(Card, Primitives.Radius.Control)
        Create.Stroke(Card)

        return Holder, Card
    end

    --// Viewport \\--
    function Media.CreateViewport(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, {
            Object = nil,
            Camera = nil,
            Clone = true,
            AutoFocus = true,
            Interactive = false,
            Height = 180,
            Visible = true,
        })
        local Cleanup = Maid.new()

        local Target = Config.Object
        if Config.Clone and typeof(Target) == "Instance" then
            local WasArch = Target.Archivable
            Target.Archivable = true
            Target = Target:Clone()
            Config.Object.Archivable = WasArch
        end
        assert(typeof(Target) == "Instance" and (Target:IsA("BasePart") or Target:IsA("Model")), "Viewport Object must be a BasePart or Model")

        local Camera = Config.Camera or Instance.new("Camera")
        local Holder, Card = WrapCard(Groupbox, Config.Height, Config.Visible ~= false)

        local ViewportFrame = New("ViewportFrame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            CurrentCamera = Camera,
            Active = Config.Interactive == true,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })
        Target.Parent = ViewportFrame

        local Obj = {
            Type = "Viewport",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            ViewportFrame = ViewportFrame,
            Object = Target,
            Camera = Camera,
            Interactive = Config.Interactive == true,
            Visible = Config.Visible ~= false,
            Destroyed = false,
            Maid = Cleanup,
        }

        local function PivotPos(): Vector3
            return (Obj.Object :: PVInstance):GetPivot().Position
        end

        local function FocusCamera()
            local Size = if Obj.Object:IsA("BasePart") then Obj.Object.Size else select(2, (Obj.Object :: Model):GetBoundingBox())
            local Extent = math.max(Size.X, Size.Y, Size.Z, 1)
            local Pos = PivotPos()
            Obj.Camera.CFrame = CFrame.new(Pos + Vector3.new(0, Extent * 0.45, Extent * 2), Pos)
        end

        local function Orbit(Yaw: number, Pitch: number)
            local Pos = PivotPos()
            local CF = Obj.Camera.CFrame
            CF = CFrame.new(Pos) * CFrame.fromAxisAngle(Vector3.yAxis, Yaw) * CFrame.new(-Pos) * CF
            local Pitched = CFrame.new(Pos) * CFrame.fromAxisAngle(CF.RightVector, Pitch) * CFrame.new(-Pos) * CF
            if Pitched.UpVector.Y > 0.1 then
                CF = Pitched
            end
            Obj.Camera.CFrame = CF
        end

        local function Zoom(Delta: number)
            Obj.Camera.CFrame += Obj.Camera.CFrame.LookVector * Delta
        end

        if Config.AutoFocus then
            FocusCamera()
        end

        -- Interactive orbit & zoom
        local Dragging = false
        local LastPos: Vector3? = nil

        Cleanup:Connect(ViewportFrame.InputBegan, function(InputObj: InputObject)
            if not Obj.Interactive then
                return
            end
            if InputObj.UserInputType == Enum.UserInputType.MouseButton2 or InputObj.UserInputType == Enum.UserInputType.Touch then
                Dragging = true
                LastPos = InputObj.Position
            end
        end)

        Cleanup:Connect(UserInputService.InputEnded, function(InputObj: InputObject)
            if InputObj.UserInputType == Enum.UserInputType.MouseButton2 or InputObj.UserInputType == Enum.UserInputType.Touch then
                Dragging = false
            end
        end)

        Cleanup:Connect(UserInputService.InputChanged, function(InputObj: InputObject)
            if not Obj.Interactive or not Dragging or not LastPos then
                return
            end
            if Input.IsMove(InputObj) then
                local Delta = InputObj.Position - LastPos
                LastPos = InputObj.Position
                Orbit(-Delta.X * 0.01, -Delta.Y * 0.01)
            end
        end)

        Cleanup:Connect(ViewportFrame.InputChanged, function(InputObj: InputObject)
            if Obj.Interactive and InputObj.UserInputType == Enum.UserInputType.MouseWheel then
                Zoom(InputObj.Position.Z * 2)
            end
        end)

        function Obj:Focus() FocusCamera() end
        function Obj:Rotate(Yaw: number, Pitch: number?) Orbit(math.rad(Yaw or 0), math.rad(Pitch or 0)) end
        function Obj:Zoom(Amount: number) Zoom(Amount) end
        function Obj:SetCamera(NewCam: Camera) Obj.Camera = NewCam; ViewportFrame.CurrentCamera = NewCam end
        function Obj:SetCameraCFrame(CF: CFrame) Obj.Camera.CFrame = CF end
        function Obj:GetCameraCFrame(): CFrame return Obj.Camera.CFrame end
        function Obj:SetFieldOfView(FOV: number) Obj.Camera.FieldOfView = math.clamp(FOV, 1, 120) end
        function Obj:SetInteractive(Value: boolean) Obj.Interactive = Value == true; ViewportFrame.Active = Obj.Interactive end

        function Obj:SetObject(NewObj: Instance, Clone: boolean?)
            if Clone then NewObj = NewObj:Clone() end
            if Obj.Object then Obj.Object:Destroy() end
            Obj.Object = NewObj
            NewObj.Parent = ViewportFrame
        end

        function Obj:SetHeight(H: number)
            Holder.Size = UDim2.new(1, 0, 0, math.max(20, H))
            if Groupbox.Resize then Groupbox:Resize() end
        end

        function Obj:SetVisible(V: boolean)
            Obj.Visible = V == true
            Holder.Visible = Obj.Visible
            if Groupbox.Resize then Groupbox:Resize() end
        end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Cleanup:Clean()
            Holder:Destroy()
            local EIdx = table.find(Groupbox.Elements, Obj)
            if EIdx then table.remove(Groupbox.Elements, EIdx) end
            if Idx ~= nil then Library.Options[Idx] = nil end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then Library.Options[Idx] = Obj end
        if Groupbox.Resize then Groupbox:Resize() end
        return Obj
    end

    --// Image \\--
    function Media.CreateImage(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, {
            Image = "",
            Transparency = 0,
            BackgroundTransparency = nil,
            Color = Color3.new(1, 1, 1),
            RectOffset = Vector2.zero,
            RectSize = Vector2.zero,
            ScaleType = Enum.ScaleType.Fit,
            Height = 160,
            Visible = true,
        })

        local Holder, Card = WrapCard(Groupbox, Config.Height, Config.Visible ~= false)
        if Config.BackgroundTransparency ~= nil then
            Card.BackgroundTransparency = Config.BackgroundTransparency
        end

        local Img = Icons.Create(Config.Image, {
            Size = UDim2.fromScale(1, 1),
            ImageColor3 = Config.Color,
            ImageTransparency = Config.Transparency,
            ScaleType = Config.ScaleType,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })
        if Config.RectOffset ~= Vector2.zero then Img.ImageRectOffset = Config.RectOffset end
        if Config.RectSize ~= Vector2.zero then Img.ImageRectSize = Config.RectSize end

        local Obj = {
            Type = "Image",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            ImageLabel = Img,
            Image = Config.Image,
            Visible = Config.Visible ~= false,
            Destroyed = false,
        }

        function Obj:SetImage(NewImg: any) Obj.Image = NewImg; Icons.Apply(Img, NewImg) end
        function Obj:SetColor(Col: Color3) Img.ImageColor3 = Col end
        function Obj:SetTransparency(T: number) Img.ImageTransparency = math.clamp(T, 0, 1) end
        function Obj:SetScaleType(S: Enum.ScaleType) Img.ScaleType = S end
        function Obj:SetRectOffset(V: Vector2) Img.ImageRectOffset = V end
        function Obj:SetRectSize(V: Vector2) Img.ImageRectSize = V end
        function Obj:SetHeight(H: number) Holder.Size = UDim2.new(1, 0, 0, math.max(16, H)); if Groupbox.Resize then Groupbox:Resize() end end
        function Obj:SetVisible(V: boolean) Obj.Visible = V == true; Holder.Visible = Obj.Visible; if Groupbox.Resize then Groupbox:Resize() end end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Holder:Destroy()
            local EIdx = table.find(Groupbox.Elements, Obj)
            if EIdx then table.remove(Groupbox.Elements, EIdx) end
            if Idx ~= nil then Library.Options[Idx] = nil end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then Library.Options[Idx] = Obj end
        if Groupbox.Resize then Groupbox:Resize() end
        return Obj
    end

    --// Video \\--
    function Media.CreateVideo(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, {
            Video = "",
            Looped = false,
            Playing = false,
            Volume = 1,
            Height = 160,
            Visible = true,
        })

        local Holder, Card = WrapCard(Groupbox, Config.Height, Config.Visible ~= false)
        local VideoFrame = New("VideoFrame", {
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Video = Config.Video,
            Looped = Config.Looped == true,
            Volume = Config.Volume,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })
        VideoFrame.Playing = Config.Playing == true

        local Obj = {
            Type = "Video",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            VideoFrame = VideoFrame,
            Visible = Config.Visible ~= false,
            Destroyed = false,
        }

        function Obj:SetVideo(V: string) VideoFrame.Video = V end
        function Obj:SetLooped(L: boolean) VideoFrame.Looped = L == true end
        function Obj:SetVolume(V: number) VideoFrame.Volume = V end
        function Obj:SetPlaying(P: boolean) VideoFrame.Playing = P == true end
        function Obj:Play() VideoFrame.Playing = true end
        function Obj:Pause() VideoFrame.Playing = false end
        function Obj:SetHeight(H: number) Holder.Size = UDim2.new(1, 0, 0, math.max(16, H)); if Groupbox.Resize then Groupbox:Resize() end end
        function Obj:SetVisible(V: boolean) Obj.Visible = V == true; Holder.Visible = Obj.Visible; if Groupbox.Resize then Groupbox:Resize() end end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Holder:Destroy()
            local EIdx = table.find(Groupbox.Elements, Obj)
            if EIdx then table.remove(Groupbox.Elements, EIdx) end
            if Idx ~= nil then Library.Options[Idx] = nil end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then Library.Options[Idx] = Obj end
        if Groupbox.Resize then Groupbox:Resize() end
        return Obj
    end

    --// UIPassthrough \\--
    function Media.CreatePassthrough(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, {
            Instance = nil,
            Height = 28,
            Visible = true,
        })
        assert(typeof(Config.Instance) == "Instance" and Config.Instance:IsA("GuiBase2d"), "Instance must be a GuiBase2d")

        local Holder = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, Config.Height),
            Visible = Config.Visible ~= false,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })
        Config.Instance.Parent = Holder

        local Obj = {
            Type = "UIPassthrough",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            Instance = Config.Instance,
            Visible = Config.Visible ~= false,
            Destroyed = false,
        }

        function Obj:SetInstance(Inst: GuiBase2d)
            if Obj.Instance then Obj.Instance.Parent = nil end
            Obj.Instance = Inst
            Inst.Parent = Holder
        end
        function Obj:SetHeight(H: number) Holder.Size = UDim2.new(1, 0, 0, math.max(1, H)); if Groupbox.Resize then Groupbox:Resize() end end
        function Obj:SetVisible(V: boolean) Obj.Visible = V == true; Holder.Visible = Obj.Visible; if Groupbox.Resize then Groupbox:Resize() end end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Holder:Destroy()
            local EIdx = table.find(Groupbox.Elements, Obj)
            if EIdx then table.remove(Groupbox.Elements, EIdx) end
            if Idx ~= nil then Library.Options[Idx] = nil end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then Library.Options[Idx] = Obj end
        if Groupbox.Resize then Groupbox:Resize() end
        return Obj
    end

    return Media
end

__MODULES["elements/ProgressBar"] = function()
    --[[
        elements/ProgressBar
        Signature Terism Pastel Bento progress bar modeled on the "Student Progress"
        bars in the visual reference: thick pill-rounded track with a soft pastel
        lavender / pink / peach gradient fill and crisp header label + ratio.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local ProgressBar = {}

    local DefaultInfo = {
        Text = "Progress",
        Default = 0,
        Min = 0,
        Max = 100,
        Suffix = "%",
        Tint = "Lavender", -- "Lavender" | "Pink" | "Peach" | "Dark"
        Color = nil,
        ShowPercent = true,
        Visible = true,
    }

    function ProgressBar.Create(Groupbox: any, Idx: any, Info: { [string]: any }?)
        local Config = Util.Validate(Info, DefaultInfo)
        local Cleanup = Maid.new()

        local Holder = New("Frame", {
            Name = "ProgressBar_" .. tostring(Idx),
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 44),
            Visible = Config.Visible ~= false,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })

        local Header = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 16),
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })

        local TitleLabel = New("TextLabel", {
            Size = UDim2.new(0.68, 0, 1, 0),
            Text = Config.Text,
            FontFace = "FontMedium",
            TextSize = 12,
            TextTransparency = 0.05,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = Holder.ZIndex + 1,
            Parent = Header,
        })

        local ValueLabel = New("TextLabel", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            Size = UDim2.new(0.32, 0, 1, 0),
            Text = "",
            FontFace = "FontSemi",
            TextSize = 11,
            TextTransparency = 0.3,
            TextXAlignment = Enum.TextXAlignment.Right,
            ZIndex = Holder.ZIndex + 1,
            Parent = Header,
        })

        -- Thick pastel-tinted Bento bar track (matches "Finished Lessons / Ongoing Lessons")
        local Track = New("Frame", {
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            Size = UDim2.new(1, 0, 0, 22),
            BackgroundColor3 = "MainColor",
            ClipsDescendants = true,
            ZIndex = Holder.ZIndex + 1,
            Parent = Holder,
        })
        Create.Corner(Track, Primitives.Radius.Small)

        local Fill = New("Frame", {
            BackgroundColor3 = Config.Color or "AccentColor",
            Size = UDim2.fromScale(0, 1),
            ZIndex = Track.ZIndex + 1,
            Parent = Track,
        })
        Create.Corner(Fill, Primitives.Radius.Small)

        if not Config.Color and (Config.Tint == "Lavender" or Config.Tint == "Pink" or Config.Tint == "Peach") then
            Primitives.ApplyPastel(Fill, Config.Tint, Cleanup)
        end

        local Obj = {
            Type = "ProgressBar",
            Idx = Idx,
            Parent = Groupbox,
            Holder = Holder,
            Text = Config.Text,
            Value = math.clamp(Config.Default, Config.Min, Config.Max),
            Min = Config.Min,
            Max = Config.Max,
            Suffix = Config.Suffix,
            Tint = Config.Tint,
            Color = Config.Color,
            ShowPercent = Config.ShowPercent ~= false,
            Visible = Config.Visible ~= false,
            Destroyed = false,
            Maid = Cleanup,
        }

        function Obj:Display(Instant: boolean?)
            if Obj.Destroyed or Library.Unloaded then
                return
            end
            local Span = math.max(Obj.Max - Obj.Min, 1e-6)
            local Ratio = math.clamp((Obj.Value - Obj.Min) / Span, 0, 1)
            if Instant then
                Fill.Size = UDim2.fromScale(Ratio, 1)
            else
                Animator.Tween(Fill, { Size = UDim2.fromScale(Ratio, 1) }, "Normal")
            end
            if Obj.Color then
                Fill.BackgroundColor3 = Obj.Color
            elseif Obj.Tint == "Dark" then
                Fill.BackgroundColor3 = Theme.Get("AccentColor")
            end
            if Obj.ShowPercent then
                ValueLabel.Text = string.format("%d/%d%s", math.floor(Obj.Value + 0.5), math.floor(Obj.Max + 0.5), Obj.Suffix)
            else
                ValueLabel.Text = string.format("%s / %s", tostring(Util.Round(Obj.Value, 1)), tostring(Obj.Max))
            end
        end

        function Obj:SetValue(Val: number)
            Obj.Value = math.clamp(tonumber(Val) or Obj.Min, Obj.Min, Obj.Max)
            Obj:Display(false)
        end

        function Obj:SetText(Text: string)
            Obj.Text = tostring(Text)
            TitleLabel.Text = Obj.Text
        end

        function Obj:SetColor(Col: Color3?)
            Obj.Color = Col
            Obj:Display(true)
        end

        function Obj:SetVisible(Visible: boolean)
            Obj.Visible = Visible == true
            Holder.Visible = Obj.Visible
            if Groupbox.Resize then Groupbox:Resize() end
        end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Cleanup:Clean()
            Holder:Destroy()
            local EIdx = table.find(Groupbox.Elements, Obj)
            if EIdx then table.remove(Groupbox.Elements, EIdx) end
            if Idx ~= nil then Library.Options[Idx] = nil end
            if Groupbox.Resize then Groupbox:Resize() end
        end

        Cleanup:Give(Theme.OnUpdate(function()
            Obj:Display(true)
        end))

        table.insert(Groupbox.Elements, Obj)
        if Idx ~= nil then Library.Options[Idx] = Obj end

        Obj:Display(true)
        if Groupbox.Resize then Groupbox:Resize() end
        return Obj
    end

    return ProgressBar
end

__MODULES["containers/DependencyBox"] = function()
    --[[
        containers/DependencyBox
        Conditional containers whose visibility is driven by Toggle or Dropdown
        values. Supports both inline DependencyBox (inside a Groupbox) and
        standalone DependencyGroupbox (frosted sibling card).
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local DependencyBox = {}
    DependencyBox.ContainerMeta = nil -- assigned by BaseContainer

    local function EvaluateDependencies(Deps: { { any } }): boolean
        for _, Dep in Deps do
            local Element, Expected = Dep[1], Dep[2]
            if not Element or Element.Disabled then
                return false
            end
            if Element.Type == "Toggle" then
                if Element.Value ~= Expected then
                    return false
                end
            elseif Element.Type == "Dropdown" then
                if typeof(Element.Value) == "table" then
                    if not Element.Value[Expected] then
                        return false
                    end
                else
                    if Element.Value ~= Expected then
                        return false
                    end
                end
            end
        end
        return true
    end

    local DeferredUpdate = Util.Debounce(function()
        if Library.Unloaded then
            return
        end
        for _, Box in Library.DependencyBoxes do
            if not Box.Destroyed then
                Box:Update(true)
            end
        end
        if Library.Searching and Library.UpdateSearch then
            Library:UpdateSearch(Library.SearchText)
        end
    end)

    function Library:UpdateDependencyBoxes(Immediate: boolean?)
        if Immediate then
            if Library.Unloaded then
                return
            end
            for _, Box in Library.DependencyBoxes do
                if not Box.Destroyed then
                    Box:Update(true)
                end
            end
            return
        end
        DeferredUpdate()
    end

    function DependencyBox.CreateInline(Groupbox: any)
        local Cleanup = Maid.new()

        local Container = New("Frame", {
            Name = "DependencyBox",
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            Visible = false,
            ZIndex = (Groupbox.Container.ZIndex or 1) + 1,
            Parent = Groupbox.Container,
        })
        Create.List(Container, Enum.FillDirection.Vertical, 8)

        local Box = {
            Type = "DependencyBox",
            Parent = Groupbox,
            Holder = Container,
            Container = Container,
            Visible = false,
            Dependencies = {},
            Elements = {},
            DependencyBoxes = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        function Box:Resize()
            if Groupbox.Resize then
                Groupbox:Resize()
            end
        end

        function Box:Update(SkipSearch: boolean?)
            if Box.Destroyed then
                return
            end
            local Show = EvaluateDependencies(Box.Dependencies)
            Box.Visible = Show
            Container.Visible = Show
            if Groupbox.Resize then
                Groupbox:Resize()
            end
            if Show and not SkipSearch and Library.Searching and Library.UpdateSearch then
                Library:UpdateSearch(Library.SearchText)
            end
        end

        function Box:SetupDependencies(Deps: { { any } })
            for _, Dep in Deps do
                assert(typeof(Dep) == "table" and Dep[1] ~= nil and Dep[2] ~= nil, "Invalid dependency entry")
            end
            Box.Dependencies = Deps
            Box:Update()
        end

        function Box:Destroy()
            if Box.Destroyed then
                return
            end
            Box.Destroyed = true
            for Index = #Box.Elements, 1, -1 do
                local E = Box.Elements[Index]
                if E and E.Destroy then E:Destroy() end
            end
            for Index = #Box.DependencyBoxes, 1, -1 do
                local D = Box.DependencyBoxes[Index]
                if D and D.Destroy then D:Destroy() end
            end
            Cleanup:Clean()
            Container:Destroy()

            local GIdx = table.find(Groupbox.DependencyBoxes, Box)
            if GIdx then table.remove(Groupbox.DependencyBoxes, GIdx) end
            local LIdx = table.find(Library.DependencyBoxes, Box)
            if LIdx then table.remove(Library.DependencyBoxes, LIdx) end
        end

        if DependencyBox.ContainerMeta then
            setmetatable(Box, DependencyBox.ContainerMeta)
        end

        table.insert(Groupbox.DependencyBoxes, Box)
        table.insert(Library.DependencyBoxes, Box)
        return Box
    end

    function DependencyBox.CreateGroupbox(Groupbox: any)
        local Cleanup = Maid.new()
        local ParentSlot = Groupbox.BoxHolder or Groupbox.Container

        local Card = Primitives.Glass({
            Name = "DependencyGroupbox",
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = "PanelTransparency",
            Size = UDim2.fromScale(1, 0),
            Visible = false,
            ZIndex = (ParentSlot.ZIndex or 1) + 1,
            Parent = ParentSlot,
        }, Primitives.Radius.Card)

        local Body = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })
        Create.Padding(Body, 10, 12, 10, 12)
        Create.List(Body, Enum.FillDirection.Vertical, 8)

        local Box = {
            Type = "DependencyGroupbox",
            Parent = Groupbox,
            Tab = Groupbox.Tab,
            BoxHolder = ParentSlot,
            Holder = Card,
            Container = Body,
            Visible = false,
            Dependencies = {},
            Elements = {},
            DependencyBoxes = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        function Box:Resize() end

        function Box:Update(SkipSearch: boolean?)
            if Box.Destroyed then
                return
            end
            local Show = EvaluateDependencies(Box.Dependencies)
            Box.Visible = Show
            Card.Visible = Show
            if Show and not SkipSearch and Library.Searching and Library.UpdateSearch then
                Library:UpdateSearch(Library.SearchText)
            end
        end

        function Box:SetupDependencies(Deps: { { any } })
            for _, Dep in Deps do
                assert(typeof(Dep) == "table" and Dep[1] ~= nil and Dep[2] ~= nil, "Invalid dependency entry")
            end
            Box.Dependencies = Deps
            Box:Update()
        end

        function Box:Destroy()
            if Box.Destroyed then
                return
            end
            Box.Destroyed = true
            for Index = #Box.Elements, 1, -1 do
                local E = Box.Elements[Index]
                if E and E.Destroy then E:Destroy() end
            end
            for Index = #Box.DependencyBoxes, 1, -1 do
                local D = Box.DependencyBoxes[Index]
                if D and D.Destroy then D:Destroy() end
            end
            Cleanup:Clean()
            Card:Destroy()

            if Groupbox.Tab and Groupbox.Tab.DependencyGroupboxes then
                local TIdx = table.find(Groupbox.Tab.DependencyGroupboxes, Box)
                if TIdx then table.remove(Groupbox.Tab.DependencyGroupboxes, TIdx) end
            end
            local LIdx = table.find(Library.DependencyBoxes, Box)
            if LIdx then table.remove(Library.DependencyBoxes, LIdx) end
        end

        if DependencyBox.ContainerMeta then
            setmetatable(Box, DependencyBox.ContainerMeta)
        end

        if Groupbox.Tab and Groupbox.Tab.DependencyGroupboxes then
            table.insert(Groupbox.Tab.DependencyGroupboxes, Box)
        end
        table.insert(Library.DependencyBoxes, Box)
        return Box
    end

    return DependencyBox
end

__MODULES["containers/Groupbox"] = function()
    --[[
        containers/Groupbox
        Frosted liquid-glass section card with icon + title + description header,
        smooth collapse toggle, optional MaxHeight scrolling, and PopOut to a
        floating draggable glass window (dock back with one click).
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Animator = __require("anim/Animator")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local Groupbox = {}
    Groupbox.ContainerMeta = nil -- assigned by BaseContainer
    Groupbox.MakeDraggable = nil -- assigned by window/Drag

    local DefaultInfo = {
        Side = 1,
        Name = "Groupbox",
        IconName = nil,
        Description = nil,
        Tint = nil, -- optional pastel Bento tint: "Lavender" | "Pink" | "Peach"
        Visible = true,
        Collapsed = false,
        DisableCollapsing = false,
        MaxHeight = nil,
        PopOut = true,
        PopOutWidth = nil,
    }

    function Groupbox.Create(Tab: any, ParentColumn: GuiObject, Info: { [string]: any }?)
        local Config = Util.Validate(Info, DefaultInfo)
        local Cleanup = Maid.new()

        local Slot = New("Frame", {
            Name = "GroupboxSlot_" .. tostring(Config.Name),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            Visible = Config.Visible ~= false,
            ZIndex = (ParentColumn.ZIndex or 1) + 1,
            Parent = ParentColumn,
        })
        Create.List(Slot, Enum.FillDirection.Vertical, 8)

        local Card = Primitives.Glass({
            Name = "GroupboxCard",
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = "PanelTransparency",
            Size = UDim2.fromScale(1, 0),
            ClipsDescendants = true,
            ZIndex = Slot.ZIndex + 1,
            Parent = Slot,
        }, Primitives.Radius.Panel)
        if Config.Tint == "Lavender" or Config.Tint == "Pink" or Config.Tint == "Peach" then
            Primitives.ApplyPastel(Card, Config.Tint, Cleanup)
        end
        Create.List(Card, Enum.FillDirection.Vertical, 0)

        -- Header
        local Header = New("Frame", {
            Name = "Header",
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            LayoutOrder = 0,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })
        Create.Padding(Header, 10, 12, 10, 12)

        local HeaderRow = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            ZIndex = Header.ZIndex + 1,
            Parent = Header,
        })
        Create.List(HeaderRow, Enum.FillDirection.Horizontal, 8, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        if Config.IconName then
            Icons.Create(Config.IconName, {
                Size = UDim2.fromOffset(16, 16),
                ImageColor3 = "AccentColor",
                LayoutOrder = 0,
                ZIndex = Header.ZIndex + 1,
                Parent = HeaderRow,
            })
        end

        local TitleStack = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            LayoutOrder = 1,
            ZIndex = Header.ZIndex + 1,
            Parent = HeaderRow,
        })
        New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = TitleStack })
        Create.List(TitleStack, Enum.FillDirection.Vertical, 2)

        local TitleLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = Config.Name,
            FontFace = "FontSemi",
            TextSize = 15,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = Header.ZIndex + 1,
            Parent = TitleStack,
        })

        local DescLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = Config.Description or "",
            FontFace = "FontRegular",
            TextTransparency = 0.4,
            TextSize = 11,
            TextWrapped = true,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = typeof(Config.Description) == "string" and Config.Description ~= "",
            ZIndex = Header.ZIndex + 1,
            Parent = TitleStack,
        })

        local HeaderActions = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 22),
            LayoutOrder = 2,
            ZIndex = Header.ZIndex + 1,
            Parent = HeaderRow,
        })
        Create.List(HeaderActions, Enum.FillDirection.Horizontal, 4, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        local Divider = New("Frame", {
            BackgroundColor3 = "OutlineColor",
            BackgroundTransparency = 0.6,
            Size = UDim2.new(1, 0, 0, 1),
            LayoutOrder = 1,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })

        local Body: ScrollingFrame = New("ScrollingFrame", {
            Name = "Body",
            AutomaticSize = if Config.MaxHeight then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
            AutomaticCanvasSize = if Config.MaxHeight then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
            CanvasSize = UDim2.new(),
            ScrollingEnabled = Config.MaxHeight ~= nil,
            ScrollBarThickness = if Config.MaxHeight then 3 else 0,
            Size = UDim2.new(1, 0, 0, Config.MaxHeight or 0),
            LayoutOrder = 2,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })
        Create.Padding(Body, 10, 12, 12, 12)
        Create.List(Body, Enum.FillDirection.Vertical, 8)

        local Box = {
            Type = "Groupbox",
            Name = Config.Name,
            Description = Config.Description,
            Tab = Tab,
            BoxHolder = Slot,
            Holder = Card,
            Container = Body,
            Visible = Config.Visible ~= false,
            Collapsed = false,
            MaxHeight = Config.MaxHeight,
            PopOutEnabled = Config.PopOut ~= false,
            PopOutWidth = Config.PopOutWidth,
            PoppedOut = false,
            PopOutFloat = nil,
            PopOutPlaceholder = nil,
            Elements = {},
            DependencyBoxes = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        local PopOutBtn: any = nil
        local CollapseBtn: any = nil

        if Box.PopOutEnabled then
            PopOutBtn = Primitives.IconButton({
                Icon = "maximize-2",
                Size = 26,
                IconSize = 12,
                Filled = true,
                LayoutOrder = 1,
                ZIndex = Header.ZIndex + 2,
                Parent = HeaderActions,
                Callback = function()
                    Box:TogglePoppedOut()
                end,
            })
            Cleanup:Give(PopOutBtn)
        end

        if not Config.DisableCollapsing then
            CollapseBtn = Primitives.IconButton({
                Icon = "chevron-up",
                Size = 26,
                IconSize = 12,
                Filled = true,
                LayoutOrder = 2,
                ZIndex = Header.ZIndex + 2,
                Parent = HeaderActions,
                Callback = function()
                    Box:ToggleCollapsed()
                end,
            })
            Cleanup:Give(CollapseBtn)
        end

        function Box:Resize()
            if Box.Destroyed then
                return
            end
            if Box.MaxHeight then
                Body.AutomaticSize = Enum.AutomaticSize.None
                Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
                Body.ScrollingEnabled = true
                Body.ScrollBarThickness = 3
                Body.Size = UDim2.new(1, 0, 0, Box.MaxHeight)
            else
                Body.AutomaticSize = Enum.AutomaticSize.Y
                Body.AutomaticCanvasSize = Enum.AutomaticSize.None
                Body.ScrollingEnabled = false
                Body.ScrollBarThickness = 0
                Body.Size = UDim2.fromScale(1, 0)
            end
        end

        function Box:SetDescription(Text: string?)
            Box.Description = Text
            DescLabel.Text = Text or ""
            DescLabel.Visible = typeof(Text) == "string" and Text ~= ""
        end

        function Box:SetCollapsed(Collapsed: boolean)
            if Config.DisableCollapsing then
                return
            end
            Box.Collapsed = Collapsed == true
            Body.Visible = not Box.Collapsed
            Divider.Visible = not Box.Collapsed
            if CollapseBtn then
                Animator.Tween(CollapseBtn.Icon, { Rotation = if Box.Collapsed then 180 else 0 }, "Fast")
            end
        end

        function Box:ToggleCollapsed()
            Box:SetCollapsed(not Box.Collapsed)
        end

        function Box:SetMaxHeight(Height: number?)
            Box.MaxHeight = Height
            Box:Resize()
        end

        function Box:SetPoppedOut(Value: boolean, FloatPos: UDim2?)
            if not Box.PopOutEnabled or Box.Destroyed then
                return
            end
            local Target = Value == true
            if Box.PoppedOut == Target then
                return
            end

            if Target then
                Screen.Init()
                local Width = Box.PopOutWidth or math.max(240, math.floor(Card.AbsoluteSize.X / Library.DPIScale))
                local AbsPos = Card.AbsolutePosition
                local Inset = Services.GuiService:GetGuiInset()

                local Placeholder = Primitives.Glass({
                    Name = "PopOutPlaceholder",
                    BackgroundColor3 = "PanelColor",
                    BackgroundTransparency = 0.65,
                    Size = UDim2.new(1, 0, 0, 40),
                    ZIndex = Slot.ZIndex + 1,
                    Parent = Slot,
                }, Primitives.Radius.Card)
                Create.Padding(Placeholder, 0, 12, 0, 12)
                New("TextLabel", {
                    Size = UDim2.new(1, -28, 1, 0),
                    Text = Box.Name .. "  <font transparency='0.5'>(popped out)</font>",
                    FontFace = "FontMedium",
                    TextTransparency = 0.35,
                    TextSize = 12,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = Placeholder.ZIndex + 1,
                    Parent = Placeholder,
                })
                local DockBack = Primitives.IconButton({
                    Icon = "minimize-2",
                    Size = 22,
                    IconSize = 12,
                    AnchorPoint = Vector2.new(1, 0.5),
                    Position = UDim2.fromScale(1, 0.5),
                    ZIndex = Placeholder.ZIndex + 2,
                    Parent = Placeholder,
                    Callback = function()
                        Box:SetPoppedOut(false)
                    end,
                })

                local Float = New("Frame", {
                    Name = "PopOut_" .. tostring(Box.Name),
                    AutomaticSize = Enum.AutomaticSize.Y,
                    BackgroundTransparency = 1,
                    Position = FloatPos or UDim2.fromOffset(AbsPos.X, AbsPos.Y + Inset.Y),
                    Size = UDim2.fromOffset(Width, 0),
                    ZIndex = 5,
                    Parent = Library.Layers.Floats,
                })
                local FloatScale = Screen.AddScale(Float)
                Card.Parent = Float

                if Groupbox.MakeDraggable then
                    Groupbox.MakeDraggable(Float, Header, true)
                end

                Box.PopOutFloat = Float
                Box.PopOutScale = FloatScale
                Box.PopOutPlaceholder = Placeholder
                Box._DockBackBtn = DockBack
                Box.PoppedOut = true
                if PopOutBtn then
                    PopOutBtn:SetIcon("minimize-2")
                end
            else
                Card.Parent = Slot
                if Box._DockBackBtn then
                    Box._DockBackBtn:Destroy()
                    Box._DockBackBtn = nil
                end
                if Box.PopOutPlaceholder then
                    Box.PopOutPlaceholder:Destroy()
                    Box.PopOutPlaceholder = nil
                end
                if Box.PopOutScale then
                    Screen.RemoveScale(Box.PopOutScale)
                    Box.PopOutScale = nil
                end
                if Box.PopOutFloat then
                    Box.PopOutFloat:Destroy()
                    Box.PopOutFloat = nil
                end
                Box.PoppedOut = false
                if PopOutBtn then
                    PopOutBtn:SetIcon("maximize-2")
                end
            end
        end

        function Box:TogglePoppedOut()
            Box:SetPoppedOut(not Box.PoppedOut)
        end

        function Box:SetVisible(Visible: boolean)
            Box.Visible = Visible == true
            Slot.Visible = Box.Visible
            if Box.PopOutFloat then
                Box.PopOutFloat.Visible = Box.Visible
            end
        end

        function Box:Show() Box:SetVisible(true) end
        function Box:Hide() Box:SetVisible(false) end

        function Box:Destroy()
            if Box.Destroyed then
                return
            end
            if Box.PoppedOut then
                Box:SetPoppedOut(false)
            end
            Box.Destroyed = true
            for Index = #Box.Elements, 1, -1 do
                local E = Box.Elements[Index]
                if E and E.Destroy then E:Destroy() end
            end
            table.clear(Box.Elements)
            for Index = #Box.DependencyBoxes, 1, -1 do
                local D = Box.DependencyBoxes[Index]
                if D and D.Destroy then D:Destroy() end
            end
            table.clear(Box.DependencyBoxes)
            Cleanup:Clean()
            Slot:Destroy()
            if Tab and Tab.Groupboxes then
                Tab.Groupboxes[Config.Name] = nil
            end
        end

        if Groupbox.ContainerMeta then
            setmetatable(Box, Groupbox.ContainerMeta)
        end

        if Config.Collapsed and not Config.DisableCollapsing then
            Box:SetCollapsed(true)
        end

        if Tab and Tab.Groupboxes then
            Tab.Groupboxes[Config.Name] = Box
        end

        return Box
    end

    return Groupbox
end

__MODULES["containers/Tabbox"] = function()
    --[[
        containers/Tabbox
        Frosted liquid-glass card with a segmented pill tab header. Each sub-tab
        inherits BaseContainer so it holds any elements.
    ]]

    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")

    local New = Create.New

    local Tabbox = {}
    Tabbox.ContainerMeta = nil -- assigned by BaseContainer

    function Tabbox.Create(ParentTab: any, ParentColumn: GuiObject, Info: { [string]: any }?)
        local Config = Util.Validate(Info, {
            Side = 1,
            Name = nil,
            MaxHeight = nil,
        })
        local Cleanup = Maid.new()

        local Card = Primitives.Glass({
            Name = "Tabbox_" .. tostring(Config.Name or "Tabs"),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = "PanelTransparency",
            Size = UDim2.fromScale(1, 0),
            ClipsDescendants = true,
            ZIndex = (ParentColumn.ZIndex or 1) + 1,
            Parent = ParentColumn,
        }, Primitives.Radius.Card)
        Create.List(Card, Enum.FillDirection.Vertical, 0)

        local HeaderBar = New("Frame", {
            Name = "TabHeader",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 38),
            LayoutOrder = 0,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })
        Create.Padding(HeaderBar, 6, 8, 6, 8)
        Create.List(HeaderBar, Enum.FillDirection.Horizontal, 4, {
            HorizontalFlex = Enum.UIFlexAlignment.Fill,
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        New("Frame", {
            BackgroundColor3 = "OutlineColor",
            BackgroundTransparency = 0.6,
            Size = UDim2.new(1, 0, 0, 1),
            LayoutOrder = 1,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })

        local BodyHost = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            LayoutOrder = 2,
            ZIndex = Card.ZIndex + 1,
            Parent = Card,
        })

        local Box = {
            Type = "Tabbox",
            Name = Config.Name,
            Tab = ParentTab,
            BoxHolder = Card,
            Holder = Card,
            ActiveTab = nil,
            MaxHeight = Config.MaxHeight,
            Tabs = {},
            Destroyed = false,
            Maid = Cleanup,
        }

        function Box:Resize()
            if Box.ActiveTab and Box.ActiveTab.Resize then
                Box.ActiveTab:Resize()
            end
        end

        function Box:SetMaxHeight(H: number?)
            Box.MaxHeight = H
            Box:Resize()
        end

        function Box:UpdateCorners() end

        function Box:AddTab(Name: string?, IconName: any?, MaxHeight: number?)
            local TabName = Name or ("Tab " .. tostring(Util.TableSize(Box.Tabs) + 1))
            local SubCleanup = Maid.new()

            local TabBtn = New("TextButton", {
                BackgroundColor3 = "MainColor",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                ZIndex = HeaderBar.ZIndex + 1,
                Parent = HeaderBar,
            })
            Create.Corner(TabBtn, Primitives.Radius.Small)

            local BtnInner = New("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundTransparency = 1,
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromScale(0, 1),
                ZIndex = TabBtn.ZIndex + 1,
                Parent = TabBtn,
            })
            Create.List(BtnInner, Enum.FillDirection.Horizontal, 6, {
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                VerticalAlignment = Enum.VerticalAlignment.Center,
            })

            local BtnIcon: ImageLabel?
            if IconName then
                BtnIcon = Icons.Create(IconName, {
                    Size = UDim2.fromOffset(14, 14),
                    ImageTransparency = 0.4,
                    ZIndex = TabBtn.ZIndex + 1,
                    Parent = BtnInner,
                })
            end

            local BtnLabel = New("TextLabel", {
                AutomaticSize = Enum.AutomaticSize.X,
                Size = UDim2.fromScale(0, 1),
                Text = TabName,
                FontFace = "FontSemi",
                TextSize = 12,
                TextTransparency = 0.4,
                Visible = Name ~= nil and Util.Trim(tostring(Name)) ~= "",
                LayoutOrder = 1,
                ZIndex = TabBtn.ZIndex + 1,
                Parent = BtnInner,
            })

            local EffectiveMax = MaxHeight or Box.MaxHeight
            local Body = New("ScrollingFrame", {
                AutomaticSize = if EffectiveMax then Enum.AutomaticSize.None else Enum.AutomaticSize.Y,
                AutomaticCanvasSize = if EffectiveMax then Enum.AutomaticSize.Y else Enum.AutomaticSize.None,
                CanvasSize = UDim2.new(),
                ScrollingEnabled = EffectiveMax ~= nil,
                ScrollBarThickness = if EffectiveMax then 3 else 0,
                Size = UDim2.new(1, 0, 0, EffectiveMax or 0),
                Visible = false,
                ZIndex = BodyHost.ZIndex + 1,
                Parent = BodyHost,
            })
            Create.Padding(Body, 10, 12, 12, 12)
            Create.List(Body, Enum.FillDirection.Vertical, 8)

            local SubTab = {
                Type = "SubTab",
                Name = TabName,
                Tab = ParentTab,
                Tabbox = Box,
                ButtonHolder = TabBtn,
                Container = Body,
                MaxHeight = MaxHeight,
                Elements = {},
                DependencyBoxes = {},
                Destroyed = false,
                Maid = SubCleanup,
            }

            local Hovered = false
            local function PaintButton()
                local Active = Box.ActiveTab == SubTab
                Animator.Tween(TabBtn, {
                    BackgroundTransparency = if Active then 0.25 elseif Hovered then 0.6 else 1,
                }, "Fast")
                Animator.Tween(BtnLabel, {
                    TextTransparency = if Active then 0 elseif Hovered then 0.2 else 0.45,
                }, "Fast")
                if BtnIcon then
                    Animator.Tween(BtnIcon, {
                        ImageTransparency = if Active then 0 elseif Hovered then 0.2 else 0.45,
                        ImageColor3 = if Active then Theme.Get("AccentColor") else Theme.Get("FontColor"),
                    }, "Fast")
                end
            end

            function SubTab:Show()
                if Box.ActiveTab == SubTab then
                    return
                end
                local Prev = Box.ActiveTab
                Box.ActiveTab = SubTab
                if Prev then
                    Prev:Hide()
                end
                Body.Visible = true
                PaintButton()
                SubTab:Resize()
            end

            function SubTab:Hide()
                Body.Visible = false
                PaintButton()
            end

            function SubTab:Resize()
                local Limit = SubTab.MaxHeight or Box.MaxHeight
                if Limit then
                    Body.AutomaticSize = Enum.AutomaticSize.None
                    Body.AutomaticCanvasSize = Enum.AutomaticSize.Y
                    Body.ScrollingEnabled = true
                    Body.ScrollBarThickness = 3
                    Body.Size = UDim2.new(1, 0, 0, Limit)
                else
                    Body.AutomaticSize = Enum.AutomaticSize.Y
                    Body.AutomaticCanvasSize = Enum.AutomaticSize.None
                    Body.ScrollingEnabled = false
                    Body.ScrollBarThickness = 0
                    Body.Size = UDim2.fromScale(1, 0)
                end
            end

            function SubTab:SetMaxHeight(H: number?)
                SubTab.MaxHeight = H
                SubTab:Resize()
            end

            function SubTab:Destroy()
                if SubTab.Destroyed then
                    return
                end
                SubTab.Destroyed = true
                for Index = #SubTab.Elements, 1, -1 do
                    local E = SubTab.Elements[Index]
                    if E and E.Destroy then E:Destroy() end
                end
                SubCleanup:Clean()
                TabBtn:Destroy()
                Body:Destroy()
                Box.Tabs[TabName] = nil
            end

            Input.Track(TabBtn, {
                Hover = function(H)
                    Hovered = H
                    PaintButton()
                end,
                Click = function()
                    SubTab:Show()
                end,
            }, SubCleanup)
            SubCleanup:Give(Theme.OnUpdate(PaintButton))

            if Tabbox.ContainerMeta then
                setmetatable(SubTab, Tabbox.ContainerMeta)
            end

            Box.Tabs[TabName] = SubTab
            if not Box.ActiveTab then
                SubTab:Show()
            else
                PaintButton()
            end

            return SubTab, TabName
        end

        function Box:Destroy()
            if Box.Destroyed then
                return
            end
            Box.Destroyed = true
            for _, Sub in Box.Tabs do
                Sub:Destroy()
            end
            table.clear(Box.Tabs)
            Cleanup:Clean()
            Card:Destroy()
        end

        if ParentTab and ParentTab.Tabboxes then
            if Config.Name then
                ParentTab.Tabboxes[Config.Name] = Box
            else
                table.insert(ParentTab.Tabboxes, Box)
            end
        end

        return Box
    end

    return Tabbox
end

__MODULES["containers/BaseContainer"] = function()
    --[[
        containers/BaseContainer
        Shared metatable attached to Groupboxes, Tabbox sub-tabs, DependencyBoxes,
        Settings popovers, Dialogs and Loading sidebars. Single source of truth
        for every element builder method.
    ]]

    local Toggle = __require("elements/Toggle")
    local Button = __require("elements/Button")
    local Slider = __require("elements/Slider")
    local Input = __require("elements/Input")
    local Dropdown = __require("elements/Dropdown")
    local Label = __require("elements/Label")
    local Media = __require("elements/Media")
    local ProgressBar = __require("elements/ProgressBar")
    local DependencyBox = __require("containers/DependencyBox")
    local Groupbox = __require("containers/Groupbox")
    local Tabbox = __require("containers/Tabbox")
    local Settings = __require("elements/Settings")
    local Dialog = __require("overlay/Dialog")
    local Loading = __require("overlay/Loading")

    local Methods = {}

    function Methods:AddToggle(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Toggle.Create(self, Idx, Info)
    end

    function Methods:AddCheckbox(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Toggle.CreateCheckbox(self, Idx, Info)
    end

    function Methods:AddButton(...: any)
        if self.Destroyed then return nil end
        return Button.Create(self, ...)
    end

    function Methods:AddSlider(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Slider.Create(self, Idx, Info)
    end

    function Methods:AddInput(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Input.Create(self, Idx, Info)
    end

    function Methods:AddDropdown(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Dropdown.Create(self, Idx, Info)
    end

    function Methods:AddLabel(...: any)
        if self.Destroyed then return nil end
        return Label.Create(self, ...)
    end

    function Methods:AddDivider(...: any)
        if self.Destroyed then return nil end
        return Label.CreateDivider(self, ...)
    end

    function Methods:AddViewport(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Media.CreateViewport(self, Idx, Info)
    end

    function Methods:AddImage(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Media.CreateImage(self, Idx, Info)
    end

    function Methods:AddVideo(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Media.CreateVideo(self, Idx, Info)
    end

    function Methods:AddUIPassthrough(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Media.CreatePassthrough(self, Idx, Info)
    end

    function Methods:AddProgressBar(Idx: any, Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return ProgressBar.Create(self, Idx, Info)
    end

    function Methods:AddDependencyBox()
        if self.Destroyed then return nil end
        return DependencyBox.CreateInline(self)
    end

    function Methods:AddDependencyGroupbox()
        if self.Destroyed then return nil end
        return DependencyBox.CreateGroupbox(self)
    end

    function Methods:AddTabbox(Info: { [string]: any }?)
        if self.Destroyed then return nil end
        return Tabbox.Create(self.Tab, self.Container, Info)
    end

    local Meta = { __index = Methods }

    -- Wire container metatable to all container types
    DependencyBox.ContainerMeta = Meta
    Groupbox.ContainerMeta = Meta
    Tabbox.ContainerMeta = Meta
    Settings.ContainerMeta = Meta
    Dialog.ContainerMeta = Meta
    Loading.ContainerMeta = Meta

    return {
        Meta = Meta,
        Methods = Methods,
    }
end

__MODULES["window/Drag"] = function()
    --[[
        window/Drag
        Dragging (with optional viewport edge/center snapping and accent snap
        guides), resizing with minimum-size clamping, and non-overlapping float
        placement.
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Screen = __require("render/Screen")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Groupbox = __require("containers/Groupbox")

    local New = Create.New
    local UserInputService = Services.UserInputService

    local Drag = {}
    Library.DraggableElements = Library.DraggableElements or {}

    local function ViewportSize(): Vector2
        local Cam = Services.Workspace.CurrentCamera
        return if Cam then Cam.ViewportSize else Vector2.new(1920, 1080)
    end

    local function SnapAxis(Val: number, ElemSize: number, MinBound: number, MaxBound: number, Margin: number, Distance: number): (number?, number?)
        local Targets = {
            { Val = MinBound + Margin, Guide = MinBound + Margin },
            { Val = MinBound + (MaxBound - MinBound - ElemSize) * 0.5, Guide = MinBound + (MaxBound - MinBound) * 0.5 },
            { Val = MaxBound - ElemSize - Margin, Guide = MaxBound - Margin },
        }
        local BestVal, BestGuide, BestDist = nil, nil, Distance
        for _, T in Targets do
            local D = math.abs(Val - T.Val)
            if D <= BestDist then
                BestDist = D
                BestVal = T.Val
                BestGuide = T.Guide
            end
        end
        return BestVal, BestGuide
    end

    function Drag.MakeDraggable(
        Target: GuiObject,
        Handle: GuiObject,
        IgnoreToggled: boolean?,
        IsMainWindow: boolean?,
        SnapConfig: { Enabled: boolean?, Distance: number?, Margin: number?, AvoidCoreGui: boolean? }?
    )
        local Dragging = false
        local StartMouse = Vector2.zero
        local StartPos = UDim2.new()
        local EndConn: RBXScriptConnection?

        local GuideX: Frame?
        local GuideY: Frame?

        local function HideGuides()
            if GuideX then GuideX.Visible = false end
            if GuideY then GuideY.Visible = false end
        end

        local function EnsureGuides()
            Screen.Init()
            if not GuideX then
                GuideX = New("Frame", {
                    AnchorPoint = Vector2.new(0.5, 0),
                    BackgroundColor3 = "AccentColor",
                    BackgroundTransparency = 0.25,
                    Size = UDim2.new(0, 2, 1, 0),
                    Visible = false,
                    ZIndex = 90,
                    Parent = Library.Layers.Tooltips,
                })
            end
            if not GuideY then
                GuideY = New("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    BackgroundColor3 = "AccentColor",
                    BackgroundTransparency = 0.25,
                    Size = UDim2.new(1, 0, 0, 2),
                    Visible = false,
                    ZIndex = 90,
                    Parent = Library.Layers.Tooltips,
                })
            end
        end

        local BeganConn = Handle.InputBegan:Connect(function(InputObj: InputObject)
            if not Input.IsClick(InputObj) then
                return
            end
            if IsMainWindow and Library.CantDragForced then
                return
            end
            Dragging = true
            StartMouse = Vector2.new(InputObj.Position.X, InputObj.Position.Y)
            StartPos = Target.Position

            if EndConn then
                EndConn:Disconnect()
            end
            EndConn = InputObj.Changed:Connect(function()
                if InputObj.UserInputState == Enum.UserInputState.End then
                    Dragging = false
                    HideGuides()
                    if EndConn then
                        EndConn:Disconnect()
                        EndConn = nil
                    end
                end
            end)
        end)

        local ChangedConn = UserInputService.InputChanged:Connect(function(InputObj: InputObject)
            if not Dragging or not Input.IsMove(InputObj) then
                return
            end
            if (not IgnoreToggled and not Library.Toggled) or (IsMainWindow and Library.CantDragForced) or not Target.Parent then
                Dragging = false
                HideGuides()
                return
            end

            local Delta = Vector2.new(InputObj.Position.X, InputObj.Position.Y) - StartMouse
            local NewX = StartPos.X.Offset + Delta.X
            local NewY = StartPos.Y.Offset + Delta.Y

            if SnapConfig and SnapConfig.Enabled then
                local VP = ViewportSize()
                local TopInset, BotInset = Vector2.zero, Vector2.zero
                if SnapConfig.AvoidCoreGui ~= false then
                    local Ok, TL, BR = pcall(Services.GuiService.GetGuiInset, Services.GuiService)
                    if Ok and TL and BR then
                        TopInset, BotInset = TL, BR
                    end
                end
                local Dist = SnapConfig.Distance or 24
                local Margin = SnapConfig.Margin or 10
                local ElemSize = Target.AbsoluteSize
                local AbsX = StartPos.X.Scale * VP.X + NewX
                local AbsY = StartPos.Y.Scale * VP.Y + NewY

                local SX, GX = SnapAxis(AbsX, ElemSize.X, TopInset.X, VP.X - BotInset.X, Margin, Dist)
                local SY, GY = SnapAxis(AbsY, ElemSize.Y, TopInset.Y, VP.Y - BotInset.Y, Margin, Dist)

                EnsureGuides()
                if SX and GuideX then
                    NewX = SX - StartPos.X.Scale * VP.X
                    GuideX.Position = UDim2.fromOffset(GX :: number, 0)
                    GuideX.Visible = true
                elseif GuideX then
                    GuideX.Visible = false
                end

                if SY and GuideY then
                    NewY = SY - StartPos.Y.Scale * VP.Y
                    GuideY.Position = UDim2.fromOffset(0, GY :: number)
                    GuideY.Visible = true
                elseif GuideY then
                    GuideY.Visible = false
                end
            end

            Target.Position = UDim2.new(StartPos.X.Scale, NewX, StartPos.Y.Scale, NewY)
        end)

        table.insert(Library.Signals, BeganConn)
        table.insert(Library.Signals, ChangedConn)

        Target.Destroying:Once(function()
            BeganConn:Disconnect()
            ChangedConn:Disconnect()
            if EndConn then EndConn:Disconnect() end
            if GuideX then GuideX:Destroy() end
            if GuideY then GuideY:Destroy() end
        end)
    end

    function Drag.MakeResizable(Target: GuiObject, Handle: GuiObject, OnResize: (() -> ())?)
        local Dragging = false
        local StartMouse = Vector2.zero
        local StartSize = UDim2.new()
        local EndConn: RBXScriptConnection?

        local BeganConn = Handle.InputBegan:Connect(function(InputObj: InputObject)
            if not Input.IsClick(InputObj) then
                return
            end
            Dragging = true
            StartMouse = Vector2.new(InputObj.Position.X, InputObj.Position.Y)
            StartSize = Target.Size

            if EndConn then
                EndConn:Disconnect()
            end
            EndConn = InputObj.Changed:Connect(function()
                if InputObj.UserInputState == Enum.UserInputState.End then
                    Dragging = false
                    if EndConn then
                        EndConn:Disconnect()
                        EndConn = nil
                    end
                end
            end)
        end)

        local ChangedConn = UserInputService.InputChanged:Connect(function(InputObj: InputObject)
            if not Dragging or not Input.IsMove(InputObj) then
                return
            end
            if not Target.Visible or not Target.Parent then
                Dragging = false
                return
            end
            local Delta = (Vector2.new(InputObj.Position.X, InputObj.Position.Y) - StartMouse) / Library.DPIScale
            local VP = ViewportSize() / Library.DPIScale
            local Min = Library.MinSize
            local NextW = math.clamp(StartSize.X.Offset + Delta.X, Min.X, math.max(Min.X, VP.X - 24))
            local NextH = math.clamp(StartSize.Y.Offset + Delta.Y, Min.Y, math.max(Min.Y, VP.Y - 24))
            Target.Size = UDim2.new(StartSize.X.Scale, math.floor(NextW), StartSize.Y.Scale, math.floor(NextH))
            if OnResize then
                Util.SafeCall(OnResize)
            end
        end)

        table.insert(Library.Signals, BeganConn)
        table.insert(Library.Signals, ChangedConn)

        Target.Destroying:Once(function()
            BeganConn:Disconnect()
            ChangedConn:Disconnect()
            if EndConn then EndConn:Disconnect() end
        end)
    end

    function Drag.PlaceNonOverlapping(Target: GuiObject, StartPos: UDim2?)
        local X = if StartPos then StartPos.X.Offset else 14
        local Y = if StartPos then StartPos.Y.Offset else 14
        local StepY = 44
        local VP = ViewportSize()

        for _ = 1, 20 do
            local Overlap = false
            for _, Other in Library.DraggableElements do
                if Other ~= Target and Other.Parent and Other.Visible then
                    local Pos, Size = Other.AbsolutePosition, Other.AbsoluteSize
                    if math.abs(Pos.X - X) < math.max(Size.X, 120) and math.abs(Pos.Y - Y) < math.max(Size.Y, 34) then
                        Overlap = true
                        Y = Pos.Y + math.max(Size.Y, 34) + 10
                        if Y > VP.Y - 80 then
                            Y = 14
                            X += math.max(Size.X, 140) + 12
                        end
                        break
                    end
                end
            end
            if not Overlap then
                break
            end
        end

        Target.Position = UDim2.fromOffset(X, Y)
    end

    -- Wire to Groupbox pop-out & Library helpers
    Groupbox.MakeDraggable = Drag.MakeDraggable
    function Library:MakeDraggable(UI, Handle, IgnoreToggled, IsMain, SnapConfig)
        return Drag.MakeDraggable(UI, Handle, IgnoreToggled, IsMain, SnapConfig)
    end
    function Library:MakeResizable(UI, Handle, Callback)
        return Drag.MakeResizable(UI, Handle, Callback)
    end

    return Drag
end

__MODULES["window/Tab"] = function()
    --[[
        window/Tab
        Terism Bento Tabs:
          - Primary tabs render as crisp segmented pills inside the centered Top Bar
            (active tab = jet-black pill with white text; inactive = clean transparent
            pill on the white segmented track, matching "Dashboard | Speaking | Progress | Courses").
          - SubTabs render as clean secondary pills ("Week | Month | Year" style).
          - Supports Standard (2-column Bento grid + WarningBox), KeyTab & CustomTab.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Tooltip = __require("overlay/Tooltip")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Groupbox = __require("containers/Groupbox")
    local Tabbox = __require("containers/Tabbox")
    local BaseContainer = __require("containers/BaseContainer")

    local New = Create.New

    local TabModule = {}

    local SideMap = { left = 1, right = 2, inspector = 3 }

    local function ParseTabArgs(...: any): { [string]: any }
        local First = select(1, ...)
        if select("#", ...) == 1 and typeof(First) == "table" then
            return {
                Name = First.Name or "Tab",
                Icon = First.Icon,
                Description = First.Description,
                Tooltip = First.Tooltip,
                Order = First.Order,
                SubTabs = First.SubTabs == true,
            }
        end
        return {
            Name = First or "Tab",
            Icon = select(2, ...),
            Description = select(3, ...),
            Order = select(4, ...),
            SubTabs = false,
        }
    end

    local function CreatePillNavButton(Window: any, ParentTab: any?, Config: { [string]: any })
        local IsSub = ParentTab ~= nil
        local ParentBar = if IsSub then ParentTab.SubTabBar else Window._TopTabTrack

        local Btn = New("TextButton", {
            Name = "TabPill_" .. tostring(Config.Name),
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = "AccentColor",
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, if IsSub then 30 else 32),
            LayoutOrder = Config.Order or 0,
            ZIndex = 7,
            Parent = ParentBar,
        })
        Create.Corner(Btn, "full")
        Create.Padding(Btn, 0, if IsSub then 14 else 16, 0, if IsSub then 14 else 16)

        local Row = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(0, 1),
            ZIndex = 8,
            Parent = Btn,
        })
        Create.List(Row, Enum.FillDirection.Horizontal, 6, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
            HorizontalAlignment = Enum.HorizontalAlignment.Center,
        })

        local IconImg: ImageLabel?
        if Config.Icon and IsSub then
            IconImg = Icons.Create(Config.Icon, {
                Size = UDim2.fromOffset(13, 13),
                ImageColor3 = "FontColor",
                ImageTransparency = 0.3,
                ZIndex = 8,
                Parent = Row,
            })
        end

        local Label = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromScale(0, 1),
            Text = Config.Name,
            FontFace = "FontMedium",
            TextColor3 = "FontColor",
            TextSize = 12,
            TextTransparency = 0.25,
            LayoutOrder = 1,
            ZIndex = 8,
            Parent = Row,
        })

        return {
            Button = Btn,
            Icon = IconImg,
            Label = Label,
            ApplyCompact = function() end,
        }
    end

    function TabModule.Create(Window: any, ParentTab: any?, Mode: "Standard" | "Key" | "Custom", ...: any)
        local Config = ParseTabArgs(...)
        local Cleanup = Maid.new()

        if Mode == "Key" and not Config.Icon then
            Config.Icon = "key"
        end
        if not tonumber(Config.Order) then
            Config.Order = if ParentTab then (#ParentTab.SubTabs + 1) else (#Window._Tabs + 1)
        end

        local HasSubTabs = Mode == "Standard" and Config.SubTabs and ParentTab == nil
        local Nav = CreatePillNavButton(Window, ParentTab, Config)

        local Page = New("Frame", {
            Name = "Page_" .. tostring(Config.Name),
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 1),
            Visible = false,
            ZIndex = 3,
            Parent = if ParentTab then ParentTab.SubTabHost else Window._PageHost,
        })

        local WarningBanner: Frame?
        local WarningTitle: TextLabel?
        local WarningDesc: TextLabel?
        local WarningStroke: UIStroke?

        local SubTabBar: ScrollingFrame?
        local SubTabHost: Frame?
        local ColumnsFrame: Frame?
        local LeftCol: ScrollingFrame?
        local RightCol: ScrollingFrame?
        local KeyScroll: ScrollingFrame?

        if HasSubTabs then
            local SubBarShell = Primitives.Glass({
                Name = "SubTabShell",
                AutomaticSize = Enum.AutomaticSize.X,
                BackgroundColor3 = "PanelColor",
                BackgroundTransparency = 0,
                Size = UDim2.fromOffset(0, 38),
                ZIndex = 4,
                Parent = Page,
            }, 19)
            Create.Padding(SubBarShell, 4, 4, 4, 4)

            SubTabBar = New("ScrollingFrame", {
                Name = "SubTabBar",
                AutomaticSize = Enum.AutomaticSize.X,
                AutomaticCanvasSize = Enum.AutomaticSize.X,
                ScrollingDirection = Enum.ScrollingDirection.X,
                ScrollBarThickness = 0,
                Size = UDim2.fromScale(0, 1),
                ZIndex = 5,
                Parent = SubBarShell,
            })
            Create.List(SubTabBar :: ScrollingFrame, Enum.FillDirection.Horizontal, 4, {
                VerticalAlignment = Enum.VerticalAlignment.Center,
            })

            SubTabHost = New("Frame", {
                Name = "SubTabHost",
                BackgroundTransparency = 1,
                Position = UDim2.fromOffset(0, 48),
                Size = UDim2.new(1, 0, 1, -48),
                ZIndex = 3,
                Parent = Page,
            })
        elseif Mode == "Standard" then
            WarningBanner = Primitives.Glass({
                Name = "WarningBox",
                AutomaticSize = Enum.AutomaticSize.Y,
                BackgroundColor3 = "PastelPinkB",
                BackgroundTransparency = 0,
                Size = UDim2.fromScale(1, 0),
                Visible = false,
                ZIndex = 4,
                Parent = Page,
            }, Primitives.Radius.Card)
            WarningStroke = Create.Stroke(WarningBanner :: Frame, "RedColor", 0.55, 1)
            Create.Padding(WarningBanner :: Frame, 10, 14, 10, 14)
            Create.List(WarningBanner :: Frame, Enum.FillDirection.Vertical, 2)

            WarningTitle = New("TextLabel", {
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.fromScale(1, 0),
                Text = "NOTICE",
                FontFace = "FontBold",
                TextColor3 = "RedColor",
                TextSize = 12,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5,
                Parent = WarningBanner,
            })
            WarningDesc = New("TextLabel", {
                AutomaticSize = Enum.AutomaticSize.Y,
                Size = UDim2.fromScale(1, 0),
                Text = "",
                FontFace = "FontRegular",
                TextSize = 12,
                TextWrapped = true,
                TextXAlignment = Enum.TextXAlignment.Left,
                ZIndex = 5,
                Parent = WarningBanner,
            })

            ColumnsFrame = New("Frame", {
                Name = "Columns",
                BackgroundTransparency = 1,
                Size = UDim2.fromScale(1, 1),
                ZIndex = 3,
                Parent = Page,
            })

            local function MakeColumn(Name: string, AnchorX: number, PosX: number): ScrollingFrame
                local Col = New("ScrollingFrame", {
                    Name = Name,
                    AnchorPoint = Vector2.new(AnchorX, 0),
                    Position = UDim2.fromScale(PosX, 0),
                    Size = UDim2.new(0.5, -6, 1, 0),
                    ZIndex = 3,
                    Parent = ColumnsFrame,
                })
                Create.Padding(Col, 2, 2, 12, 2)
                Create.List(Col, Enum.FillDirection.Vertical, 12)
                return Col
            end

            LeftCol = MakeColumn("Left", 0, 0)
            RightCol = MakeColumn("Right", 1, 1)
        elseif Mode == "Key" then
            KeyScroll = New("ScrollingFrame", {
                Size = UDim2.fromScale(1, 1),
                ZIndex = 3,
                Parent = Page,
            })
            Create.Padding(KeyScroll :: ScrollingFrame, 24, 36, 24, 36)
            Create.List(KeyScroll :: ScrollingFrame, Enum.FillDirection.Vertical, 10, {
                HorizontalAlignment = Enum.HorizontalAlignment.Center,
                VerticalAlignment = Enum.VerticalAlignment.Center,
            })
        end

        local Tab = {
            Name = Config.Name,
            Description = Config.Description,
            Icon = Config.Icon,
            Tooltip = Config.Tooltip,
            TooltipTable = nil,
            Window = Window,
            ParentTab = ParentTab,
            IsSubTab = ParentTab ~= nil,
            IsKeyTab = Mode == "Key",
            IsCustomTab = Mode == "Custom",
            HasSubTabs = HasSubTabs,
            Button = Nav.Button,
            Nav = Nav,
            Container = if Mode == "Key" then KeyScroll else Page,
            Page = Page,
            Sides = if LeftCol and RightCol then { LeftCol, RightCol } else {},
            SubTabBar = SubTabBar,
            SubTabHost = SubTabHost,
            SubTabs = {},
            ActiveSubTab = nil,
            Groupboxes = {},
            Tabboxes = {},
            DependencyGroupboxes = {},
            Elements = {},
            WarningBox = { IsNormal = false, Visible = false, Title = "NOTICE", Text = "" },
            Destroyed = false,
            Maid = Cleanup,
        }

        local Hovered = false
        local function IsActive(): boolean
            if ParentTab then
                return ParentTab.ActiveSubTab == Tab
            end
            return Window.ActiveTab == Tab
        end

        local function PaintNav()
            if Tab.Destroyed or Library.Unloaded then
                return
            end
            local Active = IsActive()
            local Accent: Color3 = Theme.Get("AccentColor")
            local Main: Color3 = Theme.Get("MainColor")
            local FontCol: Color3 = Theme.Get("FontColor")

            Animator.Tween(Nav.Button, {
                BackgroundColor3 = if Active then Accent else Main,
                BackgroundTransparency = if Active then 0 elseif Hovered then 0 else 1,
            }, "Fast")
            local TextCol = if Active then Util.Contrast(Accent) else FontCol
            Animator.Tween(Nav.Label, {
                TextColor3 = TextCol,
                TextTransparency = if Active then 0 elseif Hovered then 0.05 else 0.3,
            }, "Fast")
            if Nav.Icon then
                Animator.Tween(Nav.Icon, {
                    ImageColor3 = TextCol,
                    ImageTransparency = if Active or Hovered then 0 else 0.35,
                }, "Fast")
            end
        end

        function Tab:RefreshSides()
            if ColumnsFrame and WarningBanner then
                local Offset = if WarningBanner.Visible then (WarningBanner.AbsoluteSize.Y / Library.DPIScale + 12) else 0
                ColumnsFrame.Position = UDim2.fromOffset(0, Offset)
                ColumnsFrame.Size = UDim2.new(1, 0, 1, -Offset)
            end
        end

        function Tab:Resize()
            Tab:RefreshSides()
        end

        function Tab:UpdateWarningBox(Info: { [string]: any })
            if not WarningBanner or not WarningTitle or not WarningDesc or not WarningStroke then
                return
            end
            if typeof(Info.IsNormal) == "boolean" then Tab.WarningBox.IsNormal = Info.IsNormal end
            if typeof(Info.Visible) == "boolean" then Tab.WarningBox.Visible = Info.Visible end
            if typeof(Info.Title) == "string" then Tab.WarningBox.Title = Info.Title end
            if typeof(Info.Text) == "string" then Tab.WarningBox.Text = Info.Text end

            WarningBanner.Visible = Tab.WarningBox.Visible
            WarningTitle.Text = Tab.WarningBox.Title
            WarningDesc.Text = Tab.WarningBox.Text

            if Tab.WarningBox.IsNormal then
                WarningBanner.BackgroundColor3 = Theme.Get("PanelColor")
                WarningStroke.Color = Theme.Get("OutlineColor")
                WarningTitle.TextColor3 = Theme.Get("FontColor")
            else
                WarningBanner.BackgroundColor3 = Theme.Get("PastelPinkB")
                WarningStroke.Color = Theme.Get("RedColor")
                WarningTitle.TextColor3 = Theme.Get("RedColor")
            end
            task.defer(function()
                Tab:RefreshSides()
            end)
        end

        local function ResolveColumn(Side: any): GuiObject
            local SideNum = Side
            if typeof(Side) == "string" then
                SideNum = SideMap[string.lower(Side)] or 1
            end
            if SideNum == 3 and Window._InspectorScroll then
                return Window._InspectorScroll
            end
            return if SideNum == 2 and RightCol then RightCol else (LeftCol :: GuiObject)
        end

        function Tab:AddGroupbox(Info: { [string]: any }?)
            assert(not HasSubTabs, "Tab uses SubTabs; add groupboxes to a sub-tab instead")
            assert(LeftCol ~= nil, "Cannot add groupboxes to this tab type")
            local Col = ResolveColumn(Info and Info.Side or 1)
            return Groupbox.Create(Tab, Col, Info)
        end

        function Tab:AddLeftGroupbox(Name: string, IconName: any?, Visible: boolean?, Collapsed: boolean?, DisableCollapsing: boolean?)
            return Tab:AddGroupbox({ Side = 1, Name = Name, IconName = IconName, Visible = Visible, Collapsed = Collapsed, DisableCollapsing = DisableCollapsing })
        end

        function Tab:AddRightGroupbox(Name: string, IconName: any?, Visible: boolean?, Collapsed: boolean?, DisableCollapsing: boolean?)
            return Tab:AddGroupbox({ Side = 2, Name = Name, IconName = IconName, Visible = Visible, Collapsed = Collapsed, DisableCollapsing = DisableCollapsing })
        end

        function Tab:AddTabbox(Info: { [string]: any }?)
            assert(not HasSubTabs, "Tab uses SubTabs; add tabboxes to a sub-tab instead")
            assert(LeftCol ~= nil, "Cannot add tabboxes to this tab type")
            local Col = ResolveColumn(Info and Info.Side or 1)
            return Tabbox.Create(Tab, Col, Info)
        end

        function Tab:AddLeftTabbox(Name: string?) return Tab:AddTabbox({ Side = 1, Name = Name }) end
        function Tab:AddRightTabbox(Name: string?) return Tab:AddTabbox({ Side = 2, Name = Name }) end

        function Tab:AddSubTab(...: any)
            assert(HasSubTabs, "Tab was not created with SubTabs = true")
            local Sub = TabModule.Create(Window, Tab, "Standard", ...)
            table.insert(Tab.SubTabs, Sub)
            if not Tab.ActiveSubTab then
                Sub:Show(true)
            end
            return Sub
        end

        if Mode == "Key" then
            function Tab:AddKeyBox(Callback: (string) -> ())
                assert(typeof(Callback) == "function", "Callback must be a function")
                local Row = New("Frame", {
                    BackgroundTransparency = 1,
                    Size = UDim2.new(0.8, 0, 0, 36),
                    ZIndex = 4,
                    Parent = KeyScroll,
                })
                Create.List(Row, Enum.FillDirection.Horizontal, 8)

                local Box = New("TextBox", {
                    BackgroundColor3 = "PanelColor",
                    PlaceholderText = "Enter license key...",
                    Size = UDim2.fromScale(1, 1),
                    FontFace = "FontRegular",
                    TextSize = 13,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 5,
                    Parent = Row,
                })
                New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = Box })
                Create.Corner(Box, "full")
                Create.Padding(Box, 0, 14, 0, 14)
                local Stroke = Create.Stroke(Box)
                Cleanup:Connect(Box.Focused, function()
                    Animator.Tween(Stroke, { Color = Theme.Get("AccentColor"), Transparency = 0 }, "Fast")
                end)
                Cleanup:Connect(Box.FocusLost, function()
                    Animator.Tween(Stroke, { Color = Theme.Get("OutlineColor"), Transparency = Theme.Get("StrokeTransparency") }, "Fast")
                end)

                local ExecBtn = Primitives.PillButton({
                    Text = "Verify",
                    Variant = "Primary",
                    Height = 36,
                    ZIndex = 5,
                    Parent = Row,
                    Callback = function()
                        Util.SafeCall(Callback, Box.Text)
                    end,
                })
                Cleanup:Give(ExecBtn)
            end
            setmetatable(Tab, BaseContainer.Meta)
        end

        function Tab:Show(SkipHistory: boolean?)
            if ParentTab then
                if ParentTab.ActiveSubTab == Tab then
                    if not SkipHistory and Window.ActiveTab ~= ParentTab then
                        ParentTab:Show()
                    end
                    return
                end
                local Prev = ParentTab.ActiveSubTab
                ParentTab.ActiveSubTab = Tab
                if Prev then Prev:Hide() end
                Page.Visible = true
                PaintNav()
                Window:_SyncHeader()
                return
            end

            if Window.ActiveTab == Tab then
                return
            end
            local Prev = Window.ActiveTab
            Window.ActiveTab = Tab
            if Prev then
                Prev:Hide()
            end
            Page.Visible = true
            if Library.Animations.Enabled then
                Page.Position = UDim2.fromOffset(0, 8)
                Animator.Tween(Page, { Position = UDim2.fromOffset(0, 0) }, "Normal")
            end
            PaintNav()
            Window:_OnTabActivated(Tab, SkipHistory == true)
        end

        function Tab:Hide()
            Page.Visible = false
            PaintNav()
        end

        function Tab:SetVisible(Visible: boolean)
            Nav.Button.Visible = Visible == true
            if not Visible and IsActive() then
                Tab:Hide()
            end
        end

        function Tab:SetOrder(NewOrder: number)
            Nav.Button.LayoutOrder = NewOrder
        end

        function Tab:SetTooltip(Text: string?)
            Tab.Tooltip = Text
            if Tab.TooltipTable then
                Tab.TooltipTable:Destroy()
                Tab.TooltipTable = nil
            end
            if typeof(Text) == "string" and Text ~= "" then
                Tab.TooltipTable = Tooltip.Attach(Nav.Button, Text)
            end
        end

        function Tab:Destroy()
            if Tab.Destroyed then return end
            Tab.Destroyed = true
            if Tab.TooltipTable then Tab.TooltipTable:Destroy() end
            for _, GB in Tab.Groupboxes do if GB.Destroy then GB:Destroy() end end
            for _, TB in Tab.Tabboxes do if TB.Destroy then TB:Destroy() end end
            for _, Sub in Tab.SubTabs do if Sub.Destroy then Sub:Destroy() end end
            Cleanup:Clean()
            Nav.Button:Destroy()
            Page:Destroy()
        end

        Input.Track(Nav.Button, {
            Hover = function(H) Hovered = H; PaintNav() end,
            Press = function(P) Animator.Press(Nav.Button, P, 0.95) end,
            Click = function() Tab:Show() end,
        }, Cleanup)
        Cleanup:Give(Theme.OnUpdate(PaintNav))

        if typeof(Config.Tooltip) == "string" and Config.Tooltip ~= "" then
            Tab:SetTooltip(Config.Tooltip)
        end

        PaintNav()

        if not ParentTab then
            table.insert(Window._Tabs, Tab)
            Library.Tabs = Library.Tabs or {}
            Library.Tabs[Config.Name] = Tab
            if not Window.ActiveTab then
                Tab:Show(true)
            end
        end

        if Mode == "Custom" then
            return Page, Tab
        end
        return Tab
    end

    return TabModule
end

__MODULES["window/Window"] = function()
    --[[
        window/Window
        Terism Soft Pastel Bento Window Shell (modeled on the attached reference):
          - Pearl-lavender off-white shell with subtle pastel diagonal gradient
          - Top Navigation Bar:
              Left:   Jet-black rounded-square Logo Badge
              Center: Floating white Segmented Pill Tab Bar (active = jet-black pill)
              Right:  White pill cluster (Search expand, Keybinds/Notify dot, Avatar, Close)
          - Greeting Header ("Good morning, <DisplayName>" or custom Greeting)
          - Left Floating Vertical Pill Rail:
              Middle: White pill stack of quick-action icons (active = jet-black circle)
              Bottom: Sun / Moon Light ↔ Dark Mode Pill Switch
          - Center 2-Column Bento Workspace + Search Empty State
          - Right Featured / Inspector Bento Panel ("Select a course" style white card
            hosting pastel-tinted Lavender/Pink/Peach cards & custom inspector groupboxes)
          - Optional Compact White Pill Bottom Dock (tab steppers, progress scrubber,
            custom actions, live FPS/Ping)
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Cursor = __require("overlay/Cursor")
    local Popup = __require("overlay/Popup")
    local Tooltip = __require("overlay/Tooltip")
    local Dialog = __require("overlay/Dialog")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Drag = __require("window/Drag")
    local TabModule = __require("window/Tab")
    local Groupbox = __require("containers/Groupbox")
    local MobileToggle = __require("features/MobileToggle")

    local New = Create.New
    local UserInputService = Services.UserInputService
    local RunService = Services.RunService

    local WindowModule = {}

    local function DefaultGreeting(): string
        local Hour = tonumber(os.date("%H")) or 12
        local Prefix = if Hour < 12 then "Good morning" elseif Hour < 18 then "Good afternoon" else "Good evening"
        return string.format("%s, %s", Prefix, Services.LocalPlayer.DisplayName)
    end

    local DefaultWindow = {
        Title = "Terism",
        Footer = "v1.0.0",
        Greeting = nil,
        Icon = "command",
        Size = UDim2.fromOffset(920, 600),
        Position = nil,
        Center = true,
        AutoShow = true,
        Resizable = true,
        AlwaysOnTop = false,
        Snapping = false,
        SnapDistance = 24,
        SnapMargin = 10,
        SnapAvoidCoreGui = true,
        DisableSearch = false,
        GlobalSearch = true,
        SearchPlaceholder = "Search anything...",
        ShowCustomCursor = false,
        UnlockMouseWhileOpen = true,
        ToggleKeybind = Enum.KeyCode.RightControl,
        NotifySide = "Right",
        Font = nil,
        ShowInspector = true,
        InspectorTitle = "Quick Hub",
        InspectorSubtitle = "Pinned session cards",
        ShowBottomDock = false,
        Theme = "Light",
        ShowMobileButtons = true,
        ShowFloatingToggle = nil,
        FloatingToggleSide = "Left",
        FloatingToggleIcon = nil,
        FloatingToggleEdgeSnap = true,
    }

    local PastelPresets = { "Light", "Rose", "Lavender", "Peach", "Dark" }

    function Library:CreateWindow(WindowInfo: { [string]: any }?)
        Screen.Init()
        local Config = Util.Validate(WindowInfo, DefaultWindow)
        local Cleanup = Maid.new()

        if Config.Theme then
            Library:SetTheme(Config.Theme)
        end
        if Config.Font then
            Library:SetFont(Config.Font)
        end

        Library.ShowCustomCursor = Config.ShowCustomCursor == true
        Library.UnlockMouseWhileOpen = Config.UnlockMouseWhileOpen ~= false
        Library.ToggleKeybind = Config.ToggleKeybind or Enum.KeyCode.RightControl
        Library.GlobalSearch = Config.GlobalSearch ~= false
        Library:SetNotifySide(Config.NotifySide or "Right")

        local Viewport = if Services.Workspace.CurrentCamera then Services.Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
        local MaxW = math.max(560, Viewport.X - 48)
        local MaxH = math.max(380, Viewport.Y - 48)
        local InitW = math.clamp(Config.Size.X.Offset, Library.MinSize.X, MaxW)
        local InitH = math.clamp(Config.Size.Y.Offset, Library.MinSize.Y, MaxH)

        local StartPos = Config.Position
        if not StartPos or Config.Center then
            StartPos = UDim2.fromOffset(math.floor((Viewport.X - InitW) * 0.5), math.floor((Viewport.Y - InitH) * 0.5))
        end

        -- Root Outer Container
        local Root = New("Frame", {
            Name = "TerismWindow",
            BackgroundTransparency = 1,
            Position = StartPos,
            Size = UDim2.fromOffset(InitW, InitH),
            Visible = false,
            ZIndex = 2,
            Parent = Library.Layers.Windows,
        })
        local WindowScale = Screen.AddScale(Root)
        Primitives.Shadow(Root, 56, 0.72)

        -- Main Soft Pearl/Pastel Shell
        local Shell = New("Frame", {
            Name = "BentoShell",
            BackgroundColor3 = Color3.new(1, 1, 1),
            BackgroundTransparency = "WindowTransparency",
            Size = UDim2.fromScale(1, 1),
            ClipsDescendants = true,
            ZIndex = 2,
            Parent = Root,
        })
        Create.Corner(Shell, Primitives.Radius.Window)
        Create.Stroke(Shell, "OutlineColor", 0.35, 1)

        local ShellGrad = New("UIGradient", {
            Rotation = 135,
            Parent = Shell,
        })
        local function PaintShell()
            ShellGrad.Color = ColorSequence.new(Theme.Get("CanvasTintA"), Theme.Get("CanvasTintB"))
        end
        PaintShell()
        Cleanup:Give(Theme.OnUpdate(PaintShell))

        --// TOP NAVIGATION BAR (58px) \\--
        local TopBar = New("Frame", {
            Name = "TopBar",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 58),
            ZIndex = 6,
            Parent = Shell,
        })
        Create.Padding(TopBar, 10, 18, 8, 18)

        -- Left: Jet-Black App Logo Badge (matches top-left dark rounded square icon)
        local LogoBadge = New("Frame", {
            Name = "LogoBadge",
            BackgroundColor3 = "AccentColor",
            Size = UDim2.fromOffset(38, 38),
            ZIndex = 7,
            Parent = TopBar,
        })
        Create.Corner(LogoBadge, 11)
        local LogoIcon = Icons.Create(Config.Icon or "command", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(20, 20),
            ImageColor3 = function()
                return Util.Contrast(Theme.Get("AccentColor"))
            end,
            ZIndex = 8,
            Parent = LogoBadge,
        })
        local _ = LogoIcon

        -- Center: Floating White Segmented Pill Tab Track ("Dashboard | Speaking | Progress | Courses")
        local TopTabTrackShell = Primitives.Glass({
            Name = "TopTabTrack",
            AnchorPoint = Vector2.new(0.5, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(0, 40),
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            ZIndex = 7,
            Parent = TopBar,
        }, 20)
        Create.Padding(TopTabTrackShell, 4, 4, 4, 4)

        local TopTabTrack = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(0, 1),
            ZIndex = 7,
            Parent = TopTabTrackShell,
        })
        Create.List(TopTabTrack, Enum.FillDirection.Horizontal, 2, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        -- Right: White Pill Cluster (Search, Keybinds/Notify Dot, Player Avatar, Minimize/Close)
        local TopRight = New("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            Position = UDim2.fromScale(1, 0.5),
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 38),
            ZIndex = 7,
            Parent = TopBar,
        })
        Create.List(TopRight, Enum.FillDirection.Horizontal, 6, {
            VerticalAlignment = Enum.VerticalAlignment.Center,
        })

        -- Expandable Inline Search Pill
        local SearchOpen = false
        local SearchPill = Primitives.Glass({
            Name = "SearchPill",
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(36, 36),
            ClipsDescendants = true,
            Visible = not Config.DisableSearch,
            LayoutOrder = 1,
            ZIndex = 7,
            Parent = TopRight,
        }, 18)

        local SearchIconBtn = Primitives.IconButton({
            Icon = "search",
            Size = 36,
            IconSize = 15,
            Filled = false,
            ZIndex = 8,
            Parent = SearchPill,
        })
        Cleanup:Give(SearchIconBtn)

        local SearchBox = New("TextBox", {
            Position = UDim2.fromOffset(34, 0),
            Size = UDim2.new(1, -80, 1, 0),
            PlaceholderText = Config.SearchPlaceholder,
            FontFace = "FontRegular",
            TextSize = 12,
            TextXAlignment = Enum.TextXAlignment.Left,
            Visible = false,
            ZIndex = 8,
            Parent = SearchPill,
        })

        local SearchBadgeLabel = New("TextLabel", {
            AnchorPoint = Vector2.new(1, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            Position = UDim2.new(1, -28, 0.5, 0),
            Size = UDim2.fromOffset(0, 18),
            Text = "",
            FontFace = "FontBold",
            TextSize = 10,
            Visible = false,
            ZIndex = 9,
            Parent = SearchPill,
        })

        local ClearSearchBtn = Primitives.IconButton({
            Icon = "x",
            Size = 22,
            IconSize = 11,
            Filled = false,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.new(1, -6, 0.5, 0),
            ZIndex = 9,
            Parent = SearchPill,
            Callback = function()
                SearchBox.Text = ""
            end,
        })
        ClearSearchBtn.Button.Visible = false
        Cleanup:Give(ClearSearchBtn)

        -- Keybinds / Bell button with tiny coral dot (like notification bell in reference)
        local BellBtn = Primitives.IconButton({
            Icon = "bell",
            Size = 36,
            IconSize = 15,
            Filled = true,
            LayoutOrder = 2,
            ZIndex = 7,
            Parent = TopRight,
        })
        local CoralDot = New("Frame", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -8, 0, 8),
            Size = UDim2.fromOffset(6, 6),
            BackgroundColor3 = Color3.fromRGB(242, 92, 92),
            ZIndex = 9,
            Parent = BellBtn.Button,
        })
        Create.Corner(CoralDot, "full")
        Cleanup:Give(BellBtn)

        -- LocalPlayer Avatar Circle
        local AvatarWrap = New("Frame", {
            Size = UDim2.fromOffset(36, 36),
            BackgroundColor3 = "PanelColor",
            LayoutOrder = 3,
            ZIndex = 7,
            Parent = TopRight,
        })
        Create.Corner(AvatarWrap, "full")
        Create.Stroke(AvatarWrap, "OutlineColor", 0.25, 1)
        local AvatarImg = Icons.Create(
            string.format("rbxthumb://type=AvatarHeadShot&id=%d&w=48&h=48", Services.LocalPlayer.UserId),
            {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                Size = UDim2.fromOffset(32, 32),
                ImageColor3 = Color3.new(1, 1, 1),
                ZIndex = 8,
                Parent = AvatarWrap,
            }
        )
        Create.Corner(AvatarImg, "full")

        local CloseBtn = Primitives.IconButton({
            Icon = "x",
            Size = 32,
            IconSize = 14,
            Filled = true,
            LayoutOrder = 4,
            ZIndex = 7,
            Parent = TopRight,
        })
        Cleanup:Give(CloseBtn)

        --// GREETING HEADER ROW ("Good morning, Ethan") \\--
        local GreetingBar = New("Frame", {
            Name = "GreetingBar",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(74, 58),
            Size = UDim2.new(1, -92, 0, 40),
            ZIndex = 5,
            Parent = Shell,
        })

        local GreetingLabel = New("TextLabel", {
            Size = UDim2.new(0.7, 0, 1, 0),
            Text = Config.Greeting or DefaultGreeting(),
            FontFace = "FontMedium",
            TextSize = 22,
            TextTruncate = Enum.TextTruncate.AtEnd,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 6,
            Parent = GreetingBar,
        })

        local HeaderRight = New("Frame", {
            AnchorPoint = Vector2.new(1, 0.5),
            AutomaticSize = Enum.AutomaticSize.X,
            Position = UDim2.fromScale(1, 0.5),
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 28),
            ZIndex = 6,
            Parent = GreetingBar,
        })
        Create.List(HeaderRight, Enum.FillDirection.Horizontal, 8, { VerticalAlignment = Enum.VerticalAlignment.Center })

        local StatusPill = Primitives.Glass({
            AutomaticSize = Enum.AutomaticSize.X,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(0, 28),
            ZIndex = 6,
            Parent = HeaderRight,
        }, 14)
        Create.Padding(StatusPill, 0, 10, 0, 10)
        Create.List(StatusPill, Enum.FillDirection.Horizontal, 6, { VerticalAlignment = Enum.VerticalAlignment.Center })

        local FpsDot = New("Frame", {
            Size = UDim2.fromOffset(7, 7),
            BackgroundColor3 = Color3.fromRGB(52, 211, 153),
            ZIndex = 7,
            Parent = StatusPill,
        })
        Create.Corner(FpsDot, "full")

        local FpsLabel = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.X,
            Size = UDim2.fromScale(0, 1),
            Text = "60 FPS • 0ms",
            FontFace = "FontSemi",
            TextTransparency = 0.25,
            TextSize = 11,
            LayoutOrder = 1,
            ZIndex = 7,
            Parent = StatusPill,
        })

        --// LEFT FLOATING VERTICAL PILL RAIL \\--
        local LeftRail = New("Frame", {
            Name = "LeftRail",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(16, 106),
            Size = UDim2.new(0, 44, 1, -122),
            ZIndex = 5,
            Parent = Shell,
        })

        -- Middle floating white pill stack of quick tools
        local RailStack = Primitives.Glass({
            Name = "RailStack",
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(44, 0),
            Position = UDim2.fromOffset(0, 24),
            ZIndex = 6,
            Parent = LeftRail,
        }, 22)
        Create.Padding(RailStack, 5, 5, 5, 5)
        Create.List(RailStack, Enum.FillDirection.Vertical, 5, { HorizontalAlignment = Enum.HorizontalAlignment.Center })

        local RailHomeBtn = Primitives.IconButton({ Icon = "house", Size = 34, IconSize = 15, Filled = true, LayoutOrder = 1, ZIndex = 7, Parent = RailStack })
        RailHomeBtn:SetActive(true)
        local RailInspBtn = Primitives.IconButton({ Icon = "panel-right", Size = 34, IconSize = 15, Filled = false, LayoutOrder = 2, ZIndex = 7, Parent = RailStack })
        local RailKeyBtn = Primitives.IconButton({ Icon = "keyboard", Size = 34, IconSize = 15, Filled = false, LayoutOrder = 3, ZIndex = 7, Parent = RailStack })
        local RailThemeBtn = Primitives.IconButton({ Icon = "palette", Size = 34, IconSize = 15, Filled = false, LayoutOrder = 4, ZIndex = 7, Parent = RailStack })
        local RailResetBtn = Primitives.IconButton({ Icon = "rotate-ccw", Size = 34, IconSize = 15, Filled = false, LayoutOrder = 5, ZIndex = 7, Parent = RailStack })
        Cleanup:Give(RailHomeBtn); Cleanup:Give(RailInspBtn); Cleanup:Give(RailKeyBtn); Cleanup:Give(RailThemeBtn); Cleanup:Give(RailResetBtn)

        -- Bottom Sun / Moon Light-Dark Theme Pill (exact match to bottom-left of reference!)
        local ModePill = Primitives.Glass({
            Name = "ThemeModePill",
            AnchorPoint = Vector2.new(0, 1),
            Position = UDim2.fromScale(0, 1),
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(44, 0),
            ZIndex = 6,
            Parent = LeftRail,
        }, 22)
        Create.Padding(ModePill, 5, 5, 5, 5)
        Create.List(ModePill, Enum.FillDirection.Vertical, 4, { HorizontalAlignment = Enum.HorizontalAlignment.Center })

        local SunBtn = Primitives.IconButton({ Icon = "sun", Size = 34, IconSize = 15, Filled = true, LayoutOrder = 1, ZIndex = 7, Parent = ModePill })
        local MoonBtn = Primitives.IconButton({ Icon = "moon", Size = 34, IconSize = 15, Filled = false, LayoutOrder = 2, ZIndex = 7, Parent = ModePill })
        Cleanup:Give(SunBtn); Cleanup:Give(MoonBtn)

        local function SyncModeButtons()
            local IsLight = Theme.Get("IsLight") ~= false
            SunBtn:SetActive(IsLight)
            MoonBtn:SetActive(not IsLight)
        end
        SyncModeButtons()
        Cleanup:Give(Theme.OnUpdate(SyncModeButtons))

        --// MAIN BENTO WORKSPACE \\--
        local BottomReserve = if Config.ShowBottomDock then 64 else 16
        local Workspace = New("Frame", {
            Name = "BentoWorkspace",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(72, 104),
            Size = UDim2.new(1, -88, 1, -(104 + BottomReserve)),
            ZIndex = 3,
            Parent = Shell,
        })

        local InspectorVisible = Config.ShowInspector == true
        local InspectorWidth = 248

        local PageHost = New("Frame", {
            Name = "PageHost",
            BackgroundTransparency = 1,
            Size = UDim2.new(1, if InspectorVisible then -(InspectorWidth + 12) else 0, 1, 0),
            ClipsDescendants = true,
            ZIndex = 3,
            Parent = Workspace,
        })

        -- Search Empty State Card
        local EmptySearchCard = Primitives.Glass({
            Name = "EmptySearch",
            AnchorPoint = Vector2.new(0.5, 0.5),
            AutomaticSize = Enum.AutomaticSize.Y,
            Position = UDim2.fromScale(0.5, 0.45),
            Size = UDim2.fromOffset(290, 0),
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Visible = false,
            ZIndex = 8,
            Parent = PageHost,
        }, Primitives.Radius.Panel)
        Create.Padding(EmptySearchCard, 20, 22, 20, 22)
        Create.List(EmptySearchCard, Enum.FillDirection.Vertical, 8, { HorizontalAlignment = Enum.HorizontalAlignment.Center })
        Icons.Create("search-x", { Size = UDim2.fromOffset(26, 26), ImageColor3 = "AccentColor", ZIndex = 9, Parent = EmptySearchCard })
        New("TextLabel", { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0), Text = "No matching results", FontFace = "FontBold", TextSize = 14, ZIndex = 9, Parent = EmptySearchCard })
        local EmptySearchSub = New("TextLabel", { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0), Text = "", FontFace = "FontRegular", TextTransparency = 0.4, TextSize = 12, TextWrapped = true, ZIndex = 9, Parent = EmptySearchCard })
        local ClearEmptyBtn = Primitives.PillButton({ Text = "Clear Search", Icon = "x", Variant = "Primary", Height = 30, ZIndex = 9, Parent = EmptySearchCard, Callback = function() SearchBox.Text = "" end })
        Cleanup:Give(ClearEmptyBtn)

        --// RIGHT FEATURED / INSPECTOR BENTO PANEL ("Select a course" style) \\--
        local InspectorPanel = Primitives.Glass({
            Name = "Inspector",
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.fromScale(1, 0),
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.new(0, InspectorWidth, 1, 0),
            Visible = InspectorVisible,
            ClipsDescendants = true,
            ZIndex = 4,
            Parent = Workspace,
        }, Primitives.Radius.Panel)

        local InspHeader = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 52),
            ZIndex = 5,
            Parent = InspectorPanel,
        })
        Create.Padding(InspHeader, 12, 14, 6, 16)

        local InspTitleStack = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, -34, 1, 0),
            ZIndex = 5,
            Parent = InspHeader,
        })
        Create.List(InspTitleStack, Enum.FillDirection.Vertical, 1)
        New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = Config.InspectorTitle,
            FontFace = "FontSemi",
            TextSize = 15,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 6,
            Parent = InspTitleStack,
        })
        New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.Y,
            Size = UDim2.fromScale(1, 0),
            Text = Config.InspectorSubtitle,
            FontFace = "FontRegular",
            TextTransparency = 0.45,
            TextSize = 11,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 6,
            Parent = InspTitleStack,
        })

        local InspCloseBtn = Primitives.IconButton({
            Icon = "maximize-2",
            Size = 28,
            IconSize = 12,
            Filled = true,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.fromScale(1, 0.5),
            ZIndex = 6,
            Parent = InspHeader,
        })
        Cleanup:Give(InspCloseBtn)

        local InspScroll = New("ScrollingFrame", {
            Position = UDim2.fromOffset(0, 54),
            Size = UDim2.new(1, 0, 1, -54),
            ZIndex = 5,
            Parent = InspectorPanel,
        })
        Create.Padding(InspScroll, 4, 12, 14, 12)
        Create.List(InspScroll, Enum.FillDirection.Vertical, 10)

        --// OPTIONAL BOTTOM PILL DOCK \\--
        local DockCustomActions: Frame?
        local DockProgressFill: Frame?
        local DockProgLeft: TextLabel?
        local DockProgRight: TextLabel?
        local DockTitleLabel: TextLabel?
        local DockFooterLabel: TextLabel?
        local CustomDockProgress = false

        if Config.ShowBottomDock then
            local Dock = Primitives.Glass({
                Name = "BottomDock",
                AnchorPoint = Vector2.new(0.5, 1),
                Position = UDim2.new(0.5, 0, 1, -10),
                Size = UDim2.new(0.74, 0, 0, 46),
                BackgroundColor3 = "PanelColor",
                BackgroundTransparency = 0,
                ZIndex = 10,
                Parent = Shell,
            }, 23)
            Create.Padding(Dock, 0, 14, 0, 14)

            local DockLeft = New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(0.3, 0, 1, 0), ZIndex = 11, Parent = Dock })
            Create.List(DockLeft, Enum.FillDirection.Vertical, 1, { VerticalAlignment = Enum.VerticalAlignment.Center })
            DockTitleLabel = New("TextLabel", { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0), Text = Config.Title, FontFace = "FontBold", TextSize = 12, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = DockLeft })
            DockFooterLabel = New("TextLabel", { AutomaticSize = Enum.AutomaticSize.Y, Size = UDim2.fromScale(1, 0), Text = Config.Footer, FontFace = "FontRegular", TextTransparency = 0.45, TextSize = 10, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 12, Parent = DockLeft })

            local DockCenter = New("Frame", {
                AnchorPoint = Vector2.new(0.5, 0.5),
                Position = UDim2.fromScale(0.5, 0.5),
                BackgroundTransparency = 1,
                Size = UDim2.new(0.38, 0, 1, -6),
                ZIndex = 11,
                Parent = Dock,
            })
            Create.List(DockCenter, Enum.FillDirection.Vertical, 3, { VerticalAlignment = Enum.VerticalAlignment.Center, HorizontalAlignment = Enum.HorizontalAlignment.Center })

            local ControlsRow = New("Frame", { AutomaticSize = Enum.AutomaticSize.X, BackgroundTransparency = 1, Size = UDim2.fromOffset(0, 22), ZIndex = 11, Parent = DockCenter })
            Create.List(ControlsRow, Enum.FillDirection.Horizontal, 8, { VerticalAlignment = Enum.VerticalAlignment.Center })
            local PrevBtn = Primitives.IconButton({ Icon = "skip-back", Size = 22, IconSize = 11, Filled = false, ZIndex = 12, Parent = ControlsRow })
            local MidBtn = Primitives.IconButton({ Icon = "command", Size = 24, IconSize = 11, Filled = true, ZIndex = 12, Parent = ControlsRow })
            MidBtn:SetActive(true)
            local NextBtn = Primitives.IconButton({ Icon = "skip-forward", Size = 22, IconSize = 11, Filled = false, ZIndex = 12, Parent = ControlsRow })
            Cleanup:Give(PrevBtn); Cleanup:Give(MidBtn); Cleanup:Give(NextBtn)

            local ScrubberRow = New("Frame", { BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 10), ZIndex = 11, Parent = DockCenter })
            Create.List(ScrubberRow, Enum.FillDirection.Horizontal, 6, { VerticalAlignment = Enum.VerticalAlignment.Center })
            DockProgLeft = New("TextLabel", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), Text = "1", FontFace = "FontMedium", TextTransparency = 0.45, TextSize = 9, ZIndex = 12, Parent = ScrubberRow })
            local Track = New("Frame", { BackgroundColor3 = "MainColor", Size = UDim2.new(1, -30, 0, 4), ClipsDescendants = true, LayoutOrder = 1, ZIndex = 12, Parent = ScrubberRow })
            New("UIFlexItem", { FlexMode = Enum.UIFlexMode.Fill, Parent = Track })
            Create.Corner(Track, "full")
            DockProgressFill = New("Frame", { BackgroundColor3 = "AccentColor", Size = UDim2.fromScale(0.3, 1), ZIndex = 13, Parent = Track })
            Create.Corner(DockProgressFill :: Frame, "full")
            DockProgRight = New("TextLabel", { AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromScale(0, 1), Text = "1", FontFace = "FontMedium", TextTransparency = 0.45, TextSize = 9, LayoutOrder = 2, ZIndex = 12, Parent = ScrubberRow })

            DockCustomActions = New("Frame", {
                AnchorPoint = Vector2.new(1, 0.5),
                AutomaticSize = Enum.AutomaticSize.X,
                Position = UDim2.fromScale(1, 0.5),
                BackgroundTransparency = 1,
                Size = UDim2.fromOffset(0, 26),
                ZIndex = 11,
                Parent = Dock,
            })
            Create.List(DockCustomActions :: Frame, Enum.FillDirection.Horizontal, 4, { VerticalAlignment = Enum.VerticalAlignment.Center })

            PrevBtn.Button.Activated:Connect(function() if Library.Window then Library.Window:_StepTab(-1) end end)
            NextBtn.Button.Activated:Connect(function() if Library.Window then Library.Window:_StepTab(1) end end)
            MidBtn.Button.Activated:Connect(function()
                if Library.KeybindFrame then Library.KeybindFrame.Visible = not Library.KeybindFrame.Visible end
            end)
        end

        -- Corner Resize Grip
        local ResizeHandle = New("TextButton", {
            Name = "ResizeGrip",
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, -4, 1, -4),
            Size = UDim2.fromOffset(18, 18),
            BackgroundTransparency = 1,
            Visible = Config.Resizable ~= false,
            ZIndex = 12,
            Parent = Shell,
        })
        Icons.Create("move-diagonal-2", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(12, 12),
            ImageTransparency = 0.55,
            ZIndex = 13,
            Parent = ResizeHandle,
        })

        --// Window Object \\--
        local PresetIdx = 1
        local SnapConfig = {
            Enabled = Config.Snapping == true,
            Distance = Config.SnapDistance,
            Margin = Config.SnapMargin,
            AvoidCoreGui = Config.SnapAvoidCoreGui ~= false,
        }

        local Window = {
            MainFrame = Root,
            Shell = Shell,
            ActiveTab = nil,
            _Tabs = {},
            _TopTabTrack = TopTabTrack,
            _PageHost = PageHost,
            _InspectorScroll = InspScroll,
            Maid = Cleanup,
            Destroyed = false,
        }

        local function SetSearchExpanded(Open: boolean)
            SearchOpen = Open
            SearchBox.Visible = Open
            ClearSearchBtn.Button.Visible = Open and SearchBox.Text ~= ""
            SearchBadgeLabel.Visible = Open and SearchBox.Text ~= ""
            Animator.Tween(SearchPill, { Size = UDim2.fromOffset(if Open then 200 else 36, 36) }, "Normal")
            if Open then
                task.defer(function()
                    if SearchBox.Visible then SearchBox:CaptureFocus() end
                end)
            end
        end

        local function UpdateLayout(Instant: boolean?)
            InspectorPanel.Visible = InspectorVisible
            RailInspBtn:SetActive(InspectorVisible)
            local TargetSize = UDim2.new(1, if InspectorVisible then -(InspectorWidth + 12) else 0, 1, 0)
            if Instant then
                PageHost.Size = TargetSize
            else
                Animator.Tween(PageHost, { Size = TargetSize }, "Normal")
            end
        end

        function Window:_SyncHeader()
            if Config.Greeting then
                GreetingLabel.Text = Config.Greeting
            end
        end

        function Window:_OnTabActivated(Tab: any, _SkipHistory: boolean)
            Window:_SyncHeader()
            if not CustomDockProgress and DockProgressFill and DockProgLeft and DockProgRight then
                local Total = math.max(1, #Window._Tabs)
                local Idx = table.find(Window._Tabs, Tab) or 1
                Animator.Tween(DockProgressFill, { Size = UDim2.fromScale(Idx / Total, 1) }, "Normal")
                DockProgLeft.Text = tostring(Idx)
                DockProgRight.Text = tostring(Total)
            end
        end

        function Window:_OnSearchUpdated(Query: string, MatchCount: number)
            if Query == "" then
                EmptySearchCard.Visible = false
                SearchBadgeLabel.Visible = false
                ClearSearchBtn.Button.Visible = false
                return
            end
            ClearSearchBtn.Button.Visible = true
            SearchBadgeLabel.Visible = true
            SearchBadgeLabel.Text = tostring(MatchCount)
            SearchBadgeLabel.TextColor3 = if MatchCount == 0 then Theme.Get("RedColor") else Theme.Get("AccentColor")
            EmptySearchCard.Visible = MatchCount == 0
            if MatchCount == 0 then
                EmptySearchSub.Text = string.format('No controls matched "%s".', Query)
            end
        end

        function Window:_StepTab(Delta: number)
            if #Window._Tabs == 0 then return end
            local Cur = table.find(Window._Tabs, Window.ActiveTab) or 1
            local Next = ((Cur - 1 + Delta) % #Window._Tabs) + 1
            Window._Tabs[Next]:Show()
        end

        --// Public API \\--
        function Window:AddTab(...: any) return TabModule.Create(Window, nil, "Standard", ...) end
        function Window:AddKeyTab(...: any) return TabModule.Create(Window, nil, "Key", ...) end
        function Window:AddCustomTab(...: any) return TabModule.Create(Window, nil, "Custom", ...) end
        function Window:AddDialog(Idx: any, Info: { [string]: any }?) return Dialog.Create(Idx, Info) end

        function Window:AddInspectorGroupbox(Info: { [string]: any }?)
            return Groupbox.Create(nil, InspScroll, Info)
        end

        function Window:SetInspectorVisible(Visible: boolean)
            InspectorVisible = Visible == true
            UpdateLayout(false)
        end

        function Window:SetGreeting(Text: string)
            Config.Greeting = tostring(Text)
            GreetingLabel.Text = Config.Greeting
        end

        function Window:ChangeTitle(Title: string)
            Config.Title = tostring(Title)
            if DockTitleLabel then DockTitleLabel.Text = Config.Title end
        end

        function Window:SetFooter(Footer: string)
            Config.Footer = tostring(Footer)
            if DockFooterLabel then DockFooterLabel.Text = Config.Footer end
        end

        function Window:FocusSearch()
            if not Config.DisableSearch then
                SetSearchExpanded(true)
            end
        end

        function Window:ClearSearch()
            SearchBox.Text = ""
            SetSearchExpanded(false)
        end

        function Window:SetDockProgress(Ratio: number?, LeftText: string?, RightText: string?)
            if not DockProgressFill then return end
            if Ratio == nil then CustomDockProgress = false; return end
            CustomDockProgress = true
            Animator.Tween(DockProgressFill, { Size = UDim2.fromScale(math.clamp(Ratio, 0, 1), 1) }, "Fast")
            if DockProgLeft and LeftText ~= nil then DockProgLeft.Text = tostring(LeftText) end
            if DockProgRight and RightText ~= nil then DockProgRight.Text = tostring(RightText) end
        end

        function Window:AddDockAction(ActionInfo: { Icon: any, Tooltip: string?, Callback: () -> () })
            if not DockCustomActions then return nil end
            local Btn = Primitives.IconButton({
                Icon = ActionInfo.Icon,
                Size = 26,
                IconSize = 12,
                Filled = false,
                ZIndex = 12,
                Parent = DockCustomActions,
                Callback = ActionInfo.Callback,
            })
            if typeof(ActionInfo.Tooltip) == "string" and ActionInfo.Tooltip ~= "" then
                Cleanup:Give(Tooltip.Attach(Btn.Button, ActionInfo.Tooltip))
            end
            Cleanup:Give(Btn)
            return Btn
        end

        function Window:SetAlwaysOnTop(Enabled: boolean) Screen.SetAlwaysOnTop(Library.ScreenGui, Enabled == true) end
        function Window:IsSidebarCompacted(): boolean return true end
        function Window:SetCompact(_State: boolean) end

        function Window:SetSnapping(Enabled: boolean, Distance: number?, Margin: number?, AvoidCoreGui: boolean?)
            SnapConfig.Enabled = Enabled == true
            if Distance ~= nil then SnapConfig.Distance = math.max(0, Distance) end
            if Margin ~= nil then SnapConfig.Margin = math.max(0, Margin) end
            if AvoidCoreGui ~= nil then SnapConfig.AvoidCoreGui = AvoidCoreGui == true end
        end

        function Window:SetAnimations(Enabled: any)
            if typeof(Enabled) == "boolean" then
                Library.Animations.Enabled = Enabled
            elseif typeof(Enabled) == "table" then
                Library.Animations.Enabled = Enabled.Enabled ~= false
            end
        end

        function Window:Toggle(Value: boolean?)
            if Library.ActiveLoading and not Library.ActiveLoading.Destroyed and Value == true then
                return
            end
            local Next = if typeof(Value) == "boolean" then Value else not Library.Toggled
            Library.Toggled = Next

            if Next then
                Root.Visible = true
                if Library.Animations.Enabled then
                    local TargetScale = Library.DPIScale
                    WindowScale.Scale = TargetScale * 0.94
                    Animator.Tween(WindowScale, { Scale = TargetScale }, "Spring")
                end
            else
                Popup.CloseAll()
                Tooltip.Hide()
                if Library.Animations.Enabled then
                    Animator.Tween(WindowScale, { Scale = Library.DPIScale * 0.95 }, "Fast")
                    task.delay(0.12, function()
                        if not Library.Toggled then Root.Visible = false end
                    end)
                else
                    Root.Visible = false
                end
            end

            if Library.UnlockMouseWhileOpen and Library.ModalElement then
                Library.ModalElement.Modal = Next
            end
            Cursor.SetEnabled(Next)
            if Window.FloatingToggle then
                Window.FloatingToggle:Sync()
            end
        end

        function Library:Toggle(Value: boolean?)
            return Window:Toggle(Value)
        end

        --// Wire Controls \\--
        SearchIconBtn.Button.Activated:Connect(function()
            SetSearchExpanded(not SearchOpen)
        end)

        Cleanup:Connect(SearchBox:GetPropertyChangedSignal("Text"), function()
            if Library.UpdateSearch then
                Library:UpdateSearch(SearchBox.Text)
            end
        end)

        Cleanup:Connect(SearchBox.FocusLost, function()
            if SearchBox.Text == "" then
                SetSearchExpanded(false)
            end
        end)

        BellBtn.Button.Activated:Connect(function()
            if Library.KeybindFrame then
                Library.KeybindFrame.Visible = not Library.KeybindFrame.Visible
                BellBtn:SetActive(Library.KeybindFrame.Visible)
                RailKeyBtn:SetActive(Library.KeybindFrame.Visible)
            end
        end)

        CloseBtn.Button.Activated:Connect(function()
            Window:Toggle(false)
        end)

        RailHomeBtn.Button.Activated:Connect(function()
            if Window._Tabs[1] then Window._Tabs[1]:Show() end
        end)

        RailInspBtn.Button.Activated:Connect(function()
            Window:SetInspectorVisible(not InspectorVisible)
        end)

        InspCloseBtn.Button.Activated:Connect(function()
            Window:SetInspectorVisible(false)
        end)

        RailKeyBtn.Button.Activated:Connect(function()
            if Library.KeybindFrame then
                Library.KeybindFrame.Visible = not Library.KeybindFrame.Visible
                RailKeyBtn:SetActive(Library.KeybindFrame.Visible)
                BellBtn:SetActive(Library.KeybindFrame.Visible)
            end
        end)

        RailThemeBtn.Button.Activated:Connect(function()
            PresetIdx = (PresetIdx % #PastelPresets) + 1
            local Name = PastelPresets[PresetIdx]
            Library:SetTheme(Name)
            if Library.Notify then
                Library:Notify({ Title = "Terism Theme", Description = "Switched to " .. Name, Time = 2, Icon = "palette" })
            end
        end)

        RailResetBtn.Button.Activated:Connect(function()
            if Library.ResetAll then
                Library:ResetAll()
                if Library.Notify then
                    Library:Notify({ Title = "Reset", Description = "All controls restored to defaults.", Time = 2.5, Icon = "rotate-ccw" })
                end
            end
        end)

        SunBtn.Button.Activated:Connect(function()
            Library:SetDarkMode(false)
        end)

        MoonBtn.Button.Activated:Connect(function()
            Library:SetDarkMode(true)
        end)

        -- Live FPS & Ping updater
        local Frames = 0
        local LastStat = os.clock()
        Cleanup:Connect(RunService.RenderStepped, function()
            Frames += 1
            local Now = os.clock()
            if Now - LastStat >= 0.8 then
                local FPS = math.floor(Frames / (Now - LastStat) + 0.5)
                Frames = 0
                LastStat = Now
                local Ping = 0
                pcall(function()
                    Ping = math.floor(Services.Stats.Network.ServerStatsItem["Data Ping"]:GetValue() + 0.5)
                end)
                FpsLabel.Text = string.format("%d FPS • %dms", FPS, Ping)
                FpsDot.BackgroundColor3 = if FPS >= 45
                    then Color3.fromRGB(52, 211, 153)
                    elseif FPS >= 25 then Color3.fromRGB(251, 191, 36)
                    else Color3.fromRGB(248, 113, 113)
            end
        end)

        -- Drag & Resize
        Drag.MakeDraggable(Root, TopBar, false, true, SnapConfig)
        if Config.Resizable ~= false then
            Drag.MakeResizable(Root, ResizeHandle)
        end

        -- Global Toggle Keybind, Ctrl+K Search & Escape
        Cleanup:Connect(UserInputService.InputBegan, function(InputObj: InputObject)
            if Library.Unloaded then return end
            if InputObj.KeyCode == Enum.KeyCode.Escape then
                local Focused = UserInputService:GetFocusedTextBox()
                if Focused then Focused:ReleaseFocus(); return end
                if Library.ActiveDialog and Library.ActiveDialog.OutsideClickDismiss ~= false then Library.ActiveDialog:Dismiss(); return end
                if Popup.Current() then Popup.Current():Close(); return end
                if Library.Searching then Window:ClearSearch(); return end
                return
            end
            if UserInputService:GetFocusedTextBox() or Library.IsPicking then return end
            if Library.Toggled and not Config.DisableSearch and InputObj.KeyCode == Enum.KeyCode.K then
                if UserInputService:IsKeyDown(Enum.KeyCode.LeftControl) or UserInputService:IsKeyDown(Enum.KeyCode.RightControl) then
                    Window:FocusSearch()
                    return
                end
            end
            if typeof(Library.ToggleKeybind) == "EnumItem" and InputObj.KeyCode == Library.ToggleKeybind then
                Window:Toggle()
            end
        end)

        -- Floating Toggle Orb
        local WantFloating = if Config.ShowFloatingToggle ~= nil
            then Config.ShowFloatingToggle == true
            else (Library.IsMobile and Config.ShowMobileButtons ~= false)

        Window.FloatingToggle = MobileToggle.Create(Window, {
            Side = Config.FloatingToggleSide,
            Icon = Config.FloatingToggleIcon or Config.Icon or "command",
            EdgeSnap = Config.FloatingToggleEdgeSnap ~= false,
            Visible = WantFloating,
        })
        Cleanup:Give(Window.FloatingToggle)

        function Window:SetFloatingToggleVisible(Visible: boolean)
            if Window.FloatingToggle then
                Window.FloatingToggle:SetVisible(Visible == true)
            end
        end

        UpdateLayout(true)
        Window:SetAlwaysOnTop(Config.AlwaysOnTop)

        Library.Window = Window
        table.insert(Library.Windows, Window)

        if Config.AutoShow and not Library.ActiveLoading then
            task.defer(function()
                if not Library.Unloaded then
                    Window:Toggle(true)
                end
            end)
        end

        return Window
    end

    return WindowModule
end

__MODULES["features/Search"] = function()
    --[[
        features/Search
        Enhanced fuzzy search across Tabs, SubTabs, Groupboxes, Tabboxes,
        DependencyBoxes and Dropdown values.
        Features:
          - Live total match counter & per-tab scoring
          - Subtle accent match-bar highlight on direct matches while searching
          - Auto-switches to best-scoring tab (when GlobalSearch is on)
          - Notifies Window:_OnSearchUpdated(query, totalMatches) for match badge
            and empty-state card
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Util = __require("core/Util")

    local New = Create.New

    local Search = {}

    local ActiveHighlights: { Frame } = {}

    local function ClearHighlights()
        for Index = #ActiveHighlights, 1, -1 do
            local Bar = table.remove(ActiveHighlights, Index)
            if Bar and Bar.Parent then
                Bar:Destroy()
            end
        end
    end

    local function MarkHighlight(Holder: GuiObject?)
        if not Holder or not Holder.Parent then
            return
        end
        local Bar = New("Frame", {
            Name = "SearchMatchBar",
            AnchorPoint = Vector2.new(0, 0.5),
            Position = UDim2.new(0, -6, 0.5, 0),
            Size = UDim2.new(0, 3, 0.7, 0),
            BackgroundColor3 = "AccentColor",
            BackgroundTransparency = 0.15,
            ZIndex = (Holder.ZIndex or 1) + 4,
            Parent = Holder,
        })
        Create.Corner(Bar, "full")
        table.insert(ActiveHighlights, Bar)
    end

    local function MatchesElement(Elem: any, Query: string, Force: boolean?): (boolean, number, boolean)
        if not Elem then
            return false, 0, false
        end

        local Best = 0
        local DirectMatch = false

        for _, Field in { Elem.Text, Elem.Tooltip, Elem.DisabledTooltip, Elem.Idx } do
            if typeof(Field) == "string" and Field ~= "" then
                local Ok, Score = Util.Fuzzy(Field, Query)
                if Ok then
                    DirectMatch = true
                    if Score > Best then Best = Score end
                end
            end
        end

        if typeof(Elem.Values) == "table" then
            local Checked = 0
            for K, V in Elem.Values do
                Checked += 1
                if Checked > 150 then break end
                if typeof(V) == "table" and V.DropdownDivider then continue end
                local Ok, Score = Util.Fuzzy(tostring(V), Query)
                if Ok then
                    DirectMatch = true
                    if Score > Best then Best = Score end
                elseif typeof(K) == "string" then
                    local KOk, KScore = Util.Fuzzy(K, Query)
                    if KOk then
                        DirectMatch = true
                        if KScore > Best then Best = KScore end
                    end
                end
            end
        end

        if DirectMatch then
            return true, Best, true
        end
        if Force then
            return true, 40, false
        end
        return false, 0, false
    end

    local function FilterElements(Container: any, Query: string, Force: boolean?): (number, number)
        local VisibleCount = 0
        local BestScore = 0

        for _, Elem in (Container.Elements or {}) do
            if Elem.Type == "Divider" then
                if Elem.Holder then Elem.Holder.Visible = false end
                continue
            end
            if Elem.SubButton then
                local AOk, AScore, ADirect = MatchesElement(Elem, Query, Force)
                local BOk, BScore, BDirect = MatchesElement(Elem.SubButton, Query, Force)
                AOk = AOk and Elem.Visible ~= false
                BOk = BOk and Elem.SubButton.Visible ~= false
                if Elem.Base then Elem.Base.Visible = AOk end
                if Elem.SubButton.Base then Elem.SubButton.Base.Visible = BOk end
                if Elem.Holder then Elem.Holder.Visible = AOk or BOk end
                if AOk or BOk then
                    VisibleCount += 1
                    BestScore = math.max(BestScore, AScore, BScore)
                    if ADirect or BDirect then
                        MarkHighlight(Elem.Holder)
                    end
                end
                continue
            end

            local Ok, Score, Direct = MatchesElement(Elem, Query, Force)
            local Show = Ok and Elem.Visible ~= false
            if Elem.Holder then
                Elem.Holder.Visible = Show
            end
            if Show then
                VisibleCount += 1
                if Score > BestScore then BestScore = Score end
                if Direct then
                    MarkHighlight(Elem.Holder)
                end
            end
        end

        for _, Dep in (Container.DependencyBoxes or {}) do
            if not Dep.Visible then
                continue
            end
            local Count, Score = FilterElements(Dep, Query, Force)
            if Dep.Holder then
                Dep.Holder.Visible = Count > 0
            end
            VisibleCount += Count
            if Score > BestScore then BestScore = Score end
        end

        return VisibleCount, BestScore
    end

    local function RestoreElements(Container: any)
        for _, Elem in (Container.Elements or {}) do
            if Elem.Holder then
                Elem.Holder.Visible = Elem.Visible ~= false
            end
            if Elem.SubButton then
                if Elem.Base then Elem.Base.Visible = Elem.Visible ~= false end
                if Elem.SubButton.Base then Elem.SubButton.Base.Visible = Elem.SubButton.Visible ~= false end
            end
        end
        for _, Dep in (Container.DependencyBoxes or {}) do
            RestoreElements(Dep)
            if Dep.Holder then
                Dep.Holder.Visible = Dep.Visible == true
            end
        end
    end

    local function FilterTab(Tab: any, Query: string): (number, number)
        local TabOk, TabScore = Util.Fuzzy(Tab.Name, Query)
        local DescOk, DescScore = Util.Fuzzy(Tab.Description, Query)
        local TabMatch = TabOk or DescOk
        local Best = math.max(TabScore, DescScore)
        local TabMatches = 0

        for _, GB in (Tab.Groupboxes or {}) do
            if GB.Visible == false then continue end
            local GOk, GScore = Util.Fuzzy(GB.Name, Query)
            local DGOk, DGScore = Util.Fuzzy(GB.Description, Query)
            local Force = TabMatch or GOk or DGOk
            local Count, Score = FilterElements(GB, Query, Force)
            if GB.BoxHolder then
                GB.BoxHolder.Visible = Count > 0
            end
            if GB.PopOutFloat then
                GB.PopOutFloat.Visible = Count > 0
            end
            if Count > 0 then
                TabMatches += Count
                Best = math.max(Best, GScore, DGScore, Score)
            end
        end

        for _, TB in (Tab.Tabboxes or {}) do
            local VisibleSubs = 0
            local BestSub: any = nil
            local BestSubScore = -1

            for _, Sub in (TB.Tabs or {}) do
                local SOk, SScore = Util.Fuzzy(Sub.Name, Query)
                local Count, Score = FilterElements(Sub, Query, TabMatch or SOk)
                if Sub.ButtonHolder then
                    Sub.ButtonHolder.Visible = Count > 0
                end
                if Count > 0 then
                    VisibleSubs += 1
                    TabMatches += Count
                    local Combined = math.max(SScore, Score)
                    if Combined > BestSubScore then
                        BestSubScore = Combined
                        BestSub = Sub
                    end
                    Best = math.max(Best, Combined)
                end
            end

            if TB.BoxHolder then
                TB.BoxHolder.Visible = VisibleSubs > 0
            end
            if BestSub and TB.ActiveTab ~= BestSub then
                BestSub:Show()
            end
        end

        return TabMatches, Best
    end

    local function RestoreTab(Tab: any)
        for _, GB in (Tab.Groupboxes or {}) do
            RestoreElements(GB)
            if GB.BoxHolder then
                GB.BoxHolder.Visible = GB.Visible ~= false
            end
            if GB.PopOutFloat then
                GB.PopOutFloat.Visible = GB.Visible ~= false
            end
        end
        for _, TB in (Tab.Tabboxes or {}) do
            for _, Sub in (TB.Tabs or {}) do
                RestoreElements(Sub)
                if Sub.ButtonHolder then
                    Sub.ButtonHolder.Visible = true
                end
            end
            if TB.BoxHolder then
                TB.BoxHolder.Visible = true
            end
        end
    end

    local function CollectSearchableTabs(): { any }
        local List = {}
        local Window = Library.Window
        if not Window then
            return List
        end
        for _, Tab in Window._Tabs do
            if Tab.IsKeyTab or Tab.IsCustomTab then
                continue
            end
            if Tab.HasSubTabs then
                for _, Sub in Tab.SubTabs do
                    table.insert(List, Sub)
                end
            else
                table.insert(List, Tab)
            end
        end
        return List
    end

    function Library:UpdateSearch(RawText: string): number
        ClearHighlights()
        Library.SearchText = tostring(RawText or "")
        local Query = Util.Trim(Library.SearchText)
        local Tabs = CollectSearchableTabs()

        for _, Tab in Tabs do
            RestoreTab(Tab)
        end

        if Query == "" then
            Library.Searching = false
            if Library.Window and Library.Window._OnSearchUpdated then
                Library.Window:_OnSearchUpdated("", -1)
            end
            return 0
        end
        Library.Searching = true

        local TotalMatches = 0
        local BestTab: any = nil
        local BestScore = -1
        local Active = Library.Window and Library.Window.ActiveTab
        local ActiveLeaf = if Active and Active.ActiveSubTab then Active.ActiveSubTab else Active
        local ActiveHas = false
        local ActiveScore = -1

        for _, Tab in Tabs do
            local Count, Score = FilterTab(Tab, Query)
            if Count > 0 then
                TotalMatches += Count
                if Tab == ActiveLeaf then
                    ActiveHas = true
                    ActiveScore = Score
                end
                if Score > BestScore then
                    BestScore = Score
                    BestTab = Tab
                end
            end
        end

        if Library.GlobalSearch and BestTab and not (ActiveHas and ActiveScore >= BestScore) then
            if BestTab ~= ActiveLeaf then
                BestTab:Show(true)
            end
        end

        if Library.Window and Library.Window._OnSearchUpdated then
            Library.Window:_OnSearchUpdated(Query, TotalMatches)
        end

        return TotalMatches
    end

    return Search
end

__MODULES["features/KeybindList"] = function()
    --[[
        features/KeybindList
        Floating frosted-glass Keybinds card showing active/configured KeyPickers
        with click-to-toggle support, collapse button and smooth glass styling.
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Maid = __require("core/Maid")
    local Drag = __require("window/Drag")

    local New = Create.New

    local KeybindList = {}

    function KeybindList.Init()
        if Library.KeybindFrame then
            return Library.KeybindMenu
        end
        Screen.Init()

        local Cleanup = Maid.new()

        local Card = Primitives.Glass({
            Name = "KeybindList",
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Position = UDim2.new(0, 14, 0.5, -80),
            Size = UDim2.fromOffset(220, 0),
            Visible = false,
            ClipsDescendants = true,
            ZIndex = 4,
            Parent = Library.Layers.Floats,
        }, Primitives.Radius.Card)
        Screen.AddScale(Card)
        Create.List(Card, Enum.FillDirection.Vertical, 0)

        local Header = New("Frame", {
            BackgroundTransparency = 1,
            Size = UDim2.new(1, 0, 0, 34),
            ZIndex = 5,
            Parent = Card,
        })
        Create.Padding(Header, 0, 10, 0, 12)

        New("TextLabel", {
            Size = UDim2.new(1, -28, 1, 0),
            Text = "K E Y B I N D S",
            FontFace = "FontBold",
            TextSize = 11,
            TextTransparency = 0.15,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 6,
            Parent = Header,
        })

        local CollapseBtn = Primitives.IconButton({
            Icon = "chevron-up",
            Size = 20,
            IconSize = 11,
            Filled = false,
            AnchorPoint = Vector2.new(1, 0.5),
            Position = UDim2.fromScale(1, 0.5),
            ZIndex = 6,
            Parent = Header,
        })
        Cleanup:Give(CollapseBtn)

        local Divider = New("Frame", {
            BackgroundColor3 = "OutlineColor",
            BackgroundTransparency = 0.6,
            Size = UDim2.new(1, 0, 0, 1),
            ZIndex = 5,
            Parent = Card,
        })

        local ListBody = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.Y,
            BackgroundTransparency = 1,
            Size = UDim2.fromScale(1, 0),
            ZIndex = 5,
            Parent = Card,
        })
        Create.Padding(ListBody, 8, 10, 10, 10)
        Create.List(ListBody, Enum.FillDirection.Vertical, 5)

        Drag.MakeDraggable(Card, Header, true)
        table.insert(Library.DraggableElements, Card)

        local Menu = {
            Frame = Card,
            Container = ListBody,
            Collapsed = false,
            Maid = Cleanup,
        }

        function Menu:SetCollapsed(State: boolean)
            Menu.Collapsed = State == true
            ListBody.Visible = not Menu.Collapsed
            Divider.Visible = not Menu.Collapsed
            Animator.Tween(CollapseBtn.Icon, { Rotation = if Menu.Collapsed then 180 else 0 }, "Fast")
        end

        function Menu:ToggleCollapsed()
            Menu:SetCollapsed(not Menu.Collapsed)
        end

        function Menu:Refresh()
            for _, Child in ListBody:GetChildren() do
                if Child:IsA("GuiObject") then
                    Child:Destroy()
                end
            end

            local Count = 0
            for _, Picker in Library.KeyPickers do
                if Picker.Destroyed or Picker.NoUI or Picker.MenuVisible == false then
                    continue
                end
                if Picker.Parent and Picker.Parent.Disabled then
                    continue
                end

                Count += 1
                local Active = Picker:GetState()

                local Row = New("TextButton", {
                    BackgroundColor3 = "MainColor",
                    BackgroundTransparency = if Active then 0.35 else 1,
                    Size = UDim2.new(1, 0, 0, 24),
                    ZIndex = 6,
                    Parent = ListBody,
                })
                Create.Corner(Row, Primitives.Radius.Small)
                Create.Padding(Row, 0, 8, 0, 8)

                local Dot = New("Frame", {
                    AnchorPoint = Vector2.new(0, 0.5),
                    Position = UDim2.fromScale(0, 0.5),
                    Size = UDim2.fromOffset(6, 6),
                    BackgroundColor3 = if Active then Theme.Get("AccentColor") else Theme.Get("OutlineColor"),
                    ZIndex = 7,
                    Parent = Row,
                })
                Create.Corner(Dot, "full")

                New("TextLabel", {
                    Position = UDim2.fromOffset(12, 0),
                    Size = UDim2.new(1, -68, 1, 0),
                    Text = Picker.Text,
                    FontFace = "FontMedium",
                    TextSize = 12,
                    TextTransparency = if Active then 0 else 0.4,
                    TextTruncate = Enum.TextTruncate.AtEnd,
                    TextXAlignment = Enum.TextXAlignment.Left,
                    ZIndex = 7,
                    Parent = Row,
                })

                New("TextLabel", {
                    AnchorPoint = Vector2.new(1, 0),
                    Position = UDim2.fromScale(1, 0),
                    Size = UDim2.fromOffset(54, 24),
                    Text = string.format("[%s]", Picker.DisplayValue or "None"),
                    FontFace = "FontSemi",
                    TextSize = 10,
                    TextTransparency = if Active then 0.1 else 0.45,
                    TextXAlignment = Enum.TextXAlignment.Right,
                    ZIndex = 7,
                    Parent = Row,
                })

                Row.Activated:Connect(function()
                    if Picker.Mode == "Toggle" then
                        Picker.Toggled = not Picker.Toggled
                        Picker:DoClick()
                        Picker:Update()
                    elseif Picker.Mode == "Press" then
                        Picker:DoClick()
                    end
                end)
            end

            if Count == 0 then
                New("TextLabel", {
                    Size = UDim2.new(1, 0, 0, 20),
                    Text = "No active keybinds",
                    FontFace = "FontRegular",
                    TextTransparency = 0.5,
                    TextSize = 11,
                    ZIndex = 6,
                    Parent = ListBody,
                })
            end
        end

        function Menu:Destroy()
            Cleanup:Clean()
            local Idx = table.find(Library.DraggableElements, Card)
            if Idx then table.remove(Library.DraggableElements, Idx) end
            Card:Destroy()
            Library.KeybindFrame = nil
            Library.KeybindMenu = nil
        end

        CollapseBtn.Button.Activated:Connect(function()
            Menu:ToggleCollapsed()
        end)

        Library.KeybindFrame = Card
        Library.KeybindContainer = ListBody
        Library.KeybindMenu = Menu

        Menu:Refresh()
        return Menu
    end

    return KeybindList
end

__MODULES["features/Floats"] = function()
    --[[
        features/Floats
        Floating draggable liquid-glass widgets modeled on the mini floating cards
        in the visual reference:
          - Library:AddDraggableLabel
          - Library:AddDraggableButton
          - Library:AddDraggableImageButton
          - Library:AddDraggableMenu
          - Library:SetWatermark / Library:SetWatermarkVisibility (compat shims)
    ]]

    local Library = __require("core/Context")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Util = __require("core/Util")
    local Maid = __require("core/Maid")
    local Drag = __require("window/Drag")

    local New = Create.New

    local Floats = {}

    function Library:AddDraggableLabel(...: any)
        Screen.Init()
        local First = select(1, ...)
        local Text, Icon, IconPos
        if typeof(First) == "table" then
            Text = First.Text or ""
            Icon = First.Icon
            IconPos = string.lower(tostring(First.IconPosition or "left"))
        else
            Text = tostring(First or "")
            Icon = select(2, ...)
            IconPos = string.lower(tostring(select(3, ...) or "left"))
        end

        local Cleanup = Maid.new()

        local Card = Primitives.Glass({
            Name = "DraggableLabel",
            AutomaticSize = Enum.AutomaticSize.XY,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(0, 0),
            ZIndex = 3,
            Parent = Library.Layers.Floats,
        }, Primitives.Radius.Card)
        local Scale = Screen.AddScale(Card)
        Create.Padding(Card, 8, 14, 8, 14)
        Create.List(Card, Enum.FillDirection.Horizontal, 8, { VerticalAlignment = Enum.VerticalAlignment.Center })

        local IconImg = Icons.Create(Icon, {
            Size = UDim2.fromOffset(16, 16),
            Visible = Icon ~= nil and Icon ~= "",
            LayoutOrder = if IconPos == "right" then 2 else 0,
            ZIndex = 4,
            Parent = Card,
        })

        local Label = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.XY,
            Size = UDim2.fromOffset(0, 0),
            Text = Text,
            FontFace = "FontMedium",
            TextSize = 13,
            LayoutOrder = 1,
            ZIndex = 4,
            Parent = Card,
        })

        Drag.MakeDraggable(Card, Card, true)
        table.insert(Library.DraggableElements, Card)
        Drag.PlaceNonOverlapping(Card)

        local Obj = { Label = Card, Destroyed = false, Maid = Cleanup }

        function Obj:SetText(NewText: string)
            Label.Text = tostring(NewText)
        end

        function Obj:SetIcon(NewIcon: any)
            Icons.Apply(IconImg, NewIcon)
            IconImg.Visible = NewIcon ~= nil and NewIcon ~= ""
        end

        function Obj:SetIconPosition(Pos: string)
            IconImg.LayoutOrder = if string.lower(Pos) == "right" then 2 else 0
        end

        function Obj:SetVisible(Visible: boolean)
            Card.Visible = Visible == true
        end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Cleanup:Clean()
            Screen.RemoveScale(Scale)
            local Idx = table.find(Library.DraggableElements, Card)
            if Idx then table.remove(Library.DraggableElements, Idx) end
            Card:Destroy()
        end

        return Obj
    end

    function Library:AddDraggableButton(...: any)
        Screen.Init()
        local First = select(1, ...)
        local Text, Callback, ExcludeScaling, ExcludeDragging
        if typeof(First) == "table" then
            Text = First.Text or "Button"
            Callback = First.Callback or First.Func
            ExcludeScaling = First.ExcludeScaling == true
            ExcludeDragging = First.ExcludeDragging == true
        else
            Text = tostring(First or "Button")
            Callback = select(2, ...)
            ExcludeScaling = select(3, ...) == true
            ExcludeDragging = select(4, ...) == true
        end

        local Cleanup = Maid.new()

        local Btn = New("TextButton", {
            Name = "DraggableButton",
            AutomaticSize = Enum.AutomaticSize.XY,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(0, 0),
            Text = "",
            ZIndex = 3,
            Parent = Library.Layers.Floats,
        })
        Create.Corner(Btn, Primitives.Radius.Card)
        Primitives.Rim(Btn)
        Create.Padding(Btn, 9, 16, 9, 16)
        local Scale = if not ExcludeScaling then Screen.AddScale(Btn) else nil

        local Label = New("TextLabel", {
            AutomaticSize = Enum.AutomaticSize.XY,
            Size = UDim2.fromOffset(0, 0),
            Text = Text,
            FontFace = "FontSemi",
            TextSize = 13,
            ZIndex = 4,
            Parent = Btn,
        })

        local Obj = { Button = Btn, Destroyed = false, Maid = Cleanup }

        local PressPos: Vector2? = nil
        Cleanup:Connect(Btn.InputBegan, function(InputObj: InputObject)
            if Input.IsClick(InputObj) then
                PressPos = Btn.AbsolutePosition
                Animator.Press(Btn, true, 0.94)
            end
        end)
        Cleanup:Connect(Btn.InputEnded, function(InputObj: InputObject)
            if Input.IsClick(InputObj) then
                Animator.Press(Btn, false)
            end
        end)
        Cleanup:Connect(Btn.Activated, function()
            if PressPos and (Btn.AbsolutePosition - PressPos).Magnitude > 10 then
                return
            end
            Util.SafeCall(Callback, Obj)
        end)

        if not ExcludeDragging then
            Drag.MakeDraggable(Btn, Btn, true)
        end
        table.insert(Library.DraggableElements, Btn)
        Drag.PlaceNonOverlapping(Btn)

        function Obj:SetText(NewText: string)
            Label.Text = tostring(NewText)
        end

        function Obj:SetVisible(Visible: boolean)
            Btn.Visible = Visible == true
        end

        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Cleanup:Clean()
            if Scale then Screen.RemoveScale(Scale) end
            local Idx = table.find(Library.DraggableElements, Btn)
            if Idx then table.remove(Library.DraggableElements, Idx) end
            Btn:Destroy()
        end

        return Obj
    end

    function Library:AddDraggableImageButton(...: any)
        Screen.Init()
        local First = select(1, ...)
        local Icon, IconSize, Callback, ExcludeScaling, ExcludeDragging
        if typeof(First) == "table" then
            Icon = First.Icon
            IconSize = First.IconSize or 22
            Callback = First.Callback or First.Func
            ExcludeScaling = First.ExcludeScaling == true
            ExcludeDragging = First.ExcludeDragging == true
        else
            Icon = First
            IconSize = select(2, ...) or 22
            Callback = select(3, ...)
            ExcludeScaling = select(4, ...) == true
            ExcludeDragging = select(5, ...) == true
        end

        local Cleanup = Maid.new()

        local Btn = New("TextButton", {
            Name = "DraggableImageButton",
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(IconSize + 16, IconSize + 16),
            Text = "",
            ZIndex = 3,
            Parent = Library.Layers.Floats,
        })
        Create.Corner(Btn, Primitives.Radius.Card)
        Primitives.Rim(Btn)
        local Scale = if not ExcludeScaling then Screen.AddScale(Btn) else nil

        local Img = Icons.Create(Icon, {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(IconSize, IconSize),
            ZIndex = 4,
            Parent = Btn,
        })

        local Obj = { Button = Btn, Destroyed = false, Maid = Cleanup }

        local PressPos: Vector2? = nil
        Cleanup:Connect(Btn.InputBegan, function(InputObj: InputObject)
            if Input.IsClick(InputObj) then
                PressPos = Btn.AbsolutePosition
                Animator.Press(Btn, true, 0.92)
            end
        end)
        Cleanup:Connect(Btn.InputEnded, function(InputObj: InputObject)
            if Input.IsClick(InputObj) then
                Animator.Press(Btn, false)
            end
        end)
        Cleanup:Connect(Btn.Activated, function()
            if PressPos and (Btn.AbsolutePosition - PressPos).Magnitude > 10 then
                return
            end
            Util.SafeCall(Callback, Obj)
        end)

        if not ExcludeDragging then
            Drag.MakeDraggable(Btn, Btn, true)
        end
        table.insert(Library.DraggableElements, Btn)
        Drag.PlaceNonOverlapping(Btn)

        function Obj:SetIcon(NewIcon: any) Icons.Apply(Img, NewIcon) end
        function Obj:SetIconSize(Size: number)
            Img.Size = UDim2.fromOffset(Size, Size)
            Btn.Size = UDim2.fromOffset(Size + 16, Size + 16)
        end
        function Obj:Destroy()
            if Obj.Destroyed then return end
            Obj.Destroyed = true
            Cleanup:Clean()
            if Scale then Screen.RemoveScale(Scale) end
            local Idx = table.find(Library.DraggableElements, Btn)
            if Idx then table.remove(Library.DraggableElements, Idx) end
            Btn:Destroy()
        end

        return Obj
    end

    function Library:AddDraggableMenu(Name: string)
        Screen.Init()
        local Card = Primitives.Glass({
            Name = "DraggableMenu_" .. tostring(Name),
            AutomaticSize = Enum.AutomaticSize.XY,
            BackgroundColor3 = "PanelColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromOffset(0, 0),
            ZIndex = 3,
            Parent = Library.Layers.Floats,
        }, Primitives.Radius.Card)
        Screen.AddScale(Card)
        Create.List(Card, Enum.FillDirection.Vertical, 0)

        local TitleLabel = New("TextLabel", {
            Size = UDim2.new(1, 0, 0, 32),
            Text = Name,
            FontFace = "FontBold",
            TextSize = 13,
            TextXAlignment = Enum.TextXAlignment.Left,
            ZIndex = 4,
            Parent = Card,
        })
        local TitlePadding = Create.Padding(TitleLabel, 0, 12, 0, 12)

        local Divider = New("Frame", {
            BackgroundColor3 = "OutlineColor",
            BackgroundTransparency = 0.6,
            Size = UDim2.new(1, 0, 0, 1),
            ZIndex = 4,
            Parent = Card,
        })

        local Body = New("Frame", {
            AutomaticSize = Enum.AutomaticSize.XY,
            BackgroundTransparency = 1,
            Size = UDim2.fromOffset(0, 0),
            ZIndex = 4,
            Parent = Card,
        })
        Create.Padding(Body, 8, 10, 10, 10)
        Create.List(Body, Enum.FillDirection.Vertical, 6)

        Drag.MakeDraggable(Card, TitleLabel, true)
        table.insert(Library.DraggableElements, Card)
        Drag.PlaceNonOverlapping(Card)

        return Card, Body, TitleLabel, Divider, TitlePadding
    end

    -- Watermark compatibility shims
    local Watermark: any = nil
    function Library:SetWatermark(Text: string)
        if not Watermark or Watermark.Destroyed then
            Watermark = Library:AddDraggableLabel(Text)
        else
            Watermark:SetText(Text)
        end
    end

    function Library:SetWatermarkVisibility(Visible: boolean)
        if not Watermark or Watermark.Destroyed then
            Watermark = Library:AddDraggableLabel("")
        end
        Watermark:SetVisible(Visible == true)
    end

    return Floats
end

__MODULES["features/MobileToggle"] = function()
    --[[
        features/MobileToggle
        Liquid-glass floating toggle pill/orb designed for mobile (and optionally
        desktop). Features:
          - Frosted glass surface with top-lit rim, soft outer shadow & status dot
          - Tap to toggle the main window
          - Smooth drag anywhere + smart spring edge-snap to left/right viewport edge
          - Mini lock toggle (or long-press) to lock dragging in place
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")
    local Create = __require("render/Create")
    local Icons = __require("render/Icons")
    local Primitives = __require("render/Primitives")
    local Screen = __require("render/Screen")
    local Theme = __require("theme/Theme")
    local Animator = __require("anim/Animator")
    local Input = __require("core/Input")
    local Maid = __require("core/Maid")

    local New = Create.New
    local UserInputService = Services.UserInputService

    local MobileToggle = {}

    function MobileToggle.Create(Window: any, Options: { [string]: any }?)
        Screen.Init()
        local Opts = Options or {}
        local Cleanup = Maid.new()

        local Side = string.lower(tostring(Opts.Side or "left"))
        local Size = tonumber(Opts.Size) or 46
        local EdgeSnap = Opts.EdgeSnap ~= false
        local Locked = false

        local VP = if Services.Workspace.CurrentCamera then Services.Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
        local Margin = 14
        local InitX = if Side == "right" then (VP.X - Size - Margin) else Margin
        local InitY = math.floor(VP.Y * 0.35)

        local Wrapper = New("Frame", {
            Name = "FloatingToggle",
            BackgroundTransparency = 1,
            Position = UDim2.fromOffset(InitX, InitY),
            Size = UDim2.fromOffset(Size, Size),
            Visible = Opts.Visible ~= false,
            ZIndex = 20,
            Parent = Library.Layers.Floats,
        })
        Primitives.Shadow(Wrapper, 24, 0.45)

        local Orb = New("TextButton", {
            Name = "Orb",
            BackgroundColor3 = "AccentColor",
            BackgroundTransparency = 0,
            Size = UDim2.fromScale(1, 1),
            Text = "",
            ZIndex = 21,
            Parent = Wrapper,
        })
        Create.Corner(Orb, "full")
        local Rim = Primitives.Rim(Orb, 0.2)

        local AccentRing = Create.Stroke(Orb, "PanelColor", 0.15, 2)

        local IconImg = Icons.Create(Opts.Icon or "command", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(math.floor(Size * 0.46), math.floor(Size * 0.46)),
            ImageColor3 = "PanelColor",
            ZIndex = 22,
            Parent = Orb,
        })

        -- Live open/closed status dot (top-right)
        local StatusDot = New("Frame", {
            AnchorPoint = Vector2.new(1, 0),
            Position = UDim2.new(1, -2, 0, 2),
            Size = UDim2.fromOffset(10, 10),
            BackgroundColor3 = Color3.fromRGB(74, 222, 128),
            ZIndex = 24,
            Parent = Wrapper,
        })
        Create.Corner(StatusDot, "full")
        Create.Stroke(StatusDot, "BackgroundColor", 0, 1.5)

        -- Mini lock badge (bottom-right)
        local LockBadge = New("TextButton", {
            AnchorPoint = Vector2.new(1, 1),
            Position = UDim2.new(1, 2, 1, 2),
            Size = UDim2.fromOffset(18, 18),
            BackgroundColor3 = "MainColor",
            BackgroundTransparency = 0.15,
            Text = "",
            ZIndex = 25,
            Parent = Wrapper,
        })
        Create.Corner(LockBadge, "full")
        Create.Stroke(LockBadge, "OutlineColor", 0.3, 1)
        local LockIcon = Icons.Create("unlock", {
            AnchorPoint = Vector2.new(0.5, 0.5),
            Position = UDim2.fromScale(0.5, 0.5),
            Size = UDim2.fromOffset(10, 10),
            ImageTransparency = 0.25,
            ZIndex = 26,
            Parent = LockBadge,
        })

        local Handle = {
            Frame = Wrapper,
            Orb = Orb,
            Locked = false,
            Destroyed = false,
            Maid = Cleanup,
        }

        local function SyncVisuals()
            if Handle.Destroyed then
                return
            end
            local Open = Library.Toggled == true
            local Accent: Color3 = Theme.Get("AccentColor")
            local Panel: Color3 = Theme.Get("PanelColor")
            Animator.Tween(Orb, {
                BackgroundColor3 = if Open then Accent else Panel,
            }, "Fast")
            Animator.Tween(StatusDot, {
                BackgroundColor3 = if Open then Color3.fromRGB(52, 211, 153) else Color3.fromRGB(180, 180, 192),
            }, "Fast")
            Animator.Tween(AccentRing, {
                Color = if Open then Panel else Theme.Get("OutlineColor"),
                Transparency = if Open then 0.2 else 0.15,
            }, "Fast")
            Animator.Tween(IconImg, {
                ImageColor3 = if Open then Panel else Theme.Get("FontColor"),
                ImageTransparency = if Open then 0 else 0.25,
            }, "Fast")
            local _ = Rim
        end

        local function SetLocked(State: boolean)
            Locked = State == true
            Handle.Locked = Locked
            Icons.Apply(LockIcon, if Locked then "lock" else "unlock")
            Animator.Tween(LockBadge, {
                BackgroundColor3 = if Locked then Theme.Get("AccentColor") else Theme.Get("MainColor"),
            }, "Fast")
            Animator.Tween(LockIcon, {
                ImageColor3 = if Locked then Color3.fromRGB(14, 14, 16) else Theme.Get("FontColor"),
            }, "Fast")
        end

        Cleanup:Connect(LockBadge.Activated, function()
            SetLocked(not Locked)
        end)

        -- Drag + tap + edge snap
        local Dragging = false
        local Moved = false
        local StartMouse = Vector2.zero
        local StartPos = Vector2.zero
        local EndConn: RBXScriptConnection?

        local function SnapToEdge()
            if not EdgeSnap then
                return
            end
            local CurVP = if Services.Workspace.CurrentCamera then Services.Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
            local Pos = Wrapper.Position
            local CenterX = Pos.X.Offset + Size * 0.5
            local TargetX = if CenterX < CurVP.X * 0.5 then Margin else (CurVP.X - Size - Margin)
            local TargetY = math.clamp(Pos.Y.Offset, 44, math.max(44, CurVP.Y - Size - Margin))
            Animator.Tween(Wrapper, { Position = UDim2.fromOffset(math.floor(TargetX), math.floor(TargetY)) }, "Spring")
        end

        Cleanup:Connect(Orb.InputBegan, function(InputObj: InputObject)
            if not Input.IsClick(InputObj) then
                return
            end
            Dragging = true
            Moved = false
            StartMouse = Vector2.new(InputObj.Position.X, InputObj.Position.Y)
            StartPos = Vector2.new(Wrapper.Position.X.Offset, Wrapper.Position.Y.Offset)
            Animator.Press(Orb, true, 0.9)

            if EndConn then EndConn:Disconnect() end
            EndConn = InputObj.Changed:Connect(function()
                if InputObj.UserInputState == Enum.UserInputState.End then
                    Dragging = false
                    Animator.Press(Orb, false)
                    if EndConn then
                        EndConn:Disconnect()
                        EndConn = nil
                    end
                    if Moved then
                        SnapToEdge()
                    else
                        Window:Toggle()
                        SyncVisuals()
                    end
                end
            end)
        end)

        Cleanup:Connect(UserInputService.InputChanged, function(InputObj: InputObject)
            if not Dragging or Locked or not Input.IsMove(InputObj) then
                return
            end
            local Delta = Vector2.new(InputObj.Position.X, InputObj.Position.Y) - StartMouse
            if Delta.Magnitude > 6 then
                Moved = true
            end
            if Moved then
                local CurVP = if Services.Workspace.CurrentCamera then Services.Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
                local NextX = math.clamp(StartPos.X + Delta.X, 4, math.max(4, CurVP.X - Size - 4))
                local NextY = math.clamp(StartPos.Y + Delta.Y, 4, math.max(4, CurVP.Y - Size - 4))
                Wrapper.Position = UDim2.fromOffset(math.floor(NextX), math.floor(NextY))
            end
        end)

        Cleanup:Give(Theme.OnUpdate(SyncVisuals))

        function Handle:Sync()
            SyncVisuals()
        end

        function Handle:SetVisible(Visible: boolean)
            Wrapper.Visible = Visible == true
        end

        function Handle:SetIcon(Icon: any)
            Icons.Apply(IconImg, Icon)
        end

        function Handle:SetLocked(State: boolean)
            SetLocked(State)
        end

        function Handle:Destroy()
            if Handle.Destroyed then return end
            Handle.Destroyed = true
            if EndConn then EndConn:Disconnect() end
            Cleanup:Clean()
            Wrapper:Destroy()
        end

        SyncVisuals()
        return Handle
    end

    return MobileToggle
end

__MODULES["features/Config"] = function()
    --[[
        features/Config
        Built-in configuration serialization & reset utilities:
          - Library:ExportConfig()        -> Lua table of all Toggles & Options
          - Library:ImportConfig(data)    -> Applies saved values cleanly
          - Library:ExportJSON()          -> JSON string via HttpService
          - Library:ImportJSON(jsonStr)   -> Parses & imports JSON string
          - Library:ResetAll()            -> Resets every element to its Default
    ]]

    local Library = __require("core/Context")
    local Services = __require("core/Services")

    local Config = {}

    local HttpService = Services.HttpService

    function Library:ExportConfig(): { [string]: any }
        local Data = {
            Toggles = {},
            Options = {},
        }

        for Idx, Toggle in Library.Toggles do
            if typeof(Idx) == "string" and not Toggle.Destroyed then
                Data.Toggles[Idx] = Toggle.Value == true
            end
        end

        for Idx, Opt in Library.Options do
            if typeof(Idx) ~= "string" or Opt.Destroyed then
                continue
            end
            local Type = Opt.Type
            if Type == "Slider" or Type == "Input" then
                Data.Options[Idx] = { Type = Type, Value = Opt.Value }
            elseif Type == "Dropdown" then
                if Opt.Multi then
                    local List = {}
                    for K, Active in (Opt.Value or {}) do
                        if Active then table.insert(List, K) end
                    end
                    Data.Options[Idx] = { Type = Type, Multi = true, Value = List }
                else
                    Data.Options[Idx] = { Type = Type, Multi = false, Value = Opt.Value }
                end
            elseif Type == "ColorPicker" then
                Data.Options[Idx] = {
                    Type = Type,
                    Hex = Opt.Value:ToHex(),
                    Transparency = Opt.Transparency or 0,
                }
            elseif Type == "KeyPicker" then
                Data.Options[Idx] = {
                    Type = Type,
                    Key = Opt.Value,
                    Mode = Opt.Mode,
                    Modifiers = table.clone(Opt.Modifiers or {}),
                }
            end
        end

        return Data
    end

    function Library:ImportConfig(Data: { [string]: any })
        if typeof(Data) ~= "table" then
            return false
        end

        if typeof(Data.Toggles) == "table" then
            for Idx, Value in Data.Toggles do
                local Toggle = Library.Toggles[Idx]
                if Toggle and not Toggle.Destroyed and Toggle.SetValue then
                    Toggle:SetValue(Value == true)
                end
            end
        end

        if typeof(Data.Options) == "table" then
            for Idx, Entry in Data.Options do
                local Opt = Library.Options[Idx]
                if not Opt or Opt.Destroyed or typeof(Entry) ~= "table" then
                    continue
                end
                local Type = Opt.Type
                if Type == "Slider" or Type == "Input" then
                    Opt:SetValue(Entry.Value)
                elseif Type == "Dropdown" then
                    Opt:SetValue(Entry.Value)
                elseif Type == "ColorPicker" and typeof(Entry.Hex) == "string" then
                    local Ok, Col = pcall(Color3.fromHex, Entry.Hex)
                    if Ok and typeof(Col) == "Color3" then
                        Opt:SetValueRGB(Col, Entry.Transparency)
                    end
                elseif Type == "KeyPicker" then
                    Opt:SetValue({ Entry.Key, Entry.Mode, Entry.Modifiers })
                end
            end
        end

        return true
    end

    function Library:ExportJSON(): string
        return HttpService:JSONEncode(Library:ExportConfig())
    end

    function Library:ImportJSON(JsonStr: string): boolean
        local Ok, Decoded = pcall(function()
            return HttpService:JSONDecode(JsonStr)
        end)
        if not Ok or typeof(Decoded) ~= "table" then
            return false
        end
        return Library:ImportConfig(Decoded)
    end

    function Library:ResetAll()
        for _, Toggle in Library.Toggles do
            if not Toggle.Destroyed and Toggle.SetValue then
                Toggle:SetValue(Toggle.Default == true)
            end
        end
        for _, Opt in Library.Options do
            if Opt.Destroyed or not Opt.SetValue then
                continue
            end
            if Opt.Type == "Slider" or Opt.Type == "Input" then
                Opt:SetValue(Opt.Default)
            elseif Opt.Type == "Dropdown" then
                Opt:SetValue(Opt.Default)
            elseif Opt.Type == "ColorPicker" and typeof(Opt.Default) == "Color3" then
                Opt:SetValueRGB(Opt.Default, 0)
            elseif Opt.Type == "KeyPicker" then
                Opt:SetValue({ Opt.Default, Opt.Mode, Opt.DefaultModifiers or {} })
            end
        end
        local _ = Services
    end

    return Config
end

__MODULES["init"] = function()
    --[[
        Terism UI Library — Entrypoint
        A modern Soft Pastel Bento Roblox UI library with Light/Dark modes,
        top segmented pill navigation, pastel Bento cards and full feature parity.
    ]]

    -- Core
    local Services = __require("core/Services")
    local Library = __require("core/Context")
    local Util = __require("core/Util")

    -- Theme & Animation
    __require("theme/Theme")
    __require("anim/Animator")

    -- Rendering & Overlays
    local Screen = __require("render/Screen")
    __require("render/Create")
    __require("render/Icons")
    __require("render/Primitives")
    local Popup = __require("overlay/Popup")
    local Tooltip = __require("overlay/Tooltip")
    local Cursor = __require("overlay/Cursor")
    local Notify = __require("overlay/Notify")
    __require("overlay/Dialog")
    __require("overlay/Loading")

    -- Elements & Containers
    __require("elements/Addons")
    __require("containers/BaseContainer")

    -- Window & Features
    __require("window/Drag")
    __require("window/Tab")
    __require("window/Window")
    __require("features/Search")
    local KeybindList = __require("features/KeybindList")
    __require("features/Floats")
    __require("features/MobileToggle")
    __require("features/Config")

    -- Initialize ScreenGui & floating KeybindList
    Screen.Init()
    KeybindList.Init()

    --// Global Library lifecycle helpers \\--
    function Library:GiveSignal(Connection: RBXScriptConnection)
        if typeof(Connection) == "RBXScriptConnection" then
            table.insert(Library.Signals, Connection)
        end
        return Connection
    end

    function Library:OnUnload(Callback: () -> ())
        if typeof(Callback) == "function" then
            table.insert(Library.UnloadSignals, Callback)
        end
    end

    function Library:SafeCallback(Callback: any, ...: any)
        return Util.SafeCall(Callback, ...)
    end

    function Library:SetBackgroundImage(Image: any, Transparency: number?)
        Library.Scheme.BackgroundImage = Image or ""
        if Library.Window and Library.Window.SetBackgroundImage then
            Library.Window:SetBackgroundImage(Image, Transparency)
        end
    end

    function Library:Unload()
        if Library.Unloaded then
            return
        end
        Library.Unloaded = true

        Cursor.SetEnabled(false)
        Popup.CloseAll()
        Tooltip.Hide()
        Notify.ClearAll()

        for Index = #Library.Signals, 1, -1 do
            local Conn = table.remove(Library.Signals, Index)
            if Conn and Conn.Connected then
                Conn:Disconnect()
            end
        end

        for Index = 1, #Library.UnloadSignals do
            local Cb = Library.UnloadSignals[Index]
            if Cb then
                Util.SafeCall(Cb)
            end
        end
        table.clear(Library.UnloadSignals)

        if Library.ActiveLoading and not Library.ActiveLoading.Destroyed then
            Library.ActiveLoading:Destroy()
        end
        if Library.ActiveDialog and not Library.ActiveDialog.Destroyed then
            Library.ActiveDialog:Dismiss()
        end
        if Library.KeybindMenu then
            Library.KeybindMenu:Destroy()
        end
        for _, Win in Library.Windows do
            if Win.Maid then
                Win.Maid:Clean()
            end
        end
        if Library.ScreenGui then
            Library.ScreenGui:Destroy()
        end

        table.clear(Library.Registry)
        table.clear(Library.Toggles)
        table.clear(Library.Options)
        table.clear(Library.Labels)
        table.clear(Library.Buttons)
        table.clear(Library.KeyPickers)
        table.clear(Library.DependencyBoxes)
        table.clear(Library.Windows)

        Library.ScreenGui = nil
        Library.Window = nil
        Library.Toggle = function() end

        Services.getgenv().Library = nil
    end

    Services.getgenv().Library = Library
    return Library
end

return __require("init")
