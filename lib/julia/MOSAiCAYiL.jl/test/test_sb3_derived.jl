using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "lacz_gamma reproduces the gamma function" begin
    Γ = MA.lacz_gamma

    # the (0, 1) branch, which carries the rational-minimax coefficients
    Test.@test Γ(0.5) ≈ sqrt(pi)

    # Γ(n) = (n-1)!, crossing the branch boundary at 12
    for n in 2:20
        Test.@test Γ(Float64(n)) ≈ Float64(factorial(big(n - 1))) rtol = 1.0e-13
    end

    # the recurrence ties the branches together, down to the rain ventilation argument
    # (ν + b)/μ just off the pole at -1
    for x in (-1.0000300003000029, 0.001, 0.3, 0.9, 1.1, 3.7, 11.5, 11.9, 12.5, 30.0, 100.0, 170.0)
        Test.@test Γ(x + 1) ≈ x * Γ(x) rtol = 1.0e-12
    end

    # the reflection formula exercises the negative branch
    for x in (0.1, 0.25, 0.4, 0.7, -0.3, -1.4, -2.7, -5.5)
        Test.@test Γ(x) * Γ(1 - x) ≈ pi / sin(pi * x) rtol = 1.0e-12
    end

    # a pole returns the Fortran's error value
    Test.@test Γ(-1.0) == 1.79e308
end

Test.@testset "the pair integrals are symmetric at k = 0" begin
    p = MA.SB3_PARTICLES
    for a in (:cloud_ice, :snow, :graupel), b in (:cloud_liquid, :rain, :cloud_ice)
        pa, pb = p[a], p[b]
        Test.@test MA.sb3_delta(0, pa.μ, pa.ν, pa.b, pb.μ, pb.ν, pb.b) ≈
                   MA.sb3_delta(0, pb.μ, pb.ν, pb.b, pa.μ, pa.ν, pa.b)
        Test.@test MA.sb3_theta(0, pa.μ, pa.ν, pa.b, pa.β, pb.μ, pb.ν, pb.b, pb.β) ≈
                   MA.sb3_theta(0, pb.μ, pb.ν, pb.b, pb.β, pa.μ, pa.ν, pa.b, pa.β)
    end
end

Test.@testset "sb3_max_fall_speed refuses an unknown species" begin
    Test.@test_throws ErrorException MA.sb3_max_fall_speed(:not_a_species)
end

Test.@testset "the presence mask" begin
    # modbulkmicro3.f90:1312-1370 masks cloud liquid and cloud ice with ≥ q_min, the rest with > q_min
    for (s, p) in pairs(MA.SB3_PARTICLES)
        Test.@test MA.sb3_present(p.q_min, 1.0, s) == (s in (:cloud_liquid, :cloud_ice))
        Test.@test MA.sb3_present(2 * p.q_min, 1.0, s)
        Test.@test !MA.sb3_present(1.0, 0.0, s)
    end
end
