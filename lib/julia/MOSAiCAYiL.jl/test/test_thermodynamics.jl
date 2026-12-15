using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

const B = MA.DefaultThermodynamicsBackend()

Test.@testset "molmass_ratio is Mv/Md, not its reciprocal" begin
    # M_v/M_d = 18.015/28.964 ≈ 0.622
    Test.@test 0.62 < MA.molmass_ratio(B) < 0.63
end

Test.@testset "saturation vapour pressure refuses the vapour phase" begin
    Test.@test_throws ErrorException MA.saturation_vapor_pressure(B, 273.0, MA.Vapor())
end

Test.@testset "the liquid potential temperature and the temperature invert" begin
    for p in (1.0e5, 9.0e4, 5.0e4), θ_l in (250.0, 270.0, 290.0), q_l in (0.0, 1.0e-4)
        T = MA.temperature_from_liquid_pottemp(B, θ_l, p, q_l)
        Test.@test MA.liquid_pottemp(B, T, p, q_l) ≈ θ_l
    end
end

Test.@testset "saturation adjustment closes the round trip" begin
    tol = 1.0e-6
    worst = 0.0
    for p in (1.0e5, 9.0e4, 7.0e4), θ_l in (245.0, 260.0, 275.0, 290.0),
        q_tot in (0.0, 1.0e-4, 2.0e-3, 1.0e-2)

        (; T, q_liq, q_ice) = MA.saturation_adjust_pθq(B, p, θ_l, q_tot; tol)
        worst = max(worst, abs(MA.liquid_pottemp(B, T, p, q_liq + q_ice) - θ_l))
    end
    Test.@test worst < tol
    # the grid reaches the condensing branch
    Test.@test MA.saturation_adjust_pθq(B, 1.0e5, 275.0, 1.0e-2; tol).q_liq > 0
end

Test.@testset "saturation humidity over ice and liquid" begin
    p = 1.0e5
    Test.@test MA.q_vap_saturation_ice(B, 270.0, p) < MA.q_vap_saturation_liq(B, 270.0, p)
    Test.@test MA.q_vap_saturation(B, MA.T_mixed_high(B), p) ≈
               MA.q_vap_saturation_liq(B, MA.T_mixed_high(B), p)
    Test.@test MA.q_vap_saturation(B, MA.T_mixed_low(B), p) ≈
               MA.q_vap_saturation_ice(B, MA.T_mixed_low(B), p)
    Test.@test MA.saturation_specific_humidity_from_pT(B, p, 265.0, MA.Ice()) <
               MA.saturation_specific_humidity_from_pT(B, p, 265.0)
end
