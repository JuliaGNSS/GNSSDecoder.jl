# Galileo HAS (E6-B C/NAV) test vectors of this package's own design.
#
# Two HAS messages and one complete C/NAV page, which between them exercise every part of
# the format the decoder handles (Galileo HAS SIS ICD, Issue 1.0):
#
#  1. `HAS_EXAMPLE_1` — a Message Type 1 of `MS = 16` pages carrying a mask, orbit
#     corrections, code biases and phase biases (flags "110011"). Its mask names two
#     constellations: GPS with a Cell Mask, so its satellites carry one to three biases
#     each, and Galileo without one, so each of its satellites carries all four. Its
#     Galileo Reference IODs run above 255, which only the 10-bit Galileo field can
#     hold. Its fields take the "data not available" value of every correction, alone
#     and all together, and both ends of their ranges. Its 16 pages mix systematic and
#     parity Page IDs, up to 255.
#  2. `HAS_EXAMPLE_2` — a Message Type 1 of `MS = 2` pages carrying only clock full-set
#     corrections (flags "001000"), so it references example 1's mask by Mask ID. Both
#     of its pages are parity pages, for the smallest RS erasure decode that is not a
#     copy (k = 2). Its Delta Clock Multiplier fields are 0 and 2 (×1 and ×3), and its
#     corrections include both clock sentinels: "data not available" and "satellite
#     shall not be used".
#  3. `HAS_SAMPLE_PAGE_HEX` — one C/NAV page as broadcast: a parity page of example 1
#     sent in test mode (HAS Status 0), with the reserved bits all ones and its CRC-24Q.
#
# `HAS_EXAMPLE_1_CONTENT` and `HAS_EXAMPLE_2_CONTENT` give every field of the two
# messages, as broadcast (unscaled), and the tests check the decoder returns exactly
# these. The pages and the message octets are frozen here as MSB-first hexadecimal,
# generated from those contents by `has_message_octets` and `has_encode_pages` with the
# decoder verified against the HAS SIS ICD; a test rebuilds them, so the contents, the
# frozen octets and this package's RS(255, 32) code must keep agreeing.

using GNSSDecoder: E6B_GENERATOR_MATRIX, E6B_OCTETS_PER_PAGE, GALILEO_HAS_GF256

"""
Concatenate MSB-first hex strings into one octet vector.
"""
has_octets(hex_strings...) = mapreduce(hex2bytes, vcat, hex_strings)

# ---- Message contents ----------------------------------------------------------------

"""
    has_spread(n, step, limit) -> Int

The `n`-th value of a deterministic sequence that visits `-limit:limit` in steps of
`step`, to fill a correction field with values of both signs and many magnitudes.
"""
has_spread(n::Int, step::Int, limit::Int) = mod(n * step, 2limit + 1) - limit

"""
The constellations of example 1's mask (ICD §5.2.1), each with the cells of its Cell Mask
(one row per satellite, one column per signal) or `nothing` when it has none.
"""
const HAS_EXAMPLE_MASK = [
    (
        GNSS_ID = 0,                                    # GPS
        SVIDs = setdiff(1:32, [4, 11, 18]),             # 29 satellites
        signals = [0, 7, 9],
        # Every satellite on signal 0, two in three on signal 7, one in four on signal 9.
        cell_mask = Bool[
            (true, row % 3 != 0, row % 4 == 1)[column] for row = 1:29, column = 1:3
        ],
        nav_message = 0,
    ),
    (
        GNSS_ID = 2,                                    # Galileo
        SVIDs = setdiff(1:36, [1, 6, 16, 17, 20, 22, 23, 28, 32, 35]),   # 26 satellites
        signals = [1, 4, 8, 15],
        cell_mask = nothing,
        nav_message = 0,
    ),
]

"""
The masked satellites of `mask` in broadcast order, as `(GNSS_ID, SVID)`.
"""
has_satellites(mask) = [(system.GNSS_ID, SVID) for system in mask for SVID in system.SVIDs]

