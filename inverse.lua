--- Functions for inverting operations (for redo functionality).

local M = {}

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
    ---@return Operation
    restore = function(original)
        return {
            kind = "trash",
            payload = original.payload,
        }
    end,

    ---"Invert" a `delete` operation (this returns `nil`); you cannot undo a `delete` operation.
    ---@return nil
    delete = function(_)
        -- cannot undo delete operation
        return nil
    end,

    ---Invert a `trash` operation.
    ---@param original Operation
    ---@return Operation operation
    trash = function(original)
        return {
            kind = "restore",
            payload = original.payload,
        }
    end,

    ---Invert a `symlink` operation.
    ---@param original Operation
    ---@return Operation operation
    symlink = function(original)
        return {
            kind = "delete_symlinks",
            payload = original.payload,
        }
    end,

    ---Invert a `hardlink` operation.
    ---@param original Operation
    ---@return Operation
    hardlink = function(original)
        return {
            kind = "delete_hardlinks",
            payload = original.payload,
        }
    end,

    ---Invert a `delete_symlinks` operation.
    ---@param original Operation
    ---@return Operation
    delete_symlinks = function(original)
        return {
            kind = "symlink",
            payload = original.payload,
        }
    end,

    ---Invert a `delete_hardlinks` operation.
    ---@param original Operation
    ---@return Operation
    delete_hardlinks = function(original)
        return {
            kind = "hardlink",
            payload = original.payload,
        }
    end,
}

---Invert an operation.
---@param original Operation
---@return Operation?
function M.invert_operation(original)
    return inverses[original.kind](original)
end

return M
