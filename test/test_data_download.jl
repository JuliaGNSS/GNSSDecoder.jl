# Reference documents the tests download from their publishers. Each file is fetched on
# first use, checked against a pinned SHA-256, and cached in GNSSDECODER_TESTDATA_DIR, or
# a temporary directory if unset (CI keeps the directory between runs).
#
# Without them (offline, or the publisher moved or replaced a file), the tests that need
# them are skipped with a warning, unless GNSSDECODER_REQUIRE_TESTDATA is `true`, as on CI.

using Downloads: Downloads
using SHA: sha256

has_sha256(path, expected) = isfile(path) && bytes2hex(open(sha256, path)) == expected

"""
    download_test_data(filename, url, expected_sha256) -> String

Path of the file at `url`, downloaded once into the test data directory as `filename` and
verified by its SHA-256.
"""
function download_test_data(filename::String, url::String, expected_sha256::String)
    dir = get(ENV, "GNSSDECODER_TESTDATA_DIR", tempdir())
    mkpath(dir)
    path = joinpath(dir, filename)
    has_sha256(path, expected_sha256) && return path
    partial = path * ".part"
    try
        Downloads.download(url, partial)
    catch e
        throw(TestDataUnavailable(url, sprint(showerror, e)))
    end
    has_sha256(partial, expected_sha256) || throw(
        TestDataUnavailable(
            url,
            "it does not match its pinned SHA-256: the publisher may have replaced the file",
        ),
    )
    mv(partial, path; force = true)
    return path
end

"""
A reference document that could not be downloaded, or not the one pinned.
"""
struct TestDataUnavailable <: Exception
    url::String
    reason::String
end

Base.showerror(io::IO, e::TestDataUnavailable) =
    print(io, "reference document ", e.url, " unavailable: ", e.reason)

const REQUIRE_TEST_DATA = get(ENV, "GNSSDECODER_REQUIRE_TESTDATA", "false") == "true"

"""
    include_test_data(path) -> Bool

Include `path`, which defines reference data downloaded with `download_test_data`, and
return whether it could. If a document is unavailable, warn, record a skipped test and
return `false`, so the tests that need it can be skipped; with
GNSSDECODER_REQUIRE_TESTDATA set to `true` the error is thrown instead.
"""
function include_test_data(path::String)
    try
        include(path)
        return true
    catch e
        cause = e isa LoadError ? e.error : e
        (cause isa TestDataUnavailable && !REQUIRE_TEST_DATA) || rethrow()
        @warn "Skipping the tests that need $path" exception = cause
        @test_skip "reference data of $path"
        return false
    end
end
