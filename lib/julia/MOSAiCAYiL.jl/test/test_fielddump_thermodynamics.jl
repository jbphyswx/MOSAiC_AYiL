using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

include("fielddump_fixture.jl")

# `fielddump_thermodynamics` needs only these four fields of a column, which is the whole
# contract between it and `dales_slab_column`.
function fixture_column(f; nz, nt)
    z = collect(Float64.(1:nz) .* 10 .- 5)          # matches the fixture's `zt`
    time = collect(Float64.(1:nt) .* 1800)
    b = MA.DefaultThermodynamicsBackend()
    presf = [1.0e5 - 12.0 * z[k] + 100.0 * t for k in 1:nz, t in 1:nt]
    return (; z, time, presf, exner = MA.exner.(b, presf))
end

Test.@testset "the derived thermodynamics against the package's own formulas" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        MA.open_fielddump(dir) do fd
            column = fixture_column(f; nz = f.nz, nt = f.nt)
            th = MA.fielddump_thermodynamics(fd, column)
            b = MA.DefaultThermodynamicsBackend()
            thl, qt, ql = f.expected["thl"], f.expected["qt"], f.expected["ql"]

            want_T = [
                MA.temperature_from_liquid_pottemp(
                    b, Float64(thl[i, j, k, t]), column.presf[k, t], Float64(ql[i, j, k, t]),
                )
                for i in 1:f.nx, j in 1:f.ny, k in 1:f.nz, t in 1:f.nt
            ]
            Test.@test th.temperature[:, :, :, :] ≈ want_T

            want_ρ = [
                MA.air_density(
                    b, want_T[i, j, k, t], column.presf[k, t],
                    Float64(qt[i, j, k, t]), Float64(ql[i, j, k, t]), 0.0,
                )
                for i in 1:f.nx, j in 1:f.ny, k in 1:f.nz, t in 1:f.nt
            ]
            Test.@test th.density[:, :, :, :] ≈ want_ρ
        end
    end
end

Test.@testset "a derived variable indexes like an Array" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        MA.open_fielddump(dir) do fd
            th = MA.fielddump_thermodynamics(fd, fixture_column(f; nz = f.nz, nt = f.nt))
            full = th.temperature[:, :, :, :]
            Test.@test th.temperature[:, :, 2, 1] ≈ full[:, :, 2, 1]
            Test.@test th.temperature[1:2, 1:2, :, 1] ≈ full[1:2, 1:2, :, 1]
            Test.@test th.temperature[2, 3, 1, 2] ≈ full[2, 3, 1, 2]
            Test.@test th.density[1, 1, :, :] ≈ th.density[:, :, :, :][1, 1, :, :]
        end
    end
end

Test.@testset "a column that does not cover the fielddump is refused" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        MA.open_fielddump(dir) do fd
            good = fixture_column(f; nz = f.nz, nt = f.nt)
            # shifting either axis up leaves the fielddump's last level/time off the end,
            # which would otherwise extrapolate silently
            shifted = (; good.z, time = good.time .+ 1.0, good.presf, good.exner)
            lifted = (; z = good.z .+ 1.0, good.time, good.presf, good.exner)
            for column in (shifted, lifted)
                Test.@test_throws ErrorException MA.fielddump_thermodynamics(fd, column)
            end
        end
    end
end

Test.@testset "the column is interpolated onto the fielddump, not matched to it" begin
    mktempdir() do dir
        f = write_fielddump_tiles(dir)
        MA.open_fielddump(dir) do fd
            exact = fixture_column(f; nz = f.nz, nt = f.nt)
            reference = MA.fielddump_thermodynamics(fd, exact)

            # a column on twice as many levels, spanning the same range: its nodes include the
            # fielddump's levels and presf is linear, so interpolating back is exact
            b = MA.DefaultThermodynamicsBackend()
            fine_z = collect(range(first(exact.z), last(exact.z); length = 2 * f.nz - 1))
            fine_p = [1.0e5 - 12.0 * zk + 100.0 * t for zk in fine_z, t in 1:(f.nt)]
            fine = (; z = fine_z, exact.time, presf = fine_p, exner = MA.exner.(b, fine_p))
            got = MA.fielddump_thermodynamics(fd, fine)
            Test.@test got.pressure ≈ reference.pressure
            Test.@test got.exner ≈ reference.exner

            # a Float32 column against Float64 coordinates, exact at the nodes up to its rounding
            cheap = (;
                z = Float32.(exact.z), time = Float32.(exact.time),
                presf = Float32.(exact.presf), exner = Float32.(exact.exner),
            )
            Test.@test MA.fielddump_thermodynamics(fd, cheap).pressure ≈
                       reference.pressure rtol = eps(Float32)
        end
    end
end

Test.@testset "the level axis may follow the time axis" begin
    # an assembled global file carries (time, zt, yt, xt); `reshape` preserves linear order,
    # so a level-major column block would land transposed. nz == nt is the one shape where
    # that transpose has the right element count and would corrupt silently.
    for (nz, nt) in ((3, 2), (3, 3))
        mktempdir() do dir
            forward = joinpath(dir, "fwd")
            reversed = joinpath(dir, "rev")
            mkpath(forward)
            mkpath(reversed)
            f = write_fielddump_tiles(forward; nz, nt)
            write_fielddump_tiles(reversed; nz, nt, time_first = true)
            column = fixture_column(f; nz, nt)

            MA.open_fielddump(forward) do fwd
                MA.open_fielddump(reversed) do rev
                    a = MA.fielddump_thermodynamics(fwd, column)
                    b = MA.fielddump_thermodynamics(rev, column)
                    # the same physical field, written along opposite axes
                    Test.@test a.temperature[:, :, :, :] ≈
                               permutedims(b.temperature[:, :, :, :], (4, 3, 2, 1))
                    Test.@test a.density[:, :, :, :] ≈
                               permutedims(b.density[:, :, :, :], (4, 3, 2, 1))
                end
            end
        end
    end
end
