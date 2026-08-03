
using TOML
using Base: active_project

"""
    is_in_project(pkg)

Whether `pkg` is the active project itself or a package in its manifest. If
neither, the caller falls back to the General registry.
"""
function is_in_project(pkg)
    project = active_project()
    isfile(project) && get(TOML.parsefile(project), "name", nothing) == pkg ||
        haskey(packages_in_active_manifest(project), pkg)
end

"""
    direct_deps_from_project(project = active_project())

Return a function mapping a package name to its direct dependency names.
A package with a `Project.toml` of its own (`project` itself, and any package
in the manifest with a `path`) is read from there. The rest is read from the
manifest.
"""
direct_deps_from_project(project = active_project()) = begin
    proj = TOML.parsefile(project)
    manifest = Base.project_file_manifest_path(project)
    packages = packages_in_active_manifest(project)
    declared_deps(project_dict) = sort!(collect(keys(get(project_dict, "deps", Dict{String,Any}()))))
    function (pkgname)
        get(proj, "name", nothing) == pkgname && return declared_deps(proj)
        haskey(packages, pkgname) ||
            error("Package `$pkgname` is not in the manifest. Run `Pkg.resolve()`.")
        entries = packages[pkgname]
        length(entries) == 1 ||
            error("Multiple packages named `$pkgname` in the manifest. Not supported.")
        entry = only(entries)
        if haskey(entry, "path")
            # A manifest entry's `path` is relative to the manifest, which for
            # a workspace member sits at the workspace root.
            member = joinpath(dirname(manifest), entry["path"], "Project.toml")
            isfile(member) && return declared_deps(TOML.parsefile(member))
        end
        # A manifest entry lists its `deps` as names, or as a name => uuid
        # table when one of those names belongs to more than one package.
        deps = get(entry, "deps", String[])
        sort(deps isa AbstractDict ? collect(keys(deps)) : deps)
    end
end

"""
    packages_in_active_manifest(project = active_project())

Read and parse the `Manifest.toml` of the given project, and return its
'deps' table (as a dictionary indexed by package names). The name says
"active" because that is the default project.

Every entry in this dictionary is a list. This is for when multiple
packages would share the same name.

# Examples

```jldoctest; filter = r" => .*\$"m
julia> using PkgGraph

julia> packages = PkgGraph.packages_in_active_manifest();

julia> only(packages["PkgGraph"])
Dict{String, Any} with 4 entries:
  "deps"    => ["DefaultApplication", "TOML", "URIs"]
  "uuid"    => "f9c1b9e4-72e8-4a14-ade5-14f45fc35f11"
  "version" => "0.1.0"
  "path"    => "C:\\Users\\tfiers\\.julia\\dev\\PkgGraph"
```
"""
function packages_in_active_manifest(project = active_project())
    isfile(project) || return Dict{String,Any}()
    # `Base.project_file_manifest_path` is internal, but it is what resolves a
    # workspace member to the shared manifest at the workspace root.
    mfile = Base.project_file_manifest_path(project)
    isnothing(mfile) ? Dict{String,Any}() : get(TOML.parsefile(mfile), "deps", Dict{String,Any}())
end