"""
The cells of `mask` in broadcast order (constellation, satellite, signal), as
`(GNSS_ID, SVID, signal_index)`, leaving out those its Cell Masks exclude.
"""
has_cells(mask) = [
    (system.GNSS_ID, SVID, signal) for system in mask for
    (row, SVID) in enumerate(system.SVIDs) for
    (column, signal) in enumerate(system.signals) if
    isnothing(system.cell_mask) || system.cell_mask[row, column]
]

"""
"Data not available" value of each correction field (ICD Tables 25, 31, 37 and 40): the
most negative value of its width.
"""
const HAS_RADIAL_NOT_AVAILABLE = -4096
const HAS_TRACK_NOT_AVAILABLE = -2048
const HAS_CLOCK_NOT_AVAILABLE = -4096
const HAS_BIAS_NOT_AVAILABLE = -1024
"""
Delta Clock C0 value telling the user the satellite shall not be used (ICD Table 31).
"""
const HAS_CLOCK_DO_NOT_USE = 4095

"""
Example 1's orbit corrections, one per masked satellite: GPS 2 has every field
unavailable (and Reference IOD 0), GPS 3 takes each field's extremes, and Galileo 13 and
14 have their radial or cross-track field unavailable alone.
"""
const HAS_EXAMPLE_1_ORBIT =
    map(enumerate(has_satellites(HAS_EXAMPLE_MASK))) do (n, (GNSS_ID, SVID))
        IOD_ref = GNSS_ID == 0 ? mod(37n, 256) : mod(397n, 1024)
        radial, in_track, cross_track =
            has_spread(n, 1237, 4095), has_spread(n, 733, 2047), has_spread(n, 1931, 2047)
        if n == 2
            IOD_ref = 0
            radial, in_track, cross_track =
                HAS_RADIAL_NOT_AVAILABLE, HAS_TRACK_NOT_AVAILABLE, HAS_TRACK_NOT_AVAILABLE
        elseif n == 3
            radial, in_track, cross_track = 4095, -2047, 2047
        elseif n == 40
            radial = HAS_RADIAL_NOT_AVAILABLE
        elseif n == 41
            cross_track = HAS_TRACK_NOT_AVAILABLE
        end
        (; GNSS_ID, SVID, IOD_ref, radial, in_track, cross_track)
    end

"""
Example 1's code biases, one per cell: the 5th unavailable, the 6th and 7th the ends of
the range.
"""
const HAS_EXAMPLE_1_CODE_BIASES =
    map(enumerate(has_cells(HAS_EXAMPLE_MASK))) do (c, (GNSS_ID, SVID, signal_index))
        bias =
            c == 5 ? HAS_BIAS_NOT_AVAILABLE :
            c == 6 ? 1023 : c == 7 ? -1023 : has_spread(c, 211, 1023)
        (; GNSS_ID, SVID, signal_index, bias)
    end

"""
Example 1's phase biases, one per cell, with every Phase Discontinuity Indicator value:
Galileo's signal 15 has none available.
"""
const HAS_EXAMPLE_1_PHASE_BIASES =
    map(enumerate(has_cells(HAS_EXAMPLE_MASK))) do (c, (GNSS_ID, SVID, signal_index))
        bias = signal_index == 15 ? HAS_BIAS_NOT_AVAILABLE : has_spread(c, 157, 1023)
        (; GNSS_ID, SVID, signal_index, bias, phase_discontinuity_indicator = mod(c, 4))
    end

"""
Every field of example 1 (Message ID 12) as broadcast, the Validity Interval Indices
11, 13 and 6 standing for 600 s, 1800 s and 90 s.
"""
const HAS_EXAMPLE_1_CONTENT = (
    TOH = 1820,
    Mask_ID = 4,
    IOD_Set_ID = 21,
    mask = HAS_EXAMPLE_MASK,
    orbit = (validity_index = 11, corrections = HAS_EXAMPLE_1_ORBIT),
    clock = nothing,
    code_biases = (validity_index = 13, biases = HAS_EXAMPLE_1_CODE_BIASES),
    phase_biases = (validity_index = 6, biases = HAS_EXAMPLE_1_PHASE_BIASES),
)

