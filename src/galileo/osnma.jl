# Galileo I/NAV subframes and the OSNMA data they carry — Galileo OSNMA SIS ICD, Issue 1.1
# (October 2023), and the OSNMA Receiver Guidelines, Issue 1.3 (January 2024).
#
# An I/NAV subframe is 30 s: 15 words, each an even page part followed by an odd page part.
# Every nominal E1-B odd page part carries a 40-bit OSNMA field (OSNMA SIS ICD §2): an 8-bit
# section of the 120-bit HKROOT message followed by a 32-bit section of the 480-bit MACK
# message. The 15 sections of one subframe join, in page order, into the two messages. E5b-I
# has "Reserved 1" where E1-B has the OSNMA field, so only its words are collected.
#
# Time: the TOW a word broadcasts is the GST at the start of that word's even page part, and
# the E1-B subframe starts 1 s after a GST multiple of 30 s. Words without a TOW are dated
# from the latest one by the channel symbols received since, 250 per second, which stays
# right across page parts lost in a fade. OSNMA dates a subframe by
# GST_SF, "the E1 sub-frame start time minus 1 second" (§6.4), so a page part belongs to the
# subframe `GST_SF = t - mod(t, 30)` of its even part's start time `t`, and the OSNMA
# section it carries is `mod(t, 30) ÷ 2` (0-14). Both are checked against the Receiver
# Guidelines' Annex A, whose page table dates E02's subframe GST_SF = 345630 by page parts
# transmitted at 345631-345660.

# Seconds of an I/NAV subframe, and the OSNMA sections (one per word) it splits the HKROOT
# and MACK messages into.
const GALILEO_INAV_SUBFRAME_SECONDS = 30
const GALILEO_OSNMA_SECTIONS = 15

# Bits of an OSNMA field, of its HKROOT and MACK sections, and of the two whole messages.
const GALILEO_OSNMA_FIELD_BITS = 40
const GALILEO_OSNMA_HKROOT_SECTION_BITS = 8
const GALILEO_OSNMA_MACK_SECTION_BITS = 32
const GALILEO_OSNMA_HKROOT_BITS = GALILEO_OSNMA_SECTIONS * GALILEO_OSNMA_HKROOT_SECTION_BITS
const GALILEO_OSNMA_MACK_BITS = GALILEO_OSNMA_SECTIONS * GALILEO_OSNMA_MACK_SECTION_BITS

# Position of the OSNMA field in an E1-B odd page part (OS SIS ICD Table 38, OSNMA SIS ICD
# Figure 1): after Even/Odd (1), Page Type (1) and the 16 data bits.
const GALILEO_OSNMA_FIELD_START = 19

# Word types a subframe record keeps: 1 to 20, which spans every word type I/NAV defines
# below the Dummy Message (63) except the Spare Word (0): 1-10 (ephemeris, clock,
# ionosphere, health, time and almanac), 16 (Reduced CED) and 17-20 (FEC2 Reed-Solomon
# CED). The OSNMA ADKDs authenticate word types 1-6 and 10.
const GALILEO_INAV_SUBFRAME_WORD_TYPES = 20

# The words of a subframe before any is received.
const GALILEO_INAV_NO_WORDS =
    ntuple(_ -> zero(UInt128), Val(GALILEO_INAV_SUBFRAME_WORD_TYPES))

# The word type of the I/NAV Dummy Message.
const GALILEO_INAV_DUMMY_WORD_TYPE = 63

# Value of `GST_SF` in an empty collector, and of `anchor_time` without a time reference.
const GALILEO_INAV_NO_SUBFRAME = -1

