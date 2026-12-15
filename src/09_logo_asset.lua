-- User-approved 256px UI copy; the original PNG remains in assets/titanus-logo.png.
do
    local branding = {
        asset = "assets/titanus-logo-ui.png",
        url = "https://raw.githubusercontent.com/Pokechu90/Titanuz-HUBZ/refs/heads/main/assets/titanus-logo-ui.png",
        cache = "ClientBrandLogo-a15c144f340e.png",
        sha256 = "a15c144f340eba24df14393d3f1140db87ff19bd993e118a5974f3134a3d6e6d",
        bytes = 49117,
        state = "UNRESOLVED",
        revision = "native-logo-v2",
    }
    -- Keep the supplied design, pink color and dark background; no AI redrawing.
    ClientCtx.Branding = branding

    local function validLogo(data)
        return type(data) == "string" and #data == branding.bytes
            and data:sub(1, 8) == "\137PNG\r\n\26\n"
    end

    function ClientCtx.resolveBrandLogo(allowNetwork)
        if branding.image then return branding.image end
        local register = getcustomasset or getsynasset
        if type(register) ~= "function" then
            branding.state = "UNSUPPORTED_CUSTOM_ASSETS"
            return nil
        end
        local function loadFile(path)
            if type(isfile) == "function" then
                local ok, exists = pcall(isfile, path)
                if not ok or not exists then return nil end
            elseif type(readfile) ~= "function" then return nil end
            if type(readfile) == "function" then
                local readOK, data = pcall(readfile, path)
                if not readOK or not validLogo(data) then return nil end
            end
            local publishPath = path
            if path ~= branding.cache and type(readfile) == "function" and type(writefile) == "function" then
                local copied = pcall(function() writefile(branding.cache, readfile(path)) end)
                if copied then publishPath = branding.cache end
            end
            local registered, image = pcall(register, publishPath)
            if registered and type(image) == "string" and image ~= "" then
                branding.image, branding.state = image, "REGISTERED"
                branding.lastError = nil
                return image
            end
            branding.lastError = tostring(image)
            return nil
        end
        for _, path in ipairs({ branding.cache, branding.asset, "eldforge/" .. branding.asset }) do
            local image = loadFile(path)
            if image then return image end
        end
        if allowNetwork == false then
            return nil
        end
        if type(writefile) ~= "function" then
            branding.state = "MISSING_ASSET_FILESYSTEM"
            return nil
        end
        local ok, result = pcall(function()
            local url = branding.url .. "?v=a15c144f340e"
            local data
            local http = request or http_request or (syn and syn.request)
            if type(http) == "function" then
                local requested, response = pcall(http, { Url = url, Method = "GET" })
                if requested and type(response) == "table" and response.StatusCode == 200 and validLogo(response.Body) then
                    data = response.Body
                    branding.transport = "request"
                end
            end
            if not data then
                data = game:HttpGet(url)
                branding.transport = "HttpGet"
            end
            assert(validLogo(data), "Logo download did not return the expected UI PNG")
            -- Some custom-asset publishers reject nested paths. Publish a flat filename.
            writefile(branding.cache, data)
            return loadFile(branding.cache)
        end)
        if ok and result then return result end
        branding.state = "UNAVAILABLE"
        branding.lastError = ok and (branding.lastError or "Asset registration unavailable") or tostring(result)
        return nil -- Leave the library's default icon intact if an executor cannot load images.
    end

    -- Mount only the 22px header brand icon without modifying Dynamic Island or hover handlers.
    function ClientCtx.mountHeaderBrandLogo(image)
        local library = ClientCtx.Library
        local gui = library and library.ScreenGui
        if not image or not gui then return end
        local holder = nil
        for _, object in ipairs(gui:GetDescendants()) do
            if (object:IsA("ImageLabel") or object:IsA("ImageButton")) and object.Image == image then
                local registry = library.Registry and library.Registry[object]
                if type(registry) == "table" then registry.ImageColor3 = nil end
                object.ImageColor3 = Color3.new(1, 1, 1)
                object.ScaleType = Enum.ScaleType.Fit
                object:SetAttribute("ClientBrandLogo", true)
                branding.headerImage, branding.mountState, branding.state = object, "MOUNTED", object.IsLoaded and "READY" or "LOADING"
                return
            elseif not holder and object:IsA("TextLabel") and object.Text == "Titanus" then
                local parent = object.Parent
                for _ = 1, 4 do
                    if not parent then break end
                    local layout = parent:FindFirstChildOfClass("UIListLayout")
                    if layout and layout.FillDirection == Enum.FillDirection.Horizontal then holder = parent; break end
                    parent = parent.Parent
                end
            end
        end
        if not holder then branding.mountState = "HEADER_NOT_FOUND"; return end
        local logo = holder:FindFirstChild("ClientBrandLogo")
        if not logo then
            logo = Instance.new("ImageLabel")
            logo.Name = "ClientBrandLogo"
            logo.BackgroundTransparency = 1
            logo.BorderSizePixel = 0
            logo.ClipsDescendants = true
            logo.Size = UDim2.fromOffset(22, 22)
            logo.LayoutOrder = -1
            logo.Parent = holder
            Instance.new("UICorner", logo).CornerRadius = UDim.new(0, 6)
        end
        logo.Image, logo.ImageColor3, logo.ScaleType = image, Color3.new(1, 1, 1), Enum.ScaleType.Fit
        logo:SetAttribute("ClientBrandLogo", true)
        branding.headerImage, branding.mountState, branding.state = logo, "MOUNTED", logo.IsLoaded and "READY" or "LOADING"
        if type(ClientCtx.regConn) == "function" and branding.watchedImage ~= logo then
            local function loaded()
                if logo.IsLoaded then branding.state = "READY" end
            end
            if branding.loadConnection then branding.loadConnection:Disconnect() end
            branding.watchedImage = logo
            branding.loadConnection = ClientCtx.regConn(logo:GetPropertyChangedSignal("IsLoaded"):Connect(loaded))
            loaded()
        end
    end
end
