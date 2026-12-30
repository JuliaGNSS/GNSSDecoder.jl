# Galileo E6-B C/NAV (High Accuracy Service) decoder tests.
#
# The test vectors are this package's own, from `has_test_vectors.jl`: a sample C/NAV page
# and two complete HAS messages, given field by field and as the pages that broadcast
# them. The Reed-Solomon layer underneath is tested separately in `reed_solomon.jl`.
#
# As in the E5a tests, each page is encoded through the transmit chain (rate-1/2 K=7 NSC
# convolutional code with G2 inverted, 123×8 block interleave, 16-symbol sync prefix,
# shared helpers in `galileo_test_utils.jl`) to synthesise the on-air soft-bit stream, and
# the full `decode` path is driven from there. The decoded fields are compared with every
# field the messages were built from, by a builder that shares no code with the parser;
# the reassembled octets and the sample page, its CRC included, are compared with the
# frozen vectors.

using Unitful: Hz
using GNSSDecoder: crc24q

"""
C/NAV synchronisation pattern `1011011101110000` (HAS SIS ICD §2.3.1).
"""
const GALILEO_E6B_SYNC = (1, 0, 1, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0, 0, 0, 0)

"""
    e6b_page_bits(header, encoded_page; reserved) -> Vector{Bool}

Build the 486 information bits of one C/NAV page from a 24-bit HAS Page Header
and 53 HAS Encoded Page octets, appending the CRC-24Q over the leading 462 bits
(HAS SIS ICD Table 5, §2.3.3). The 14 reserved bits default to all ones, as they
are in `HAS_SAMPLE_PAGE_HEX`.
"""
function e6b_page_bits(
    header::Integer,
    encoded_page::AbstractVector{UInt8};
    reserved = 0x3fff,
)
    bits = Bool[]
    galileo_push_field!(bits, reserved, 14)
    galileo_push_field!(bits, header, 24)
    for octet in encoded_page
        galileo_push_field!(bits, octet, 8)
    end
    @assert length(bits) == 462
    galileo_push_field!(bits, crc24q(bits), 24)
    @assert length(bits) == 486
    bits
end

"""
Compose a 24-bit HAS Page Header (HAS SIS ICD Table 7: HASS, reserved, MT, MID, MS, PID).
"""
function e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 4, page_id = 40)
    bits = Bool[]
    galileo_push_field!(bits, has_status, 2)
    galileo_push_field!(bits, 0, 2)                    # reserved
    galileo_push_field!(bits, MT, 2)
    galileo_push_field!(bits, MID, 5)
    galileo_push_field!(bits, MS - 1, 5)     # "0" = 1 page (Table 8)
    galileo_push_field!(bits, page_id, 8)
    value = UInt32(0)
    for b in bits
        value = (value << 1) | UInt32(b)
    end
    value
end

"""
Concatenate C/NAV pages (1000 on-air symbols each, from 486 information bits)
into a soft-bit stream, closed by a trailing sync pattern so the final page's
window is bounded by the next page's sync.
"""
e6b_symbol_stream(pages::Vector{Vector{Bool}}) =
    galileo_symbol_stream(pages, GALILEO_E6B_SYNC, 123)

"""
The 486 bits of the sample C/NAV page, taken verbatim from `HAS_SAMPLE_PAGE_HEX`.
"""
function e6b_sample_page_bits()
    value = parse(BigInt, HAS_SAMPLE_PAGE_HEX; base = 16)
    Bool[(value >> (512 - i)) & 1 == 1 for i = 1:486]
end

"""
Pages of one example of `has_test_vectors.jl`, wrapped in HAS Page Headers.
`has_status` defaults to operational so the decoder reports the satellite as usable.
"""
function e6b_example_pages(example; has_status = 1, MID = example.MID)
    map(enumerate(example.page_ids)) do (index, page_id)
        octets = hex2bytes(example.encoded_pages_hex[index])
        header = e6b_header(; has_status, MT = example.MT, MID, MS = example.MS, page_id)
        e6b_page_bits(header, octets)
    end
end

"""
Drive `decode` over a whole symbol stream in one call.
"""
e6b_decode_stream(state, stream) = decode!(state, stream, length(stream))

"""
The value of a correction field as decoded from its broadcast value `raw`: `nothing` for
its "data not available" value, else `raw` times its scale factor `lsb`.
"""
has_scaled(raw, not_available, lsb) = raw == not_available ? nothing : raw * lsb

"""
The fields `names` of every entry of `entries`, one tuple per entry.
"""
has_fields(entries, names...) =
    [map(name -> getproperty(entry, name), names) for entry in entries]

@testset "Galileo E6-B constructor" begin
    decoder = GalileoE6BDecoderState(1)
    @test decoder.prn == 1
    @test decoder.data isa GalileoE6BData
    @test decoder.constants.sync_unit_length == 1000
    @test decoder.constants.preamble_length == 16
    @test decoder.constants.preamble == 0b1011011101110000
    @test decoder.constants.preamble == 0xB770
    @test get_signal_type(decoder) == GalileoE6B
    @test get_band(decoder) == E6()
    @test get_bit_rate(decoder) == 1000Hz
    # C/NAV rides on E6-B; E6-C is the dataless pilot, so only E6-B maps to a
    # decoder. Checked by method existence rather than by constructing the
    # signal, which would build its spreading-code table.
    @test hasmethod(GNSSDecoderState, Tuple{GalileoE6B,Int})
    @test !hasmethod(GNSSDecoderState, Tuple{GalileoE6C,Int})
    # No ephemeris of its own — corrections only.
    @test !has_positioning_data(decoder)
    @test !is_sat_healthy(decoder)
end

@testset "Galileo E6-B validity interval table" begin
    # ICD Table 23, with 15 reserved.
    @test GNSSDecoder.e6b_validity_interval(0) == 5
    @test GNSSDecoder.e6b_validity_interval(5) == 60
    @test GNSSDecoder.e6b_validity_interval(10) == 300
    @test GNSSDecoder.e6b_validity_interval(14) == 3600
    @test isnothing(GNSSDecoder.e6b_validity_interval(15))
end

