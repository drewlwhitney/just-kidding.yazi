--- Functions for handling DDS events.

local M = {}

---Handle files being moved (i.e. cut/paste).
---@param state State
---@param body MoveBody
function M.handle_move(state, body)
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
function M.handle_rename(state, body)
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
function M.handle_bulk_rename(state, body)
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
function M.handle_trash(state, body)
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
function M.handle_copy(state, body, use_trash)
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
function M.handle_create(state, body, use_trash)
    state.undo_operation = {
        kind = use_trash and "trash" or "delete",
        payload = { body.url },
    }
end

---Handle multiple files being created.
---@param state State
---@param body BulkCreateBody
---@param use_trash boolean
function M.handle_bulk_create(state, body, use_trash)
    state.undo_operation = {
        kind = use_trash and "trash" or "delete",
        payload = body.urls,
    }
end

---Handle files being symlinked.
---@param state State
---@param body SymlinkBody
function M.handle_symlink(state, body)
    local payload = {}
    for _, item in ipairs(body.items) do
        payload[item.link] = Url(item.target)
    end
    state.undo_operation = {
        kind = "delete_symlinks",
        payload = payload,
    }
end

---Handle files being hardlinked.
---@param state State
---@param body HardlinkBody
function M.handle_hardlink(state, body)
    local payload = {}
    for _, item in ipairs(body.items) do
        payload[item.link] = item.original
    end
    state.undo_operation = {
        kind = "delete_hardlinks",
        payload = payload,
    }
end

return M
