using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

const DIAG_DATE = "20200503"

# mean of the 60 s tmser samples in the 300 s profile window ending at each of `ends`
window_mean(series, time, ends) =
    [let s = series[t - 300 .< time .<= t]; sum(s) / length(s) end for t in ends]

Test.@testset "the nudging rate DALES applied" begin
    z = collect(100.0:100.0:3000.0)
    q_tot = fill(5.0e-3, length(z))
    z_inv = 800.0
    rate = MA.dales_nudging_rate(z, q_tot, z_inv)

    # nothing is nudged below the inversion, everything above the ramp is
    Test.@test all(iszero, rate.heat[z .<= z_inv])
    top = z .>= z_inv + MA.NAMELIST.tb_zmidnudge
    Test.@test all(rate.heat[top] .≈ 1 / MA.NAMELIST.tb_taunudge)

    # heat and moisture agree in moist air
    Test.@test rate.heat == rate.moisture

    # dry air relaxes moisture at the timestep
    dry = MA.dales_nudging_rate(z, fill(1.0e-8, length(z)), z_inv; dt = 20.0)
    Test.@test dry.moisture[end] ≈ 1 / 20.0

    # the relaxation never outruns one step (`modtestbed.f90:1570`)
    fast = MA.dales_nudging_rate(z, q_tot, z_inv; timescale = 1.0, dt = 20.0)
    Test.@test fast.heat[end] ≈ 1 / 20.0

    # a q_tot longer than z would otherwise be truncated silently
    Test.@test_throws ErrorException MA.dales_nudging_rate(z, [q_tot; 5.0e-3], z_inv)
end

Test.@testset "the surface fluxes against DALES's own surface series" begin
    # profiles' subfilter fluxes at the lowest face against tmser wtheta, wq and wthetav
    # (`modtimestat.f90:277-279`), five 60 s samples against one 300 s average
    f = MA.surface_fluxes(DIAG_DATE)
    tmser(name) = MA.read_variable(name, DIAG_DATE; file = :tmser, translate_units = false)
    for (name, flux) in (("wtheta", f.wθ_l), ("wq", f.wq_t), ("wthetav", f.wθ_v))
        s = tmser(name)
        Test.@test window_mean(s.data, s.time, f.time) ≈ flux rtol = 1.0e-2
    end
end

Test.@testset "the resolved and subfilter flux partition" begin
    p = MA.flux_partition("wthl", DIAG_DATE)
    # w = 0 at the surface, so the lowest face carries no resolved flux, only subfilter
    Test.@test all(iszero, p.resolved[1, :])
    Test.@test p.subfilter[1, :] ≈ p.total[1, :]
end

Test.@testset "water paths" begin
    # the tmser paths against the profile integral of the five SB3 condensate species
    w = MA.water_paths(DIAG_DATE)
    q(name) = MA.read_variable(name, DIAG_DATE; file = :profiles, translate_units = false)
    cloud_liquid = q("sv005")
    condensate = cloud_liquid.data .+ q("sv002").data .+ q("sv008").data .+
                 q("sv010").data .+ q("sv012").data
    ρ = MA.dales_rhof(DIAG_DATE, Float64).rhof
    path = MA.column_water_path(Float64.(condensate), ρ, Float64.(MA.LES_FACES))
    Test.@test window_mean(w.total, w.time, cloud_liquid.time) ≈ path rtol = 1.0e-2
end

Test.@testset "surface precipitation" begin
    # the tmser split against the lowest-level fall rates of mphysprofiles, on a day whose
    # precipitation is both rain and ice
    date = "20200702"
    p = MA.surface_precipitation(date)
    rate(name) = MA.read_variable(name, date; file = :mphys, translate_units = false)
    rain = rate("rain_rate")
    ρ = MA.dales_rhof(date, Float64).rhof[1, :]
    liquid = ρ .* rain.data[1, :]
    ice = ρ .* (rate("ice_rate").data[1, :] .+ rate("snow_rate").data[1, :] .+
                rate("graupel_rate").data[1, :])
    Test.@test window_mean(p.liquid, p.time, rain.time) ≈ liquid rtol = 1.0e-2
    Test.@test window_mean(p.ice, p.time, rain.time) ≈ ice rtol = 1.0e-2
end
