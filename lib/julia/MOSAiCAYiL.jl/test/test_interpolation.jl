using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

const ASC_X = [0.0, 1.0, 2.0, 3.0]
const ASC_F = [0.0, 10.0, 20.0, 30.0]

Test.@testset "the boundary conditions on both ends of both orientations" begin
    below, above = -1.0, 4.0
    for (xp, fp) in ((ASC_X, ASC_F), (reverse(ASC_X), reverse(ASC_F)))
        for x in (below, above)
            Test.@test_throws ErrorException MA.interpolate_1d(
                x, xp, fp; bc = MA.ErrorBoundaryCondition(),
            )
        end
        # the value at the nearer end
        Test.@test MA.interpolate_1d(below, xp, fp; bc = MA.NearestBoundaryCondition()) == 0.0
        Test.@test MA.interpolate_1d(above, xp, fp; bc = MA.NearestBoundaryCondition()) == 30.0
    end
end

Test.@testset "a single node" begin
    xp, fp = [2.0], [5.0]
    for bc in (MA.ExtrapolateBoundaryCondition(), MA.NearestBoundaryCondition())
        Test.@test MA.interpolate_1d(2.0, xp, fp; bc) == 5.0
        Test.@test MA.interpolate_1d(9.0, xp, fp; bc) == 5.0
    end
    Test.@test_throws ErrorException MA.interpolate_1d(
        9.0, xp, fp; bc = MA.ErrorBoundaryCondition(),
    )
end

Test.@testset "a missing node or value drops the pair" begin
    xp = Union{Missing, Float64}[0.0, missing, 2.0, 3.0]
    fp = Union{Missing, Float64}[0.0, 10.0, 20.0, missing]
    # what survives is (0, 0) and (2, 20), so the midpoint is 10
    Test.@test MA.interpolate_1d(1.0, xp, fp; bc = MA.ErrorBoundaryCondition()) == 10.0
end

Test.@testset "the shape of the nodes and values is checked" begin
    # the evaluation reads with @inbounds, so a mismatch would read past the arrays
    Test.@test_throws ErrorException MA.Linear1DInterpolant(ASC_X, ASC_F[1:2])
    Test.@test_throws ErrorException MA.Linear1DInterpolant(Float64[], Float64[])
end
