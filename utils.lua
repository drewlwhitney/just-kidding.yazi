-- Utility functions for the plugin

local M = {}

---Show a notification.
---@param title string
---@param content string
function M.notify(title, content)
    ya.notify({
        title = title,
        content = content,
        timeout = 4.0,
        level = "info",
    })
end

---Show an error notification.
---@param message string
function M.notify_err(message)
    ya.notify({
        title = "just-kidding Error",
        content = message,
        timeout = 4.0,
        level = "error",
    })
end

---Get the keys of a table.
---@generic K
---@generic V
---@param tab table<K, V>
---@return K[]
function M.keys(tab)
    local out = {}
    for key, _ in pairs(tab) do
        out[#out + 1] = key
    end
    return out
end

---Get the values of a table.
---@generic K
---@generic V
---@param tab table<K, V>
---@return V[]
function M.values(tab)
    local out = {}
    for _, value in pairs(tab) do
        out[#out + 1] = value
    end
    return out
end

---Replace `/home/[USER]` with `~`.
---@param path string
function M.shorten_home(path)
    local homedir = os.getenv("HOME")
    if homedir == nil then
        return path
    end

    return string.gsub(path, homedir, '~', 1)
end

-- for debugging only
function M.dump(o)
    if type(o) == 'table' then
        local s = '{ '
        for k, v in pairs(o) do
            local foo = ""
            if type(k) ~= 'number' then foo = '"' .. foo .. '"' end
            s = s .. '[' .. foo .. '] = ' .. M.dump(v) .. ','
        end
        return s .. '} '
    else
        return tostring(o)
    end
end

---Ensure none of the paths exist. If any do, return the first one.
---@param paths Url[]
---@return Url?
local function ensure_none_exist(paths)
    for _, path in ipairs(paths) do
        local stat, _ = fs.lstat(path)
        -- this indicates the file exists
        if stat ~= nil then
            return path
        end
    end
end

---Format a path map as a newline-separated string.
---@param path_map PathMap
---@param should_shorten_home boolean
---@return string
function M.path_map_to_string(path_map, should_shorten_home)
    local content = ""
    for from, to in pairs(path_map) do
        local from_string = tostring(from)
        local to_string = tostring(to)
        if should_shorten_home then
            from_string = M.shorten_home(from_string)
            to_string = M.shorten_home(to_string)
        end
        content = content .. string.format("%s => %s\n", from_string, to_string)
    end
    return content
end

---Format a list of paths (`Url`s) as a newline-separated string.
---@param paths Url[]
---@param should_shorten_home boolean
---@return string
function M.paths_to_string(paths, should_shorten_home)
    local content = ""
    for _, path in ipairs(paths) do
        local path_string = tostring(path)
        if should_shorten_home then
            path_string = M.shorten_home(path_string)
        end
        content = content .. path_string .. "\n"
    end
    return content
end

---Format a list of paths (`Url`s) as a list of `Line`s.
---@param paths Url[]
---@param should_shorten_home boolean
---@return ui.Line[]
function M.format_path_list(paths, should_shorten_home)
    local lines = {}
    for _, path in ipairs(paths) do
        local path_string = tostring(path)
        if should_shorten_home then
            path_string = M.shorten_home(path_string)
        end
        lines[#lines + 1] = ui.Line(path_string):align(ui.Align.LEFT)
    end
    return lines
end

---Restore a list of files from the trash. Restores the most recent entries.
---@param paths Url[]
---@return string? error
function M.restore_from_trash(paths)
    local trash_entries, list_err = fs.trash.list() -- top level of the trash
    if list_err then
        return tostring(list_err)
    end

    -- have to extract the `ctime` because `table.sort` doesn't play well with `TrashEntry:stat()`
    local trash_items = {}
    for _, entry in ipairs(trash_entries) do
        trash_items[#trash_items + 1] = { trash_entry = entry, ctime = entry:stat().ctime }
    end

    -- sort by most-recently-trashed
    -- NOTE: this only works if the files have not been modified while
    -- in the trash bin
    table.sort(trash_items, function(first, second)
        return first.ctime > second.ctime
    end)

    local entries_to_restore = {}

    for _, path in ipairs(paths) do
        for _, item in ipairs(trash_items) do
            local entry = item.trash_entry
            if tostring(entry.original) == tostring(path) then
                entries_to_restore[#entries_to_restore + 1] = entry
                break
            end
        end
    end

    local _, restore_err = fs.trash.restore(entries_to_restore)
    if restore_err then
        return tostring(restore_err)
    end
end

---Send files to the trash (currently uses `trash-cli`).
---@param paths Url[]
---@return string? error
function M.send_to_trash(paths)
    for _, path in ipairs(paths) do
        -- mainly based on https://github.com/sxyazi/yazi/pull/4521
        local stat, stat_err = fs.lstat(path)
        if stat_err then
            return tostring(stat_err)
        end
        local to = fs.prepare(Url("trash:///@//" .. path.name), { from = path, stat = stat })
        local _, move_err = fs.move(path, to)
        if move_err then
            return tostring(move_err)
        end
    end
end

---Move (or rename) files in the map.
---@param path_map PathMap
---@return string? error
function M.move_paths(path_map)
    local existing_path = ensure_none_exist(M.values(path_map))
    if existing_path ~= nil then
        return "Path exists: " .. tostring(existing_path)
    end

    for from, to in pairs(path_map) do
        local _, err = fs.move(from, to)
        if err then
            return tostring(err)
        end
    end
end

---Permanently delete files/folders.
---@param paths Url[]
---@return string? error
function M.delete_paths(paths)
    for _, path in pairs(paths) do
        local stat, stat_err = fs.lstat(path)
        if stat_err then
            return tostring(stat_err)
        end

        ---@cast stat Stat already checked the error

        local _, remove_err = (stat.is_dir and fs.remove_dir or fs.remove_file)(path)
        if remove_err then
            return tostring(remove_err)
        end
    end
end

---Symlink the keys to point to the values in the path map.
---@param path_map PathMap
---@return string? error
function M.symlink_paths(path_map)
    local existing_path = ensure_none_exist(M.keys(path_map))
    if existing_path ~= nil then
        return "Path exists: " .. tostring(existing_path)
    end

    for link, target in pairs(path_map) do
        local stat, stat_err = fs.lstat(target)
        if stat_err then
            return tostring(stat_err)
        end

        ---@cast stat Stat already checked the error

        local _, symlink_err = (stat.is_dir and fs.symlink_dir or fs.symlink_file)(
            link,
            tostring(target) -- this must be a `string`, not a `Url`
        )
        if symlink_err then
            return tostring(symlink_err)
        end
    end
end

---Hardlink the keys to point to the values in the path map.
---@param path_map PathMap
function M.hardlink_paths(path_map)
    for link, original in pairs(path_map) do
        local _, err = fs.hardlink(original, link)
        if err then
            return tostring(err)
        end
    end
end

return M
