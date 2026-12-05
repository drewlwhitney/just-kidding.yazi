-- you can use this to write an UNDO plugin

local utils = require(".utils")

---Invert a `move` or `rename` operation by swapping the `to`s and `from`s in the path map.
---@param original Operation
---@param _ Config
---@return Operation operation
local function invert_move_or_rename(original, _)
    local payload = {}
    -- swap the "to" and "from" locations
    for from, to in pairs(original.payload) do
        payload[to] = from
    end
    return {
        kind = original.kind,
        payload = payload,
    }
end

-- used by `invert_operation()`
local inverses = {
    move = invert_move_or_rename,

    rename = invert_move_or_rename,

    ---Invert a `restore` operation.
    ---@param original Operation
    ---@param config Config
    ---@return Operation
    restore = function(original, config)
        return {
            kind = config.use_trash and "trash" or "delete",
            payload = original.payload,
        }
    end,

    ---"Invert" a `delete` operation (this returns `nil`); you cannot undo a `delete` operation.
    ---@return nil
    delete = function(_, _)
        -- cannot undo delete operation
        return nil
    end,

    ---Invert a `trash` operation.
    ---@param original Operation
    ---@param _ Config
    ---@return Operation operation
    trash = function(original, _)
        return {
            kind = "restore",
            payload = original.payload,
        }
    end,

    ---Invert a `symlink` operation.
    ---@param original Operation
    ---@param _ Config
    ---@return Operation operation
    symlink = function(original, _)
        return {
            kind = "delete_symlinks",
            payload = original.payload,
        }
    end,

    ---Invert a `hardlink` operation.
    ---@param original Operation
    ---@param _ Config
    ---@return Operation
    hardlink = function(original, _)
        return {
            kind = "delete_hardlinks",
            payload = original.payload,
        }
    end,

    ---Invert a `delete_symlinks` operation.
    ---@param original Operation
    ---@param _ Config
    ---@return Operation
    delete_symlinks = function(original, _)
        return {
            kind = "symlink",
            payload = original.payload,
        }
    end,

    ---Invert a `delete_hardlinks` operation.
    ---@param original Operation
    ---@param _ Config
    ---@return Operation
    delete_hardlinks = function(original, _)
        return {
            kind = "hardlink",
            payload = original.payload,
        }
    end,
}

---Invert an operation.
---@param original Operation
---@param config Config
---@return Operation?
local function invert_operation(original, config)
    return inverses[original.kind](original, config)
end

---Get the top undo operation. TODO: replace with `pop_undo_operation()`
local get_undo_operation = ya.sync(function(state)
    local op = state.undo_operation
    -- reset the operation
    state.undo_operation = nil
    return op
end)

---Set the undo operation. TODO: replace with `push_undo_operation()`
local set_undo_operation = ya.sync(function(state, undo_operation)
    state.undo_operation = undo_operation
end)

---Get the config.
---@return Config
local get_config = ya.sync(function(state)
    return state.config
end)

