using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "homogeneous freezing rises across the Cotton & Field (2002) branches" begin
    p = MA.SB3_FREEZING
    warm = MA.sb3_homogeneous_nucleation_rate(p.tmp_lim1_CF02 + 1.0)
    mid = MA.sb3_homogeneous_nucleation_rate(230.0)
    cold = MA.sb3_homogeneous_nucleation_rate(p.tmp_lim2_CF02 - 1.0)
    Test.@test warm < mid < cold
end