@testset "Galileo E6-B page layout of the sample C/NAV page" begin
    bits = e6b_sample_page_bits()
    @test length(bits) == 486
    # The page carries its frozen checksum: CRC-24Q over all 486 bits (462 message +
    # 24 CRC) must vanish.
    @test crc24q(bits) == 0
    # ...and the 462-bit scope reproduces the broadcast checksum exactly.
    stored = UInt32(0)
    for b in bits[463:486]
        stored = (stored << 1) | UInt32(b)
    end
    @test crc24q(bits[1:462]) == stored
    # Reserved field is all ones in this page.
    @test all(bits[1:14])

    # Re-encode the page and drive it through the production decode path:
    # sync → 123×8 deinterleave → Viterbi → CRC → header → encoded-page octets.
    decoder = GalileoE6BDecoderState(1)
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream([bits]))
    # MS = 16, so one page cannot complete the message; it must be held.
    groups = decoder.cache.page_groups
    @test haskey(groups, HAS_SAMPLE_PAGE_HEADER.MID)
    group = groups[HAS_SAMPLE_PAGE_HEADER.MID]
    @test group.MT == HAS_SAMPLE_PAGE_HEADER.MT
    @test group.MS == HAS_SAMPLE_PAGE_HEADER.MS
    @test length(group.page_ids) == 1
    @test group.page_ids[1] == HAS_SAMPLE_PAGE_HEADER.page_id
    @test group.octets[1, :] == hex2bytes(HAS_SAMPLE_ENCODED_PAGE_HEX)
    # HAS status 0 = test mode: decoded, but not reported as usable.
    @test decoder.raw_data.HASS == GNSSDecoder.has_test_mode
    @test !is_sat_healthy(decoder)
    @test isnothing(decoder.data.message)
end

@testset "Galileo E6-B FEC round-trip" begin
    # Encoding a page and decoding it back through the production Viterbi path
    # must recover the exact 486 info bits — confirms the 123×8 deinterleave, the
    # G2 sign flip, and the AFF3CT Viterbi configuration are mutually consistent.
    decoder = GalileoE6BDecoderState(1)
    rng = MersenneTwister(20260821)
    for _ = 1:3
        octets = rand(rng, UInt8, 53)
        header = e6b_header(; has_status = 1, MT = 1, MID = 7, MS = 4, page_id = 200)
        bits = e6b_page_bits(header, octets)
        on_air = GNSSDecoder.interleave(galileo_conv_encode(bits), 123, 8)
        recovered = GNSSDecoder.galileo_viterbi(
            decoder.cache.viterbi,
            on_air,
            GNSSDecoder.E6B_INTERLEAVER_COLUMNS,
            GNSSDecoder.UInt512,
        )
        expected = GNSSDecoder.UInt512(0)
        for b in bits
            expected = (expected << 1) | GNSSDecoder.UInt512(b)
        end
        @test recovered == expected
    end
end

@testset "Galileo HAS test vectors encode their contents" begin
    # The frozen octets are the messages built from the contents the decode tests check
    # against, and the frozen pages are what this package's RS(255, 32) code encodes
    # them to: the contents, the vectors and the code cannot drift apart.
    for (example, content) in
        ((HAS_EXAMPLE_1, HAS_EXAMPLE_1_CONTENT), (HAS_EXAMPLE_2, HAS_EXAMPLE_2_CONTENT))
        message = has_message_octets(content, example.MS)
        @test message == has_octets(example.message_octets_hex...)
        @test has_encode_pages(message, example.MS, example.page_ids) ==
              hex2bytes.(example.encoded_pages_hex)
    end
    # A systematic Page ID p ≤ MS broadcasts the non-encoded page M_p itself.
    @test HAS_EXAMPLE_1.page_ids[1:3] == [3, 8, 14]
    @test HAS_EXAMPLE_1.encoded_pages_hex[1:3] ==
          HAS_EXAMPLE_1.message_octets_hex[[3, 8, 14]]
    # The sample page is example 1's Page ID 40, in test mode.
    header = e6b_header(; has_status = 0, MT = 1, MID = 12, MS = 16, page_id = 40)
    @test e6b_page_bits(header, hex2bytes(HAS_SAMPLE_ENCODED_PAGE_HEX)) ==
          e6b_sample_page_bits()
end

@testset "Galileo E6-B HPVRS reassembly of the HAS examples" begin
    # The step between "k valid pages collected" and "a HAS message": the
    # Reed-Solomon erasure decode. Checked against the frozen message octets,
    # independently of how they are later parsed — so a reassembly error cannot hide
    # behind a compensating parse error.
    for example in (HAS_EXAMPLE_1, HAS_EXAMPLE_2)
        cache = GNSSDecoder.GalileoE6BCache()
        group = nothing
        for (index, page_id) in enumerate(example.page_ids)
            octets = hex2bytes(example.encoded_pages_hex[index])
            group = GNSSDecoder.e6b_collect_page!(
                cache,
                example.MID,
                example.MT,
                example.MS,
                page_id,
            ) do row
                row .= octets
            end
        end
        # Only the last page completes the group.
        @test !isnothing(group)
        @test length(group.page_ids) == example.MS
        octets = Vector{UInt8}(undef, example.MS * 53)
        @test GNSSDecoder.e6b_reassemble_message!(
            octets,
            GNSSDecoder.RSErasureScratch(32),
            group,
        ) == length(octets)
        @test octets == has_octets(example.message_octets_hex...)
    end
end