"""
Example 2's clock corrections, one per satellite of example 1's mask: GPS 2 unavailable,
GPS 6 the most negative value, and Galileo 5 not to be used.
"""
const HAS_EXAMPLE_2_CLOCK =
    map(enumerate(has_satellites(HAS_EXAMPLE_MASK))) do (n, (GNSS_ID, SVID))
        δ_clock =
            n == 2 ? HAS_CLOCK_NOT_AVAILABLE :
            n == 5 ? -4095 : n == 33 ? HAS_CLOCK_DO_NOT_USE : has_spread(n, 571, 4094)
        (; GNSS_ID, SVID, δ_clock)
    end

"""
Every field of example 2 (Message ID 27) as broadcast: clock corrections on example 1's
Mask ID 4, the Validity Interval Index 3 standing for 20 s, and the Delta Clock
Multiplier fields 0 for GPS and 2 for Galileo standing for ×1 and ×3 (ICD Table 29).
"""
const HAS_EXAMPLE_2_CONTENT = (
    TOH = 3599,
    Mask_ID = 4,
    IOD_Set_ID = 21,
    mask = nothing,
    orbit = nothing,
    clock = (
        validity_index = 3,
        multiplier_fields = [0, 2],
        corrections = HAS_EXAMPLE_2_CLOCK,
    ),
    code_biases = nothing,
    phase_biases = nothing,
)

# ---- Encoding a message ----------------------------------------------------------------

"""
Append the low `width` bits of the signed `value`, two's complement, MSB first.
"""
has_push_signed!(bits::Vector{Bool}, value::Integer, width::Int) =
    galileo_push_field!(bits, mod(value, 2^width), width)

"""
    has_message_bits(content) -> Vector{Bool}

The bits of a Message Type 1 HAS message (ICD §5.1) with the fields of `content`: the
MT1 header, then each content block present, in flag order.
"""
function has_message_bits(content)
    bits = Bool[]
    galileo_push_field!(bits, content.TOH, 12)
    for block in (
        content.mask,
        content.orbit,
        content.clock,
        nothing,
        content.code_biases,
        content.phase_biases,
    )
        push!(bits, !isnothing(block))             # flags; no clock subset block
    end
    galileo_push_field!(bits, 0, 4)                 # reserved
    galileo_push_field!(bits, content.Mask_ID, 5)
    galileo_push_field!(bits, content.IOD_Set_ID, 5)
    if !isnothing(content.mask)
        galileo_push_field!(bits, length(content.mask), 4)
        for system in content.mask
            galileo_push_field!(bits, system.GNSS_ID, 4)
            galileo_push_field!(
                bits,
                sum(UInt64(1) << (40 - SVID) for SVID in system.SVIDs),
                40,
            )
            galileo_push_field!(
                bits,
                sum(1 << (15 - signal) for signal in system.signals),
                16,
            )
            push!(bits, !isnothing(system.cell_mask))
            isnothing(system.cell_mask) || append!(bits, vec(permutedims(system.cell_mask)))
            galileo_push_field!(bits, system.nav_message, 3)
        end
        galileo_push_field!(bits, 0, 6)             # reserved
    end
    if !isnothing(content.orbit)
        galileo_push_field!(bits, content.orbit.validity_index, 4)
        for c in content.orbit.corrections
            galileo_push_field!(bits, c.IOD_ref, c.GNSS_ID == 0 ? 8 : 10)
            has_push_signed!(bits, c.radial, 13)
            has_push_signed!(bits, c.in_track, 12)
            has_push_signed!(bits, c.cross_track, 12)
        end
    end
    if !isnothing(content.clock)
        galileo_push_field!(bits, content.clock.validity_index, 4)
        foreach(
            field -> galileo_push_field!(bits, field, 2),
            content.clock.multiplier_fields,
        )
        foreach(c -> has_push_signed!(bits, c.δ_clock, 13), content.clock.corrections)
    end
    if !isnothing(content.code_biases)
        galileo_push_field!(bits, content.code_biases.validity_index, 4)
        foreach(c -> has_push_signed!(bits, c.bias, 11), content.code_biases.biases)
    end
    if !isnothing(content.phase_biases)
        galileo_push_field!(bits, content.phase_biases.validity_index, 4)
        for c in content.phase_biases.biases
            has_push_signed!(bits, c.bias, 11)
            galileo_push_field!(bits, c.phase_discontinuity_indicator, 2)
        end
    end
    return bits
