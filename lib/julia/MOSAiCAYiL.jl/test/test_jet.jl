using JET: JET
using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

# function, number of leading floating-point arguments, then any others
const PER_CELL = (
    (MA.sb3_mean_mass, 2, MA.SB3_PARTICLES.rain),
    (MA.sb3_diameter, 1, MA.SB3_PARTICLES.rain),
    (MA.sb3_present, 2, :rain),
    (MA.sb3_rain_dsd, 3),
    (MA.sb3_growth_parameter, 3),
    (MA.sb3_autoconversion_rate, 3),
    (MA.sb3_accretion_rate, 4),
    (MA.sb3_cloud_self_collection_rate, 2),
    (MA.sb3_rain_self_collection_rate, 4),
    (MA.sb3_rain_breakup_rate, 2),
    (MA.sb3_rain_evaporation_rate, 8),
    (MA.sb3_deposition_correction, 5),
    (MA.sb3_collision_efficiency, 3),
    (MA.sb3_collision_pair, 0, :snow, :rain),
    (MA.sb3_collision_rates, 9, MA.sb3_collision_pair(:snow, :rain)),
    (MA.sb3_sticking_efficiency, 1),
    (MA.sb3_ice_nucleus_target, 3),
    (MA.sb3_homogeneous_nucleation_rate, 1),
    (MA.sb3_droplet_freezing_rate, 4),
    (MA.sb3_ice_multiplication_rate, 2),
    (MA.sb3_rain_terminal_velocity, 2),
    (MA.sb3_sedimentation_substeps, 3),
    (MA.psim, 1),
    (MA.psih, 1),
    (MA.phim, 1),
    (MA.phih, 1),
    (MA.bulk_richardson, 4),
    (MA.obukhov_length, 4),
    (MA.drag_coefficients, 4),
    (MA.nudge_ramp, 3),
    (MA.lacz_gamma, 1),
)

column_functions(::Type{FT}) where {FT} =
    let B = MA.DefaultThermodynamicsBackend, V = Vector{FT}
        (
            (MA.inversion_height, (V, V, FT, FT)),
            (MA.interpolate_1d, (V, V, V)),
            (MA.Linear1DInterpolant(FT[0, 1], FT[0, 1]), (FT,)),
            (MA.saturation_adjust_pθq, (B, FT, FT, FT)),
            (MA.equilibrium_condensate, (B, FT, FT, FT)),
            (MA.air_density, (B, FT, FT, FT)),
            (MA.temperature_from_liquid_pottemp, (B, FT, FT, FT)),
        )
    end

Test.@testset "JET.jl" begin
    JET.test_package(MA; target_modules = (MA,))
    Test.@testset "no run-time dispatch: $f, $FT" for FT in (Float32, Float64), (f, n, rest...) in PER_CELL
        JET.test_opt(f, (ntuple(_ -> FT, n)..., map(typeof, rest)...); target_modules = (MA,))
    end
    Test.@testset "no run-time dispatch: columns, $FT" for FT in (Float32, Float64)
        for (f, types) in column_functions(FT)
            JET.test_opt(f, types; target_modules = (MA,))
        end
    end
end