"""
$(TYPEDEF)

The OSNMA data one satellite broadcast in one Galileo E1-B I/NAV subframe: the HKROOT and
MACK messages of the subframe, each joined from the sections its pages carry, with the
header fields that need no other subframe to read.

The DSM block is the one part of a DSM the satellite broadcast in this subframe; a whole
DSM-KROOT or DSM-PKR is joined, by `BID`, from the blocks of one `DSM_ID` across
subframes, and possibly across satellites (OSNMA SIS ICD §5.3). The MACK message is kept
whole: where its tags and its key end depends on the key size `KS` and tag size `TS` a
DSM-KROOT carries (§4).

A record is made from the sections of every page that passed the CRC-24Q, also when pages
were lost, as `GalileoINAVSubframe` is made from the words received: `sections` tells
which came. A section not received is zeros in `HKROOT` and `MACK`, and a field read from
it is `nothing`: the NMA Header is section 0, the DSM Header section 1 and the DSM block
sections 2-14. No record is made from a subframe whose OSNMA fields were all zeros, which
is what a satellite not distributing OSNMA broadcasts (§2).

The ICD's numbering is bit 0 for the most significant bit; both messages are kept
right-aligned, so the first bit of the HKROOT message is bit 120 of `HKROOT` counted from
1 at the least significant bit. Section `k` is the HKROOT message's bits `8k` to `8k + 7`
and the MACK message's bits `32k` to `32k + 31`, in the ICD's numbering.

# Fields

  - `WN::Int`: Week number of the subframe's GST_SF (the E1 subframe start minus 1 s)
  - `TOW::Int`: Time of week of the subframe's GST_SF (s), a multiple of 30
  - `HKROOT::UInt128`: The 120-bit HKROOT message (§3), right-aligned
  - `MACK::UInt512`: The 480-bit MACK message (§4), right-aligned
  - `sections::UInt16`: Sections received, bit `k` for section `k` (0-14), the OSNMA field
    of the `k + 1`-th page of the subframe
  - `NMAS::Union{Nothing,Int}`: NMA Status (§3.1.1): 0 reserved, 1 test, 2 operational,
    3 don't use
  - `CID::Union{Nothing,Int}`: Chain ID of the TESLA chain in force (§3.1.2), 0-3
  - `CPKS::Union{Nothing,Int}`: Chain and Public Key Status (§3.1.3): 0 reserved,
    1 nominal, 2 end of chain, 3 chain revoked, 4 new public key, 5 public key revoked,
    6 new Merkle tree, 7 alert message
  - `DSM_ID::Union{Nothing,Int}`: ID of the DSM the block belongs to (§3.2.1.1): 0-11
    DSM-KROOT, 12-15 DSM-PKR
  - `BID::Union{Nothing,Int}`: Position of the block in its DSM, from 0 (§3.2.1.2)
  - `DSM_block::Union{Nothing,UInt128}`: The 104-bit DSM block, right-aligned

# Reference

Galileo OSNMA SIS ICD, Issue 1.1, Chapters 2-4
"""
struct GalileoOSNMAMessage
    WN::Int
    TOW::Int
    HKROOT::UInt128
    MACK::UInt512
    sections::UInt16
    NMAS::Union{Nothing,Int}
    CID::Union{Nothing,Int}
    CPKS::Union{Nothing,Int}
    DSM_ID::Union{Nothing,Int}
    BID::Union{Nothing,Int}
    DSM_block::Union{Nothing,UInt128}
end

# Sections of the NMA Header, of the DSM Header and of the DSM block.
const GALILEO_OSNMA_NMA_HEADER_SECTIONS = 0x0001
const GALILEO_OSNMA_DSM_HEADER_SECTIONS = 0x0002
const GALILEO_OSNMA_DSM_BLOCK_SECTIONS = 0x7ffc

"""
$(TYPEDSIGNATURES)

The OSNMA message of a subframe from its two joined messages and the sections received,
reading the NMA Header (`NMAS` 2 bits, `CID` 2, `CPKS` 3, 1 reserved) and the DSM Header
(`DSM_ID` 4 bits, `BID` 4) from the first 16 bits of `HKROOT` and keeping the 104 bits
after them as the DSM block (OSNMA SIS ICD Figures 3-5), each if its sections came.
"""
function GalileoOSNMAMessage(
    WN::Integer,
    TOW::Integer,
    HKROOT::UInt128,
    MACK::UInt512,
    sections::UInt16,
)
    bits = GALILEO_OSNMA_HKROOT_BITS
    has(mask) = sections & mask == mask
    has_NMA_header = has(GALILEO_OSNMA_NMA_HEADER_SECTIONS)
    has_DSM_header = has(GALILEO_OSNMA_DSM_HEADER_SECTIONS)
    field(first, num_bits) = Int(get_bits(HKROOT, bits, first, num_bits))
    GalileoOSNMAMessage(
        Int(WN),
        Int(TOW),
        HKROOT,
        MACK,
        sections,
        has_NMA_header ? field(1, 2) : nothing,
        has_NMA_header ? field(3, 2) : nothing,
        has_NMA_header ? field(5, 3) : nothing,
        has_DSM_header ? field(9, 4) : nothing,
        has_DSM_header ? field(13, 4) : nothing,
        has(GALILEO_OSNMA_DSM_BLOCK_SECTIONS) ?
        UInt128(get_bits(HKROOT, bits, 17, bits - 16)) : nothing,
    )
