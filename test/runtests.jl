using Test
import Pkg
import TOML
import CompatHelperLocal as CHL

# CompatHelperLocal itself only depends on stdlibs, so this is deterministic
@test CHL.@check()

function temp_project(toml)
    dir = mktempdir()
    write(joinpath(dir, "Project.toml"), toml)
    return dir
end
entry(entries, name) = only(filter(d -> d.name == name, entries))

const projfile = "./test_package_dir/Project.toml"

@testset "project_compats" begin
    compats = CHL.project_compats(projfile)
    @test map(c -> c.name, compats) == ["CSV", "DataFrames", "Dates", "Downloads", "OrderedCollections", "Scratch", "YYYPackageYYY", "xxxPackageXXX", "julia"]

    scratch = entry(compats, "Scratch")
    @test scratch.kind == :package
    @test CHL.status(scratch) == :ok
    @test scratch.compat == "0.1, 0.2, 1"
    @test CHL.suggested_compat(scratch) == "0.1, 0.2, 1"

    for name in ["xxxPackageXXX", "YYYPackageYYY"]
        c = entry(compats, name)
        @test c.kind == :package
        @test isnothing(c.latest)
        @test CHL.status(c) == :notfound
    end
    @test CHL.suggested_compat(entry(compats, "xxxPackageXXX")) == "1.0"
    @test isnothing(CHL.suggested_compat(entry(compats, "YYYPackageYYY")))

    for name in ["Dates", "Downloads"]
        c = entry(compats, name)
        @test c.kind == :stdlib
        @test isnothing(c.latest)
        @test CHL.status(c) == :missing
        @test CHL.suggested_compat(c) == "1"
    end

    csv = entry(compats, "CSV")
    @test CHL.status(csv) == :missing
    @test csv.latest isa VersionNumber
    @test CHL.suggested_compat(csv) == string(csv.latest)
    @test occursin(r"^\d+\.\d+\.\d+$", CHL.suggested_compat(csv))

    julia = entry(compats, "julia")
    @test julia.kind == :julia
    @test CHL.status(julia) == :missing
    @test CHL.suggested_compat(julia) == CHL.JULIA_COMPAT_SUGGESTED == "1.10"
end

@testset "compat_block" begin
    compats = CHL.project_compats(projfile)
    block = CHL.compat_block(compats)
    @test occursin(r"""^\[compat\]
CSV = "\d+\.\d+\.\d+"
DataFrames = "\d+\.\d+\.\d+"
Dates = "1"
Downloads = "1"
OrderedCollections = "\d+\.\d+\.\d+"
Scratch = "0.1, 0.2, 1"
xxxPackageXXX = "1.0"
julia = "1.10"
$""", block)
    # suggested values are valid [compat] specs
    @test all(values(TOML.parse(block)["compat"])) do v
        Pkg.Versions.semver_spec(v) isa Pkg.Versions.VersionSpec
    end
end

@testset "issues" begin
    compats = CHL.project_compats(projfile)
    issues = map(CHL.issue_message, CHL.issues(compats))
    @test map(((msg, args),) -> args.name, issues) == ["CSV", "DataFrames", "Dates", "Downloads", "OrderedCollections", "julia", "YYYPackageYYY", "xxxPackageXXX"]
    @test issues[1] == ("[compat] missing", (name="CSV",))
    @test issues[end] == ("package in [deps] but not found in registries", (name="xxxPackageXXX",))
end

@testset "outdated" begin
    dir = temp_project("""
    name = "X"
    uuid = "fde2a2d7-f0f0-4afe-ab6c-a8c3d7349667"
    [deps]
    Scratch = "6c6a2e73-6563-6170-7368-637461726353"
    [compat]
    Scratch = "0.1, 0.2"
    julia = "1.10"
    """)
    scratch = entry(CHL.project_compats(joinpath(dir, "Project.toml")), "Scratch")
    @test CHL.status(scratch) == :outdated
    @test scratch.latest >= v"1.0.3"
    @test CHL.suggested_compat(scratch) == "0.1, 0.2, $(scratch.latest)"
    @test CHL.issue_message(scratch) == ("[compat] outdated", (name="Scratch", compat="0.1, 0.2", latest=scratch.latest))
    @test !CHL.check(dir; quiet=true)
end