@testset "Galileo E6-B decodes HAS example 1" begin
    content = HAS_EXAMPLE_1_CONTENT
    decoder = GalileoE6BDecoderState(1)
    pages = e6b_example_pages(HAS_EXAMPLE_1)
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream(pages))
    # A completed message clears its page group.
    @test isempty(decoder.cache.page_groups)
    @test decoder.raw_data.HASS == GNSSDecoder.has_operational_mode
    @test is_sat_healthy(decoder)
    # Corrections are published immediately (nothing left to corroborate).
    @test decoder.data == decoder.raw_data

    message = decoder.data.message
    @test !isnothing(message)
    @test message.message_id == 12
    @test message.message_type == 1
    @test message.message_size == 16
    # Message header: TOH 1820, flags [1 1 0 0 1 1], Mask ID 4, IOD Set ID 21.
    @test message.TOH == 1820
    @test message.mask_id == 4
    @test message.IOD_set_id == 21
    @test !isnothing(message.mask)
    @test !isnothing(message.orbit_corrections)
    @test isnothing(message.clock_corrections)
    @test isnothing(message.clock_subset_corrections)
    @test !isnothing(message.code_biases)
    @test !isnothing(message.phase_biases)

    # Mask: N_sys = 2; GPS (GNSS ID 0) with 29 satellites, signals {0, 7, 9} and a Cell
    # Mask; Galileo (GNSS ID 2) with 26 satellites, signals {1, 4, 8, 15} and none.
    mask = message.mask
    @test mask.mask_id == 4
    @test length(mask.satellite_masks) == 2
    gps, galileo = mask.satellite_masks
    @test gps.GNSS_ID == 0
    @test gps.SVIDs == vcat(1:3, 5:10, 12:17, 19:32)
    @test gps.signal_indices == [0, 7, 9]
    @test gps.cell_mask == content.mask[1].cell_mask
    @test gps.cell_mask[1:4, :] == Bool[1 1 1; 1 1 0; 1 0 0; 1 1 0]
    @test gps.nav_message_index == 0
    @test galileo.GNSS_ID == 2
    @test galileo.SVIDs == content.mask[2].SVIDs
    @test galileo.signal_indices == [1, 4, 8, 15]
    @test isnothing(galileo.cell_mask)
    @test galileo.nav_message_index == 0
    @test sum(length(m.SVIDs) for m in mask.satellite_masks) == 55
    # The mask is remembered under its Mask ID for later messages.
    @test decoder.data.masks[4] == mask

    # Orbit corrections: Validity Interval Index 11 = 600 s, one entry per masked
    # satellite, GPS first.
    orbit = message.orbit_corrections
    expected = content.orbit.corrections
    @test orbit.validity_interval == 600
    @test orbit.mask_id == 4 && orbit.IOD_set_id == 21 && orbit.TOH == 1820
    ids = (:GNSS_ID, :SVID, :IOD_ref)
    @test has_fields(orbit.corrections, ids...) == has_fields(expected, ids...)
    @test isequal(
        [c.δ_radial for c in orbit.corrections],
        [has_scaled(e.radial, HAS_RADIAL_NOT_AVAILABLE, 0.0025) for e in expected],
    )
    @test isequal(
        [c.δ_in_track for c in orbit.corrections],
        [has_scaled(e.in_track, HAS_TRACK_NOT_AVAILABLE, 0.008) for e in expected],
    )
    @test isequal(
        [c.δ_cross_track for c in orbit.corrections],
        [has_scaled(e.cross_track, HAS_TRACK_NOT_AVAILABLE, 0.008) for e in expected],
    )
    let c = orbit.corrections[1]     # G01: 37, -7.1450, -10.5120, -0.9280
        @test (c.GNSS_ID, c.SVID, c.IOD_ref) == (0, 1, 37)
        @test c.δ_radial ≈ -7.145
        @test c.δ_in_track ≈ -10.512
        @test c.δ_cross_track ≈ -0.928
    end
    let c = orbit.corrections[2]     # G02: the "data not available" sentinels
        @test (c.GNSS_ID, c.SVID, c.IOD_ref) == (0, 2, 0)
        @test isnothing(c.δ_radial)
        @test isnothing(c.δ_in_track)
        @test isnothing(c.δ_cross_track)
    end
    let c = orbit.corrections[3]     # G03: the ends of each range (ICD Table 25)
        @test c.δ_radial ≈ 10.2375
        @test c.δ_in_track ≈ -16.376
        @test c.δ_cross_track ≈ 16.376
    end
    let c = orbit.corrections[30]    # E02: a Reference IOD only 10 bits can hold
        @test (c.GNSS_ID, c.SVID, c.IOD_ref) == (2, 2, 646)
        @test c.δ_radial ≈ 0.6275
        @test c.δ_in_track ≈ -4.256
        @test c.δ_cross_track ≈ -11.576
    end
    # A single field unavailable leaves the others.
    let c = orbit.corrections[40]    # E13
        @test isnothing(c.δ_radial)
        @test c.δ_in_track ≈ -11.136
        @test c.δ_cross_track ≈ 11.864
    end
    let c = orbit.corrections[41]    # E14
        @test c.δ_radial ≈ -6.31
        @test c.δ_in_track ≈ -5.272
        @test isnothing(c.δ_cross_track)
    end

    # Code biases: Validity Interval Index 13 = 1800 s. GPS carries one to three biases
    # per satellite as the Cell Mask dictates (57 in all); Galileo carries four for each
    # of its 26.
    code = message.code_biases
    expected = content.code_biases.biases
    @test code.validity_interval == 1800
    @test length(code.corrections) == 161
    @test count(c -> c.GNSS_ID == 0, code.corrections) == 57
    @test count(c -> c.GNSS_ID == 2, code.corrections) == 104
    cells = (:GNSS_ID, :SVID, :signal_index)
    @test has_fields(code.corrections, cells...) == has_fields(expected, cells...)
    @test isequal(
        [c.bias for c in code.corrections],
        [has_scaled(e.bias, HAS_BIAS_NOT_AVAILABLE, 0.02) for e in expected],
    )
    @test [c.signal_index for c in code.corrections[1:7]] == [0, 7, 9, 0, 7, 0, 0]
    @test [c.SVID for c in code.corrections[1:7]] == [1, 1, 1, 2, 2, 3, 5]
    @test [c.bias for c in code.corrections[1:4]] ≈ [-16.24, -12.02, -7.8, -3.58]
    @test isnothing(code.corrections[5].bias)
    @test code.corrections[6].bias ≈ 20.46
    @test code.corrections[7].bias ≈ -20.46
    let e02 = filter(c -> c.GNSS_ID == 2 && c.SVID == 2, code.corrections)
        @test [c.signal_index for c in e02] == [1, 4, 8, 15]
        @test e02[1].bias ≈ 19.6
    end

    # Phase biases: Validity Interval Index 6 = 90 s, over the same cells, with every
    # Phase Discontinuity Indicator value. Galileo's signal 15 has none available: the
    # case a decoder that folds the sentinel to 0.0 would silently corrupt.
    phase = message.phase_biases
    expected = content.phase_biases.biases
    @test phase.validity_interval == 90
    @test length(phase.corrections) == 161
    @test has_fields(phase.corrections, cells...) == has_fields(expected, cells...)
    @test isequal(
        [c.bias for c in phase.corrections],
        [has_scaled(e.bias, HAS_BIAS_NOT_AVAILABLE, 0.01) for e in expected],
    )
    @test has_fields(phase.corrections, :phase_discontinuity_indicator) ==
          has_fields(expected, :phase_discontinuity_indicator)
    @test [c.bias for c in phase.corrections[1:3]] ≈ [-8.66, -7.09, -5.52]
    @test [c.phase_discontinuity_indicator for c in phase.corrections[1:4]] == [1, 2, 3, 0]
    @test all(isnothing(c.bias) == (c.signal_index == 15) for c in phase.corrections)
