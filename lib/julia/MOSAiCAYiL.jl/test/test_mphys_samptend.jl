using MOSAiCAYiL: MOSAiCAYiL as MA
using NCDatasets: NCDatasets as NC
using Test: Test

const COORD_NAMES = ("time", "zt", "zm")

Test.@testset "every mphys and samptend variable reads at default settings" begin
    date = "20200503"
    for (file, path) in
        ((:mphys, MA.mphys_path(date)), (:samptend, MA.samptend_path(date)))
        names = NC.NCDataset(path, "r") do ds
            [n for n in keys(ds) if !(n in COORD_NAMES)]
        end
        failed = filter(names) do n
            try
                MA.read_variable(n, date; file)
                false
            catch
                true
            end
        end
        Test.@test isempty(failed)
    end
    # the samptend number family is per mass and needs the density
    NC.NCDataset(MA.samptend_path(date), "r") do ds
        Test.@test MA.ρ_power(ds, "nrtendadvall"; file = :samptend) == 1
    end
end

Test.@testset "a per-mass number is converted by the day's rhof" begin
    date = "20200503"
    ρ = MA.dales_slab_column(date).rhof
    for (name, file) in (("dn_i_inuc", :mphys), ("sv007", :profiles))
        translated = MA.read_variable(name, date; file)
        untranslated = MA.read_variable(name, date; file, translate_units = false)
        Test.@test translated.data == untranslated.data .* ρ
    end
end

Test.@testset "mphys, samptend and profiles share one time and height axis" begin
    date = "20200503"
    axes_of(path) = NC.NCDataset(path, "r") do ds
        (
            vec(Array(NC.variable(ds, "time"))),
            vec(Array(ds["zt"])),
            vec(Array(ds["zm"])),
        )
    end
    reference = axes_of(MA.les_profiles_path(date))
    for path in (MA.mphys_path(date), MA.samptend_path(date))
        Test.@test axes_of(path) == reference
    end
end

# Autoconversion is the one process the archive records twice through different code paths:
# `mphysprofiles.001.nc` writes the cloud-side tendency from `modbulkmicrostat3`, and
# `profiles.001.nc` writes the rain-side one through BULKMICROSTAT3 at genstat's shared
# counter, displaced by one record that `read_variable` undoes.
Test.@testset "autoconversion agrees across its two archive paths" begin
    date = "20200503"
    cloud = MA.read_variable("dq_c_au", date; file = :mphys, translate_units = false)
    rain = MA.read_variable("qrpauto", date; file = :profiles, translate_units = false)
    shared = intersect(Float64.(cloud.time), Float64.(rain.time))
    at(times) = [findfirst(==(t), Float64.(times)) for t in shared]
    a = Float64.(cloud.data[:, at(cloud.time)])
    b = Float64.(rain.data[:, at(rain.time)])
    active = abs.(b) .> 1.0e-20
    Test.@test any(active)
    # the cloud loses exactly what the rain gains
    Test.@test a[active] == -b[active]

    # two cloud droplets per rain drop (`modbulkmicro3.f90:2696-2698`); `dn_c_au` is per unit
    # mass and `npauto` per unit volume, and the density is a 300 s mean applied after averaging
    cloud_n = MA.read_variable("dn_c_au", date; file = :mphys, translate_units = false)
    rain_n = MA.read_variable("npauto", date; file = :profiles, translate_units = false)
    column = MA.dales_slab_column(date, Float64)
    ρ = column.rhof[:, at(column.time)]
    an = Float64.(cloud_n.data[:, at(cloud_n.time)])
    bn = Float64.(rain_n.data[:, at(rain_n.time)])
    active_n = abs.(bn) .> 1.0e-20
    Test.@test any(active_n)
    Test.@test (an .* ρ)[active_n] ≈ (-2 .* bn)[active_n] rtol = 1.0e-3
end
