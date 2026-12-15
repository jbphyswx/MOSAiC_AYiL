using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

using OhMyThreads: OhMyThreads
using Distributed: Distributed

Test.@testset "tmap takes the catalog's own container" begin
    # `MOSAiCAYiL_dates` is a Tuple, which `OhMyThreads.tmap` does not accept
    Test.@test MA.tmap(MA.date_string, MA.MOSAiCAYiL_dates) ==
               map(MA.date_string, collect(MA.MOSAiCAYiL_dates))
end

Test.@testset "a fielddump sweep runs on workers" begin
    include("fielddump_fixture.jl")
    mktempdir() do root
        dirs = [joinpath(root, "run$i") for i in 1:3]
        expected = map(dirs) do d
            mkpath(d)
            write_fielddump_tiles(d; nx = 6, ny_per_tile = 3, n_tiles = 2, nz = 2, nt = 2)
        end

        ids = MA.addprocs(2)
        try
            got = MA.pmap(MA.load_fielddump, dirs)
            for i in eachindex(dirs)
                Test.@test got[i].fields["thl"] == expected[i].expected["thl"]
            end
        finally
            Distributed.rmprocs(ids)
        end
    end
end