end

"""
$(TYPEDEF)

The I/NAV words one satellite broadcast in one subframe, as received: each is the
128-bit word of a CRC-valid page (the even part's 112 data bits followed by the odd
part's 16), word type in its first 6 bits, before any field is scaled. These are the bits
OSNMA authenticates (OSNMA SIS ICD Annex B), so a tag is checked against them rather
than against the decoded fields.

The subframe is dated the way OSNMA dates it, by GST_SF, so an E1-B record and the
`GalileoOSNMAMessage` of the same subframe carry the same `WN` and `TOW`. A word belongs to
the subframe in which its even page part began.

Word types 1 to 20 are kept; the Spare Word (0) and the Dummy Message (63) are not.
If a word type came twice in one subframe, the later word is kept. Read a word with
`GNSSDecoder.get_word`.

# Fields

  - `WN::Int`: Week number of the subframe's GST_SF (the E1 subframe start minus 1 s)
  - `TOW::Int`: Time of week of the subframe's GST_SF (s), a multiple of 30
  - `words::NTuple{20,UInt128}`: The word of word type `k` at index `k`, right-aligned;
    zero for a word type not received
  - `word_types::UInt32`: Word types received, bit `k - 1` set for word type `k`

# Reference

Galileo OS SIS ICD, Issue 2.2, §4.3; Galileo OSNMA SIS ICD, Issue 1.1, Annex B
"""
struct GalileoINAVSubframe
    WN::Int
    TOW::Int
    words::NTuple{GALILEO_INAV_SUBFRAME_WORD_TYPES,UInt128}
    word_types::UInt32
end

"""
$(TYPEDSIGNATURES)

The 128-bit word of word type `word_type` that `subframe` received, or `nothing` if the
subframe holds none.
"""
function get_word(subframe::GalileoINAVSubframe, word_type::Integer)
    has_word(subframe.word_types, word_type) ? subframe.words[word_type] : nothing
end

has_word(word_types::UInt32, word_type::Integer) =
    1 <= word_type <= GALILEO_INAV_SUBFRAME_WORD_TYPES &&
    (word_types >> (word_type - 1)) & 1 == 1

"""
$(TYPEDEF)

The subframe a Galileo I/NAV decoder is collecting: its words, and on E1-B the OSNMA
sections, until the subframe ends. Mutable and overwritten in place inside the decoder
cache, like the other in-flight assemblies (see `CONTEXT.md`).

# Fields

$(TYPEDFIELDS)
"""
mutable struct GalileoINAVSubframeCollector
    """
    GST_SF of the subframe being collected, in seconds since the GST origin, or
    `GALILEO_INAV_NO_SUBFRAME` when empty
    """
    GST_SF::Int
    """
    Start of the even page part of the latest word that broadcast a time of week, in
    seconds since the GST origin, or `GALILEO_INAV_NO_SUBFRAME` without one
    """
    anchor_time::Int
    """
    Channel symbols the decoder had received when that word's odd page part was decoded
    """
    anchor_symbols::Int
    """
    Words received so far, at the index of their word type
    """
    words::NTuple{GALILEO_INAV_SUBFRAME_WORD_TYPES,UInt128}
    """
    Word types received so far, bit `k - 1` for word type `k`
    """
    word_types::UInt32
    """
    Pages received so far, bit `k` for the page whose OSNMA field is section `k` (0-14),
    on either signal and whatever its word type
    """
    pages::UInt16
    """
    HKROOT sections received so far, each in its place
    """
    HKROOT::UInt128
    """
    MACK sections received so far, each in its place
    """
    MACK::UInt512
    """
    OSNMA sections received so far, bit `k` for section `k` (0-14)
    """
    sections::UInt16
end

GalileoINAVSubframeCollector() = GalileoINAVSubframeCollector(
    GALILEO_INAV_NO_SUBFRAME,
    GALILEO_INAV_NO_SUBFRAME,
    0,
    GALILEO_INAV_NO_WORDS,
    zero(UInt32),
    zero(UInt16),
    zero(UInt128),
    zero(UInt512),
    zero(UInt16),
)

# `anchor_symbols` is a reading of the decoder's running symbol count, whose origin is
# arbitrary: `GalileoINAVCache`'s `==` compares it relative to that count instead.
Base.:(==)(a::GalileoINAVSubframeCollector, b::GalileoINAVSubframeCollector) =
    a.GST_SF == b.GST_SF &&
    a.anchor_time == b.anchor_time &&
    a.words == b.words &&
    a.word_types == b.word_types &&
    a.pages == b.pages &&
    a.HKROOT == b.HKROOT &&
    a.MACK == b.MACK &&
    a.sections == b.sections

