using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test
using Zarr: Zarr

include("fielddump_fixture.jl")

Test.@testset "a fielddump written to Zarr reads back unchanged" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        store = joinpath(dir, "out.zarr")
        source = MA.open_fielddump(dir) do fd
            MA.write_zarr(store, fd; chunks = (f.nx, 2, f.nz, f.nt))
            (; names = sort(collect(keys(fd.vars))), fd.units, fd.coords)
        end

        z = MA.open_zarr(store)
        Test.@test sort(collect(keys(z.vars))) == source.names
        Test.@test z.units == source.units
        for axis in keys(source.coords)
            Test.@test z.coords[axis] == source.coords[axis]
        end

        # the stagger survives the round trip through `dimension_names`
        Test.@test z.dims["thl"] == ("xt", "yt", "zt", "time")
        Test.@test z.dims["v"] == ("xt", "ym", "zt", "time")
        Test.@test z.dims["w"] == ("xt", "yt", "zm", "time")

        # written slab by slab along yt and ym
        Test.@test z.vars["thl"][:, :, :, :] == f.expected["thl"]
        Test.@test z.vars["v"][:, :, :, :] == f.expected["v"]

        # time is selected by dimension name
        loaded = MA.load_zarr(store; vars = ["thl"], time_indices = 1:1)
        Test.@test loaded.fields["thl"] == f.expected["thl"][:, :, :, 1:1]
        Test.@test loaded.coords["time"] == source.coords["time"][1:1]
    end
end

Test.@testset "the consolidated metadata reads as the per-array metadata does" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        store = joinpath(dir, "out.zarr")
        MA.open_fielddump(dir) do fd
            MA.write_zarr(store, fd; chunks = (f.nx, 2, f.nz, f.nt), vars = ["thl"])
        end

        a = MA.open_zarr(store; consolidated = true)
        b = MA.open_zarr(store; consolidated = false)
        Test.@test a.dims == b.dims
        Test.@test a.units == b.units
        Test.@test a.attrs == b.attrs
        Test.@test a.variable_attrs == b.variable_attrs
        Test.@test a.vars["thl"][:, :, :, :] == b.vars["thl"][:, :, :, :]
    end
end

Test.@testset "write_zarr validates before it writes" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        store = joinpath(dir, "out.zarr")
        MA.open_fielddump(dir) do fd
            # a chunk shape of the wrong rank, or a selection of nothing, leaves no store behind
            Test.@test_throws ErrorException MA.write_zarr(store, fd; chunks = (2, 2))
            Test.@test !ispath(store)
            Test.@test_throws ErrorException MA.write_zarr(
                store, fd; chunks = (f.nx, 2, f.nz, f.nt), vars = ["nope"],
            )
            Test.@test !ispath(store)

            MA.write_zarr(store, fd; chunks = (f.nx, 2, f.nz, f.nt), vars = ["thl"])
            # and an existing path is never written over
            Test.@test_throws ErrorException MA.write_zarr(
                store, fd; chunks = (f.nx, 2, f.nz, f.nt),
            )
        end
    end
end