@testset "julia and stdlibs: any existing compat is ok" begin
    dir = temp_project("""
    name = "X"
    uuid = "fde2a2d7-f0f0-4afe-ab6c-a8c3d7349667"
    [deps]
    Dates = "ade2ca70-3891-5945-98fb-dc099432e06a"
    [compat]
    Dates = "1.11"
    julia = "1.11"
    """)
    compats = CHL.project_compats(joinpath(dir, "Project.toml"))
    @test all(c -> CHL.status(c) == :ok, compats)
    @test CHL.compat_block(compats) == "[compat]\nDates = \"1.11\"\njulia = \"1.11\"\n"
    @test CHL.check(dir)
end

@testset "stdlibs with non-1.x versions" begin
    dir = temp_project("""
    name = "X"
    uuid = "fde2a2d7-f0f0-4afe-ab6c-a8c3d7349667"
    [deps]
    LibCURL = "b27032c2-a3e7-50c8-80cd-2d36dbcbfd21"
    OpenBLAS_jll = "4536629a-c528-5b80-bd46-f80d51c5b363"
    SHA = "ea8e919c-243c-51af-8825-aaa63cd721ce"
    [compat]
    julia = "1.10"
    """)
    compats = CHL.project_compats(joinpath(dir, "Project.toml"))
    @test all(c -> c.kind == :stdlib, filter(c -> c.name != "julia", compats))
    @test CHL.suggested_compat(entry(compats, "SHA")) == "0.7, 1"
    @test CHL.suggested_compat(entry(compats, "LibCURL")) == "0.6, 1"
    jll = entry(compats, "OpenBLAS_jll")
    @test CHL.status(jll) == :missing
    @test isnothing(CHL.suggested_compat(jll))
    @test CHL.compat_block(compats) == "[compat]\nLibCURL = \"0.6, 1\"\nSHA = \"0.7, 1\"\njulia = \"1.10\"\n"
end

@testset "LTS stdlibs" begin
    # Statistics is a stdlib in Julia 1.10, a regular package in newer versions
    dir = temp_project("""
    name = "X"
    uuid = "fde2a2d7-f0f0-4afe-ab6c-a8c3d7349667"
    [deps]
    Statistics = "10745b16-79ce-11e8-11f9-7d13ad32a3b2"
    """)
    stats = entry(CHL.project_compats(joinpath(dir, "Project.toml")), "Statistics")
    @test stats.kind == :stdlib
    @test CHL.status(stats) == :missing
    @test CHL.suggested_compat(stats) == "1"

    if VERSION.major == 1 && VERSION.minor == parse(Int, split(CHL.JULIA_COMPAT_SUGGESTED, ".")[2])
        @test CHL.LTS_STDLIBS == Set(keys(Pkg.Types.stdlibs()))
    end
end

@testset "registry lookup" begin
    # JSExpr v1.0.0 and v1.0.1 are yanked
    jsexpr = CHL.latest_registered_version(Base.UUID("97c1335a-c9c5-57fe-bc5d-ec35cebe8660"))
    @test jsexpr isa VersionNumber
    @test jsexpr < v"1"
    # lookup is by UUID: registered name, unregistered UUID
    dir = temp_project("""
    name = "X"
    uuid = "fde2a2d7-f0f0-4afe-ab6c-a8c3d7349667"
    [deps]
    CSV = "336ed68f-0bac-5ca0-87d4-7b16caf5d00a"
    libsodium_jll = "a9144af2-ca23-56d9-984f-0d03f7b5ccf8"
    [weakdeps]
    Scratch = "6c6a2e73-6563-6170-7368-637461726353"
    """)
    compats = CHL.project_compats(joinpath(dir, "Project.toml"))
    @test CHL.status(entry(compats, "CSV")) == :notfound
    # weakdeps are included
    @test CHL.status(entry(compats, "Scratch")) == :missing
    # build number is dropped from suggestions
    sodium = entry(compats, "libsodium_jll")
    @test !isempty(sodium.latest.build)
    @test CHL.suggested_compat(sodium) == string(Base.thispatch(sodium.latest))
end

@testset "package_root and @check location" begin
    root = abspath("test_package_dir")
    @test CHL.package_root(joinpath(root, "test", "runtests.jl")) == root
    @test CHL.package_root(joinpath(root, "test", "nested", "deeper", "file.jl")) == root
    @test CHL.package_root(joinpath(root, "Project.toml")) == root
    @test CHL.package_root(root) == root
    @test_throws ErrorException CHL.package_root(joinpath(mktempdir(), "file.jl"))

    # macro called from a nested test file
    pkgdir = joinpath(mktempdir(), "Pkg")
    cp(root, pkgdir)
    mkpath(joinpath(pkgdir, "test", "nested"))
    file = joinpath(pkgdir, "test", "nested", "file.jl")
    write(file, "CHL.@check(quiet=true)")
    @test include(file) == false
    write(file, "@macroexpand CHL.@check(quiet=true)")
    @test realpath(only(filter(a -> a isa String, include(file).args))) == realpath(pkgdir)
