# Galileo OSNMA reference data: the Annex B test vectors of the Galileo OSNMA Receiver
# Guidelines, Issue 1.3 (January 2024), and expected values from their Annex A
# (© European Union 2024). The tests download the test vectors from the European GNSS
# Service Centre (`Test_vectors.zip`, "Galileo OSNMA in force Reference Documents" at
# https://www.gsc-europa.eu) and check them against a pinned SHA-256, as GNSS-SDR does for
# its own OSNMA tests.
#
# The archive is downloaded by `download_test_data` (`test_data_download.jl`).
#
# A test vector file holds, per satellite, the E1-B I/NAV stream of one hour: 120 bits per
# page part (114 information bits and 6 tail bits), 30 hexadecimal digits each. Its name
# gives the GST of the first page part. E1-B subframes start 1 s after a GST multiple of
# 30 s, so the page part starting at TOW `t` belongs to the subframe dated
# GST_SF = `t - mod(t, 30)`.

using ZipFile: ZipFile

const OSNMA_TEST_VECTORS_URL = "https://www.gsc-europa.eu/sites/default/files/sites/all/files/Test_vectors.zip"
const OSNMA_TEST_VECTORS_SHA256 = "ef9b9afc6ef9e1c57393415cf2a1dc80c4035e7c06123907ea0bb97dd3ccf370"

osnma_test_vectors_zip() = download_test_data(
    "Galileo_OSNMA_Test_vectors.zip",
    OSNMA_TEST_VECTORS_URL,
    OSNMA_TEST_VECTORS_SHA256,
)

"""
    osnma_test_vector_streams(name) -> Dict{Int,String}

The E1-B stream of each satellite, as hexadecimal digits keyed by SVID, from the test
vector file whose path inside the archive ends in `name`.
"""
function osnma_test_vector_streams(name::AbstractString)
    reader = ZipFile.Reader(osnma_test_vectors_zip())
    try
        file = only(file for file in reader.files if endswith(file.name, name))
        lines = split(read(file, String), '\n'; keepempty = false)
        fields = (split(line, ',') for line in lines[2:end]) # after the header line
        return Dict(parse(Int, f[1]) => String(strip(f[3])) for f in fields)
    finally
        close(reader)
    end
end

"""
Configuration 2 (Annex B.3): from 2023-07-27 00:00:01 GST, WN 1248, TOW 345601. Annex A
works its examples on it.
"""
const OSNMA_CONFIGURATION_2 =
    osnma_test_vector_streams("configuration_2/27_JUL_2023_GST_00_00_01.csv")
const OSNMA_CONFIGURATION_2_FIRST_TOW = 345601

"""
    osnma_page_parts_hex(svid, first_TOW, last_TOW) -> String

The page parts satellite `svid` broadcast in configuration 2, from the one starting at
`first_TOW` to the one starting at `last_TOW` (WN 1248).
"""
function osnma_page_parts_hex(svid::Int, first_TOW::Int, last_TOW::Int)
    first = first_TOW - OSNMA_CONFIGURATION_2_FIRST_TOW
    last = last_TOW - OSNMA_CONFIGURATION_2_FIRST_TOW
    return OSNMA_CONFIGURATION_2[svid][(30*first+1):(30*(last+1))]
end

"""
E02's page parts from TOW 345615 to 345690: the two subframes, GST_SF 345630 and 345660,
whose MACK messages Annex A.6.1 lists, and before them the word that carries the week
number. Annex A.6.3 tabulates the pages of the first.
"""
const OSNMA_E02_FIRST_TOW = 345615
const OSNMA_E02_LAST_TOW = 345690

"""
Seven satellites whose page parts from TOW 345979 (the word that carries the week number)
to the given TOW hold the whole DSM-KROOT with DSM ID 4: blocks 1-7 in the subframe GST_SF
345990, and block 0 from E15 in the subframe after.
"""
const OSNMA_DSM_KROOT_FIRST_TOW = 345979
const OSNMA_DSM_KROOT_LAST_TOWS = Dict(
    9 => 346020,
    2 => 346020,
    3 => 346020,
    4 => 346020,
    5 => 346020,
    30 => 346020,
    15 => 346050,
)

"""
The NMA Header Annex A.3 lists: NMAS operational, CID 0, CPKS nominal.
"""
const OSNMA_ANNEX_A_NMA_HEADER = 0b10000010

"""
The MACK messages E02 broadcast in the subframes GST_SF 345630 and 345660 (WN 1248),
Annex A.6.1.
"""
const OSNMA_ANNEX_A_MACK = Dict(
    345630 =>
        "4DA9D1D763DE4FDE4439ED5A180F765C4FFE3D1B0FE7025D4D0A02CF4947DAFF180" *
        "C0F97FF3ABD2312C42DC3A3CDB117FAADB83B5F0B6FEA88EB0000",
    345660 =>
        "E37BC4F858B08F0726A9000C12057BB238C883024FC8FB247323050F91F230FE4D0" *
        "2CF2F1C4D28C1220F2E9C651C410CFF23D370497D28AB4B140000",
)

"""
The 832-bit DSM-KROOT of Annex A.4: 8 blocks, the chain with CIDKR 0.
"""
const OSNMA_ANNEX_A_DSM_KROOT =
    "2210492204E060610BDF26D77B5BF8C9CBFCF70422081475FD445DF0FFF8CD88299FA4605" *
    "800207BFEBEAC55024053F30F7C69B35C15E60800AC3B6FE3ED0639952F7B028D8686744596" *
    "1FFE94FB226BFF7006E0C451EE3F8728C177FB5E130DA4B44BBE7EC29522"
