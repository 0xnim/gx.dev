-- app.lua — Centered landing; #app mount; simple layout
local gx = _G.gx

-- Demo: Counter
local function DemoCounter()
    local count = gx.state(0)
    return gx.h("div", { style = "card" }, {
        gx.h("div", { style = "flex items-center justify-between mb-2" }, {
            gx.h("h3", { style = "text-lg font-semibold", text = "Counter" }),
            gx.h("span", {
                style = "chip",
                bindText = gx.computed(function() return "count=" .. tostring(count:get()) end, { count }),
            }),
        }),
        gx.h("div", { style = "flex gap-2" }, {
            gx.h("button",
                { style = "btn btn-primary", text = "Increment", on = { click = function() count:set(count:get() + 1) end } }),
            gx.h("button", { style = "btn btn-ghost", text = "Reset", on = { click = function() count:set(0) end } }),
        }),
    })
end

-- Demo: Mini Todo (safe add/delete)
local function DemoTodo()
    local items = gx.state({ "Install GX", "Build your first UI" })
    local input = gx.state("")

    local function add()
        gx.nextTick(function()
            local t = string.trim(input:get() or "")
            if t == "" then return end
            local src, copy = items:get() or {}, {}
            for i = 1, #src do copy[i] = src[i] end
            table.insert(copy, 1, t)
            items:set(copy)
            input:set("")
        end)
    end

    local function Row(label, i)
        return gx.h("div", {
            style = "flex items-center justify-between bg-[#0a1528] border border-[#1f2a44] rounded px-3 py-2",
        }, {
            gx.h("span", { text = label }),
            gx.h("button", {
                style = "btn btn-ghost",
                text = "Delete",
                on = {
                    click = function()
                        local idx = i
                        gx.nextTick(function()
                            local src, copy = items:get() or {}, {}
                            for j = 1, #src do if j ~= idx then table.insert(copy, src[j]) end end
                            items:set(copy)
                        end)
                    end
                },
            }),
        })
    end

    return gx.h("div", { style = "card" }, {
        gx.h("div", { style = "flex items-center justify-between mb-2" }, {
            gx.h("h3", { style = "text-lg font-semibold", text = "Mini Todo" }),
            gx.h("span", {
                style = "chip",
                bindText = gx.computed(function()
                    local l = items:get() or {}
                    return "#items=" .. tostring(#l)
                end, { items }),
            }),
        }),
        gx.h("div", { style = "flex items-center gap-2 mb-2" }, {
            gx.h("input", {
                style = "border border-[#1f2a44] rounded px-3 py-2 w-64 bg-[#0b1220] text-[#e2e8f0]",
                bindValue = input,
                attrs = { type = "text", placeholder = "Add a task…" },
            }),
            gx.h("button", { style = "btn btn-primary", text = "Add", on = { click = add } }),
        }),
        gx.For(gx.computed(function() return items:get() end, { items }), Row),
    })
end

-- Header: brand on left; all nav on right, spaced out more
local function Header()
    return gx.h("header", { style = "wrap flex items-center py-4" }, {
        -- Left: only the brand line
        gx.h("div", { style = "flex-1" }, {
            gx.h("span", { style = "text-lg font-semibold", text = "GX — Reactive Lua UI" }),
        }),
        -- Right: everything else, spread with larger gap
        gx.h("nav", { style = "flex-1 flex items-center justify-end gap-6" }, {
            gx.h("a", { style = "btn btn-ghost", text = "Learn", attrs = { href = "https://gurted.com" } }),
            gx.h("a", { style = "btn btn-ghost", text = "API", attrs = { href = "#features" } }),
            gx.h("a", { style = "btn btn-ghost", text = "Demos", attrs = { href = "#demos" } }),
            gx.h("a", { style = "btn btn-primary", text = "Get GX", attrs = { href = "https://gx.dev/gx.lua" } }),
        }),
    })
end

local function Hero()
    return gx.h("section", { style = "wrap hero text-center items-center" }, {
        gx.h("div", { style = "flex flex-col items-center gap-3" }, {
            gx.h("span", { style = "chip", text = "Tiny • Fast • Lua" }),
            gx.h("h1", { style = "text-4xl font-bold", text = "Build reactive UIs in Lua" }),
            gx.h("p",
                { style = "muted", text =
                "GX is a small component library for Flumi/Gurted—components are Lua functions, state is reactive, no build step." }),
            gx.h("div", { style = "flex items-center gap-2 mt-2" }, {
                gx.h("a", { style = "btn btn-primary", text = "Get GX", attrs = { href = "https://gx.dev/gx.lua" } }),
                gx.h("a", { style = "btn btn-ghost", text = "API Reference", attrs = { href = "#features" } }),
            }),
        }),
    })
end

local function Features()
    return gx.h("section", { style = "wrap flex flex-col gap-3", attrs = { id = "features" } }, {
        gx.h("h2", { style = "text-2xl font-bold text-center", text = "Why GX" }),
        gx.h("div", { style = "flex flex-wrap gap-3 items-center justify-center" }, {
            gx.h("div", { style = "card w-[320px] text-center" }, {
                gx.h("h3", { style = "text-lg font-semibold mb-1", text = "Lightweight" }),
                gx.h("p", { style = "muted", text = "Minimal primitives that cover most apps." }),
            }),
            gx.h("div", { style = "card w-[320px] text-center" }, {
                gx.h("h3", { style = "text-lg font-semibold mb-1", text = "Reactive State" }),
                gx.h("p", { style = "muted", text = "state, computed, and effect — in Lua." }),
            }),
            gx.h("div", { style = "card w-[320px] text-center" }, {
                gx.h("h3", { style = "text-lg font-semibold mb-1", text = "Native Rendering" }),
                gx.h("p", { style = "muted", text = "Runs inside Flumi with native performance." }),
            }),
        }),
    })
end

local SAMPLE = [[
<!-- index.html -->
<script src="https://gx.dev/gx.lua" />
<script src="app.lua" />

-- app.lua
local gx = _G.gx
local count = gx.state(0)
local App = gx.h("div", { style = "p-4 text-center items-center" }, {
  gx.h("h1", { style = "text-2xl font-bold", text = "Hello GX" }),
  gx.h("p", { bindText = gx.computed(function() return "Count: "..count:get() end, { count }) }),
  gx.h("button", { style = "btn btn-primary", text = "Increment",
    on = { click = function() count:set(count:get()+1) end } }),
})
gx.mount("#app", App)
]]

-- Centered Get Started (title + code block)
local function GetStarted()
    return gx.h("section", { style = "wrap flex flex-col items-center text-center gap-3" }, {
        gx.h("h2", { style = "text-2xl font-bold", text = "Get Started" }),
        gx.h("div", { style = "code" }, { gx.h("pre", { text = SAMPLE }) }),
    })
end

local function Demos()
    return gx.h("section", { style = "wrap flex flex-col items-center text-center gap-3", attrs = { id = "demos" } }, {
        gx.h("h2", { style = "text-2xl font-bold", text = "Live Demos" }),
        gx.h("div", { style = "flex flex-wrap gap-3 items-center justify-center" }, {
            DemoCounter(),
            DemoTodo(),
        }),
    })
end

local function Footer()
    return gx.h("footer", { style = "wrap text-center muted py-6" }, {
        gx.h("p", { text = "© 2025 GX — micro framework for Flumi/Gurted" }),
    })
end

-- Page
local App = gx.h("div", { style = "flex flex-col gap-8 py-6" }, {
    Header(),
    Hero(),
    Features(),
    GetStarted(),
    Demos(),
    Footer(),
})

gx.mount("#app", App)