end

# Test with a package that has both main and test Project.toml
@testset "main + test filtering integration" begin
    test_logger = Test.TestLogger()

    result = Test.with_logger(test_logger) do
        redirect_stdout(devnull) do
            CHL.check("./test_package_dir/")
        end
    end
    @test !result

    logs = test_logger.logs

    # Check that both projects are warned about
    @test any(l -> l.level == Base.CoreLogging.Warn && occursin("test_package_dir/Project.toml", string(get(l.kwargs, :project, ""))), logs)
    @test any(l -> l.level == Base.CoreLogging.Warn && occursin("test_package_dir/test/Project.toml", string(get(l.kwargs, :project, ""))), logs)

    # Find where test project warning starts
    test_warn_idx = findfirst(l -> l.level == Base.CoreLogging.Warn && occursin("test/Project.toml", string(get(l.kwargs, :project, ""))), logs)
    @test !isnothing(test_warn_idx)

    # Logs before test warning are from main project
    main_logs = logs[1:test_warn_idx-1]
    main_package_names = [get(l.kwargs, :name, nothing) for l in main_logs if l.level == Base.CoreLogging.Info]

    # Logs after test warning are from test project
    test_logs = logs[test_warn_idx+1:end]
    test_package_names = [get(l.kwargs, :name, nothing) for l in test_logs if l.level == Base.CoreLogging.Info]

    # Main project should mention CSV, DataFrames, etc
    @test "CSV" ∈ main_package_names
    @test "DataFrames" ∈ main_package_names
    @test "OrderedCollections" ∈ main_package_names

    # Test project should only mention test-exclusive packages
    @test "JSON3" ∈ test_package_names
    @test "Test" ∈ test_package_names

    # Test project should NOT mention packages from main
    @test "CSV" ∉ test_package_names
    @test "OrderedCollections" ∉ test_package_names
    @test "Scratch" ∉ test_package_names
    # Even packages in both should be filtered
    @test "DataFrames" ∉ test_package_names
    @test "Dates" ∉ test_package_names

    # quiet: no output at all
    quiet_logger = Test.TestLogger()
    @test !Test.with_logger(() -> CHL.check("./test_package_dir/"; quiet=true), quiet_logger)
    @test isempty(quiet_logger.logs)
end

function captured_stdout(f)
    path, io = mktemp()
    result = redirect_stdout(f, io)
    close(io)
    return result, read(path, String)
end

@testset "check: return value and stdout" begin
    pkg = temp_project("""
    name = "X"
    uuid = "fde2a2d7-f0f0-4afe-ab6c-a8c3d7349667"
    [deps]
    Dates = "ade2ca70-3891-5945-98fb-dc099432e06a"
    [compat]
    Dates = "1"
    julia = "1.10"
    """)
    @test captured_stdout(() -> CHL.check(pkg)) == (true, "")

    # main ok, test project has issues
    mkpath(joinpath(pkg, "test"))
    write(joinpath(pkg, "test", "Project.toml"), """
    [deps]
    Dates = "ade2ca70-3891-5945-98fb-dc099432e06a"
    Test = "8dfed614-e22c-5e08-85e1-65c5234f0b40"
    """)
    result, out = Test.with_logger(Test.TestLogger()) do
        captured_stdout(() -> CHL.check(pkg))
    end
    @test !result
    @test out == "\nSuggested content:\n[compat]\nTest = \"1\"\n\n\n"
    @test captured_stdout(() -> CHL.check(pkg; quiet=true)) == (false, "")

    # the package itself as a test dependency (e.g. via [sources]) is not checked
    write(joinpath(pkg, "test", "Project.toml"), """
    [deps]
    X = "fde2a2d7-f0f0-4afe-ab6c-a8c3d7349667"
    Test = "8dfed614-e22c-5e08-85e1-65c5234f0b40"
    [sources]
    X = {path = ".."}
    [compat]
    Test = "1"
    """)
    @test captured_stdout(() -> CHL.check(pkg)) == (true, "")
end
