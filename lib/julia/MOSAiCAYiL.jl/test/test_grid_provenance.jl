using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "the centres and the faces are one grid" begin
    # LES_CENTRES are the face midpoints, so vertical_metrics' zh recursion must return the faces
    Test.@test Float32.(MA.vertical_metrics(MA.LES_CENTRES).zh) == MA.LES_FACES

    # the archive's stored zt ends against the centres derived from the faces
    Test.@test Float32(first(MA.LES_CENTRES)) == MA.LES_Z_CENTRE_BOTTOM
    Test.@test Float32(last(MA.LES_CENTRES)) == MA.LES_Z_CENTRE_TOP
end
