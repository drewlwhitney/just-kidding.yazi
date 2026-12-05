-- you can use this to write an UNDO plugin

local utils = require(".utils")
local handlers = require(".handlers")
local operations = require(".operations")
local inverse = require(".inverse")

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

---Get the top redo operation. TODO: replace with `pop_redo_operation()`
local get_redo_operation = ya.sync(function(state)
    local op = state.redo_operation
    --- reset the operation
    state.redo_operation = nil
    return op
end)

---Set the redo operation. TODO: replace with `push_redo_operation()`
local set_redo_operation = ya.sync(function(state, redo_operation)
    state.redo_operation = redo_operation
end)

---Get the config.
---@return Config
local get_config = ya.sync(function(state)
    return state.config
end)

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
            delete = true,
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
        ps.sub("move", function(body)
            ---@cast body MoveBody
            handlers.handle_move(state, body)
            -- NOTE: if you switch to a stack-based system, make sure you clear the whole stack here
            set_redo_operation(nil)
        end)
    end

    -- handle single-file renames
    if oper_config.rename then
        ps.sub("rename", function(body)
            ---@cast body RenameBody
            handlers.handle_rename(state, body)
            set_redo_operation(nil)
        end)
    end

    -- handle multi-file renames
    if oper_config.bulk_rename then
        ps.sub("bulk-rename", function(body)
            ---@cast body BulkRenameBody
            handlers.handle_bulk_rename(state, body)
            set_redo_operation(nil)
        end)
    end

    -- handle files being sent to the trash
    if oper_config.trash then
        ps.sub("trash", function(body)
            ---@cast body TrashBody
            handlers.handle_trash(state, body)
            set_redo_operation(nil)
        end)
    end

    -- handle files being copied
    if oper_config.copy then
        ps.sub("duplicate", function(body)
            ---@cast body CopyBody
            handlers.handle_copy(state, body, use_trash)
            set_redo_operation(nil)
        end)
    end

    --handle single-file creation
    if oper_config.create then
        ps.sub("create", function(body)
            ---@cast body CreateBody
            handlers.handle_create(state, body, use_trash)
            set_redo_operation(nil)
        end)
    end

    --handle multi-file creation
    if oper_config.create then
        ps.sub("bulk-create", function(body)
            ---@cast body BulkCreateBody
            handlers.handle_bulk_create(state, body, use_trash)
            set_redo_operation(nil)
        end)
    end

    if oper_config.symlink then
        ps.sub("symlink", function(body)
            ---@cast body SymlinkBody
            handlers.handle_symlink(state, body)
            set_redo_operation(nil)
        end)
    end

    if oper_config.hardlink then
        ps.sub("hardlink", function(body)
            ---@cast body HardlinkBody
            handlers.handle_hardlink(state, body)
            set_redo_operation(nil)
        end)
    end

    if oper_config.delete then
        -- all this does is reset the redo history on permanent deletes
        ps.sub("delete", function(_)
            set_redo_operation(nil)
        end)
    end
end

return {
    setup = setup,
    entry = function(_self, job)
        local args = job.args or {}
        if not args.redo then -- undo
            local undo_operation = get_undo_operation()
            ---@cast undo_operation Operation the function returns the correct type

            if undo_operation == nil then
                return
            end

            local config = get_config()

            local ran, err = operations.run_operation(undo_operation, config)
            if err then
                utils.notify_err(err)
            end
            if err ~= nil or not ran then
                -- if the operation did not run, put it back on the stack
                set_undo_operation(undo_operation)
            else
                -- otherwise, the operation ran, so put it on the redo stack
                set_redo_operation(inverse.invert_operation(undo_operation))
            end
        else -- redo
            local redo_operation = get_redo_operation()
            ---@cast redo_operation Operation the function returns the correct type

            if redo_operation == nil then
                return
            end

            local config = get_config()

            local ran, err = operations.run_operation(redo_operation, config)
            if err then
                utils.notify_err(err)
            end
            if err ~= nil or not ran then
                -- if the operation did not run, put it back on the stack
                set_redo_operation(redo_operation)
            else
                -- otherwise, the operation ran, so put it on the redo stack
                set_undo_operation(inverse.invert_operation(redo_operation))
            end
        end
    end,
}