end

@testset "Galileo E6-B decodes HAS example 2" begin
    # Example 2 is a clock-only message that references the mask of another
    # message by Mask ID, so it can only be parsed once example 1's mask is in.
    decoder = GalileoE6BDecoderState(1)
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_2)))

    message = decoder.data.message
    @test message.message_id == 27
    @test message.message_size == 2
    # Message header: TOH 3599, flags [0 0 1 0 0 0], Mask ID 4, IOD Set ID 21.
    @test message.TOH == 3599
    @test message.mask_id == 4
    @test message.IOD_set_id == 21
    @test isnothing(message.mask)          # referenced, not carried
    @test isnothing(message.orbit_corrections)
    @test !isnothing(message.clock_corrections)
    @test isnothing(message.clock_subset_corrections)
    @test isnothing(message.code_biases)
    @test isnothing(message.phase_biases)
    # The earlier message's blocks survive; only the clock block is replaced.
    @test !isnothing(decoder.data.orbit_corrections)
    @test !isnothing(decoder.data.code_biases)
    @test decoder.data.clock_corrections === message.clock_corrections

    clock = message.clock_corrections
    expected = HAS_EXAMPLE_2_CONTENT.clock.corrections
    @test clock.validity_interval == 20     # Validity Interval Index 3
    @test length(clock.corrections) == 55
    @test has_fields(clock.corrections, :GNSS_ID, :SVID) ==
          has_fields(expected, :GNSS_ID, :SVID)
    # Table 29 maps the Delta Clock Multiplier fields, 0 for GPS and 2 for Galileo, to
    # the multipliers 1 and 3: the field is not the multiplier itself.
    @test all(c.multiplier == 1 for c in clock.corrections if c.GNSS_ID == 0)
    @test all(c.multiplier == 3 for c in clock.corrections if c.GNSS_ID == 2)
    # Scaled as broadcast, then multiplied: the parser's order of operations.
    δ_clock = [
        e.δ_clock in (HAS_CLOCK_NOT_AVAILABLE, HAS_CLOCK_DO_NOT_USE) ? nothing :
        e.δ_clock * 0.0025 * (e.GNSS_ID == 0 ? 1 : 3) for e in expected
    ]
    @test isequal([c.δ_clock for c in clock.corrections], δ_clock)
    do_not_use = [e.δ_clock == HAS_CLOCK_DO_NOT_USE for e in expected]
    @test [c.do_not_use for c in clock.corrections] == do_not_use
    let c = clock.corrections[1]            # G01: -8.8075 × 1
        @test (c.GNSS_ID, c.SVID) == (0, 1)
        @test c.δ_clock ≈ -8.8075
        @test !c.do_not_use
    end
    let c = clock.corrections[2]            # G02: data not available
        @test (c.GNSS_ID, c.SVID) == (0, 2)
        @test isnothing(c.δ_clock)
        @test !c.do_not_use
    end
    let c = clock.corrections[5]            # G06: the most negative value, -10.2375 × 1
        @test (c.GNSS_ID, c.SVID) == (0, 6)
        @test c.δ_clock ≈ -10.2375
    end
    let c = clock.corrections[30]           # E02: -8.355 × 3
        @test (c.GNSS_ID, c.SVID) == (2, 2)
        @test c.δ_clock ≈ -8.355 * 3
    end
    let c = clock.corrections[33]           # E05: satellite shall not be used
        @test (c.GNSS_ID, c.SVID) == (2, 5)
        @test isnothing(c.δ_clock)
        @test c.do_not_use
    end
    let c = clock.corrections[55]           # E36: 6.86 × 3
        @test (c.GNSS_ID, c.SVID) == (2, 36)
        @test c.δ_clock ≈ 6.86 * 3
    end
end

