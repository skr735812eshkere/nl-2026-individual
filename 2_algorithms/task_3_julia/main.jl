function partition(values, k)
    n = length(values)
    1 <= k <= n || error("Invalid block count")
    dp = fill(Inf, k + 1, n + 1)
    parent = fill(0, k + 1, n + 1)
    dp[1, 1] = 0.0
    for b in 1:k
        for last in b:n
            lo = values[last]
            hi = values[last]
            for first in last:-1:b
                lo = min(lo, values[first])
                hi = max(hi, values[first])
                candidate = dp[b, first] + (hi - lo)
                if candidate < dp[b + 1, last + 1]
                    dp[b + 1, last + 1] = candidate
                    parent[b + 1, last + 1] = first
                end
            end
        end
    end
    blocks = Tuple{Int,Int}[]
    last = n
    for b in k:-1:1
        first = parent[b + 1, last + 1]
        push!(blocks, (first, last))
        last = first - 1
    end
    dp[k + 1, n + 1], reverse(blocks)
end

function main()
    length(ARGS) == 2 || error("Usage: julia main.jl sample.txt blocks")
    values = parse.(Float64, split(read(ARGS[1], String)))
    all(isfinite, values) || error("Invalid measurement")
    k = parse(Int, ARGS[2])
    cost, blocks = partition(values, k)
    println("Minimum: ", cost)
    for (first, last) in blocks
        println(first, "-", last, ": ", join(values[first:last], " "))
    end
end

main()
