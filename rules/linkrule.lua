rule("linkrule")
    on_config(function(target)
        target:add("shflags", "/DELAYLOAD:bedrock_runtime.dll")
    end)

    before_link(function(target)
        import("lib.detect.find_file")
        import("core.project.config")
        import("core.project.depend")
        import("core.base.option")

        local plat = config.get("plat") or "windows"
        local arch = config.get("arch") or "x64"
        local target_type = config.get("target_type") or "server"

        local builddir = config.builddir()
        local outdir = path.join(builddir, ".prelink")
        local libdir = path.join(outdir, "lib")

        os.mkdir(libdir)

        local envs = os.joinenvs(target:pkgenvs(), os.getenvs())
        local searchpaths = path.splitenv(envs.PATH or envs.Path or envs.path or "")
        local data = assert(find_file("bedrock_runtime_data", searchpaths), "Cannot find bedrock_runtime_data, search paths: " .. table.concat(searchpaths, ","))
        local link = assert(find_file("prelink.exe", searchpaths), "Cannot find prelink.exe, search paths: " .. table.concat(searchpaths, ","))

        local inputs = table.copy(target:objectfiles())

        for _, dep in ipairs(target:orderdeps()) do
            if dep:kind() == "static" then
                local libfile = dep:targetfile()
                if libfile and os.isfile(libfile) then
                    table.insert(inputs, libfile)
                end
            end
        end
        for _, pkg in ipairs(target:orderpkgs()) do
            for _, linkdir in ipairs(pkg:get("linkdirs")) do
                for _, link in pairs(pkg:get("links")) do
                    local libfile = path.join(linkdir, link .. ".lib")
                    if os.isfile(libfile) then
                        table.insert(inputs, libfile)
                        --print(libfile)
                    end
                end
            end
        end

        -- wrap the expensive prelink step with depend.on_changed
        depend.on_changed(function ()
            print("Running prelink...")

            os.execv(link, {
                string.format("%s-%s-%s", target_type, plat, arch),
                outdir,
                data,
                table.unpack(inputs)
            })
        end, {
            changed = target:is_rebuilt(),
            values = { link, data },
            files = inputs
        })

        target:add("linkdirs", libdir)
        target:add("links", "bedrock_runtime_api")
    end)

    after_link(function(target)
        os.rm("$(builddir)/.prelink/lib/*.lib")
    end)
rule_end()
