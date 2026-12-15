using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "the stability functions are continuous at neutral" begin
    # psim/psih switch at `ζ <= 0` while phim/phih switch at `ζ < 0`
    Test.@test MA.psim(0.0) == 0
    Test.@test MA.psih(0.0) == 0
    Test.@test MA.phim(0.0) == 1
    Test.@test MA.phih(0.0) == 1
    for arctic_stable in (true, false)
        Test.@test MA.psim(-1.0e-12; arctic_stable) ≈ MA.psim(1.0e-12; arctic_stable) atol =
            1.0e-9
        Test.@test MA.psih(-1.0e-12; arctic_stable) ≈ MA.psih(1.0e-12; arctic_stable) atol =
            1.0e-9
        Test.@test MA.phim(-1.0e-12; arctic_stable) ≈ MA.phim(1.0e-12; arctic_stable) atol =
            1.0e-9
        Test.@test MA.phih(-1.0e-12; arctic_stable) ≈ MA.phih(1.0e-12; arctic_stable) atol =
            1.0e-9
    end
end

Test.@testset "obukhov_length inverts its own relation" begin
    z, z0m, z0h = 5.0, 2.2e-3, 2.2e-4
    for L in (0.5, 2.0, 10.0, 100.0, 1.0e4, -0.5, -2.0, -10.0, -100.0, -1.0e4)
        heat = log(z / z0h) - MA.psih(z / L) + MA.psih(z0h / L)
        momentum = log(z / z0m) - MA.psim(z / L) + MA.psim(z0m / L)
        Rib = z / L * heat / momentum^2
        # ten times the solver's relative stopping tolerance of 1e-4
        Test.@test MA.obukhov_length(Rib, z, z0m, z0h) ≈ L rtol = 1.0e-3
    end
end

Test.@testset "drag coefficients and the neutral limit" begin
    z, z0m, z0h = 5.0, 2.2e-3, 2.2e-4
    κ = MA.DALES_CONSTANTS.von_karman
    # the neutral log law
    neutral = MA.drag_coefficients(1.0e12, z, z0m, z0h)
    Test.@test neutral.C_m ≈ κ^2 / log(z / z0m)^2 rtol = 1.0e-6
    Test.@test neutral.C_s ≈ κ^2 / (log(z / z0m) * log(z / z0h)) rtol = 1.0e-6
    # stable air suppresses the exchange, unstable enhances it
    Test.@test MA.drag_coefficients(50.0, z, z0m, z0h).C_m < neutral.C_m
    Test.@test MA.drag_coefficients(-50.0, z, z0m, z0h).C_m > neutral.C_m
end

Test.@testset "surface_layer_fluxes sign convention" begin
    # air colder than the skin: heat flows up and the bulk Richardson number is negative
    warm = MA.surface_layer_fluxes(;
        θ_l = 265.0, θ_l_skin = 268.0, q_tot = 1.0e-3, q_skin = 1.2e-3,
        wind_speed = 5.0, z = 5.0, z0m = 2.2e-3, z0h = 2.2e-4,
    )
    Test.@test warm.θ_l_flux > 0
    Test.@test warm.Rib < 0
end
