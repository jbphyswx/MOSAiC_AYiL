using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "the catalog is the archive's day directories" begin
    Test.@test MA.available_dates() == collect(MA.MOSAiCAYiL_dates)
end

Test.@testset "scm_in 20200503" begin
    c = MA.case("20200503")
    fd = MA.testbed_forcing(c)
    # scm_in stores its levels top-down
    Test.@test issorted(fd.z)
    Test.@test length(fd.z) == MA.scm_in_levels(c)
    # the absent surface fluxes are netCDF fill, which must not come back as 9.97e36 W/m²
    Test.@test fd.surface.sensible_heat_flux === missing
    # the blend of the two skins against the file's own t_skin, to about 3 Float32 ulps at 270 K
    Test.@test MA.surface_temperature(fd) ≈ fd.surface.t_skin atol = 1.0e-4
end

Test.@testset "the tabulated inversion is the one the package computes" begin
    date = "20200503"
    thl = MA.read_variable("thl", date; file = :profiles, translate_units = false)
    live = MA.inversion_height(
        Float64.(thl.data[:, 1]), Float64.(thl.z),
        MA.INVERSION_SEARCH_MIN, MA.INVERSION_SEARCH_MAX,
    )
    Test.@test MA.inversion_height(date) == live
end

Test.@testset "the forcing extrapolates below the lowest ERA5 level" begin
    # linearly, as DALES's unclamped `fac` does (`modtestbed.f90:1082-1121`)
    f = MA.testbed_forcing("20200503")
    Test.@test MA.interpolate_forcing(f, [0.0]).ta[1] ≈
               f.ta[1] + (f.ta[2] - f.ta[1]) * (0 - f.z[1]) / (f.z[2] - f.z[1])
end

Test.@testset "day scalars vs scm_in" begin
    c = MA.case("20200503")
    fd = MA.testbed_forcing(c)
    Test.@test MA.latitude(c) == fd.surface.trajectory_latitude
    Test.@test MA.longitude(c) == fd.surface.trajectory_longitude

    # the tabulated CCN against every day's uniform scm_in profile
    disagreeing = String[]
    for d in MA.MOSAiCAYiL_dates
        ymd = MA.date_string(d)
        lo, hi = extrema(MA.testbed_forcing(ymd).n_ccn)
        (lo == hi == MA.n_ccn(ymd)) || push!(disagreeing, ymd)
    end
    Test.@test isempty(disagreeing)
end

Test.@testset "forcing file round-trip" begin
    c = MA.case("20200503")
    direct = MA.testbed_forcing(c)
    mktempdir() do dir
        back = MA.read_forcing_file(MA.write_forcing_file(joinpath(dir, "forcing.nc"), c))
        for name in keys(MA.FORCING_PROFILE_UNITS)
            a, b = getproperty(direct, name), getproperty(back, name)
            Test.@test eltype(a) == eltype(b)
            Test.@test a == b
        end
        for name in keys(MA.FORCING_SURFACE_UNITS)
            Test.@test isequal(getproperty(direct.surface, name), getproperty(back.surface, name))
        end
        Test.@test back.nudging == MA.nudging_parameters(c)
    end
end
