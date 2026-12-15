using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "inversion height" begin
    # a θ_l profile with a sharp jump: the centred difference peaks one level
    # *below* the jump (`modtestbed.f90:1521-1543`).
    z = collect(50.0:100.0:1950.0)
    θ = 280.0 .+ 0.001 .* z
    k_jump = 8
    θ[k_jump] += 10.0
    Test.@test MA.inversion_height(θ, z, 100.0, 2000.0) == z[k_jump - 1]
end
