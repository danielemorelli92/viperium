local _, addon = ...

-- Sorting one large result array in a single frame defeats a sliced scan.
function addon.sortRows(rows, less, cooperative)
    local count, size = #rows, 512
    if not cooperative or count <= size then
        table.sort(rows, less)
        return rows
    end
    for first = 1, count, size do
        local run = {}
        for index = first, math.min(count, first + size - 1) do
            run[#run + 1] = rows[index]
        end
        table.sort(run, less)
        for index, row in ipairs(run) do
            rows[first + index - 1] = row
        end
        if (first - 1) % (2 * size) == size then
            coroutine.yield()
        end
    end
    local source, target, remaining = rows, {}, 4096
    while size < count do
        for first = 1, count, 2 * size do
            local left, right = first, first + size
            local lastLeft, lastRight = right - 1, math.min(count, right + size - 1)
            for index = first, lastRight do
                if left > lastLeft or (right <= lastRight and less(source[right], source[left])) then
                    target[index], right = source[right], right + 1
                else
                    target[index], left = source[left], left + 1
                end
                remaining = remaining - 1
                if remaining == 0 then
                    remaining = 4096
                    coroutine.yield()
                end
            end
        end
        source, target = target, source
        size = size * 2
    end
    return source
end
