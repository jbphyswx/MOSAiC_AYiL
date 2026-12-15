"""
    MOSAiCAYiLZarrExt

Loads when `Zarr` is available. Reads and writes the 3D fields as a Zarr v3 store.

Zarr.jl presents a store's axes reversed from the order they are written in, so a store
written `(time, z, y, x)` indexes here as `(x, y, z, time)` — the order a fielddump
already has, and nothing is transposed in either direction.
"""
module MOSAiCAYiLZarrExt

using MOSAiCAYiL: MOSAiCAYiL
using Zarr: Zarr

"""The axes a store written here carries, under DALES's own names."""
const COORD_NAMES = ("xt", "xm", "yt", "ym", "zt", "zm", "time")

# --- reading ----------------------------------------------------------------- #

function MOSAiCAYiL.open_zarr(source::AbstractString; consolidated::Bool = true)
    isdir(source) || error("No Zarr store at $source")
    g = Zarr.zopen(source, "r"; consolidated)
    g isa Zarr.ZGroup || error("$source is a Zarr array, not a group of variables")

    coords = Dict{String, Vector}()
    vars = Dict{String, Zarr.ZArray}()
    dims = Dict{String, Tuple}()
    units = Dict{String, String}()
    variable_attrs = Dict{String, Dict{String, Any}}()
    for (name, z) in g.arrays
        if ndims(z) == 1 && name in COORD_NAMES
            coords[name] = vec(z[:])
            continue
        end
        a = Dict{String, Any}(z.attrs)
        vars[name] = z
        dims[name] = something(Zarr.dimension_names(z), ())
        units[name] = get(a, "units", "")
        variable_attrs[name] = a
    end
    attrs = Dict{String, Any}(g.attrs)
    return (; vars, coords, dims, units, attrs, variable_attrs, source)
end

function MOSAiCAYiL.load_zarr(
    source::AbstractString;
    vars = nothing,
    time_indices = Colon(),
    consolidated::Bool = true,
)
    zs = MOSAiCAYiL.open_zarr(source; consolidated)
    fields = Dict{String, Array}()
    for (name, z) in zs.vars
        (vars === nothing || name in vars) || continue
        d = get(zs.dims, name, ())
        idx = ntuple(ndims(z)) do k
            k <= length(d) && d[k] == "time" ? time_indices : Colon()
        end
        fields[name] = z[idx...]
    end
    isempty(fields) && error("No variables selected from $source")
    coords = copy(zs.coords)
    if time_indices !== Colon() && haskey(coords, "time")
        coords["time"] = coords["time"][time_indices]
    end
    return (; zs.dims, coords, fields, zs.units, zs.attrs, zs.source)
end

# --- writing ----------------------------------------------------------------- #


_fill_value(::Type{T}) where {T <: AbstractFloat} = T(NaN)
_fill_value(::Type{T}) where {T} = zero(T)

_coord_units(axis) = axis == "time" ? "s" : "m"

function MOSAiCAYiL.write_zarr(
    dest::AbstractString,
    fd;
    vars = nothing,
    chunks,
    compressor = Zarr.BloscCompressor(cname = "zstd", clevel = 3, shuffle = 2),
    attrs = Dict{String, Any}(),
)
    ispath(dest) && error("$dest already exists")
    selected = sort!(filter(n -> vars === nothing || n in vars, collect(keys(fd.vars))))
    isempty(selected) && error("No fielddump variables selected from $(fd.source)")
    for name in selected
        v = fd.vars[name]
        length(chunks) == ndims(v) && continue
        error(
            "`$name` has $(ndims(v)) axes $(fd.dims[name]) of size $(size(v)); `chunks` \
             gives $(length(chunks)).",
        )
    end

    g = Zarr.zgroup(
        Zarr.DirectoryStore(dest), "", 3;
        attrs = merge(
            Dict{String, Any}("source" => string(fd.source), "n_tiles" => fd.tiles),
            attrs,
        ),
    )

    for axis in sort!(collect(keys(fd.coords)))
        values = fd.coords[axis]
        isempty(values) && continue
        z = Zarr.zcreate(
            eltype(values), g, axis, length(values);
            chunks = (length(values),), fill_value = _fill_value(eltype(values)),
            compressor, attrs = Dict{String, Any}("units" => _coord_units(axis)),
            dimension_names = (axis,),
        )
        z[:] = values
    end

    for name in selected
        v = fd.vars[name]
        d = fd.dims[name]
        z = Zarr.zcreate(
            eltype(v), g, name, size(v)...;
            chunks, fill_value = _fill_value(eltype(v)), compressor,
            attrs = Dict{String, Any}(
                "units" => fd.units[name],
                "dales_fielddump_name" => v.raw,
            ),
            dimension_names = d,
        )
        _write_in_slabs!(z, v, d, chunks)
    end

    Zarr.consolidate_metadata(g)
    return dest
end

# Copy one chunk-row at a time along the decomposed axis, so no variable is ever held whole.
function _write_in_slabs!(z, v, dims, chunks)
    axis = something(findfirst(d -> d in ("yt", "ym"), collect(dims)), 0)
    whole = ntuple(_ -> Colon(), ndims(v))
    if axis == 0
        z[whole...] = v[whole...]
        return z
    end
    for lo in 1:chunks[axis]:size(v, axis)
        hi = min(lo + chunks[axis] - 1, size(v, axis))
        idx = ntuple(k -> k == axis ? (lo:hi) : Colon(), ndims(v))
        z[idx...] = v[idx...]
    end
    return z
end

end
