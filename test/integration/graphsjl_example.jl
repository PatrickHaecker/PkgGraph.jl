
"""
NOTE: When updating this script, make sure the distillation in
docs/bg/graphsjl.md is up-to-date too.
"""

using PkgGraph
using Test

println("Loading Graphs")
using Graphs: DiGraph,
              outdegree,
              indegree,
              dijkstra_shortest_paths
println(" … done")
# When running full test suite, `vertices` is still loaded from another
# test file, and we get a "conflict" warning if we just do `using
# Graphs`. Hence this specific list of names.

edges = PkgGraph.depgraph("Test")

packages = PkgGraph.vertices(edges)
node     = PkgGraph.node_index(edges)
A        = PkgGraph.adjacency_matrix(edges)

# Or, more efficiently:
packages, node, A = PkgGraph.as_graphsjl_input(edges)

g = DiGraph(A)

@test outdegree(g, node("Test")) == 4
@test indegree(g, node("Test")) == 0

ds = dijkstra_shortest_paths(g, node("Test"))

io = IOBuffer()
println(io, "Distance from Test to …")
for (i, pkg) in enumerate(packages)
    dist = ds.dists[i]
    print(io, lpad(pkg, maximum(length, packages) + 2))
    println(io, ": ", Int(dist))
end
print(String(take!(io)))  # Shown for reference; the exact tree varies by Julia version.

# `Test`'s deeper dependencies shift between Julia versions (e.g. `Markdown`
# gained `StyledStrings` and `JuliaSyntaxHighlighting`). So check the distances
# of the packages whose place in the tree is stable.
dist = Dict(zip(packages, Int.(ds.dists)))
@test dist["Test"]             == 0
@test dist["InteractiveUtils"] == 1
@test dist["Logging"]          == 1
@test dist["Random"]           == 1
@test dist["Serialization"]    == 1
@test dist["Markdown"]         == 2
@test dist["SHA"]              == 2
@test dist["Base64"]           == 3
