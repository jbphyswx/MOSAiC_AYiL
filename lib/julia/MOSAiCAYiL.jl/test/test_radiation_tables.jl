using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "cloud_liquid_optics reproduces the table at its own radii" begin
    t = MA.CLOUD_LIQUID_OPTICS
    wc = 1.0e-4                       # kg/m^3, well above the cutoff
    for band in axes(t.extinction, 2), j in 2:(length(t.r_eff) - 1)
        got = MA.cloud_liquid_optics(band, wc, t.r_eff[j])
        Test.@test got.single_scattering_albedo ≈ t.single_scattering_albedo[j, band]
        Test.@test got.asymmetry ≈ t.asymmetry[j, band]
        Test.@test got.extinction ≈ wc * t.extinction[j, band] / t.water_content[j]
    end
end

Test.@testset "cloud_liquid_optics interpolates as modradfull does" begin
    # modradfull.f90:3100-3106
    t = MA.CLOUD_LIQUID_OPTICS
    wc = 1.0e-4
    band, j = 5, 3
    j1 = j + 1

    # the albedo and the asymmetry are linear in r_eff
    mid = MA.cloud_liquid_optics(band, wc, (t.r_eff[j] + t.r_eff[j1]) / 2)
    Test.@test mid.single_scattering_albedo ≈
               (t.single_scattering_albedo[j, band] + t.single_scattering_albedo[j1, band]) / 2
    Test.@test mid.asymmetry ≈ (t.asymmetry[j, band] + t.asymmetry[j1, band]) / 2

    # the mass extinction is linear in 1/r_eff
    harmonic = MA.cloud_liquid_optics(band, wc, 2 / (1 / t.r_eff[j] + 1 / t.r_eff[j1]))
    β(i) = t.extinction[i, band] / t.water_content[i]
    Test.@test harmonic.extinction ≈ wc * (β(j) + β(j1)) / 2
end

Test.@testset "cloud_liquid_optics clamps rather than extrapolating" begin
    t = MA.CLOUD_LIQUID_OPTICS
    wc = 1.0e-4
    band = 7
    below = MA.cloud_liquid_optics(band, wc, first(t.r_eff) / 2)
    Test.@test below.single_scattering_albedo == t.single_scattering_albedo[1, band]
    Test.@test below.asymmetry == t.asymmetry[1, band]

    above = MA.cloud_liquid_optics(band, wc, last(t.r_eff) * 2)
    n = length(t.r_eff)
    Test.@test above.single_scattering_albedo == t.single_scattering_albedo[n, band]
    Test.@test above.asymmetry == t.asymmetry[n, band]
end

Test.@testset "the cloud table is matched to the radiation bands" begin
    # band centres from cldwtr.inp against band edges from ckd.inp; a reversed order would
    # return another band's optics
    b = MA.RADIATION_BANDS
    Test.@test length(MA.CLOUD_LIQUID_OPTICS.band_centre) == length(b.power)
    for i in eachindex(MA.CLOUD_LIQUID_OPTICS.band_centre)
        Test.@test MA.CLOUD_LIQUID_OPTICS.band_centre[i] ≈ (b.edge[i] + b.edge[i + 1]) / 2
    end
end
