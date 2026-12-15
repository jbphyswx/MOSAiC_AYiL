using MOSAiCAYiL: MOSAiCAYiL as MA
using Test: Test

Test.@testset "the constants are checkable against the namelist" begin
    nl = MA.namelist("20200503")
    Test.@test MA.namelist_value(Float64, nl, :namfielddump, :dtav) == MA.FIELDDUMP_DT_S
    Test.@test MA.namelist_value(Int, nl, :namfielddump, :khigh) == MA.FIELDDUMP_NZ
    Test.@test MA.namelist_value(Float64, nl, :namgenstat, :timeav) == MA.PROFILES_DT_S
    Test.@test MA.namelist_value(Float64, nl, :namtimestat, :dtav) == MA.TMSER_DT_S
    Test.@test MA.namelist_value(Float64, nl, :run, :runtime) == MA.PUBLISHED_RUNTIME_S
    Test.@test MA.namelist_value(Int, nl, :nammicrophysics, :imicro) == MA.NAMELIST.imicro
    Test.@test MA.namelist_value(Int, nl, :run, :nsv) == MA.NAMELIST.nsv
    Test.@test MA.namelist_value(Float64, nl, :nambulk3, :nc0) == MA.NAMELIST.nc0
    Test.@test MA.namelist_value(Float64, nl, :namtestbed, :tb_taunudge) ==
               MA.NAMELIST.tb_taunudge
    Test.@test MA.namelist_value(Float64, nl, :namtestbed, :tb_zmidnudge) ==
               MA.NAMELIST.tb_zmidnudge
    Test.@test MA.namelist_value(Float64, nl, :namtestbed, :tb_zminnudge) ==
               MA.NAMELIST.tb_zminnudge
    Test.@test MA.namelist_value(Int, nl, :namradiation, :cnstzenithtime) ==
               MA.NAMELIST.cnstzenithtime

    # the profile times the package states against the archive's own axis
    Test.@test collect(MA.PROFILES_TIME) ==
               MA.read_variable("thl", "20200503"; file = :profiles, translate_units = false).time
end

Test.@testset "placeholders refuse to be read as physics" begin
    nl = MA.namelist("20200503")
    for (group, key) in keys(MA.NAMELIST_PLACEHOLDERS)
        # a misspelt table key would make the refusal below pass and leak the placeholder
        Test.@test haskey(nl[group], key)
        Test.@test_throws ErrorException MA.namelist_value(nl, group, key)
    end
end

Test.@testset "the configuration record agrees with the namelist it came from" begin
    nl = MA.namelist("20200503")
    Test.@test MA.namelist_value(Int, nl, :dynamics, :iadv_mom) == MA.ADVECTION.iadv_mom
    Test.@test MA.namelist_value(Int, nl, :dynamics, :iadv_thl) == MA.ADVECTION.iadv_thl
    Test.@test MA.namelist_value(Int, nl, :dynamics, :iadv_sv) ==
               MA.ADVECTION.iadv_sv_namelist
    Test.@test MA.namelist_value(Int, nl, :physics, :iradiation) == MA.RADIATION.iradiation
    Test.@test MA.namelist_value(Float64, nl, :namradiation, :emissurf) ==
               MA.RADIATION.emissurf
    Test.@test MA.namelist_value(Int, nl, :namsurface, :isurf) == MA.SURFACE_LAYER.isurf
    Test.@test MA.namelist_value(Bool, nl, :namsurface, :lmostlocal) ===
               MA.SURFACE_LAYER.lmostlocal
    Test.@test MA.namelist_value(Bool, nl, :namsurface, :larcticstab) ===
               MA.SURFACE_LAYER.larcticstab
    Test.@test MA.namelist_value(Int, nl, :run, :irandom) == MA.PERTURBATIONS.irandom
    Test.@test MA.namelist_value(Float64, nl, :run, :randthl) == MA.PERTURBATIONS.randthl
    Test.@test MA.namelist_value(Float64, nl, :run, :randqt) == MA.PERTURBATIONS.randqt
    Test.@test MA.namelist_value(Bool, nl, :physics, :lcoriol) === MA.CORIOLIS.lcoriol
    Test.@test MA.namelist_value(Bool, nl, :dynamics, :llsadv) === MA.ADVECTION.llsadv
    Test.@test MA.namelist_value(Float64, nl, :dynamics, :cu) == MA.ADVECTION.cu

    # the sponge is in no namelist group, which is why it is recorded in the package
    Test.@test isempty(MA.namelist_groups_with(nl, :ksp))
    Test.@test isempty(MA.namelist_groups_with(nl, :rnu0))
    # and there is no &NAMSUBGRID group at all, so every subgrid input is a Fortran default
    Test.@test !haskey(nl, :namsubgrid)
end

Test.@testset "xday is the only per-day key" begin
    reference = MA.namelist(MA.date_string(first(MA.MOSAiCAYiL_dates)))
    numeric(s) = tryparse(Float64, replace(s, "d" => "e", "D" => "e"))
    disagreeing = String[]
    xday_mismatch = String[]
    for d in MA.MOSAiCAYiL_dates
        ymd = MA.date_string(d)
        nl = MA.namelist(ymd)
        MA.namelist_value(Int, nl, :domain, :xday) == MA.xday(MA.case(ymd)) ||
            push!(xday_mismatch, ymd)
        for (group, entries) in nl, (key, value) in entries
            (group, key) == (:domain, :xday) && continue
            other = get(get(reference, group, Dict{Symbol, String}()), key, nothing)
            if isnothing(other)
                push!(disagreeing, "$ymd &$group $key absent from the reference day")
                continue
            end
            # typed, so "10800" and "10800.0" are the same value
            a, b = numeric(value), numeric(other)
            same = isnothing(a) || isnothing(b) ? value == other : a == b
            same || push!(disagreeing, "$ymd &$group $key: $value vs $other")
        end
    end
    Test.@test isempty(disagreeing)
    Test.@test isempty(xday_mismatch)
end
