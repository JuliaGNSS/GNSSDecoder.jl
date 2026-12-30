using Test, GNSSDecoder, BitIntegers, GNSSSignals
using Aqua
using Dictionaries
import Aff3ct

BitIntegers.@define_integers 4000

"""
    to_soft_symbols(bits, num_bits) -> Vector{Float32}

Convert a packed unsigned integer of hard-decision bits (MSB-first) into a
vector of ±1.0f0 soft symbols. The v2 decoder consumes soft symbols
(`Float32`, positive ⇒ bit 0, negative ⇒ bit 1, magnitude ⇒ confidence);
fixtures in this test suite were captured as hard bits, so the test
boundary uses this helper to feed them into the soft API.
"""
function to_soft_symbols(bits::T, num_bits::Int) where {T<:Unsigned}
    out = Vector{Float32}(undef, num_bits)
    for i = 1:num_bits
        shift = num_bits - i
        bit = (bits >> shift) & T(1)
        out[i] = bit == T(0) ? 1.0f0 : -1.0f0
    end
    out
end

include("allocation_utils.jl")
include("test_data_download.jl")

@testset "GNSSDecoder.jl" begin
    @testset "Aqua" begin
        # Aff3ct is referenced from `src/` (Galileo E1B's K=7 NSC Viterbi,
        # issue #37, and the GPS L1C-D LDPC decoders, issue #38), so it
        # needs no stale-dep exemption.
        Aqua.test_all(GNSSDecoder)
    end

    include("api.jl")
    include("gnss_supertype.jl")
    include("signal_accessors.jl")
    include("satellite_time_accessors.jl")
    # Decoder states whose data passes the readiness gate, for the accessors
    # that answer only once it does.
    include("complete_data.jl")
    include("decoded_time.jl")
    include("group_delay.jl")
    include("ephemeris.jl")
    include("ionosphere.jl")
    include("time_parameters.jl")
    include("range_accuracy.jl")
    include("reset_for_another_satellite.jl")
    include("bit_fiddling.jl")
    include("gpsl1.jl")
    # Shared CNAV transmit-chain helpers, consumed by the L5I and L2C tests, and the
    # ISM Packet builder, consumed by the L1C-D subframe 3 page 8 tests as well.
    include("cnav_test_utils.jl")
    include("gps_l1c_d.jl")
    include("gps_l5i.jl")
    include("gps_l2cm.jl")
    # Shared Galileo transmit-chain helpers (the K=7 NSC encoder every Galileo
    # data channel uses), consumed by the E5a and E6-B tests.
    include("galileo_test_utils.jl")
    include("galileo_e1b.jl")
    include("galileo_e5b.jl")
    # Galileo OSNMA reference data from the OSNMA Receiver Guidelines (their test vectors
    # are downloaded on first use), and the subframe and OSNMA records decoded from them
    # (uses the E5b page helpers), skipped without them.
    global OSNMA_TEST_DATA = include_test_data("osnma_test_vectors.jl")
    OSNMA_TEST_DATA && include("galileo_osnma.jl")
    include("galileo_e5a.jl")
    # Galileo HAS test vectors of this package's own design.
    include("has_test_vectors.jl")
    include("galileo_e6b.jl")
    # BeiDou B1I/B3I legacy NAV transmit-chain helpers, consumed by both tests.
    include("dnav_test_utils.jl")
    include("beidou_b1i.jl")
    include("beidou_b3i.jl")
    include("beidou_b1c.jl")
    include("beidou_b2a.jl")
    include("beidou_b2b.jl")
    # Every message type across a week crossover, on the transmit chains above.
    include("week_crossover.jl")

    # v2 shared-utility deep-module tests (issue #36)
    include("storage.jl")
    include("crc.jl")
    include("reed_solomon.jl")
    include("bch_toi.jl")
    include("deinterleave.jl")
    include("alist.jl")
    include("beidou_ldpc.jl")
end
