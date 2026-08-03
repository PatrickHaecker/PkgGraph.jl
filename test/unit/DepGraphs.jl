
using PkgGraph.DepGraphs
using Test

@testset "DepGraph" begin

    @test depgraph("TOML") == [
        "TOML" => "Dates",
        "Dates" => "Printf",
        "Printf" => "Unicode"
    ]

    if VERSION ≥ v"1.8"  # Julia v1.7 does not support error string matching
        @test_throws(
            "Package `DinnaeExist` not found",
            depgraph("DinnaeExist")
        )
    end

    @testset "jll & stdlib exclusion" begin

        using PkgGraph: is_jll, is_in_stdlib, should_be_included

        @test !is_jll("TOML")
        @test  is_in_stdlib("TOML")
        @test !is_jll("Graphs")
        @test !is_in_stdlib("Graphs")
        @test  is_jll("LibUV_jll")
        @test  is_in_stdlib("LibUV_jll")

        @test  should_be_included("LibUV_jll")
        @test !should_be_included("LibUV_jll", include_stdlib = false)
        @test !should_be_included("LibUV_jll", include_jll = false)
        @test !should_be_included("TOML", include_stdlib = false)
        @test  should_be_included("TOML", include_jll = false)

        # User might run with proj `test` active (`] test`), or project `PkgGraph` (`include("..")`)
        # The latter does not have Graphs in its manifest; so it comes from registry, and there
        # deps have different order (also on julia 1.6 there's no registry querying).
        # Heeence, why `../standalone` exists.

        using Pkg
        deps = Pkg.dependencies()
        @assert "Graphs" in [dep.name for dep in values(deps)] "Please use [activate_standalone.jl]"
        # The full transitive tree drifts with registry versions (e.g. `Compat`
        # comes and goes; `StaticArrays` gained `PrecompileTools`). So assert the
        # stable core edges of Graphs.jl, plus that no jll/stdlib slips through.
        graph = depgraph("Graphs"; jll = false, stdlib = false)
        pkgs = unique!(reduce(vcat, [[a, b] for (a, b) in graph]))
        @test !any(is_jll, pkgs)
        @test !any(is_in_stdlib, pkgs)
        for edge in [
            "Graphs"         => "ArnoldiMethod"
            "ArnoldiMethod"  => "StaticArrays"
            "StaticArrays"   => "StaticArraysCore"
            "Graphs"         => "DataStructures"
            "DataStructures" => "OrderedCollections"
            "Graphs"         => "Inflate"
            "Graphs"         => "SimpleTraits"
            "SimpleTraits"   => "MacroTools"
        ]
            @test edge in graph
        end
    end


    if VERSION ≥ v"1.12"  # Workspaces were introduced in Julia 1.12
        @testset "Workspace" begin

            # A workspace member has no Manifest.toml of its own. The shared
            # manifest, at the workspace root, is the one to read.
            root = mktempdir()
            previous_project = Base.active_project()
            try
                Pkg.generate(joinpath(root, "Alpha"), io = devnull)
                Pkg.generate(joinpath(root, "Beta"), io = devnull)
                Pkg.generate(joinpath(root, "Gamma"), io = devnull)
                write(joinpath(root, "Project.toml"), """
                    [workspace]
                    projects = ["Alpha", "Beta", "Gamma"]
                    """)
                Pkg.activate(joinpath(root, "Alpha"), io = devnull)
                Pkg.develop(path = joinpath(root, "Beta"), io = devnull)
                # Adding Gamma to Beta leaves Beta's manifest entry without it,
                # so Beta's own Project.toml has to be read.
                Pkg.activate(joinpath(root, "Beta"), io = devnull)
                Pkg.develop(path = joinpath(root, "Gamma"), io = devnull)
                Pkg.activate(joinpath(root, "Alpha"), io = devnull)

                @test !isfile(joinpath(root, "Alpha", "Manifest.toml"))
                @test depgraph("Alpha") == ["Alpha" => "Beta", "Beta" => "Gamma"]
            finally
                Base.set_active_project(previous_project)
            end
        end
    end


    @testset "Graphs.jl export" begin

        edges = depgraph("Test")
        nt = as_graphsjl_input(edges)
        @test nt.vertices          == vertices(edges)
        @test nt.indexof("Base64") == node_index(edges)("Base64")
        @test nt.adjacency_matrix  == adjacency_matrix(edges)
    end
end
