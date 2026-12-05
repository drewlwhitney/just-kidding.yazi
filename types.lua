-- type definitions for the plugin

---@alias PathMap table<Url, Url>

---@class MoveBody
---@field items { from: Url, to: Url }[]

---@class CopyBody
---@field items { from: Url, to: Url }[]

---@class RenameBody
---@field tab integer
---@field from Url
---@field to Url

---@class BulkRenameBody
---@field __len fun(self: self): integer
---@field __pairs fun(self: self): (Url, Url)[] -- I don't think this is quite right (type-wise)

---@class TrashBody
---@field urls Url[]

---@class CreateBody
---@field url Url

---@class BulkCreateBody
---@field urls Url[]

---@class SymlinkBody
---@field items { target: Path, link: Url }[]

---@class HardlinkBody
---@field items { original: Url, link: Url }[]

---@class State
---@field undo_operation Operation?
---@field config Config

---@alias OperationPayload PathMap | Url[]

---@class Operation
---@field payload OperationPayload
---@field kind "move" | "rename" | "restore" | "delete" | "trash" | "symlink" | "delete_symlinks" | "delete_hardlinks"

---@class Config
---@field notify boolean
---@field prompt_delete boolean
---@field shorten_home boolean
---@field use_trash boolean
---@field operations {
---    move: boolean,
---    rename: boolean,
---    bulk_rename: boolean,
---    trash: boolean,
---    copy: boolean,
---    create: boolean,
---    bulk_create: boolean,
---    symlink: boolean,
---    hardlink: boolean,
---    delete: boolean,
---    }

---@class Options
---@field notify boolean?
---@field prompt_delete boolean?
---@field shorten_home boolean?
---@field use_trash boolean?
---@field operations {
---    move: boolean?,
---    rename: boolean?,
---    bulk_rename: boolean?,
---    trash: boolean?,
---    copy: boolean?,
---    create: boolean?,
---    bulk_create: boolean?,
---    symlink: boolean?,
---    hardlink: boolean?,
---    delete: boolean?,
---    }?
