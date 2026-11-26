local K = KiwiDesk

-- =========================================================
-- Variables
-- =========================================================

local mod = "lalt"
local alt = "ralt"

local terminal = "Ghostty"

local bar_height = 32
local gaps_in = 8
local gaps_out = 8

-- =========================================================
-- Keyboard
-- =========================================================

K.set_hyper_key("off")
K.set_modifier_sides(true)

local function bind(key, action)
    K.bind(key, action)
end

-- =========================================================
-- Gaps
-- =========================================================

K.set_gap_global({
    top = gaps_out,
    bottom = gaps_out,
    left = gaps_out,
    right = gaps_out,
    inner_horizontal = gaps_in,
    inner_vertical = gaps_in,
})

-- =========================================================
-- Master layout
-- =========================================================

stack.set_master_count(1)
stack.set_master_ratio(0.60)
stack.set_stack_position("right")
stack.set_new_window_placement("last")
stack.set_fill_when_alone(true)

for i = 1, 4 do
    local space = tostring(i)

    K.create_space(space, "stack")
    K.set_mode(space, "stack")
end

-- =========================================================
-- Borders
-- =========================================================

border.set_enabled(true)
border.set_width(2)
border.set_focused_color("#E5E5E5")
border.set_unfocused_enabled(false)
border.set_glow(false)
border.set_sheen(0)
border.set_corner_style("rounded")

-- =========================================================
-- Mouse
-- =========================================================

mouse.set_hover_focus(true)
mouse.set_hover_focus_delay(0)
mouse.set_follows_focus(false)

-- Mouse gestures use the generic Option modifier.
gesture.bind("drag", "alt", "move")
gesture.bind("drag", "alt+shift", "resize")

-- =========================================================
-- Disable native KiwiDesk bars
-- =========================================================

space_bar.set_visibility("hidden")
kiwishelf.set_pocket_visibility("hidden")

-- =========================================================
-- Workspace transitions
-- =========================================================

K.set_space_transition("none")
K.set_space_scroll_transition("none")

-- =========================================================
-- Window management
-- =========================================================

bind(mod .. "+q", function()
    K.close_window()
end)

bind(mod .. "+t", function()
    K.toggle_floating()
end)

bind(mod .. "+s", function()
    stack.promote()
end)

bind(mod .. "+shift+f", function()
    K.toggle_maximized()
end)

-- =========================================================
-- Focus and movement
-- =========================================================

local directions = {
    h = "left",
    j = "down",
    k = "up",
    l = "right",
}

for key, direction in pairs(directions) do
    bind(mod .. "+" .. key, function()
        K.focus(direction)
    end)

    bind(mod .. "+shift+" .. key, function()
        K.swap(direction)
    end)
end

-- =========================================================
-- Application shortcuts
-- =========================================================

-- Finder
bind(mod .. "+f", function()
    K.exec([[
        osascript \
            -e 'tell application "Finder" to make new Finder window' \
            -e 'tell application "Finder" to activate'
    ]])
end)

-- Ghostty
bind(mod .. "+return", function()
    K.exec([[
        osascript -e 'tell application "Ghostty"
            if it is running then
                new window
            else
                activate
            end if
        end tell'
    ]])
end)

-- Helium
bind(mod .. "+b", function()
    K.exec([[
        /Applications/Helium.app/Contents/MacOS/Helium \
            --new-window about:newtab
    ]])
end)

-- =========================================================
-- Workspaces
-- =========================================================

for i = 1, 4 do
    local space = tostring(i)

    bind(mod .. "+" .. space, function()
        K.focus_space(space)
    end)

    bind(mod .. "+shift+" .. space, function()
        K.move_to_space(space)
    end)
end

-- =========================================================
-- Dynamic monitor management
-- =========================================================

local function get_monitors()
    local monitors = K.list_monitors()

    table.sort(monitors, function(a, b)
        local a_main = a.frame.x == 0 and a.frame.y == 0
        local b_main = b.frame.x == 0 and b.frame.y == 0

        if a_main ~= b_main then
            return a_main
        end

        if a.frame.x == b.frame.x then
            return a.frame.y < b.frame.y
        end

        return a.frame.x < b.frame.x
    end)

    return monitors
end

local function monitor_space(index)
    local monitor = get_monitors()[index]

    return monitor and monitor.space_id
end

for i = 1, 9 do
    local key = tostring(i)

    bind(alt .. "+" .. key, function()
        local space = monitor_space(i)

        if space then
            K.focus_space(space)
        end
    end)

    bind(alt .. "+shift+" .. key, function()
        local space = monitor_space(i)

        if space then
            K.move_to_space(space)
        end
    end)
end

-- =========================================================
-- Secondary monitor layouts
-- =========================================================

local function configure_secondary_monitors()
    local monitors = get_monitors()

    for i = 2, #monitors do
        local space = monitors[i].space_id

        if space then
            K.set_mode(space, "stack")
        end
    end
end

-- =========================================================
-- SketchyBar integration
-- =========================================================

local function refresh_bar()
    K.exec("sketchybar --trigger kiwi_update")
end

local events = {
    "space_change",
    "desktop_change",
    "focus_change",
    "window_created",
    "window_destroyed",
    "layout_change",
}

for _, event in ipairs(events) do
    K.on(event, refresh_bar)
end

K.on("monitor_change", function()
    configure_secondary_monitors()
    refresh_bar()
end)

configure_secondary_monitors()
refresh_bar()
