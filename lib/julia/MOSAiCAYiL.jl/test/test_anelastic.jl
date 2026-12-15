using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "anelastic_base_density rebuilds the shipped baseprof" begin
    file = MA.read_baseprof(MA.ARCHIVE_BASEPROF_DATE)
    ρ = MA.anelastic_base_density(MA.case(MA.ARCHIVE_BASEPROF_DATE))
    # the stored heights are rounded to about 2e-4 m, ≈ 3e-8 of the density scale height
    Test.@test maximum(abs, (ρ .- file.rhobf) ./ file.rhobf) < 1.0e-7
end

Test.@testset "anelastic_base_state on a linear density" begin
    # with ρ linear in z, every half-level value is ρ(zh) and both gradients are the slope
    z = MA.LES_CENTRES
    a, s = 1.3, -1.0e-4
    state = MA.anelastic_base_state(a .+ s .* z, z)
    zh = MA.vertical_metrics(z).zh
    Test.@test state.rhobh ≈ a .+ s .* zh
    Test.@test all(≈(s), state.drhobdzf)
    Test.@test all(≈(s), state.drhobdzh)
end