-- used by `run_operation()`
local operations = {
    ---Move files and maybe notify.
    ---@param path_map PathMap
    ---@param config Config
    ---@return boolean? ran, string? error
    move = function(path_map, config)
        local err = utils.move_paths(path_map)
        if err then
            return nil, "Failed to move paths. Cause: " .. err
        end
        if config.notify then
            utils.notify(
                "Moved Files",
                utils.path_map_to_string(path_map, config.shorten_home)
            )
        end
        return true, nil
    end,

    ---Rename files and maybe notify.
    ---@param path_map PathMap
    ---@param config Config
    ---@return boolean? ran, string? error
    rename = function(path_map, config)
        local err = utils.move_paths(path_map)
        if err then
            return nil, "Failed to rename paths. Cause: " .. err
        end
        if config.notify then
            utils.notify(
                "Renamed Files",
                utils.path_map_to_string(path_map, config.shorten_home)
            )
        end
        return true, nil
    end,

    ---Restore files from the trash.
    ---@param paths Url[]
    ---@param config Config
    ---@return boolean? ran, string? error
    restore = function(paths, config)
        local err = utils.restore_from_trash(paths)
        if err then
            return nil, "Failed to restore paths. Cause: " .. err
        end
        if config.notify then
            utils.notify("Restored Files", utils.paths_to_string(paths, config.shorten_home))
        end
        return true, nil
    end,

    ---Permanently delete files/folders. Cannot be undone.
    ---@param paths Url[]
    ---@param config Config
    ---@return boolean? ran, string? error
    delete = function(paths, config)
        if config.prompt_delete then
            local proceed = ya.confirm({
                pos = { "center", w = 70, h = 20 },
                title = "Permanently delete " .. #paths .. " files?",
                body = ui.Text(
                    utils.format_path_list(paths, config.shorten_home)
                ):align(ui.Align.LEFT),
            })
            if not proceed then
                return false, nil
            end
        end
        local err = utils.delete_paths(paths)
        if err then
            return nil, "Failed to delete paths. Cause: " .. err
        end
        if config.notify then
            utils.notify("Deleted Files", utils.paths_to_string(paths, config.shorten_home))
        end
        return true, nil
    end,

    ---Send files/folders to the trash.
    ---@param paths Url[]
    ---@param config Config
    ---@return boolean? ran, string? error
    trash = function(paths, config)
        local err = utils.send_to_trash(paths)
        if err then
            return nil, "Failed to trash paths. Cause: " .. err
        end
        if config.notify then
            utils.notify("Trashed Files", utils.paths_to_string(paths, config.shorten_home))
        end
        return true, nil
    end,

    ---Symlink files/folders.
    ---@param path_map PathMap
    ---@param config Config
    ---@return boolean? ran, string? error
    symlink = function(path_map, config)
        local err = utils.symlink_paths(path_map)
        if err then
            return nil, "Failed to symlink paths. Cause: " .. err
        end
        if config.notify then
            utils.notify("Symlinked Files", utils.path_map_to_string(path_map, config.shorten_home))
        end
        return true, nil
    end,

    ---Hardlink files/folders.
    ---@param path_map PathMap
    ---@param config Config
    hardlink = function(path_map, config)
        --NOTE: currently this will always fail because there is no Lua API for hardlinking
        local err = utils.hardlink_paths(path_map)
        if err then
            return nil, "Failed to hardlink paths. Cause: " .. err
        end
        if config.notify then
            utils.notify(
                "Hardlinked Files",
                utils.path_map_to_string(path_map, config.shorten_home)
            )
        end
        return true, nil
    end,

    ---Delete symlinks.
    ---@param path_map PathMap
    ---@param config Config
    delete_symlinks = function(path_map, config)
        local paths = utils.keys(path_map)
        local err = utils.delete_paths(paths)
        if err then
            return nil, "Failed to delete symlinks. Cause: " .. err
        end
        if config.notify then
            utils.notify("Deleted Symlinks", utils.paths_to_string(paths, config.shorten_home))
        end
        return true, nil
    end,

    ---Delete hardlinks.
    ---@param path_map PathMap
    ---@param config Config
    delete_hardlinks = function(path_map, config)
        local paths = utils.keys(path_map)
        local err = utils.delete_paths(paths)
        if err then
            return nil, "Failed to delete hardlinks. Cause: " .. err
        end
        if config.notify then
            utils.notify("Deleted Hardlinks", utils.paths_to_string(paths, config.shorten_home))
        end
        return true, nil
    end,
}

---Run an operation.
---@param operation Operation
---@param config Config
---@return boolean? ran, string? error
local function run_operation(operation, config)
    local ran, err = operations[operation.kind](operation.payload, config)
    if err then
        return nil, err
    end
    return ran, nil
end

---Handle files being moved (i.e. cut/paste).
---@param state State
---@param body MoveBody
local function handle_move(state, body)
    local payload = {}
    for _, item in ipairs(body.items) do
        payload[item.to] = item.from
    end

    -- store the "from-to" path map in reverse
    state.undo_operation = {
        kind = "move",
        payload = payload,
    }
end

---Handle a single file being renamed.
---@param state State
---@param body RenameBody
local function handle_rename(state, body)
    --don't do anything if the name didn't actually change
    if tostring(body.to) == tostring(body.from) then
        return
    end

    local payload = {}
    payload[body.to] = body.from
    -- store the "from" and "to" paths in reverse
    state.undo_operation = {
        kind = "rename",
        -- using the same payload as a bulk rename
        payload = payload,
    }
end

---Handle multiple files being renamed at once.
---@param state State
---@param body BulkRenameBody
local function handle_bulk_rename(state, body)
    -- store the "from" and "to" paths in reverse
    local payload = {}
    for from, to in pairs(body) do
        payload[to] = from
    end
    state.undo_operation = {
        kind = "rename",
        payload = payload,
    }
end

---Handle files being trashed.
---@param state State
---@param body TrashBody
local function handle_trash(state, body)
    -- store the trashed paths
    state.undo_operation = {
        kind = "restore",
        payload = body.urls,
    }
end

