using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "a name two files carry has to be asked for by file" begin
    # `profiles.001.nc` and `scm_in` both carry these, on different grids
    for raw in ("u", "v", "ql")
        Test.@test_throws ErrorException MA.variable_product(raw)
    end
end
