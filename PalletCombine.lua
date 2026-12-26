-- Pallet Combine: combines part-full pallets held in object storage.
-- Only the host or server changes storage; the game syncs the result to players.
PalletCombine = {}

local TAG = "[PalletCombine] "
local EPS = 0.001
local RUN_AT_MINUTE = 30 -- in-game minute, leaves time for hourly distribution first
local capacityCache = {}
local warned = {} -- so each skip reason is logged only once

local function log(text)
    print(TAG .. text)
end

-- Turn a value into a stable string, so only truly identical pallet types group.
local function serialize(value)
    if type(value) ~= "table" then return tostring(value) end
    local keys = {}
    for k in pairs(value) do table.insert(keys, k) end
    table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
    local parts = {}
    for _, k in ipairs(keys) do
        table.insert(parts, tostring(k) .. "=" .. serialize(value[k]))
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function groupKey(attributes)
    local copy = {}
    for k, v in pairs(attributes) do
        if k ~= "fillLevel" then copy[k] = v end
    end
    return serialize(copy)
end

-- Capacity comes from the pallet's own XML, so mod pallets work too.
local function warnOnce(text)
    if not warned[text] then
        warned[text] = true
        log(text)
    end
end

local function getCapacity(attributes)
    local config = attributes.configurations ~= nil and attributes.configurations.fillUnit or 1
    local cacheKey = attributes.configFileName .. "|" .. tostring(config)
    if capacityCache[cacheKey] == nil then
        local capacity = false
        local xml = XMLFile.load("palletCombinePallet", attributes.configFileName)
        if xml ~= nil then
            local key = string.format("vehicle.fillUnit.fillUnitConfigurations.fillUnitConfiguration(%d).fillUnits.fillUnit(0)#capacity", config - 1)
            capacity = xml:getFloat(key) or false
            xml:delete()
        end
        capacityCache[cacheKey] = capacity
    end
    return capacityCache[cacheKey] or nil
end

local function describe(attributes)
    local file = attributes.configFileName:match("([^/\\]+)%.xml$") or attributes.configFileName
    local fillName = g_fillTypeManager:getFillTypeNameByIndex(attributes.fillType)
    return tostring(fillName) .. " (" .. file .. ", farm " .. tostring(attributes.ownerFarmId) .. ")"
end

local function buildGroups(stored)
    local groups, order = {}, {}
    for _, object in ipairs(stored) do
        local a = object.palletAttributes -- bales have none, so they are ignored
        if a ~= nil and type(a.configFileName) == "string" and type(a.fillLevel) == "number" and a.fillLevel > 0 then
            local key = groupKey(a)
            if groups[key] == nil then
                groups[key] = {}
                table.insert(order, key)
            end
            table.insert(groups[key], object)
        end
    end
    return groups, order
end

-- Merges the part pallets of one group. Returns true if anything changed.
local function poolGroup(group, toRemove, storageName)
    local a = group[1].palletAttributes
    local capacity = getCapacity(a)
    if capacity == nil or capacity <= 0 then
        warnOnce("Skipped " .. describe(a) .. ": could not read capacity")
        return false
    end

    local partials, total = {}, 0
    for _, object in ipairs(group) do
        local level = object.palletAttributes.fillLevel
        if level > capacity + EPS then
            warnOnce("Skipped " .. describe(a) .. ": a pallet holds more than the capacity read from its file")
            return false
        end
        if level < capacity - EPS then
            table.insert(partials, object)
            total = total + level
        end
    end
    if #partials < 2 then return false end

    local needed = math.max(1, math.ceil(total / capacity - 0.000001))
    local remaining = total
    for i, object in ipairs(partials) do
        if i <= needed then
            local level = math.min(capacity, remaining)
            object.palletAttributes.fillLevel = level
            remaining = remaining - level
        else
            toRemove[object] = true
        end
    end
    log(string.format("%s: %s, %d part pallets -> %d (total %.1f)",
        storageName, describe(a), #partials, needed, total))
    return true
end

local function poolStorage(placeable)
    local spec = placeable.spec_objectStorage
    if spec.objectSpawn.isActive then return end -- pallets are being taken out

    local storageName = tostring(placeable:getName())
    local groups, order = buildGroups(spec.storedObjects)
    local toRemove, changed = {}, false
    for _, key in ipairs(order) do
        if poolGroup(groups[key], toRemove, storageName) then
            changed = true
        end
    end
    if not changed then return end

    for i = #spec.storedObjects, 1, -1 do
        local object = spec.storedObjects[i]
        if toRemove[object] then
            table.remove(spec.storedObjects, i)
            object:delete()
        end
    end
    spec.numStoredObjects = #spec.storedObjects
    placeable:setObjectStorageObjectInfosDirty() -- refreshes the menu and syncs players
end

function PalletCombine:run()
    local mission = g_currentMission
    if mission == nil or not mission:getIsServer() then return end
    for _, placeable in ipairs(mission.placeableSystem.placeables) do
        if placeable.spec_objectStorage ~= nil then
            poolStorage(placeable)
        end
    end
end

-- Run once per in-game hour, at or after RUN_AT_MINUTE.
function PalletCombine:onMinuteChanged()
    local env = g_currentMission.environment
    if env.currentMinute < RUN_AT_MINUTE then return end
    local hourKey = tostring(env.currentMonotonicDay) .. ":" .. tostring(env.currentHour)
    if hourKey == self.lastRunHour then return end
    self.lastRunHour = hourKey
    self:run()
end

function PalletCombine:loadMap()
    self.lastRunHour = nil
    g_messageCenter:subscribe(MessageType.MINUTE_CHANGED, self.onMinuteChanged, self)
end

function PalletCombine:deleteMap()
    g_messageCenter:unsubscribeAll(self)
end

addModEventListener(PalletCombine)