end

"""
    has_message_octets(content, MS) -> Vector{UInt8}

The `MS` non-encoded pages of the message with the fields of `content`, concatenated:
its bits padded to `MS` pages of 53 octets with "010101…" (ICD §4).
"""
function has_message_octets(content, MS::Int)
    bits = has_message_bits(content)
    length(bits) <= 8 * E6B_OCTETS_PER_PAGE * MS ||
        error("the message needs more than $MS pages")
    append!(bits, iseven.(1:(8*E6B_OCTETS_PER_PAGE*MS-length(bits))))   # 0, 1, 0, 1, …
    return [
        foldl((octet, bit) -> (octet << 1) | UInt8(bit), bits[i:(i+7)]; init = 0x00) for
        i = 1:8:length(bits)
    ]
end

"""
    has_encode_pages(message_octets, MS, page_ids) -> Vector{Vector{UInt8}}

The HAS encoded pages `page_ids` of a message of `MS` non-encoded pages, concatenated in
`message_octets`: page `p` is row `p` of the RS(255, 32) generator matrix applied to
each octet column of the message, padded with zero pages to 32 (ICD §6.3).
"""
function has_encode_pages(message_octets::Vector{UInt8}, MS::Int, page_ids)
    pages = reshape(message_octets, E6B_OCTETS_PER_PAGE, MS)   # column i: page M_i
    map(page_ids) do page_id
        map(1:E6B_OCTETS_PER_PAGE) do j
            reduce(
                GNSSDecoder.gf_add,
                (
                    GNSSDecoder.gf_multiply(
                        GALILEO_HAS_GF256,
                        E6B_GENERATOR_MATRIX[page_id, i],
                        pages[j, i],
                    ) for i = 1:MS
                ),
            )
        end
    end
end

# ---- The frozen vectors ----------------------------------------------------------------

