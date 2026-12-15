using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "the subgrid closure is the one init computed" begin
    # modsubgrid.f90:62-70 with modsubgriddata.f90's cf = 2.5, alpha_kolm = 1.5, cn = 0.76,
    # Rigc = 0.25, ch1 = 1
    s = MA.SUBGRID
    cm = 10 / (27π)
    ceps = 32π / 135
    Test.@test s.cm ≈ cm
    Test.@test s.ceps ≈ ceps
    Test.@test s.ce1 ≈ 1.7328 * cm
    Test.@test s.ce2 ≈ ceps - 1.7328 * cm
end

Test.@testset "the sponge layer" begin
    # modboundary.f90:51-60: ksp = min(3kmax/4, kmax - 15), rate = rnu0 sin²(π/2 (z - zspb)/(zspt - zspb))
    Test.@test MA.sponge_base_level(286) == 214

    zf = MA.LES_CENTRES
    ksp = MA.sponge_base_level(length(zf))
    rate = MA.sponge_damping_rate(zf)
    Test.@test all(iszero, rate[1:ksp])
    Test.@test last(rate) ≈ MA.SPONGE.rnu0

    # 101 levels of 10 m: the sponge runs from zf[75] = 750 m to zf[101] = 1010 m, with its
    # midpoint 880 m on zf[88], where sin²(π/4) = 1/2
    Test.@test MA.sponge_damping_rate(collect(10.0:10.0:1010.0))[88] ≈ MA.SPONGE.rnu0 / 2
end

Test.@testset "eleven of the twelve scalars are not flux-limited" begin
    # modglobal.f90:129, :368-372
    schemes = MA.scalar_advection_schemes(MA.NAMELIST.nsv)
    Test.@test schemes[1] == MA.ADVECTION_SCHEMES.kappa_f
    Test.@test all(==(MA.ADVECTION_SCHEMES.fifth), schemes[2:end])
end

Test.@testset "coriolis" begin
    # at the pole the vertical component is the whole 2Ω
    Test.@test MA.coriolis_parameters(90.0).om23 ≈ 2 * MA.CORIOLIS.omega
end
