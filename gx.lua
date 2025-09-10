-- gx.lua - Gurted/Flumi micro framework (fixed, resilient)
-- Exposes _G.gx for "imports" via _G.gx

do
    -- locals to global APIs
    local gurt = _G.gurt
    local Signal = _G.Signal
    local JSON = _G.JSON
    local fetch = _G.fetch
    local WebSocket = _G.WebSocket
    local setTimeout = _G.setTimeout

    ---------------------------------------------------------------------------
    -- utils
    ---------------------------------------------------------------------------

    local function is_element(x)
        return type(x) == "table"
            and x.append ~= nil
            and x.remove ~= nil
    end

    local function safe_remove(node)
        local ok, _ = pcall(function()
            node:remove()
        end)
        return ok
    end

    local function clear_children(el)
        local kids = (el and el.children) or {}
        for i = #kids, 1, -1 do
            -- be defensive: nodes may already be in disposal
            safe_remove(kids[i])
        end
    end

    local function append_child(parent, child)
        if child == nil then
            return
        end
        local t = type(child)
        if is_element(child) then
            parent:append(child)
        elseif t == "string" or t == "number" then
            parent:append(
                gurt.create("span", { text = tostring(child) })
            )
        elseif t == "table" then
            -- treat as array of children
            for i = 1, #child do
                append_child(parent, child[i])
            end
        end
    end

    local function nextTick(fn)
        setTimeout(fn, 10)
    end

    local function is_signal(x)
        return type(x) == "table"
            and type(x.get) == "function"
            and type(x.subscribe) == "function"
    end

    local function to_signal(x)
        return is_signal(x) and x or nil
    end

    ---------------------------------------------------------------------------
    -- reactive state (self-safe, async notifications)
    ---------------------------------------------------------------------------

    -- State is implemented with an internal "box" upvalue so methods
    -- don't depend on colon vs dot call. This prevents "attempt to index
    -- nil with _value" even if users call s.set(value) by mistake.
    local function state(initial)
        local box = {
            value = initial,
            pending = false,
            changed = Signal.new(),
        }

        local api = {}

        function api:get()
            return box.value
        end

        function api:set(v)
            if v ~= box.value then
                box.value = v
                if not box.pending then
                    box.pending = true
                    nextTick(function()
                        box.pending = false
                        box.changed:fire(box.value)
                    end)
                end
            end
        end

        function api:subscribe(fn)
            return box.changed:connect(fn)
        end

        return api
    end

    local function computed(fn, deps)
        local s = state(fn())
        local function recalc()
            s:set(fn())
        end
        if deps and #deps > 0 then
            for i = 1, #deps do
                local d = deps[i]
                local sig = to_signal(d) or state(d)
                sig:subscribe(recalc)
            end
        end
        return s
    end

    local function effect(fn, deps)
        local function run()
            fn()
        end
        if deps and #deps > 0 then
            for i = 1, #deps do
                local sig = to_signal(deps[i]) or state(deps[i])
                sig:subscribe(run)
            end
        end
        -- always run once initially
        nextTick(run)
    end

    ---------------------------------------------------------------------------
    -- bindings
    ---------------------------------------------------------------------------

    local function as_sig_or_value(x)
        return to_signal(x) or state(x)
    end

    local function bind_text(el, sig_like)
        local sig = as_sig_or_value(sig_like)
        el.text = tostring(sig:get())
        sig:subscribe(function(v)
            el.text = tostring(v)
        end)
        return el
    end

    local function bind_visible(el, sig_like)
        local sig = as_sig_or_value(sig_like)
        local function apply(v)
            el.visible = v and true or false
        end
        apply(sig:get())
        sig:subscribe(apply)
        return el
    end

    local function bind_value(el, sig_like)
        local sig = as_sig_or_value(sig_like)
        local function apply_from_sig(v)
            if el.value ~= v then
                el.value = v
            end
        end
        apply_from_sig(sig:get())
        sig:subscribe(apply_from_sig)
        el:on("input", function(e)
            sig:set(e.value)
        end)
        return el
    end

    local function toggle_class(el, class_name, cond_like)
        local sig = as_sig_or_value(cond_like)
        local function apply(v)
            if v then
                el.classList:add(class_name)
            else
                el.classList:remove(class_name)
            end
        end
        apply(sig:get())
        sig:subscribe(apply)
        return el
    end

    ---------------------------------------------------------------------------
    -- element builder
    ---------------------------------------------------------------------------

    local function h(tag, props, children)
        props = props or {}
        local options = {}

        if props.style then
            options.style = props.style
        end
        if props.id then
            options.id = props.id
        end
        if props.text then
            options.text = props.text
        end
        if props.class and type(props.class) == "string" then
            options.class = props.class
        end
        if props.attrs then
            for k, v in pairs(props.attrs) do
                options[k] = v
            end
        end

        local el = gurt.create(tag, options)

        if props.class and type(props.class) == "table" then
            for i = 1, #props.class do
                el.classList:add(props.class[i])
            end
        end

        if props.on then
            for evt, handler in pairs(props.on) do
                el:on(evt, handler)
            end
        end

        if props.bindText ~= nil then
            bind_text(el, props.bindText)
        end
        if props.bindVisible ~= nil then
            bind_visible(el, props.bindVisible)
        end
        if props.bindValue ~= nil then
            bind_value(el, props.bindValue)
        end

        if props.ref then
            if type(props.ref) == "function" then
                props.ref(el)
            elseif type(props.ref) == "table" then
                props.ref.el = el
            end
        end

        if children ~= nil then
            append_child(el, children)
        end

        return el
    end

    ---------------------------------------------------------------------------
    -- mount
    ---------------------------------------------------------------------------

    local function mount(root_selector, node, opts)
        opts = opts or {}
        local root = (root_selector == "body") and gurt.body
            or gurt.select(root_selector)

        if not root then
            error(
                "gx.mount: root not found: " .. tostring(root_selector)
            )
        end
        if opts.clear ~= false then
            clear_children(root)
        end
        append_child(root, node)
        return root
    end

    ---------------------------------------------------------------------------
    -- conditional
    ---------------------------------------------------------------------------

    local function Show(cond_like, builder_fn)
        local cond = as_sig_or_value(cond_like)
        local host = gurt.create("div")
        local current = nil

        local function render()
            local ok = cond:get()
            if ok and not current then
                current = builder_fn()
                host:append(current)
            elseif (not ok) and current then
                safe_remove(current)
                current = nil
            end
        end

        cond:subscribe(function()
            nextTick(render)
        end)
        render()
        return host
    end

    ---------------------------------------------------------------------------
    -- list
    ---------------------------------------------------------------------------

    local function For(items_like, render_fn)
        local items_sig = as_sig_or_value(items_like)
        local host = gurt.create("div")

        local function render()
            clear_children(host)
            local items = items_sig:get() or {}
            -- assume array-like; if not, iterate pairs
            if #items > 0 then
                for i = 1, #items do
                    local child = render_fn(items[i], i)
                    if child then
                        host:append(child)
                    end
                end
            else
                for k, v in pairs(items) do
                    local child = render_fn(v, k)
                    if child then
                        host:append(child)
                    end
                end
            end
        end

        items_sig:subscribe(function()
            nextTick(render)
        end)
        render()
        return host
    end

    ---------------------------------------------------------------------------
    -- router (in-memory)
    ---------------------------------------------------------------------------

    local function Router(routes, opts)
        opts = opts or {}
        local r = {}
        r.state = state(nil)

        function r.navigate(name, params)
            r.state:set({ name = name, params = params or {} })
        end

        function r.view()
            local host = gurt.create("div")
            local function render()
                local curr = r.state:get()
                local name = (curr and curr.name) or opts.default
                    or "home"
                local params = (curr and curr.params) or {}
                local builder = routes[name]
                clear_children(host)
                if builder then
                    host:append(builder(params))
                else
                    host:append(
                        h("div", {
                            style = "text-[#ef4444] p-2",
                            text = "Route not found: " .. tostring(name),
                        })
                    )
                end
            end
            r.state:subscribe(function()
                nextTick(render)
            end)
            if opts.default and r.state:get() == nil then
                r.navigate(opts.default)
            else
                render()
            end
            return host
        end

        function r.Link(label, name, params, style)
            return h("button", {
                style = style
                    or "px-3 py-1 rounded bg-[#3b82f6] text-white",
                text = label,
                on = {
                    click = function()
                        r.navigate(name, params)
                    end,
                },
            })
        end

        return r
    end

    ---------------------------------------------------------------------------
    -- http/websocket helpers
    ---------------------------------------------------------------------------

    local function http_json(url, method, body_table, headers)
        local opts = {
            method = method or "GET",
            headers = headers or {},
        }
        if body_table ~= nil then
            opts.body = JSON.stringify(body_table)
            opts.headers["Content-Type"] = "application/json"
        end
        local res = fetch(url, opts)
        local ok = res:ok()
        local out = { ok = ok, status = res.status }
        if ok then
            out.data = res:json()
        else
            out.error = res:text()
        end
        return out
    end

    local function ws_ctor(url)
        if WebSocket and WebSocket.new then
            return WebSocket.new(url)
        else
            return WebSocket:new(url)
        end
    end

    local function ws_connect(url, handlers)
        local ws = ws_ctor(url)
        handlers = handlers or {}
        if handlers.open then
            ws:on("open", handlers.open)
        end
        if handlers.message then
            ws:on("message", handlers.message)
        end
        if handlers.close then
            ws:on("close", handlers.close)
        end
        if handlers.error then
            ws:on("error", handlers.error)
        end
        return ws
    end

    ---------------------------------------------------------------------------
    -- export
    ---------------------------------------------------------------------------

    _G.gx = {
        h = h,
        mount = mount,
        state = state,
        computed = computed,
        effect = effect,
        nextTick = nextTick,
        bind = {
            text = bind_text,
            visible = bind_visible,
            value = bind_value,
            toggleClass = toggle_class,
        },
        Show = Show,
        For = For,
        Router = Router,
        http = {
            get = function(url, headers)
                return http_json(url, "GET", nil, headers)
            end,
            post = function(url, body, headers)
                return http_json(url, "POST", body, headers)
            end,
            put = function(url, body, headers)
                return http_json(url, "PUT", body, headers)
            end,
            delete = function(url, headers)
                return http_json(url, "DELETE", nil, headers)
            end,
        },
        ws = { connect = ws_connect },
        util = {
            clear = clear_children,
            isElement = is_element,
        },
    }
end