"""
Example 1 (`HAS_EXAMPLE_1_CONTENT`): the 16 encoded pages received, with their Page IDs,
and the 16 non-encoded pages they decode to.
"""
const HAS_EXAMPLE_1 = (
    MID = 12,
    MT = 1,
    MS = 16,
    page_ids = Int[3, 8, 14, 40, 41, 42, 77, 128, 129, 150, 199, 200, 201, 230, 254, 255],
    encoded_pages_hex = [
        "1a7520323425787e2f692d50ea9ae985c3a88a22c611268dfb71df9f7ebd2e6b75ae48540a477304d5f50959c4bb4a4e05bfaa7f27",   # Page ID 3
        "40ab61d5c7faa58977c7cb13c5c5223177d52fac8e64e6e0286e9b0506d5a154fdba1a8fbb0492387bd613958d34f307ee2f6a220a",   # Page ID 8
        "12d1205d5110017b947ae8b9001ca36eefc5900118b162cff90016733d6e3a1001b5d64bf7410010450bfcae100152d333de81001a",   # Page ID 14
        "eed066cfa6573ff506f7ddb712580abc308e992a2f8f6308c9e774398ccf774bccc4cd5b82542435dfe2f26a40ea6643b096865550",   # Page ID 40
        "c867bfb0af7c02c834cfe638b4ddbf3782931a5c9cb823f85b0a64fd6ee5d6088560713743334a57c31d8e0d6c431b4a0679caaf10",   # Page ID 41
        "ba8500a2c9b2dce469945ba2f7735375fe8b618a8ba7c0a3c780571b7da21c6d21f69a4e6122139e04c4e3b667602f8e6eb27158fb",   # Page ID 42
        "945692f67b0e42a162456426d7c768f5c3ab371e58db9713dff2f5f3c28552c6efc950d8d4b3d25e1359542bbe22497f86588c1eb6",   # Page ID 77
        "5b3a63ec18a34b9050b703a1d0823450367a88d8a748f1467d7f46d2b00580fc10d2b0d649bc5612db066474f7d0f7425288c57a03",   # Page ID 128
        "7ef1958b5a50341423873363db8381d5c1cdf9bf3945063ef37130eff640519abdf1805af3bb5a2b756621c598c2e4c34152b55d10",   # Page ID 129
        "1f46dd3d2631b2b576d9b1c67afa75c080629173054734392e6ec561c80ba42619188cb8f6ce0fa9352053776d56a33cdc890aa44a",   # Page ID 150
        "12e4ef6732d6e67f395b146d906cd06774f98b90673dabf880744f620fbcd78ac516f0cedd861cc8379a45576843c672bf67b466fa",   # Page ID 199
        "71bf3f74ff57f1d78bc299aac74c21fb5937391d7b108b3a8b631348da19dd2848e6133d49fbd49ba17ebb25357c7d4f121751a0f4",   # Page ID 200
        "d16cfad89fca5890004f2d4b46a4e57045e9325f870e85d5637a2d60df1e1a165d4380f8a1f834271e96e8838a932b00a962d5b59c",   # Page ID 201
        "e43434ce6b0c96406f8e7e4ebd522ec17b4a8680b2f8a7a32d66491c8ce711fe85816726a470ca8a2ff54b5b02895288b075e2f08c",   # Page ID 230
        "8f195dbfe1a5e1a7e1009a0b8168c78b5627278e9a2921eccaa884b82baf6f7c814fd962bdd0090f8b7ece2fb8f563c28e1af128c3",   # Page ID 254
        "49c5cfd8919c0bc5d49126afd4d1b84fc277839a940f69894ed5dc2dc95e6e635c802d3a6b73ad5982f70bad0242a58de6a7dceca2",   # Page ID 255
    ],
    message_octets_hex = [
        "71ccc09520efdfbfff008140fd379b5da7d379b5da7d3704f7fcd3dda0910200592d35ab7be3002001001000defff8017ff941aa9b",   # non-encoded page M1
        "ab175ca0a994b6eb799ff260a8a071d5c0dcd128b5577522e26edfc71efa1c80a89486e72e529781affbc4ff52f94570bb4f4f2858",   # non-encoded page M2
        "1a7520323425787e2f692d50ea9ae985c3a88a22c611268dfb71df9f7ebd2e6b75ae48540a477304d5f50959c4bb4a4e05bfaa7f27",   # non-encoded page M3
        "9e0588781fe65ee8a4ea347e6927f09b4c4ef857cf27c5543b60cba8c195a118f09ac3cb368607def652c8265d00c91e468154a74d",   # non-encoded page M4
        "2e196bde9a0c3ecbaa284b0c43c8f925c3e012f53bf5e36f3ab08b3c7e3ca6ee3d226ab5a0f6c797b2e40822001520b97cad8935b6",   # non-encoded page M5
        "00122d7c82527155ffce327c6e0f0946c087f2e4a5e238ae1756726ddf9881c7323e9ca9c9c2ff02f244ffef33515a6cd8a0d13998",   # non-encoded page M6
        "9f62e677a118ca2916999dc0ab18c08bf2df83bea7b9547b62979cc5856f7d9a969f3d74d800ffe00a996d910289de6d73e302f932",   # non-encoded page M7
        "40ab61d5c7faa58977c7cb13c5c5223177d52fac8e64e6e0286e9b0506d5a154fdba1a8fbb0492387bd613958d34f307ee2f6a220a",   # non-encoded page M8
        "da2e602f525457bc9dc87fa0c73349b5a04149cf6eb46f60066418ecaac6ff14e935f9d99e7c39145430baddf492acb8e385fde162",   # non-encoded page M9
        "6112bb2a7fb346d2677e94074781c352cda61ed10bc7adbc485c25e8096aba88f953f116f5f9026cb7241628f9e5dd8ecc3cd0038d",   # non-encoded page M10
        "a35aa01a9c279f57375077308c464f62bf72519a9ce0cdbfec842958456bf9e8ca5af192f8f7f1188d279a775d8f3a9c49f5f04cc7",   # non-encoded page M11
        "486194472c0dae8fe9931535ee919bde197a9c23038d30121dd5d0d5d7e9492e979731cd3706fd181011bb17ad0b8ad16a33eee461",   # non-encoded page M12
        "4a5b8d663f801e750750d7cba084555d34bdf41219a475c0f2e9be9f2f034c6890014172a8da2900190151dedd1001de9791c17100",   # non-encoded page M13
        "12d1205d5110017b947ae8b9001ca36eefc5900118b162cff90016733d6e3a1001b5d64bf7410010450bfcae100152d333de81001a",   # non-encoded page M14
        "175a8f229001eff01cc5c90013e7290d9690018d1505ed11001db9779c0b10012a11edd451001789462e7f9001c736d6fb9900115b",   # non-encoded page M15
        "14acf390016433bee2e1001b2d633f6810010150a7ca210014fd31bddc10019e7590f1690015555555555555555555555555555555",   # non-encoded page M16
    ],
)