@testset "Galileo E6-B holds a message until its mask arrives" begin
    # Reverse the order: the clock-only message arrives first, with no mask to
    # size its block. The ICD gives no recovery for this, but masks recur every
    # few messages, so the message is held and re-parsed once one lands.
    decoder = GalileoE6BDecoderState(1)
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_2)))
    @test isnothing(decoder.data.clock_corrections)
    @test isnothing(decoder.data.message)
    @test !isnothing(decoder.cache.pending_message[])

    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    @test isnothing(decoder.cache.pending_message[])
    # Both messages are now applied: the mask message's blocks and the held
    # clock block.
    @test !isnothing(decoder.data.orbit_corrections)
    @test !isnothing(decoder.data.clock_corrections)
    @test length(decoder.data.clock_corrections.corrections) == 55
    @test decoder.data.clock_corrections.corrections[1].δ_clock ≈ -8.8075

    # ...and the released orphan is merged *underneath* the message that unlocked
    # it, not on top. The orphan completed earlier, so it must not win the
    # single-valued header fields, nor replace a block of the same kind that the
    # newer message carried. Example 1 is the message that just completed here, so
    # it — not the held example 2 — is the one published as "most recent".
    @test decoder.data.message.message_id == HAS_EXAMPLE_1.MID
    @test decoder.data.message.TOH == 1820
    @test decoder.data.message.mask_id == 4
    @test decoder.data.message.IOD_set_id == 21
    @test !isnothing(decoder.data.message.orbit_corrections)
    # Every block each message carried is still published — the orphan's clock
    # block and the newer message's orbit/code/phase blocks do not collide.
    @test !isnothing(decoder.data.code_biases)
    @test !isnothing(decoder.data.phase_biases)
    # Arrival order aside, the outcome matches feeding them the other way round.
    forward = GalileoE6BDecoderState(1)
    forward =
        e6b_decode_stream(forward, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    @test decoder.data.orbit_corrections == forward.data.orbit_corrections
    @test decoder.data.code_biases == forward.data.code_biases
    @test decoder.data.message == forward.data.message
end

"""
Pack a bit vector into whole octets, zero-padding the tail — the shape
`parse_has_message!` reads a reassembled HAS message in.
"""
function e6b_message_octets(bits::Vector{Bool})
    padded = vcat(bits, falses(mod(-length(bits), 8)))
    map(1:8:length(padded)) do i
        reduce((acc, b) -> (acc << 1) | UInt8(b), padded[i:(i+7)]; init = UInt8(0))
    end
end

"""
Parse `octets` as one whole HAS message (ID 1, type 1, size 1, no mask) with a
fresh parser, so the result owns its blocks.
"""
parse_has_message(octets::Vector{UInt8}) = GNSSDecoder.parse_has_message!(
    GNSSDecoder.GalileoHASParser(),
    octets,
    length(octets),
    1,
    1,
    1,
    nothing,
)

"""
The 32 MT1 header bits (HAS SIS ICD Table 12).
"""
function e6b_mt1_header_bits(;
    TOH = 0,
    mask = false,
    orbit = false,
    clock_full = false,
    clock_subset = false,
    code_bias = false,
    phase_bias = false,
    Mask_ID = 0,
    IOD_Set_ID = 0,
)
    bits = Bool[]
    galileo_push_field!(bits, TOH, 12)
    append!(bits, (mask, orbit, clock_full, clock_subset, code_bias, phase_bias))
    galileo_push_field!(bits, 0, 4)          # reserved
    galileo_push_field!(bits, Mask_ID, 5)
    galileo_push_field!(bits, IOD_Set_ID, 5)
    @assert length(bits) == 32
    bits
end

"""
One constellation's entry in a Mask block (ICD Table 16), with no Cell Mask.
"""
function e6b_system_mask_bits(; GNSS_ID, satellite_mask, signal_mask, nav_message = 0)
    bits = Bool[]
    galileo_push_field!(bits, GNSS_ID, 4)
    galileo_push_field!(bits, satellite_mask, 40)
    galileo_push_field!(bits, signal_mask, 16)
    push!(bits, false)                   # Cell Mask Availability Flag
    galileo_push_field!(bits, nav_message, 3)
    bits
end

@testset "Galileo E6-B rejects the reserved Nsys and Nsys_sub values" begin
    # One GPS satellite (index 0 = PRN 1) on one signal, for the positive controls.
    one_gps_system = e6b_system_mask_bits(;
        GNSS_ID = 0,
        satellite_mask = UInt64(1) << 39,
        signal_mask = UInt16(1) << 15,
    )

    @testset "Nsys = 0 is reserved" begin
        # ICD §5.2.1: Nsys assumes "values from 1 to 15 (value \"0\" is Reserved)".
        # An accepted zero would cache a mask correcting nothing under a real Mask
        # ID, which would then satisfy later Mask Flag = 0 messages instead of
        # holding them until the genuine mask arrives.
        bits = vcat(
            e6b_mt1_header_bits(; mask = true, Mask_ID = 7),
            galileo_push_field!(Bool[], 0, 4),      # Nsys = 0
            galileo_push_field!(Bool[], 0, 6),      # reserved
        )
        @test isnothing(parse_has_message(e6b_message_octets(bits)))
        # Positive control: the same message with Nsys = 1 parses, so the
        # rejection above is the zero and not the framing.
        bits = vcat(
            e6b_mt1_header_bits(; mask = true, Mask_ID = 7),
            galileo_push_field!(Bool[], 1, 4),
            one_gps_system,
            galileo_push_field!(Bool[], 0, 6),
        )
        message = parse_has_message(e6b_message_octets(bits))
        @test message isa GalileoHASMessage
        @test message.mask.mask_id == 7
        @test message.mask.satellite_masks[1].SVIDs == [1]
    end

    @testset "Nsys_sub = 0 ends the Clock Subset block" begin
        # The ICD does not reserve Nsys_sub = 0 (Table 32), but a subset block
        # correcting no constellation is vacuous and would otherwise publish an
        # empty `clock_subset_corrections` over a good one.
        bits = vcat(
            e6b_mt1_header_bits(; mask = true, clock_subset = true, Mask_ID = 3),
            galileo_push_field!(Bool[], 1, 4),
            one_gps_system,
            galileo_push_field!(Bool[], 0, 6),
            galileo_push_field!(Bool[], 5, 4),      # Validity Interval Index
            galileo_push_field!(Bool[], 0, 4),      # Nsys_sub = 0
        )
        message = parse_has_message(e6b_message_octets(bits))
        # The mask parsed before the bad block survives; the block itself does not.
        @test message isa GalileoHASMessage
        @test !isnothing(message.mask)
        @test isnothing(message.clock_subset_corrections)
        # Positive control: Nsys_sub = 1 for the masked GPS satellite decodes.
        bits = vcat(
            e6b_mt1_header_bits(; mask = true, clock_subset = true, Mask_ID = 3),
            galileo_push_field!(Bool[], 1, 4),
            one_gps_system,
            galileo_push_field!(Bool[], 0, 6),
            galileo_push_field!(Bool[], 5, 4),      # Validity Interval Index 5 = 60 s
            galileo_push_field!(Bool[], 1, 4),      # Nsys_sub = 1
            galileo_push_field!(Bool[], 0, 4),      # GNSS ID 0 = GPS
            galileo_push_field!(Bool[], 2, 2),      # Delta Clock Multiplier field 2 → ×3
            Bool[true],                         # satellite submask: the one satellite
            galileo_push_field!(Bool[], 400, 13),   # Delta Clock C0 = 400 × 0.0025 m
        )
        message = parse_has_message(e6b_message_octets(bits))
        subset = message.clock_subset_corrections
        @test !isnothing(subset)
        @test subset.validity_interval == 60
        @test length(subset.corrections) == 1
        @test subset.corrections[1].SVID == 1
        @test subset.corrections[1].multiplier == 3
        @test subset.corrections[1].δ_clock ≈ 400 * 0.0025 * 3
    end
end

@testset "Galileo E6-B arms the framework time-reference counter" begin
    # `num_bits_since_time_reference` is documented as symbols since the
    # last valid sync, `nothing` meaning "not yet synchronised". A locked E6-B
    # decoder must not keep reporting `nothing` — that is how a consumer tells a
    # tracking decoder from a dead one.
    decoder = GalileoE6BDecoderState(1)
    @test isnothing(decoder.num_bits_since_time_reference)
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    # Re-armed to the trailing next-page sync that `drain_after_sync!` keeps.
    @test decoder.num_bits_since_time_reference == decoder.constants.preamble_length
    # A page whose contents are unusable still framed correctly, so it re-arms too.
    dummy = e6b_page_bits(0xAF3BC3, hex2bytes(HAS_EXAMPLE_1.encoded_pages_hex[1]))
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream([dummy]))
    @test decoder.num_bits_since_time_reference == decoder.constants.preamble_length
end

