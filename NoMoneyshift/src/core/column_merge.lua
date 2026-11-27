-- app/NoMoneyshift/src/core/column_merge.lua
-- Point merging for a PedalTrace series when samples are closer than a
-- pixel: consecutive samples are grouped so a group spans at most one pixel,
-- and only each group's lowest and highest samples are kept, in the order
-- they happened, so a line drawn through the points keeps every spike while
-- the point count stays at most two per pixel however long the history is.
--
-- Stable while scrolling: groups are cut by absolute sample number
-- (trace.total), not screen position, so a group holds the same samples
-- every frame; kept points stay at their sample's exact x. With samples a
-- pixel or more apart nothing is merged.

local ColumnMerge = {}

local floor = math.floor

--- Creates the reusable output.
-- @return table Points: x[1..n], v[1..n] (value), n
function ColumnMerge.new()
    return { x = {}, v = {}, n = 0 }
end

-- Context of the current build (no closures or tables per call).
local out, right, stepX, count = nil, 0, 1, 0

local function addPoint(k, v)
    local n = out.n + 1
    out.x[n], out.v[n] = right - (count - k) * stepX, v
    out.n = n
end

local function flush(lo, hi, loK, hiK)
    if loK == hiK then
        addPoint(loK, lo)
    elseif loK < hiK then
        addPoint(loK, lo)
        addPoint(hiK, hi)
    else
        addPoint(hiK, hi)
        addPoint(loK, lo)
    end
end

--- Fills `out` with the merged points of one series, oldest first. Sample k
-- (1 = oldest) sits at x = right - (count - k) * stepX, as the graph draws it.
-- @param into table From ColumnMerge.new (overwritten)
-- @param trace table From PedalTrace.new (count, head, cap, total)
-- @param values table One of the trace's series arrays (e.g. trace.gas)
-- @param rightX number x of the newest sample
-- @param step number Distance between two samples in px
function ColumnMerge.build(into, trace, values, rightX, step)
    out, right, stepX, count = into, rightX, step, trace.count
    out.n = 0
    local cap, base = trace.cap, trace.head - count - 1
    -- Samples per group: as many as fit in one pixel (1 = no merging).
    local per = step > 0 and floor(1 / step) or 1
    if per < 1 then per = 1 end
    local first = trace.total - count
    local group, lo, hi, loK, hiK = nil, 0, 0, 0, 0
    for k = 1, count do
        local v = values[(base + k) % cap + 1]
        local g = floor((first + k - 1) / per)
        if g ~= group then
            if group then flush(lo, hi, loK, hiK) end
            group, lo, hi, loK, hiK = g, v, v, k, k
        elseif v < lo then
            lo, loK = v, k
        elseif v > hi then
            hi, hiK = v, k
        end
    end
    if group then flush(lo, hi, loK, hiK) end
end

return ColumnMerge
