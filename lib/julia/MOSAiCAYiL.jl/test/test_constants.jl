using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "the stretch formula reproduces the uniform 10 m region" begin
    Test.@test MA.stretch_faces()[1:122] == MA.LES_FACES[1:122]
end