@testset "Galileo E6-B expires a held message with its page groups" begin
    # The orphan slot has the same 150 s deadline as an incomplete page group:
    # past it, the corrections it carries have outlived their validity intervals,
    # so a late mask must not resurrect them.
    dummy = e6b_page_bits(0xAF3BC3, hex2bytes(HAS_EXAMPLE_1.encoded_pages_hex[1]))
    decoder = GalileoE6BDecoderState(1)
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_2)))
    held = decoder.cache.pending_message[]
    @test !isnothing(held)
    # The slot carries its own Message Type now, rather than assuming MT1.
    @test held.MT == 1
    @test held.MID == HAS_EXAMPLE_2.MID
    @test held.MS == HAS_EXAMPLE_2.MS

    decoder = e6b_decode_stream(decoder, e6b_symbol_stream(fill(dummy, 150)))
    @test isnothing(decoder.cache.pending_message[])
    # The mask now arrives, and finds nothing to unlock.
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    @test isnothing(decoder.data.clock_corrections)
    @test !isnothing(decoder.data.orbit_corrections)
end

@testset "Galileo E6-B cache equality sees in-flight state" begin
    # A cache holding most of a message must not compare equal to an empty one:
    # the two behave completely differently on the next page.
    empty_state = GalileoE6BDecoderState(1)
    partial = e6b_decode_stream(
        GalileoE6BDecoderState(1),
        e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)[1:14]),
    )
    @test length(partial.cache.page_groups[HAS_EXAMPLE_1.MID].page_ids) == 14
    @test partial.cache != empty_state.cache
    @test partial != empty_state

    # ...and, the other way round, two decoders fed the same pages must compare
    # equal. `GalileoHASPageGroup` is mutable, so the default `==` is reference
    # equality: without its own definition this holds only for the empty store,
    # and any decoder with a message in flight would differ from its own twin.
    twin = e6b_decode_stream(
        GalileoE6BDecoderState(1),
        e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)[1:14]),
    )
    @test partial.cache.page_groups == twin.cache.page_groups
    @test partial.cache == twin.cache
    @test partial == twin

    # The symbol count matters only as the age of what is in flight: a page group
    # (example 1, incomplete) or a message waiting for its mask (example 2).
    noise(n) = decode!(GalileoE6BDecoderState(1), ones(Float32, n))
    @test noise(5000) == noise(5001)
    for pages in (e6b_example_pages(HAS_EXAMPLE_1)[1:14], e6b_example_pages(HAS_EXAMPLE_2))
        symbols = e6b_symbol_stream(pages)
        early, late = e6b_decode_stream.((noise(5000), noise(5001)), Ref(symbols))
        @test early.cache.num_symbols[] != late.cache.num_symbols[]
        @test early == late
        # One more symbol since the pages, and the same symbols buffered.
        late.cache.num_symbols[] += 1
        @test early != late
    end
end

@testset "Galileo E6-B page acceptance rules" begin
    example = HAS_EXAMPLE_1
    octets = hex2bytes(example.encoded_pages_hex[1])

    @testset "dummy pages are discarded" begin
        decoder = GalileoE6BDecoderState(1)
        dummy = e6b_page_bits(0xAF3BC3, octets)
        decoder = e6b_decode_stream(decoder, e6b_symbol_stream([dummy, dummy]))
        # Received (they anchor the time reference), but never stored.
        @test decoder.num_bits_since_time_reference == decoder.constants.preamble_length
        @test isempty(decoder.cache.page_groups)
        @test isnothing(decoder.raw_data.HASS)
    end

    @testset "reserved page ID and message type are discarded" begin
        for header in (
            e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 4, page_id = 0),
            e6b_header(; has_status = 1, MT = 2, MID = 3, MS = 4, page_id = 40),
            # Page IDs MS+1 … 32 are the message's zero padding and are
            # never transmitted (ICD §6.3).
            e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 4, page_id = 30),
        )
            decoder = GalileoE6BDecoderState(1)
            decoder = e6b_decode_stream(
                decoder,
                e6b_symbol_stream([e6b_page_bits(header, octets)]),
            )
            @test decoder.num_bits_since_time_reference == decoder.constants.preamble_length
            @test isempty(decoder.cache.page_groups)
            # The status is still read from a structurally valid page.
            @test decoder.raw_data.HASS == GNSSDecoder.has_operational_mode
        end
    end

    @testset "reserved HAS status is discarded" begin
        decoder = GalileoE6BDecoderState(1)
        header = e6b_header(; has_status = 2, MT = 1, MID = 3, MS = 4, page_id = 40)
        decoder =
            e6b_decode_stream(decoder, e6b_symbol_stream([e6b_page_bits(header, octets)]))
        @test decoder.raw_data.HASS == GNSSDecoder.has_status_reserved
        @test isempty(decoder.cache.page_groups)
        @test !is_sat_healthy(decoder)
    end

    @testset "duplicate page IDs are ignored" begin
        decoder = GalileoE6BDecoderState(1)
        header = e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 4, page_id = 40)
        page = e6b_page_bits(header, octets)
        decoder = e6b_decode_stream(decoder, e6b_symbol_stream([page, page, page]))
        @test length(decoder.cache.page_groups[3].page_ids) == 1
    end

    @testset "a new message size restarts the group" begin
        decoder = GalileoE6BDecoderState(1)
        first_page = e6b_page_bits(
            e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 4, page_id = 40),
            octets,
        )
        second_page = e6b_page_bits(
            e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 5, page_id = 41),
            octets,
        )
        decoder = e6b_decode_stream(decoder, e6b_symbol_stream([first_page, second_page]))
        group = decoder.cache.page_groups[3]
        @test group.MS == 5
        @test length(group.page_ids) == 1
        @test group.page_ids[1] == 41
    end

    @testset "incomplete messages time out after 150 s" begin
        decoder = GalileoE6BDecoderState(1)
        page = e6b_page_bits(
            e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 3, page_id = 40),
            octets,
        )
        dummy = e6b_page_bits(0xAF3BC3, octets)
        decoder = e6b_decode_stream(decoder, e6b_symbol_stream([page]))
        @test haskey(decoder.cache.page_groups, 3)
        # 149 further pages (seconds) keep it alive; the 150th expires it.
        decoder = e6b_decode_stream(decoder, e6b_symbol_stream(fill(dummy, 149)))
        @test haskey(decoder.cache.page_groups, 3)
        decoder = e6b_decode_stream(decoder, e6b_symbol_stream([dummy]))
        @test isempty(decoder.cache.page_groups)
    end

    @testset "seconds without a valid page count towards the 150 s" begin
        page = e6b_page_bits(
            e6b_header(; has_status = 1, MT = 1, MID = 3, MS = 3, page_id = 40),
            octets,
        )
        dummy = e6b_page_bits(0xAF3BC3, octets)
        for (faded_seconds, is_kept) in ((148, true), (149, false))
            decoder =
                e6b_decode_stream(GalileoE6BDecoderState(1), e6b_symbol_stream([page]))
            # Constant symbols never match the sync pattern.
            decoder = e6b_decode_stream(decoder, ones(Float32, 1000 * faded_seconds))
            decoder = e6b_decode_stream(decoder, e6b_symbol_stream([dummy]))
            @test haskey(decoder.cache.page_groups, 3) == is_kept
        end
    end
