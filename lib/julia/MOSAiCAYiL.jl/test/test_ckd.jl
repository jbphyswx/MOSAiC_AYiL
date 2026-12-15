using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "read_ckd parses the k-distributions" begin
    ckd = MA.read_ckd("20200503")

    # the stored band and gas constants against the parsed file
    Test.@test collect(ckd.edge) == collect(MA.RADIATION_BANDS.edge)
    Test.@test collect(ckd.power) == collect(MA.RADIATION_BANDS.power)
    Test.@test [(g.name, g.band) for g in ckd.gases] == collect(MA.RADIATION_GASES)

    # DALES stops the run when the weights do not sum to one (modradfull.f90:2716)
    for g in ckd.gases
        Test.@test sum(g.hk) ≈ 1
    end

    by_name(n) = unique(
        g.default_concentration for g in ckd.gases if g.name == n && g.default_concentration != 0
    )
    Test.@test only(by_name("CH4")) == MA.TRACE_GAS_CONCENTRATIONS.CH4
    Test.@test only(by_name("N2O")) == MA.TRACE_GAS_CONCENTRATIONS.N2O
    Test.@test only(by_name("OVRLP")) == MA.TRACE_GAS_CONCENTRATIONS.CO2
end
