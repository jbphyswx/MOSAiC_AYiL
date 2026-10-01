"""
    build_data_artifact.jl

Fetch the MOSAiC AYiL model configuration and results from Zenodo and populate
the local artifact cache. Normal package use installs this artifact on first use.

This script is useful for manually preparing a cache on a machine.

    julia --project=gen -e 'include("gen/build_data_artifact.jl"); build_data_artifact()'

Zenodo record 10.5281/zenodo.10491362, CC-BY-4.0:
"A year in LES: Standardized daily high-resolution Large Eddy Simulations of the
Arctic boundary layer and clouds during the MOSAiC drift".
"""

using Artifacts: Artifacts
using Downloads: Downloads
using MOSAiCAYiL: MOSAiCAYiL
using SHA: SHA

const NAME = "ayil_config_input_results"
const URL = "https://zenodo.org/api/records/10491362/files/ayil_config_input_results.zip/content"
# The record's published size. The SHA-256 below verifies the downloaded bytes.
const SIZE_BYTES = 910_740_303

artifacts_toml() = joinpath(dirname(@__DIR__), "Artifacts.toml")

"""
    build_data_artifact(; zip = joinpath(tempdir(), "\$NAME.zip"), keep_zip = true)

Download (unless `zip` already holds the right number of bytes), verify, unpack,
and check the content hash against `Artifacts.toml`.
"""
function build_data_artifact(;
    zip::AbstractString = joinpath(tempdir(), "$NAME.zip"),
    keep_zip::Bool = true,
)
    if isfile(zip) && filesize(zip) == SIZE_BYTES
        @info "reusing download" zip
    else
        @info "downloading" URL size_gb = round(SIZE_BYTES / 2^30; digits = 2) zip
        Downloads.download(URL, zip)
        got = filesize(zip)
        got == SIZE_BYTES || error("downloaded $got bytes, the record says $SIZE_BYTES")
    end

    sha256 = bytes2hex(open(SHA.sha256, zip))
    meta = Artifacts.artifact_meta(NAME, artifacts_toml())
    sha256 == meta["zenodo_zip"]["sha256"] || error("Zenodo ZIP SHA-256 mismatch")
    hash = MOSAiCAYiL._artifact_from_zip(zip)
    hash == Artifacts.artifact_hash(NAME, artifacts_toml()) ||
        error("Zenodo artifact tree hash mismatch: got $hash")
    @info "artifact installed" hash path = Artifacts.artifact_path(hash)
    keep_zip || rm(zip; force = true)
    return nothing
end