end

@testset "Galileo E6-B HAS status 'do not use' discards everything" begin
    decoder = GalileoE6BDecoderState(1)
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    @test !isnothing(decoder.data.orbit_corrections)
    # ICD Table 9: "Users shall stop using HAS from all satellites and discard
    # previously received messages."
    stop = e6b_page_bits(
        e6b_header(; has_status = 3, MT = 1, MID = 3, MS = 4, page_id = 40),
        hex2bytes(HAS_EXAMPLE_1.encoded_pages_hex[1]),
    )
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream([stop]))
    @test decoder.data.HASS == GNSSDecoder.has_do_not_use
    @test !is_sat_healthy(decoder)
    @test isnothing(decoder.data.orbit_corrections)
    @test isnothing(decoder.data.code_biases)
    @test isnothing(decoder.data.message)
    @test isnothing(decoder.data.masks)
    @test isempty(decoder.cache.page_groups)
end

@testset "Galileo E6-B resolves the 180-degree ambiguity" begin
    pages = e6b_example_pages(HAS_EXAMPLE_1)
    upright = GalileoE6BDecoderState(1)
    upright = e6b_decode_stream(upright, e6b_symbol_stream(pages))
    inverted = GalileoE6BDecoderState(1)
    inverted = e6b_decode_stream(inverted, -e6b_symbol_stream(pages))
    @test !upright.is_polarity_inverted
    @test inverted.is_polarity_inverted
    @test inverted.data.message == upright.data.message
    @test inverted.data.orbit_corrections == upright.data.orbit_corrections
end

@testset "Galileo E6-B reset_decoder_state" begin
    decoder = GalileoE6BDecoderState(1)
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    # Leave one page of a second message in flight.
    partial = e6b_page_bits(
        e6b_header(; has_status = 1, MT = 1, MID = 9, MS = 4, page_id = 77),
        hex2bytes(HAS_EXAMPLE_1.encoded_pages_hex[1]),
    )
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream([partial]))
    @test haskey(decoder.cache.page_groups, 9)

    decoder = reset_decoder_state!(decoder)
    # In-flight pages go: they would look fresh after an outage without symbols.
    @test isempty(decoder.cache.page_groups)
    @test isempty(decoder.cache.soft_buffer)
    @test isnothing(decoder.num_bits_since_time_reference)
    @test isnothing(decoder.data.orbit_corrections)
    # Masks survive — they change only when the corrected set does.
    @test haskey(decoder.raw_data.masks, 4)
    @test decoder.raw_data.HASS == GNSSDecoder.has_operational_mode

    # And a clock-only message decodes straight away on the surviving mask.
    decoder =
        e6b_decode_stream(decoder, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_2)))
    @test !isnothing(decoder.data.clock_corrections)
end

@testset "Galileo E6-B PRN handover preserves shared HAS state" begin
    pages = e6b_example_pages(HAS_EXAMPLE_1)
    decoder =
        e6b_decode_stream(GalileoE6BDecoderState(1), e6b_symbol_stream(pages[1:(end-1)]))
    MID = HAS_EXAMPLE_1.MID
    @test length(decoder.cache.page_groups[MID].page_ids) == length(pages) - 1
    num_symbols = decoder.cache.num_symbols[]
    masks = decoder.raw_data.masks

    decoder = reset_decoder_state!(decoder, 2)
    @test decoder.prn == 2
    @test decoder.cache.num_symbols[] == num_symbols
    @test isempty(decoder.cache.soft_buffer)
    @test isnothing(decoder.num_bits_since_time_reference)
    @test !decoder.is_polarity_inverted
    @test length(decoder.cache.page_groups[MID].page_ids) == length(pages) - 1
    @test decoder.raw_data.masks === masks

    # The final encoded page can come from a different satellite and completes
    # the HAS message assembled from the first satellite's pages.
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream(pages[end:end]))
    @test isempty(decoder.cache.page_groups)
    @test decoder.data.message.message_id == MID
    @test haskey(decoder.raw_data.masks, 4)

    # An orphaned, reassembled message also survives handover and is released
    # when its missing mask subsequently arrives.
    pending = e6b_decode_stream(
        GalileoE6BDecoderState(3),
        e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_2)),
    )
    held = pending.cache.pending_message[]
    @test !isnothing(held)
    pending = reset_decoder_state!(pending, 4)
    @test pending.prn == 4
    @test pending.cache.pending_message[] === held
    pending =
        e6b_decode_stream(pending, e6b_symbol_stream(e6b_example_pages(HAS_EXAMPLE_1)))
    @test isnothing(pending.cache.pending_message[])
    @test !isnothing(pending.data.clock_corrections)
end

@testset "Galileo E6-B PRN handover after a gap" begin
    # Resetting before the handover drops the unfinished message but keeps the masks.
    pages = e6b_example_pages(HAS_EXAMPLE_1)
    decoder = e6b_decode_stream(GalileoE6BDecoderState(1), e6b_symbol_stream(pages))
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream(pages[1:(end-1)]))
    @test haskey(decoder.cache.page_groups, HAS_EXAMPLE_1.MID)

    decoder = reset_decoder_state!(reset_decoder_state!(decoder), 2)
    @test decoder.prn == 2
    @test isempty(decoder.cache.page_groups)
    @test haskey(decoder.raw_data.masks, 4)
    decoder = e6b_decode_stream(decoder, e6b_symbol_stream(pages[end:end]))
    @test isnothing(decoder.data.message)
end

