# Verifies MOSAiCAYiLClimaAtmosExt. Not part of the default `test/runtests.jl`.
#
#   julia --project=test/environments/clima test/environments/clima/clima_ext.jl
#
# Does not call `solve_atmos!`.

using Test: Test
using ClimaAtmos: ClimaAtmos
using MOSAiCAYiL: MOSAiCAYiL as MA

# ClimaAtmos's own linear, flat-extrapolating interpolator, independent of the extension's
linear_flat(z, values) =
    ClimaAtmos.Intp.extrapolate(ClimaAtmos.Intp.interpolate((z,), values, ClimaAtmos.Intp.Gridded(ClimaAtmos.Intp.Linear())), ClimaAtmos.Intp.Flat())

Test.@testset "MOSAiCAYiLClimaAtmosExt (ClimaAtmos $(MA.climaatmos_pkg_version()))" begin
    FT = Float64
    c = MA.case("20200503")
    fd = MA.testbed_forcing(c)
    faces = collect(FT, range(0, MA.LES_TOP_FACE; length = 120))

    Test.@testset "ClimaAtmos resolves DALES's constants" begin
        # a misspelt ClimaParams key would be ignored silently
        th = ClimaAtmos.Parameters.thermodynamics_params(MA.ClimaAtmos_MOSAiCAYiL_params(FT, c))
        TP = ClimaAtmos.TD.Parameters
        Test.@test TP.R_d(th) == MA.DALES_CONSTANTS.R_d
        Test.@test TP.cp_d(th) == MA.DALES_CONSTANTS.cp_d
        Test.@test TP.LH_v0(th) == MA.DALES_CONSTANTS.L_v
    end

    Test.@testset "the forcing cache samples the profiles onto the model levels" begin
        # a fixed nudging onset height is DALES's other mode, which would be ignored silently
        Test.@test_throws ErrorException MA.ClimaAtmosMOSAiCAYiLForcing(
            FT, c; forcing = fd,
            nudging = (; timescale = 10800.0, ramp_depth = 300.0, z_min = 500.0),
        )

        forcing = MA.ClimaAtmosMOSAiCAYiLForcing(FT, c; forcing = fd)
        grid = MA.ClimaAtmos_MOSAiCAYiL_grid(FT; z = faces)
        coords = ClimaAtmos.CC.Fields.coordinate_field(ClimaAtmos.get_spaces(grid).center_space)
        Y = (; c = map(_ -> (; ρ = FT(1)), coords))
        cache = ClimaAtmos.external_forcing_cache(
            Y, forcing, MA.ClimaAtmos_MOSAiCAYiL_params(FT, c), nothing,
        )
        z = MA.ClimaAtmos_MOSAiCAYiL_z(grid)
        for (field, values) in (
            (:ᶜT_nudge, forcing.ta), (:ᶜqt_nudge, forcing.hus),
            (:ᶜu_nudge, forcing.ua), (:ᶜls_subsidence, forcing.wa),
        )
            Test.@test vec(Array(parent(getproperty(cache, field)))) ≈
                       linear_flat(forcing.z, values).(z)
        end
    end

    Test.@testset "the grid takes faces, a mesh or a grid" begin
        grid = MA.ClimaAtmos_MOSAiCAYiL_grid(FT; z = faces)
        face_z = ClimaAtmos.CC.Fields.coordinate_field(ClimaAtmos.get_spaces(grid).face_space).z
        Test.@test vec(Array(parent(face_z))) ≈ faces

        default = MA.ClimaAtmos_MOSAiCAYiL_grid(FT)
        default_z = ClimaAtmos.CC.Fields.coordinate_field(ClimaAtmos.get_spaces(default).face_space).z
        Test.@test vec(Array(parent(default_z))) ≈ Float64.(MA.LES_FACES)

        # ClimaCore accepts decreasing faces, so these would build a wrong grid silently
        Test.@test_throws ErrorException MA.ClimaAtmos_MOSAiCAYiL_grid(FT; z = reverse(faces))
        # keywords and a precision passed with a ready grid would otherwise be dropped
        Test.@test_throws ErrorException MA.ClimaAtmos_MOSAiCAYiL_grid(
            FT; z = grid, z_max = FT(1000),
        )
        Test.@test_throws ErrorException MA.ClimaAtmos_MOSAiCAYiL_grid(Float32; z = grid)
    end

    Test.@testset "the initial density is scm_in_air_density on the model levels" begin
        grid = MA.ClimaAtmos_MOSAiCAYiL_grid(FT; z = faces)
        z = MA.ClimaAtmos_MOSAiCAYiL_z(grid)
        params = MA.ClimaAtmos_MOSAiCAYiL_params(FT, c)
        setup = MA.ClimaAtmosMOSAiCAYiLSetup(FT, c; forcing_data = fd)
        lg = ClimaAtmos.CC.Fields.local_geometry_field(ClimaAtmos.get_spaces(grid).center_space)
        ρ = [ClimaAtmos.Setups.center_initial_condition(setup, lg[k], params).ρ for k in eachindex(z)]
        z_scm, ρ_scm = MA.scm_in_air_density(fd)
        Test.@test ρ ≈ linear_flat(collect(FT, z_scm), collect(FT, ρ_scm)).(z)
    end

    Test.@testset "polar-night insolation" begin
        # Insolation returns max(0, cos θ) and the full flux at night; the extension's branch
        # holds the zenith angle at eps
        december = MA.ClimaAtmosMOSAiCAYiLInsolation(FT, MA.case("20191219"))
        Test.@test december.cos_zenith == eps(FT)
    end
end
