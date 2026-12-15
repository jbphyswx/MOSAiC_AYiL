using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "dales_slab_column" begin
    b = MA.DefaultThermodynamicsBackend()
    date = "20200503"
    c = MA.dales_slab_column(date, Float64)
    presh_file = Float64.(
        MA.read_variable("presh", date; file = :profiles, translate_units = false).data
    )

    # pressure_fromztop, fed θ from the archive's θ_v, rebuilds the archive's presh at every record
    for k in axes(presh_file, 2)
        rebuilt = MA.pressure_fromztop(
            c.ps[k], c.θ[:, k], c.q_tot[:, k], c.q_liq[:, k], c.z; backend = b,
        ).presh
        Test.@test maximum(abs, (rebuilt .- presh_file[:, k]) ./ presh_file[:, k]) < 1.0e-5
    end

    # presf sits between the half-level pressures below and above it
    Test.@test all(c.presh[2:end, :] .< c.presf[1:(end - 1), :] .< c.presh[1:(end - 1), :])
end