@testset "Galileo E6-B decode! is allocation-free" begin
    octets = hex2bytes(HAS_EXAMPLE_1.encoded_pages_hex[1])
    header(; kwargs...) = e6b_header(; has_status = 1, MT = 1, kwargs...)
    page(; kwargs...) = e6b_page_bits(header(; kwargs...), octets)
    dummy = e6b_page_bits(0xAF3BC3, octets)
    example_1 = e6b_example_pages(HAS_EXAMPLE_1)
    example_2 = e6b_example_pages(HAS_EXAMPLE_2)
    # A one-page message (MS = 1, Page ID 1: the systematic row, so the encoded
    # page is the message itself) defining Mask ID 3 and carrying a Clock Subset
    # block — the one content block the two examples do not exercise.
    subset_bits = vcat(
        e6b_mt1_header_bits(; TOH = 30, mask = true, clock_subset = true, Mask_ID = 3),
        galileo_push_field!(Bool[], 1, 4),
        e6b_system_mask_bits(;
            GNSS_ID = 0,
            satellite_mask = UInt64(0b11) << 38,
            signal_mask = UInt16(1) << 15,
        ),
        galileo_push_field!(Bool[], 0, 6),
        galileo_push_field!(Bool[], 5, 4),      # Validity Interval Index 5 = 60 s
        galileo_push_field!(Bool[], 1, 4),      # Nsys_sub = 1
        galileo_push_field!(Bool[], 0, 4),      # GNSS ID 0 = GPS
        galileo_push_field!(Bool[], 2, 2),      # Delta Clock Multiplier ×3
        Bool[false, true],                      # submask: PRN 2 only
        galileo_push_field!(Bool[], 400, 13),
    )
    subset_octets = e6b_message_octets(subset_bits)
    append!(
        subset_octets,
        zeros(UInt8, GNSSDecoder.E6B_OCTETS_PER_PAGE - length(subset_octets)),
    )
    subset_page = e6b_page_bits(header(; MID = 21, MS = 1, page_id = 1), subset_octets)
    stop =
        e6b_page_bits(e6b_header(; has_status = 3, MID = 3, MS = 4, page_id = 40), octets)
    reserved_status =
        e6b_page_bits(e6b_header(; has_status = 2, MID = 3, MS = 4, page_id = 40), octets)
    pages = vcat(
        example_2,                              # held: its mask is unknown
        [page(; MID = 9, MS = 4, page_id = 77)],
        fill(dummy, 150),                       # expires the held message and group 9
        example_2,                              # held again
        example_1,                              # defines Mask ID 0 and releases it
        example_2,                              # parses straight on the known mask
        [subset_page],                          # a second mask and a clock subset
        [dummy, reserved_status],
        [page(; MID = 3, MS = 4, page_id = 0)],     # reserved Page ID
        [page(; MID = 3, MS = 4, page_id = 30)],    # zero padding
        [page(; MID = 3, MS = 4, page_id = 40)],
        [page(; MID = 3, MS = 4, page_id = 40)],    # duplicate
        [page(; MID = 3, MS = 5, page_id = 41)],    # restarts group
        [stop],                                 # "do not use": everything goes
        example_1,
        example_2,
        [subset_page],
    )
    symbols = e6b_symbol_stream(pages)

    allocations = decode_allocations(() -> GalileoE6BDecoderState(1), symbols)
    @test allocations.fresh == 0 skip = !CHECK_ALLOCATIONS
    @test allocations.warm == 0 skip = !CHECK_ALLOCATIONS
    @test allocations.reset == 0 skip = !CHECK_ALLOCATIONS
    # The stream really decoded every content block and both masks.
    data = allocations.state.data
    @test data.message.message_id == 21
    @test !isnothing(data.orbit_corrections)
    @test length(data.clock_corrections.corrections) == 55
    @test length(data.code_biases.corrections) == 161
    @test length(data.phase_biases.corrections) == 161
    @test data.clock_subset_corrections.corrections[1].SVID == 2
    @test data.clock_subset_corrections.corrections[1].δ_clock ≈ 400 * 0.0025 * 3
    @test collect(keys(data.masks)) == [3, 4]
    @test is_sat_healthy(allocations.state)

    # `data` is a copy of `raw_data`, never the same containers.
    raw = allocations.state.raw_data
    @test data == raw
    @test data.message !== raw.message
    @test data.masks !== raw.masks
    @test data.orbit_corrections !== raw.orbit_corrections
    @test data.orbit_corrections.corrections !== raw.orbit_corrections.corrections

    # A `copy` is independent: decoding into it leaves the original untouched.
    state = GalileoE6BDecoderState(1)
    decoded = decode!(copy(state), symbols, length(symbols))
    @test decoded.data == data
    @test state == GalileoE6BDecoderState(1)
    @test isempty(state.cache.page_groups)
    # The copy goes down to the page store's groups.
    first_pages = e6b_symbol_stream(example_1[1:3])
    partial = decode!(GalileoE6BDecoderState(1), first_pages, length(first_pages))
    snapshot = copy(partial)
    next_pages = e6b_symbol_stream(example_1[4:6])
    partial = decode!(partial, next_pages, length(next_pages))
    @test length(snapshot.cache.page_groups[HAS_EXAMPLE_1.MID].page_ids) == 3
    @test length(partial.cache.page_groups[HAS_EXAMPLE_1.MID].page_ids) == 6
end

@testset "Galileo HAS inline mask types" begin
    # 16-bit Signal Mask 0b1010_0000_0000_0001: signals 0, 2 and 15.
    signals = GNSSDecoder.GalileoHASMaskIndices(UInt64(0xa001), 16, 0)
    @test length(signals) == 3
    @test signals == [0, 2, 15]
    @test signals[2] == 2
    @test collect(signals) == [0, 2, 15]
    @test_throws BoundsError signals[4]
    @test isempty(GNSSDecoder.GalileoHASMaskIndices(UInt64(0), 40, 1))

    cells = Bool[1 0 1; 0 1 1]
    mask = convert(GNSSDecoder.GalileoHASCellMask, cells)
    @test mask isa GNSSDecoder.GalileoHASCellMask
    @test size(mask) == (2, 3)
    @test mask == cells
    @test convert(GNSSDecoder.GalileoHASCellMask, mask) === mask
    @test_throws ArgumentError GNSSDecoder.GalileoHASCellMask(falses(41, 1))

    # A held message compares by its own octets only; the rest of the buffer is
    # leftover from earlier messages.
    a = GNSSDecoder.GalileoHASPendingMessage()
    b = GNSSDecoder.GalileoHASPendingMessage()
    a.num_octets = b.num_octets = 2
    a.octets[1:3] .= (1, 2, 3)
    b.octets[1:3] .= (1, 2, 9)
    @test a == b
    b.octets[2] = 7
    @test a != b
    b.octets[2] = 2
    b.MID = 1
    @test a != b
end
