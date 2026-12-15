using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "dales_surface_layer against the archive's own surface time series" begin
    # an unstable day and a stable one; profiles record 4 is the 300 s mean ending at 1200 s,
    # and tmser samples every 60 s
    for date in ("20200503", "20200720")
        got = MA.dales_surface_layer(date; time_index = 4)
        tmser(name) = MA.read_variable(name, date; file = :tmser, translate_units = false)

        # the slab-mean solve lies within what DALES produced over the same 300 s
        for (name, value) in (("ustar", got.ustar), ("wtheta", got.θ_l_flux), ("wq", got.q_tot_flux))
            s = tmser(name)
            lo, hi = extrema(Float64.(s.data[900 .< s.time .<= 1200]))
            Test.@test lo <= value <= hi
        end

        # t_skin / exner(ps) is the skin θ DALES wrote, to the Float32 it is stored in
        thlskin = tmser("thlskin")
        Test.@test MA.surface_pottemp(MA.case(date)) ≈
                   Float64(thlskin.data[findfirst(==(1200.0f0), thlskin.time)]) rtol = eps(Float32)
    end
end