# Start collecting the subframe `GST_SF`, discarding whatever was collected.
function restart!(collector::GalileoINAVSubframeCollector, GST_SF::Int)
    collector.GST_SF = GST_SF
    collector.words = GALILEO_INAV_NO_WORDS
    collector.word_types = zero(UInt32)
    collector.pages = zero(UInt16)
    collector.HKROOT = zero(UInt128)
    collector.MACK = zero(UInt512)
    collector.sections = zero(UInt16)
    return collector
end

# Forget everything, the time reference included: after a reset, the next time of week
# starts afresh.
function clear!(collector::GalileoINAVSubframeCollector)
    restart!(collector, GALILEO_INAV_NO_SUBFRAME)
    collector.anchor_time = GALILEO_INAV_NO_SUBFRAME
    collector.anchor_symbols = 0
    return collector
end

# Start of the even page part of the word whose odd page part was decoded after
# `num_symbols` channel symbols, dated from the latest time of week; `nothing` without one.
function counted_word_time(collector::GalileoINAVSubframeCollector, num_symbols::Int)
    elapsed = symbols_since_anchor(collector, num_symbols)
    elapsed === nothing && return nothing
    return collector.anchor_time + round(Int, elapsed / GALILEO_INAV_PAGE_PART_SYMBOLS)
end

# Channel symbols received since the latest time of week, out of the `num_symbols`
# received in all; `nothing` without one.
function symbols_since_anchor(collector::GalileoINAVSubframeCollector, num_symbols::Int)
    collector.anchor_time == GALILEO_INAV_NO_SUBFRAME && return nothing
    return num_symbols - collector.anchor_symbols
end

# Add the word of page `page` (0-14).
function add_word!(
    collector::GalileoINAVSubframeCollector,
    word::UInt128,
    word_type::Int,
    page::Int,
)
    collector.pages |= one(UInt16) << page
    if 1 <= word_type <= GALILEO_INAV_SUBFRAME_WORD_TYPES
        collector.words = Base.setindex(collector.words, word, word_type)
        collector.word_types |= one(UInt32) << (word_type - 1)
    end
    return collector
end

# Place the 40-bit OSNMA field of section `section` (0-14): its first 8 bits in the
# HKROOT message, its last 32 in the MACK message (OSNMA SIS ICD Figure 2).
function add_osnma_field!(
    collector::GalileoINAVSubframeCollector,
    field::UInt64,
    section::Int,
)
    remaining = GALILEO_OSNMA_SECTIONS - 1 - section
    HKROOT_section = field >> GALILEO_OSNMA_MACK_SECTION_BITS
    MACK_section = field & (one(UInt64) << GALILEO_OSNMA_MACK_SECTION_BITS - one(UInt64))
    collector.HKROOT |=
        UInt128(HKROOT_section) << (GALILEO_OSNMA_HKROOT_SECTION_BITS * remaining)
    collector.MACK |= UInt512(MACK_section) << (GALILEO_OSNMA_MACK_SECTION_BITS * remaining)
    collector.sections |= one(UInt16) << section
    return collector
end

has_page(collector::GalileoINAVSubframeCollector, page::Int) =
    collector.pages & one(UInt16) << page != 0

is_collecting(collector::GalileoINAVSubframeCollector) =
    collector.GST_SF != GALILEO_INAV_NO_SUBFRAME

# Week number and time of week of a time in seconds since the GST origin.
gst_week_and_time_of_week(seconds::Int) =
    (fld(seconds, SECONDS_PER_WEEK), mod(seconds, SECONDS_PER_WEEK))

# The words collected, as a record; `nothing` if there are none.
function collected_subframe(collector::GalileoINAVSubframeCollector)
    collector.word_types == 0 && return nothing
    WN, TOW = gst_week_and_time_of_week(collector.GST_SF)
    return GalileoINAVSubframe(WN, TOW, collector.words, collector.word_types)
end

# The OSNMA message collected, unless the sections received are all zeros (or none came).
function collected_osnma_message(collector::GalileoINAVSubframeCollector)
    iszero(collector.HKROOT) && iszero(collector.MACK) && return nothing
    WN, TOW = gst_week_and_time_of_week(collector.GST_SF)
    return GalileoOSNMAMessage(
        WN,
        TOW,
        collector.HKROOT,
        collector.MACK,
        collector.sections,
    )
end