"""
Example 2 (`HAS_EXAMPLE_2_CONTENT`): the 2 encoded pages received, with their Page IDs,
and the 2 non-encoded pages they decode to.
"""
const HAS_EXAMPLE_2 = (
    MID = 27,
    MT = 1,
    MS = 2,
    page_ids = Int[66, 187],
    encoded_pages_hex = [
        "f8bcc3bfc9540517fb8d2a24db15fe52c3a8b8a61b64441cca6dfa7b2c4380b43849ecadc11a70aebfe5dcf61b74f32fcdae8936c0",   # Page ID 66
        "9cba8ef92464967e900980c5ef886b4507f13ed2092596ac0030515e990ecdba7d8b0931d2179f8de4a577d046d1cfa3145c85a16a",   # Page ID 187
    ],
    message_octets_hex = [
        "e0f200953291ec002d678ee800f593f3e1da20a9941116ac6680bcf22f53b5af860af4cdca1f6e045c6a458d3e4280d87ce7985bcb",   # non-encoded page M1
        "caa5b7687ffef7bc320541479328e0a9405bdb6d9fe322fa355a971c1b1beab7e4439840732121f5570aaaaaaaaaaaaaaaaaaaaaaa",   # non-encoded page M2
    ],
)

"""
486-bit C/NAV page, MSB first, zero-padded to 512 bits: 14 reserved bits all ones, the
HAS Page Header `HAS_SAMPLE_PAGE_HEADER`, Page ID 40 of example 1 and the CRC-24Q.
"""
const HAS_SAMPLE_PAGE_HEX = "fffc163ca3bb419b3e995cffd41bdf76dc49602af0c23a64a8be3d8c23279dd0e6333ddd2f3313356e095090d77f8bc9a903a9990ec25a195543f49d90000000"

"""
Header fields of `HAS_SAMPLE_PAGE_HEX`: example 1's page 40, in test mode.
"""
const HAS_SAMPLE_PAGE_HEADER = (HASS = 0, MT = 1, MID = 12, MS = 16, page_id = 40)

"""
The 53 HAS Encoded Page octets of `HAS_SAMPLE_PAGE_HEX`.
"""
const HAS_SAMPLE_ENCODED_PAGE_HEX = HAS_EXAMPLE_1.encoded_pages_hex[findfirst(
    ==(HAS_SAMPLE_PAGE_HEADER.page_id),
    HAS_EXAMPLE_1.page_ids,
)]
