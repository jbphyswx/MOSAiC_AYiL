using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "cloud tops are defined only where they exist" begin
    tabulated = sort(collect(keys(MA.CLOUD_TOP_M)))
    undetermined = sort(collect(MA.CLOUD_TOP_UNDETERMINED))

    # together they account for exactly the days a domain top is known for
    Test.@test sort(vcat(tabulated, undetermined)) == MA.best_dates()
    Test.@test isempty(intersect(tabulated, undetermined))

    # a tabulated top sits below that day's domain top, which is what makes it a top
    for d in tabulated
        Test.@test 0 < MA.cloud_top(d) <= MA.BEST_SIMULATION_TOP_F[d]
    end

    # a day whose cloud reaches the boundary errors rather than returning the boundary
    for d in undetermined
        Test.@test_throws ErrorException MA.cloud_top(d)
    end
    # and so does a day outside the set entirely
    Test.@test_throws ErrorException MA.cloud_top("20191017")
end
