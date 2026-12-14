module CompatHelperLocal
import Pkg
import TOML
using Base: UUID

# update to latest Julia LTS whenever one comes out:
const JULIA_COMPAT_SUGGESTED = "1.10"
# stdlibs are suggested "1", except those with non-1.x versions in Julia LTS;
# _jll stdlibs get no suggestion at all
const STDLIB_COMPAT_SUGGESTED = Dict("SHA" => "0.7, 1", "LibCURL" => "0.6, 1")
# stdlibs in Julia LTS: treated as stdlibs even on newer Julia versions where they became regular packages (e.g. Statistics)
# update together with JULIA_COMPAT_SUGGESTED: union of keys of Pkg.Types.stdlibs() over all Julia LTS releases
# (e.g. MbedTLS_jll until Julia 1.10.14; OpenSSL_jll and Zstd_jll from Julia 1.10.15)
const LTS_STDLIBS = Set([
    UUID("0dad84c5-d112-42e6-8d28-ef12dabb789f"),  # ArgTools
    UUID("56f22d72-fd6d-98f1-02f0-08ddc0907c33"),  # Artifacts
    UUID("2a0f44e3-6c83-55bd-87e4-b1978d98bd5f"),  # Base64
    UUID("8bf52ea8-c179-5cab-976a-9e18b702a9bc"),  # CRC32c
    UUID("e66e0078-7015-5450-92f7-15fbd957f2ae"),  # CompilerSupportLibraries_jll
    UUID("ade2ca70-3891-5945-98fb-dc099432e06a"),  # Dates
    UUID("8ba89e20-285c-5b6f-9357-94700520ee1b"),  # Distributed
    UUID("f43a241f-c20a-4ad4-852c-f6b1247861c6"),  # Downloads
    UUID("7b1f6079-737a-58dc-b8bc-7a2ca5c1b5ee"),  # FileWatching
    UUID("9fa8497b-333b-5362-9e8d-4d0656e87820"),  # Future
    UUID("781609d7-10c4-51f6-84f2-b8444358ff6d"),  # GMP_jll
    UUID("b77e0a4c-d291-57a0-90e8-8db25a27a240"),  # InteractiveUtils
    UUID("d55e3150-da41-5e91-b323-ecfd1eec6109"),  # LLD_jll
    UUID("47c5dbc3-30ba-59ef-96a6-123e260183d9"),  # LLVMLibUnwind_jll
    UUID("4af54fe1-eca0-43a8-85a7-787d91b784e3"),  # LazyArtifacts
    UUID("b27032c2-a3e7-50c8-80cd-2d36dbcbfd21"),  # LibCURL
    UUID("deac9b47-8bc7-5906-a0fe-35ac56dc84c0"),  # LibCURL_jll
    UUID("76f85450-5226-5b5a-8eaa-529ad045b433"),  # LibGit2
    UUID("e37daf67-58a4-590a-8e99-b0245dd2ffc5"),  # LibGit2_jll
    UUID("29816b5a-b9ab-546f-933c-edad1886dfa8"),  # LibSSH2_jll
    UUID("183b4373-6708-53ba-ad28-60e28bb38547"),  # LibUV_jll
    UUID("745a5e78-f969-53e9-954f-d19f2f74f4e3"),  # LibUnwind_jll
    UUID("8f399da3-3557-5675-b5ff-fb832c97cbdb"),  # Libdl
    UUID("37e2e46d-f89d-539d-b4ee-838fcccc9c8e"),  # LinearAlgebra
    UUID("56ddb016-857b-54e1-b83d-db4d58db5568"),  # Logging
    UUID("3a97d323-0669-5f0c-9066-3539efd106a3"),  # MPFR_jll
    UUID("d6f4376e-aef5-505a-96c1-9c027394607a"),  # Markdown
    UUID("c8ffd9c3-330d-5841-b78e-0817d7145fa1"),  # MbedTLS_jll
    UUID("a63ad114-7e13-5084-954f-fe012c677804"),  # Mmap
    UUID("14a3606d-f60d-562e-9121-12d972cd8159"),  # MozillaCACerts_jll
    UUID("ca575930-c2e3-43a9-ace4-1e988b2c1908"),  # NetworkOptions
    UUID("4536629a-c528-5b80-bd46-f80d51c5b363"),  # OpenBLAS_jll
    UUID("05823500-19ac-5b8b-9628-191a04bc5112"),  # OpenLibm_jll
    UUID("458c3c95-2e84-50aa-8efc-19380b2a3a95"),  # OpenSSL_jll
    UUID("efcefdf7-47ab-520b-bdef-62a2eaa19f15"),  # PCRE2_jll
    UUID("44cfe95a-1eb2-52ea-b672-e2afdf69b78f"),  # Pkg
    UUID("de0858da-6303-5e67-8744-51eddeeeb8d7"),  # Printf
    UUID("9abbd945-dff8-562f-b5e8-e1ebf5ef1b79"),  # Profile
    UUID("3fa0cd96-eef1-5676-8a61-b3b8758bbffb"),  # REPL
    UUID("9a3f8284-a2c9-5f02-9a11-845980a1fd5c"),  # Random
    UUID("ea8e919c-243c-51af-8825-aaa63cd721ce"),  # SHA
    UUID("9e88b42a-f829-5b0c-bbe9-9e923198166b"),  # Serialization
    UUID("1a1011a3-84de-559e-8e89-a11a2f7dc383"),  # SharedArrays
    UUID("6462fe0b-24de-5631-8697-dd941f90decc"),  # Sockets
    UUID("2f01184e-e22b-5df5-ae63-d93ebab69eaf"),  # SparseArrays
    UUID("10745b16-79ce-11e8-11f9-7d13ad32a3b2"),  # Statistics
    UUID("4607b0f0-06f3-5cda-b6b1-a6196a1729e9"),  # SuiteSparse
    UUID("bea87d4a-7f5b-5778-9afe-8cc45184846c"),  # SuiteSparse_jll
    UUID("fa267f1f-6049-4f14-aa54-33bafae1ed76"),  # TOML
    UUID("a4e569a6-e804-4fa4-b0f3-eef7a1d5b13e"),  # Tar
    UUID("8dfed614-e22c-5e08-85e1-65c5234f0b40"),  # Test
    UUID("cf7118a7-6976-5b1a-9a39-7adc72f591a4"),  # UUIDs
    UUID("4ec0a83e-493e-50e2-b9ac-8f72acf5a8f5"),  # Unicode
    UUID("83775a58-1f1d-513f-b197-d71354ab007a"),  # Zlib_jll
    UUID("3161d3a3-bdf6-5164-811a-617609db77b4"),  # Zstd_jll
    UUID("05ff407c-b0c1-5878-9df8-858cc2e60c36"),  # dSFMT_jll
    UUID("8f36deef-c2a5-5394-99ed-8e07531fb29a"),  # libLLVM_jll
    UUID("8e850b90-86db-534c-a0d3-1478176c7d93"),  # libblastrampoline_jll
    UUID("8e850ede-7688-5339-a07c-302acd2aaf8d"),  # nghttp2_jll
    UUID("3f19e933-33d8-53b3-aaab-bd5110c3b7a0"),  # p7zip_jll
])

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
        is_stdlib = Pkg.Types.is_stdlib(uuid) || uuid ∈ LTS_STDLIBS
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
