using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

include("fielddump_fixture.jl")

Test.@testset "fielddump tiles stitch onto the global grid" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        MA.open_fielddump(dir) do fd
            # coordinate variables are not fields
            Test.@test sort(collect(keys(fd.vars))) ==
                       ["n_rain", "ql", "qt", "thl", "v", "w"]
            Test.@test fd.vars["thl"][:, :, :, :] == f.expected["thl"]
            # `v` lives on `ym` and is stitched along it
            Test.@test fd.vars["v"][:, :, :, :] == f.expected["v"]
            # a renamed scalar is read under its raw name
            Test.@test fd.vars["n_rain"][:, :, :, :] == f.expected["sv001"]
            Test.@test fd.coords["yt"] == 20 .* (1:f.ny) .- 10
        end
    end
end

Test.@testset "indexing reads only what is asked, with Base's semantics" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        MA.open_fielddump(dir) do fd
            v = fd.vars["thl"]
            want = f.expected["thl"]
            Test.@test v[:, :, 2, 1] == want[:, :, 2, 1]
            Test.@test v[1:2, 1:2, :, 1] == want[1:2, 1:2, :, 1]
            Test.@test v[2, 3, 1, 2] === want[2, 3, 1, 2]
            # a request that straddles the tile boundary is stitched
            Test.@test v[:, 3:6, :, :] == want[:, 3:6, :, :]
        end
    end
end

Test.@testset "load_fielddump selects, and matches the lazy read" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        Test.@test MA.load_fielddump(dir).fields["thl"] == f.expected["thl"]

        one = MA.load_fielddump(dir; vars = ["thl"], time_indices = 1:1)
        Test.@test collect(keys(one.fields)) == ["thl"]
        Test.@test one.fields["thl"] == f.expected["thl"][:, :, :, 1:1]
        Test.@test length(one.coords["time"]) == 1

        # selecting nothing would otherwise return an empty result
        Test.@test_throws ErrorException MA.load_fielddump(dir; vars = ["nope"])
    end
end

Test.@testset "the do-block closes the tiles even when its body throws" begin
    mktempdir() do dir
        write_fielddump_tiles(dir)
        escaped = Ref{Any}(nothing)
        Test.@test_throws ErrorException MA.open_fielddump(dir) do g
            escaped[] = g
            error("boom")
        end
        Test.@test !any(isopen, values(escaped[].handles.open))
    end
end

Test.@testset "fielddump units" begin
    # a number scalar is per unit mass whatever the file's `(kg/kg)` says, and the humidities
    # are written in kg/kg whatever their `1e-5kg/kg` says (`modmicrodata3.f90:106-117`,
    # `modfielddump.f90:228-242`)
    Test.@test MA.fielddump_units("sv001", "(kg/kg)") == "kg^-1"
    Test.@test MA.fielddump_units("sv002", "(kg/kg)") == "kg/kg"
    Test.@test MA.fielddump_units("qt", "1e-5kg/kg") == "kg/kg"
end

Test.@testset "a single global file is one tile" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir; n_tiles = 1, ny_per_tile = 6)
        path = only(filter(endswith(".nc"), readdir(dir; join = true)))
        MA.open_fielddump(path) do fd
            Test.@test fd.vars["thl"][:, :, :, :] == f.expected["thl"]
        end
    end
end

Test.@testset "a caller rename map keys the variables differently" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        rename = Dict("ql" => "q_liquid", "n_rain" => "number_rain")
        MA.open_fielddump(dir; rename) do fd
            Test.@test sort(collect(keys(fd.vars))) ==
                       ["number_rain", "q_liquid", "qt", "thl", "v", "w"]
            Test.@test fd.vars["q_liquid"][:, :, :, :] == f.expected["ql"]
        end
        # renaming onto a name the file already carries would otherwise shadow it
        Test.@test_throws ErrorException MA.open_fielddump(
            dir; rename = Dict("qt" => "ql"),
        ) do fd
        end
        # `load_fielddump` selects on the renamed key
        loaded = MA.load_fielddump(dir; rename = Dict("ql" => "q_liquid"), vars = ["q_liquid"])
        Test.@test collect(keys(loaded.fields)) == ["q_liquid"]
    end
end