---Handle files being copied.
---@param state State
---@param body CopyBody
---@param use_trash boolean
local function handle_copy(state, body, use_trash)
    -- discard the sources, store the destinations
    local destinations = {}
    for _, item in ipairs(body.items) do
        destinations[#destinations + 1] = item.to
    end

    state.undo_operation = {
        kind = use_trash and "trash" or "delete",
        payload = destinations,
    }
end

---Handle a single file being created.
---@param state State
---@param body CreateBody
---@param use_trash boolean
local function handle_create(state, body, use_trash)
    state.undo_operation = {
        kind = use_trash and "trash" or "delete",
        payload = { body.url },
    }
end

---Handle multiple files being created.
---@param state State
---@param body BulkCreateBody
---@param use_trash boolean
local function handle_bulk_create(state, body, use_trash)
    state.undo_operation = {
        kind = use_trash and "trash" or "delete",
        payload = body.urls,
    }
end

---Handle files being symlinked.
---@param state State
---@param body SymlinkBody
local function handle_symlink(state, body)
    local payload = {}
    for _, item in ipairs(body.items) do
        payload[item.link] = item.target
    end
    state.undo_operation = {
        kind = "delete_symlinks",
        payload = payload,
    }
end

---Handle files being hardlinked.
---@param state State
---@param body HardlinkBody
local function handle_hardlink(state, body)
    local payload = {}
    for _, item in ipairs(body.items) do
        payload[item.link] = item.original
    end
    state.undo_operation = {
        kind = "delete_hardlinks",
        payload = payload,
    }
end


---Create the config, overriding any options provided.
---@param opts Options
---@return Config
local function create_config(opts)
    ---Merge the `config_table` with the `opts_table`.
    ---@param config_table table
    ---@param opts_table table
    ---@return string? error
    local function merge_config(config_table, opts_table)
        for key, opts_value in pairs(opts_table) do
            local config_value = config_table[key]
            if config_value == nil then
                return "Unknown config option: " .. key
            end

            local opts_value_type = type(opts_value)
            local config_value_type = type(config_value)

            if opts_value_type == "table" then
                if config_value_type ~= "table" then
                    return "Invalid value for key: " .. key
                end
                merge_config(config_value, opts_value)
            else
                if config_value_type ~= opts_value_type then
                    return "Invalid value for key: " .. key
                end
                config_table[key] = opts_value
            end
        end
    end

    ---@type Config
    local config = {
        notify = true,
        prompt_delete = true,
        shorten_home = false,
        use_trash = true,
        operations = {
            move = true,
            rename = true,
            bulk_rename = true,
            trash = true,
            copy = true,
            create = true,
            bulk_create = true,
            symlink = true,
            hardlink = true,
        },
    }

    merge_config(config, opts)

    return config
end

---Setup.
---@param state State
---@param opts Options?
local function setup(state, opts)
    state.undo_operation = nil

    state.config = create_config(opts or {})
    local oper_config = state.config.operations
    local use_trash = state.config.use_trash

    -- handle file moves (i.e. cut/paste)
    if oper_config.move then
        if state.config.operations.move then
            ps.sub("move", function(body)
                ---@cast body MoveBody
                handle_move(state, body)
            end)
        end
    end

    -- handle single-file renames
    if oper_config.rename then
        ps.sub("rename", function(body)
            ---@cast body RenameBody
            handle_rename(state, body)
        end)
    end

    -- handle multi-file renames
    if oper_config.bulk_rename then
        ps.sub("bulk-rename", function(body)
            ---@cast body BulkRenameBody
            handle_bulk_rename(state, body)
        end)
    end

    -- handle files being sent to the trash
    if oper_config.trash then
        ps.sub("trash", function(body)
            ---@cast body TrashBody
            handle_trash(state, body)
        end)
    end

    -- handle files being copied
    if oper_config.copy then
        ps.sub("duplicate", function(body)
            ---@cast body CopyBody
            handle_copy(state, body, use_trash)
        end)
    end

    --handle single-file creation
    if oper_config.create then
        ps.sub("create", function(body)
            ---@cast body CreateBody
            handle_create(state, body, use_trash)
        end)
    end

    --handle multi-file creation
    if oper_config.create then
        ps.sub("bulk-create", function(body)
            ---@cast body BulkCreateBody
            handle_bulk_create(state, body, use_trash)
        end)
    end

    if oper_config.symlink then
        ps.sub("symlink", function(body)
            ---@cast body SymlinkBody
            handle_symlink(state, body)
        end)
    end

    if oper_config.hardlink then
        ps.sub("hardlink", function(body)
            ---@cast body HardlinkBody
            handle_hardlink(state, body)
        end)
    end
end

return {
    setup = setup,
    entry = function(_self, _job)
        local undo_operation = get_undo_operation()
        ---@cast undo_operation Operation

        if undo_operation == nil then
            return
        end

        local config = get_config()

        local ran, err = run_operation(undo_operation, config)
        if err then
            utils.notify_err(err)
        end
        -- if the operation did not run, put it back on the stack
        if err ~= nil or not ran then
            set_undo_operation(undo_operation)
        end
    end,
}
