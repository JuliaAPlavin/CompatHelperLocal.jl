module CompatHelperLocal
import Pkg
import TOML
using Base: UUID

# update to latest Julia LTS whenever one comes out:
const JULIA_COMPAT_SUGGESTED = "1.10"
# stdlibs are suggested "1", except those with non-1.x versions in Julia LTS;
# _jll stdlibs get no suggestion at all
const STDLIB_COMPAT_SUGGESTED = Dict("SHA" => "0.7, 1", "LibCURL" => "0.6, 1")

"""
A single `[deps]`/`[weakdeps]` entry (or `julia`) of a project, together with its `[compat]` and the latest registered version.
`kind` is `:julia`, `:stdlib`, or `:package`. `latest` is `nothing` for julia, stdlibs, and packages not found in registries.
"""
struct DepCompat
    name::String
    kind::Symbol
    compat::Union{String, Nothing}
    latest::Union{VersionNumber, Nothing}
end

# Pkg in Julia 1.10 has registry_info(entry), newer versions have registry_info(reg, entry)
registry_info(reg, entry) = applicable(Pkg.Registry.registry_info, reg, entry) ? Pkg.Registry.registry_info(reg, entry) : Pkg.Registry.registry_info(entry)

function latest_registered_version(uuid::UUID)
    versions = mapreduce(vcat, Pkg.Registry.reachable_registries(); init=VersionNumber[]) do reg
        entry = get(reg, uuid, nothing)
        isnothing(entry) && return VersionNumber[]
        return [v for (v, vinfo) in registry_info(reg, entry).version_info if !vinfo.yanked]
    end
    return isempty(versions) ? nothing : maximum(versions)
end

const PROJECT_FILE_NAMES = ("JuliaProject.toml", "Project.toml")
function project_file(dir)
    i = findfirst(n -> isfile(joinpath(dir, n)), PROJECT_FILE_NAMES)
    return isnothing(i) ? nothing : joinpath(dir, PROJECT_FILE_NAMES[i])
end

"""
    project_compats(project_file) -> Vector{DepCompat}

All `[deps]`, `[weakdeps]`, and `julia` entries of the project, sorted by name with `julia` last.
"""
function project_compats(project_file)
    proj = TOML.parsefile(project_file)
    compat = get(proj, "compat", Dict{String, Any}())
    deps = [collect(get(proj, "deps", Dict{String, Any}())); collect(get(proj, "weakdeps", Dict{String, Any}()))]
    entries = map(deps) do (name, uuid_str)
        uuid = UUID(uuid_str)
        is_stdlib = Pkg.Types.is_stdlib(uuid)
        DepCompat(name, is_stdlib ? :stdlib : :package, get(compat, name, nothing), is_stdlib ? nothing : latest_registered_version(uuid))
    end
    push!(entries, DepCompat("julia", :julia, get(compat, "julia", nothing), nothing))
    return sort(entries, by=d -> (d.name == "julia", d.name))
end

"""
    status(d::DepCompat)

One of `:ok`, `:missing`, `:outdated`, `:notfound`.
For julia and stdlibs, any existing `[compat]` is considered ok.
"""
function status(d::DepCompat)
    d.kind == :package && isnothing(d.latest) && return :notfound
    isnothing(d.compat) && return :missing
    d.kind == :package && d.latest ∉ Pkg.Versions.semver_spec(d.compat) && return :outdated
    return :ok
end

new_compat(d::DepCompat) = new_compat(Val(d.kind), d)
new_compat(::Val{:julia}, d) = JULIA_COMPAT_SUGGESTED
new_compat(::Val{:stdlib}, d) = endswith(d.name, "_jll") ? nothing : get(STDLIB_COMPAT_SUGGESTED, d.name, "1")
new_compat(::Val{:package}, d) = string(Base.thispatch(d.latest))

"""
    suggested_compat(d::DepCompat) -> Union{String, Nothing}

Suggested `[compat]` value: the existing one if ok, otherwise a new or extended one. `nothing` if there is nothing to suggest.
"""
function suggested_compat(d::DepCompat)
    s = status(d)
    s == :missing && return new_compat(d)
    s == :outdated && return "$(d.compat), $(new_compat(d))"
    return d.compat
end

issue_message(d::DepCompat) = issue_message(d, Val(status(d)))
issue_message(d, ::Val{:missing}) = ("[compat] missing", (; d.name))
issue_message(d, ::Val{:outdated}) = ("[compat] outdated", (; d.name, d.compat, d.latest))
issue_message(d, ::Val{:notfound}) = ("package in [deps] but not found in registries", (; d.name))

const ISSUE_ORDER = (:missing, :outdated, :notfound)
issues(entries) = sort(filter(d -> status(d) != :ok, entries), by=d -> (findfirst(==(status(d)), ISSUE_ORDER), d.name))

function compat_block(entries)
    lines = map(filter(d -> !isnothing(suggested_compat(d)), entries)) do d
        "$(d.name) = \"$(suggested_compat(d))\""
    end
    return join(["[compat]"; lines], "\n") * "\n"
end

function report(entries, project_file, title; quiet)
    ds = issues(entries)
    isempty(ds) && return true
    quiet && return false
    @warn title project=project_file
    for d in ds
        msg, args = issue_message(d)
        @info msg args...
    end
    println()
    println("Suggested content:")
    println(compat_block(entries))
    println()
    return false
end

"""
    check(pkg_dir::AbstractString; quiet=false)

Check [compat] entries for package in `pkg_dir`.
Checks both main Project.toml and test/Project.toml (if present).
For test dependencies, only recommends compats for packages not in main Project.toml (nor the package itself).
Reports issues and returns whether checks pass.
"""
function check(pkg_dir::AbstractString; quiet=false)
    main_file = project_file(pkg_dir)
    if isnothing(main_file)
        @warn "No Project.toml found in $pkg_dir"
        return false
    end
    main = project_compats(main_file)
    main_ok = report(main, main_file, "Issues with project's [compat]"; quiet)

    test_file = project_file(joinpath(pkg_dir, "test"))
    isnothing(test_file) && return main_ok
    # the package itself can be a test dependency, e.g. via [sources]
    main_names = Set([map(d -> d.name, main); get(TOML.parsefile(main_file), "name", nothing)])
    test = filter(d -> d.name ∉ main_names, project_compats(test_file))
    test_ok = report(test, test_file, "Issues with test project's [compat]"; quiet)
    return main_ok && test_ok
end

"""
    check(m::Module; kwargs...)

Check [compat] entries for package that contains module `m`.
Checks both main Project.toml and test/Project.toml (if present).
For test dependencies, only recommends compats for packages not in main Project.toml.
Reports issues and returns whether checks pass.
"""
check(m::Module; kwargs...) = check(pkgdir(m); kwargs...)

"""
    package_root(path)

Directory of the nearest project file with a `uuid` (that is, a package) at or above `path`.
"""
function package_root(path::AbstractString)
    dir = isdir(path) ? abspath(path) : dirname(abspath(path))
    while true
        f = project_file(dir)
        !isnothing(f) && haskey(TOML.parsefile(f), "uuid") && return dir
        parent = dirname(dir)
        parent == dir && error("No package Project.toml (with uuid) found at or above $path")
        dir = parent
    end
end

"""
    @check(args...)

Check [compat] entries for current package.
Checks both main Project.toml and test/Project.toml (if present).
For test dependencies, only recommends compats for packages not in main Project.toml.
Reports issues and returns whether checks pass.
Can be called from any file within the package, including its tests.
"""
macro check(args...)
    dir = package_root(String(__source__.file))
    :(check($dir; $(esc.(args)...)))
end

end
