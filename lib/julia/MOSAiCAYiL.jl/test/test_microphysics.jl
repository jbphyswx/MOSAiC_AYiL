using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "the per-species helpers" begin
    # the mean mass is q/n
    Test.@test MA.sb3_mean_mass(1.0e-6, 1.0e3, MA.SB3_PARTICLES.cloud_ice) ≈ 1.0e-9
end
