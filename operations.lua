--- Functions for operations.

local M = {}

local utils = require(".utils")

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
        -- TODO: awaiting https://github.com/sxyazi/yazi/issues/4542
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
function M.run_operation(operation, config)
    local ran, err = operations[operation.kind](operation.payload, config)
    if err then
        return nil, err
    end
    return ran, nil
end

return M
