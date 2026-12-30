# Shared Galileo I/NAV navigation message core — Galileo OS SIS ICD, Issue 2.2
# §4.3 (I/NAV Message Description).
#
# I/NAV is broadcast on E1-B and E5b-I, which "use the same page layout ... Only page
# sequencing is different" (§4.3.1): 250 sps, 250-symbol (1 s) page parts, 10-bit
# page sync `0101100000`, K=7 rate-1/2 NSC FEC over a 30×8 block interleaver, even/odd
# pairing into 128-bit nominal words, CRC-24Q over the 196 protected bits of a pair.
#
# The page-part layouts differ only past the 16 data bits of the odd part (Table 38):
# E1-B's has OSNMA(40) + SAR(22) + Spare(2) where E5b-I has "Reserved 1" (64), and ends
# in the 8-bit SSP where E5b-I has "Reserved 2". The *protected* prefix is 82 bits either
# way, the CRC sits at odd-part bits 83-106, and neither trailing 8-bit field is covered.
# CRC scope, word extraction and word-type parsers are therefore identical on both
# signals; only the OSNMA field is read, and only on E1-B (`galileo/osnma.jl`).
#
# This file holds the whole I/NAV decoder and the shared `GalileoINAVData`; `e1b.jl` and
# `e5b.jl` carry only the `*Constants` alias, decoder-state constructor,
# `get_signal_type` and the health facet in `is_sat_healthy` (both facets come from word
# type 5). GPS L5I/L2C share `gps/cnav.jl` and BeiDou B1I/B3I share `beidou/dnav.jl`
# likewise.
#
# Word types 16 (Reduced CED) and 17-20 (FEC2 RS CED) are E1-B only (Table 40); an
# E5b-I decoder never observes them and the parser needs no special case.

# The packed page-pair word (even part's 114 bits + odd part's leading 106 = the 220
# bits the CRC-24Q gate runs over) is `UInt288`, defined in `gnss.jl` because two other
# decoders use the same width.

# Page-part geometry as module-level constants: `try_sync` passes them to
# `detect_preamble_pair` per symbol, and compile-time constants let its bit packing
# unroll.
const GALILEO_INAV_PAGE_PART_SYMBOLS = 250
const GALILEO_INAV_SYNC_SYMBOLS = 10

# Shared K=7 NSC FEC (`GALILEO_VITERBI_POLY`, see `galileo.jl`). After the 30×8
# deinterleave a page has 240 encoded symbols = 120 trellis steps (114 information bits
# + 6 tail bits). AFF3CT's `ConvViterbiDecoder` (K = 114, N = 240) terminates the
# trellis internally and returns only the 114 information bits.
const GALILEO_INAV_VITERBI_K = 114
const GALILEO_INAV_VITERBI_N = 240

# Octets spanned by the 220 CRC-checked bits (196 protected + 24-bit CRC) for the
# packed-word `crc24q`. 220 rounds up to 28 octets; the four leading bits are zero and
# neutral since CRC-24Q initialises its register to zero.
const GALILEO_INAV_CRC_OCTETS = cld(114 + 106, 8)

# Columns of the I/NAV block interleaver; the 8 rows every Galileo channel shares
# are `GALILEO_INTERLEAVER_ROWS` in `galileo.jl` (ICD 8×30).
const GALILEO_INAV_INTERLEAVER_COLUMNS = 30

"""
    GalileoINAVConstants{S}

I/NAV message structure parameters shared by E1-B and E5b-I. Aliased as
[`GalileoE1BConstants`](@ref GNSSDecoder.GalileoE1BConstants) (`S = :GalileoE1B`) and
[`GalileoE5bConstants`](@ref GNSSDecoder.GalileoE5bConstants) (`S = :GalileoE5bI`);
field values are identical and `S` only selects the signal reported by
[`get_signal_type`](@ref) and the health facet checked by [`is_sat_healthy`](@ref).

# Fields

  - `sync_unit_length::Int`: Length of the sync unit in channel symbols (250 symbols per page)
  - `preamble::UInt16`: Page synchronization pattern (0101100000 binary)
  - `preamble_length::Int`: Length of preamble in bits (10)

# Reference

Galileo OS SIS ICD, Issue 2.2, Table 68
"""
Base.@kwdef struct GalileoINAVConstants{S} <: AbstractGNSSConstants
    sync_unit_length::Int = GALILEO_INAV_PAGE_PART_SYMBOLS
    preamble::UInt16 = 0b0101100000
    preamble_length::Int = GALILEO_INAV_SYNC_SYMBOLS
end

"""
    GalileoReducedCED

Reduced Clock and Ephemeris Data, decoded from word type 16.

A compact, reduced-accuracy ephemeris/clock set in a single I/NAV word, allowing an
initial fix before the full ephemeris (words 1-4) is collected. Must NOT be combined
with full-precision parameters from words 1-4.

# Fields

  - `ΔA_red::Float64`: Difference of semi-major axis from nominal (meters)
  - `e_x_red::Float64`: Eccentricity vector x-component, e·cos(ω) (dimensionless)
  - `e_y_red::Float64`: Eccentricity vector y-component, e·sin(ω) (dimensionless)
  - `Δi_0_red::Float64`: Inclination delta from nominal (rad)
  - `Ω_0_red::Float64`: Longitude of ascending node at weekly epoch (rad)
  - `λ_0_red::Float64`: Mean argument of latitude, M0+ω (rad)
  - `a_f0_red::Float64`: SV clock bias correction coefficient (seconds)
  - `a_f1_red::Float64`: SV clock drift correction coefficient (s/s)

# Reference

Galileo OS SIS ICD, Issue 2.2, Table 87
"""
Base.@kwdef struct GalileoReducedCED
    ΔA_red::Union{Nothing,Float64} = nothing
    e_x_red::Union{Nothing,Float64} = nothing
    e_y_red::Union{Nothing,Float64} = nothing
    Δi_0_red::Union{Nothing,Float64} = nothing
    Ω_0_red::Union{Nothing,Float64} = nothing
    λ_0_red::Union{Nothing,Float64} = nothing
    a_f0_red::Union{Nothing,Float64} = nothing
    a_f1_red::Union{Nothing,Float64} = nothing
end

"""
    GalileoINAVData

Decoded Galileo I/NAV data, shared by E1-B and E5b-I: ephemeris, clock correction,
signal health, group delay, ionospheric correction, GST-UTC and GST-GPS conversion,
almanac and Reduced CED parameters (Galileo OS SIS ICD, Issue 2.2).

# Galileo System Time (GST) Fields

  - `WN::Int64`: Week Number (0-4095)
  - `time_of_week_at_last_WN::Int64`: The `TOW` broadcast with `WN` (word types 0 and 5; seconds)
  - `TOW::Int64`: Time of Week at message transmission (seconds, 0-604799)

# Satellite Identification (Word Type 4)

  - `SVID::Int`: Satellite Identifier (1-36 nominal range)

# Ephemeris Parameters (Word Types 1-3)

  - `t_0e::Float64`: Ephemeris reference time (seconds)
  - `M_0::Float64`: Mean anomaly at reference time (rad)
  - `e::Float64`: Eccentricity (dimensionless)
  - `sqrt_A::Float64`: Square root of semi-major axis (√m)
  - `Ω_0::Float64`: Longitude of ascending node at weekly epoch (rad)
  - `i_0::Float64`: Inclination angle at reference time (rad)
  - `ω::Float64`: Argument of perigee (rad)
  - `i_dot::Float64`: Rate of change of inclination angle (rad/s)
  - `Ω_dot::Float64`: Rate of change of right ascension (rad/s)
  - `Δn::Float64`: Mean motion difference from computed value (rad/s)
  - `C_uc::Float64`: Cosine harmonic correction to argument of latitude (rad)
  - `C_us::Float64`: Sine harmonic correction to argument of latitude (rad)
  - `C_rc::Float64`: Cosine harmonic correction to orbit radius (meters)
  - `C_rs::Float64`: Sine harmonic correction to orbit radius (meters)
  - `C_ic::Float64`: Cosine harmonic correction to inclination (rad)
  - `C_is::Float64`: Sine harmonic correction to inclination (rad)

# Signal-In-Space Accuracy (Word Type 3)

  - `SISA_E1_E5b::Int`: SISA index for dual frequency E1-E5b (Table 91/92; 255 = NAPA)

# Clock Correction Parameters (Word Type 4)

  - `t_0c::Float64`: Clock correction reference time (seconds)
  - `a_f0::Float64`: SV clock bias correction coefficient (seconds)
  - `a_f1::Float64`: SV clock drift correction coefficient (s/s)
  - `a_f2::Float64`: SV clock drift rate correction coefficient (s/s²)

# Issue of Data (Word Types 1-4)

  - `IOD_nav1::UInt`: The ICD's IOD_nav as broadcast in word type 1 (10-bit)
  - `IOD_nav2::UInt`: The ICD's IOD_nav as broadcast in word type 2 (10-bit)
  - `IOD_nav3::UInt`: The ICD's IOD_nav as broadcast in word type 3 (10-bit)
  - `IOD_nav4::UInt`: The ICD's IOD_nav as broadcast in word type 4 (10-bit)
  - `num_pages_since_last_TOW::Int`: Pages decoded since last TOW update
  - `num_bits_since_time_reference_at_last_TOW::Int`: Time-reference counter reading when
    `TOW` was decoded

# Signal Health and Data Validity (Word Type 5)

  - `E1B_SHS::SignalHealth`: E1-B/C signal health status (ICD E1-B_SHS, hyphen dropped; 0=OK, 1=out of service, 2=Extended Operations Mode, 3=in test)
  - `E5b_SHS::SignalHealth`: E5b signal health status
  - `E1B_DVS::DataValidityStatus`: E1-B data validity (ICD E1-B_DVS, hyphen dropped; 0=valid, 1=working without guarantee)
  - `E5b_DVS::DataValidityStatus`: E5b data validity

# Broadcast Group Delay (Word Type 5)

  - `BGD_E1_E5a::Float64`: E1-E5a group delay correction (seconds)
  - `BGD_E1_E5b::Float64`: E1-E5b group delay correction (seconds)

# Ionospheric Correction (Word Type 5)

  - `a_i0::Float64`: Effective Ionisation Level 1st-order coefficient (sfu)
  - `a_i1::Float64`: Effective Ionisation Level 2nd-order coefficient (sfu/degree)
  - `a_i2::Float64`: Effective Ionisation Level 3rd-order coefficient (sfu/degree²)
  - `SF_1..SF_5::Bool`: Ionospheric Disturbance (storm) flags for regions 1-5

# GST-UTC Conversion (Word Type 6)

  - `A_0::Float64`: Constant term of the GST-UTC polynomial (s)
  - `A_1::Float64`: 1st-order term of the GST-UTC polynomial (s/s)
  - `Δt_LS::Int`: Leap Second count before leap second adjustment (s)
  - `t_0t::Int`: UTC data reference Time of Week (s)
  - `WN_0t::Int`: UTC data reference Week Number (8-bit, modulo 256)
  - `WN_LSF::Int`: Week Number of leap second adjustment (8-bit, modulo 256)
  - `DN::Int`: Day Number at end of which leap second becomes effective (1=Sunday … 7=Saturday)
  - `Δt_LSF::Int`: Leap Second count after leap second adjustment (s)

# GST-GPS Conversion / GGTO (Word Type 10)

  - `A_0G::Float64`: Constant term of GST-GPS offset polynomial (s)

  - `A_1G::Float64`: Rate of change of GST-GPS offset (s/s)

  - `t_0G::Int`: GGTO reference time (s)

  - `WN_0G::Int`: GGTO reference Week Number (6-bit)

    All four stay `nothing` when the satellite broadcasts the "GGTO not valid"
    encoding, all four fields all ones (5.1.8).

# Almanac (Word Types 7-10)

  - `almanacs::SlotDictionary{GalileoAlmanac,64}`: Decoded almanacs keyed by
    SVID; SVIDs not yet seen are absent. In-flight word type 7→10 chain partials live
    in the decoder cache and are flushed here only once a full almanac with a
    consistent IODa is assembled. The store has one preallocated slot per 6-bit SVID
    value (0-63); each flush **overwrites** that slot in place (see
    [`decode!`](@ref)).

# Reduced Clock and Ephemeris Data (Word Type 16)

  - `reduced_ced::GalileoReducedCED`: Reduced CED for fast initial fix

# Subframe and OSNMA

  - `subframe::GalileoINAVSubframe`: The words of the most recently completed subframe,
    as received
  - `osnma::GalileoOSNMAMessage`: The OSNMA data of the most recently completed subframe
    that carried any, with the sections its received pages carried; E1-B only (E5b-I
    broadcasts no OSNMA)

A subframe completes with its last word, or, if that word is lost, with the first word of
a later subframe. Both records are dated by their own `WN` and `TOW`, and `data` takes them
as soon as they complete, without waiting for a consistent ephemeris. A caller that
decodes more than 30 s of symbols per [`decode!`](@ref) call sees only the last subframe
of each call.

Words are dated by the channel symbols received since the latest word that broadcast a
time of week, so collecting starts once a week number (word type 0 or 5) and a time of
week are decoded, and page parts lost in a fade leave the dates right. A time of week that
disagrees with the count, or a second word dated to a page already received, discards the
subframe being collected.

# Reference

Galileo OS SIS ICD, Issue 2.2, Tables 42-55, 67-87; Galileo OSNMA SIS ICD, Issue 1.1
"""
Base.@kwdef struct GalileoINAVData <: AbstractGalileoEphemerisData
    WN::Union{Nothing,Int64} = nothing
    time_of_week_at_last_WN::Union{Nothing,Int64} = nothing
    TOW::Union{Nothing,Int64} = nothing

    SVID::Union{Nothing,Int} = nothing

    t_0e::Union{Nothing,Float64} = nothing
    M_0::Union{Nothing,Float64} = nothing
    e::Union{Nothing,Float64} = nothing
    sqrt_A::Union{Nothing,Float64} = nothing
    Ω_0::Union{Nothing,Float64} = nothing
    i_0::Union{Nothing,Float64} = nothing
    ω::Union{Nothing,Float64} = nothing
    i_dot::Union{Nothing,Float64} = nothing
    Ω_dot::Union{Nothing,Float64} = nothing
    Δn::Union{Nothing,Float64} = nothing
    C_uc::Union{Nothing,Float64} = nothing
    C_us::Union{Nothing,Float64} = nothing
    C_rc::Union{Nothing,Float64} = nothing
    C_rs::Union{Nothing,Float64} = nothing
    C_ic::Union{Nothing,Float64} = nothing
    C_is::Union{Nothing,Float64} = nothing

    SISA_E1_E5b::Union{Nothing,Int} = nothing

    t_0c::Union{Nothing,Float64} = nothing
    a_f0::Union{Nothing,Float64} = nothing
    a_f1::Union{Nothing,Float64} = nothing
    a_f2::Union{Nothing,Float64} = nothing

    IOD_nav1::Union{Nothing,UInt} = nothing
    IOD_nav2::Union{Nothing,UInt} = nothing
    IOD_nav3::Union{Nothing,UInt} = nothing
    IOD_nav4::Union{Nothing,UInt} = nothing
    num_pages_since_last_TOW::Int = 0
    num_bits_since_time_reference_at_last_TOW::Union{Nothing,Int} = nothing

    E1B_SHS::Union{Nothing,SignalHealth} = nothing
    E5b_SHS::Union{Nothing,SignalHealth} = nothing
    E1B_DVS::Union{Nothing,DataValidityStatus} = nothing
    E5b_DVS::Union{Nothing,DataValidityStatus} = nothing

    BGD_E1_E5a::Union{Nothing,Float64} = nothing
    BGD_E1_E5b::Union{Nothing,Float64} = nothing

    a_i0::Union{Nothing,Float64} = nothing
    a_i1::Union{Nothing,Float64} = nothing
    a_i2::Union{Nothing,Float64} = nothing
    SF_1::Union{Nothing,Bool} = nothing
    SF_2::Union{Nothing,Bool} = nothing
    SF_3::Union{Nothing,Bool} = nothing
    SF_4::Union{Nothing,Bool} = nothing
    SF_5::Union{Nothing,Bool} = nothing

    A_0::Union{Nothing,Float64} = nothing
    A_1::Union{Nothing,Float64} = nothing
    Δt_LS::Union{Nothing,Int} = nothing
    t_0t::Union{Nothing,Int} = nothing
    WN_0t::Union{Nothing,Int} = nothing
    WN_LSF::Union{Nothing,Int} = nothing
    DN::Union{Nothing,Int} = nothing
    Δt_LSF::Union{Nothing,Int} = nothing

    A_0G::Union{Nothing,Float64} = nothing
    A_1G::Union{Nothing,Float64} = nothing
    t_0G::Union{Nothing,Int} = nothing
    WN_0G::Union{Nothing,Int} = nothing

    almanacs::Union{Nothing,SlotDictionary{GalileoAlmanac,GALILEO_ALMANAC_SLOTS}} = nothing

    reduced_ced::GalileoReducedCED = GalileoReducedCED()

    subframe::Union{Nothing,GalileoINAVSubframe} = nothing
    osnma::Union{Nothing,GalileoOSNMAMessage} = nothing
end

@inline function GalileoINAVData(
    data::GalileoINAVData;
    WN = data.WN,
    time_of_week_at_last_WN = data.time_of_week_at_last_WN,
    TOW = data.TOW,
    SVID = data.SVID,
    t_0e = data.t_0e,
    M_0 = data.M_0,
    e = data.e,
    sqrt_A = data.sqrt_A,
    Ω_0 = data.Ω_0,
    i_0 = data.i_0,
    ω = data.ω,
    i_dot = data.i_dot,
    Ω_dot = data.Ω_dot,
    Δn = data.Δn,
    C_uc = data.C_uc,
    C_us = data.C_us,
    C_rc = data.C_rc,
    C_rs = data.C_rs,
    C_ic = data.C_ic,
    C_is = data.C_is,
    SISA_E1_E5b = data.SISA_E1_E5b,
    t_0c = data.t_0c,
    a_f0 = data.a_f0,
    a_f1 = data.a_f1,
    a_f2 = data.a_f2,
    IOD_nav1 = data.IOD_nav1,
    IOD_nav2 = data.IOD_nav2,
    IOD_nav3 = data.IOD_nav3,
    IOD_nav4 = data.IOD_nav4,
    num_pages_since_last_TOW = data.num_pages_since_last_TOW,
    num_bits_since_time_reference_at_last_TOW = data.num_bits_since_time_reference_at_last_TOW,
    E1B_SHS = data.E1B_SHS,
    E5b_SHS = data.E5b_SHS,
    E1B_DVS = data.E1B_DVS,
    E5b_DVS = data.E5b_DVS,
    BGD_E1_E5a = data.BGD_E1_E5a,
    BGD_E1_E5b = data.BGD_E1_E5b,
    a_i0 = data.a_i0,
    a_i1 = data.a_i1,
    a_i2 = data.a_i2,
    SF_1 = data.SF_1,
    SF_2 = data.SF_2,
    SF_3 = data.SF_3,
    SF_4 = data.SF_4,
    SF_5 = data.SF_5,
    A_0 = data.A_0,
    A_1 = data.A_1,
    Δt_LS = data.Δt_LS,
    t_0t = data.t_0t,
    WN_0t = data.WN_0t,
    WN_LSF = data.WN_LSF,
    DN = data.DN,
    Δt_LSF = data.Δt_LSF,
    A_0G = data.A_0G,
    A_1G = data.A_1G,
    t_0G = data.t_0G,
    WN_0G = data.WN_0G,
    almanacs = data.almanacs,
    reduced_ced = data.reduced_ced,
    subframe = data.subframe,
    osnma = data.osnma,
)
    GalileoINAVData(
        WN,
        time_of_week_at_last_WN,
        TOW,
        SVID,
        t_0e,
        M_0,
        e,
        sqrt_A,
        Ω_0,
        i_0,
        ω,
        i_dot,
        Ω_dot,
        Δn,
        C_uc,
        C_us,
        C_rc,
        C_rs,
        C_ic,
        C_is,
        SISA_E1_E5b,
        t_0c,
        a_f0,
        a_f1,
        a_f2,
        IOD_nav1,
        IOD_nav2,
        IOD_nav3,
        IOD_nav4,
        num_pages_since_last_TOW,
        num_bits_since_time_reference_at_last_TOW,
        E1B_SHS,
        E5b_SHS,
        E1B_DVS,
        E5b_DVS,
        BGD_E1_E5a,
        BGD_E1_E5b,
        a_i0,
        a_i1,
        a_i2,
        SF_1,
        SF_2,
        SF_3,
        SF_4,
        SF_5,
        A_0,
        A_1,
        Δt_LS,
        t_0t,
        WN_0t,
        WN_LSF,
        DN,
        Δt_LSF,
        A_0G,
        A_1G,
        t_0G,
        WN_0G,
        almanacs,
        reduced_ced,
        subframe,
        osnma,
    )
end

# The default `==` is `===`, which fails for the mutable `almanacs` field even when
# contents match. Compare field-by-field.
Base.:(==)(a::GalileoINAVData, b::GalileoINAVData) = fields_equal(a, b)

# The one container field, at its ICD size: a slot per 6-bit SVID.
preallocated_data(::Type{GalileoINAVData}) =
    GalileoINAVData(; almanacs = SlotDictionary{GalileoAlmanac,GALILEO_ALMANAC_SLOTS}())

# A page is split into even and odd parts (120 bits); the even part is cached and
# decoded together with the odd part.
#
# Almanac chain partials carry across word types 7-10 within one subframe:
#   WT7  fills SV-position-1 first half
#   WT8  fills SV-position-1 second half (flush to almanacs[SVID])
#         and SV-position-2 first half
#   WT9  fills SV-position-2 second half (flush)
#         and SV-position-3 first half
#   WT10 fills SV-position-3 second half (flush)
"""
$(TYPEDEF)

Per-decoder cache for Galileo I/NAV (E1-B and E5b-I).

Holds the soft-bit `CircularDeque{Float32}` (capacity 250 + 10 = 260), the scratch
buffer for the polarity-resolved page part, the cached even-page bits, and the
two-position almanac-chain state merging word types 7-10.

Soft symbols are consumed end-to-end: the page-sync hook hard-slices only the two
10-bit preamble windows, while the K=7 NSC FEC is undone on the raw `Float32` LLRs via
AFF3CT.jl's `ConvViterbiDecoder` (issue #37). The deque-backed input is identical to
L1 C/A.

# Fields

$(TYPEDFIELDS)
"""
struct GalileoINAVCache <: AbstractGNSSCache
    """
    Soft-bit buffer (260 = 250 sync unit + 10 preamble)
    """
    soft_buffer::CircularDeque{Float32}
    """
    Polarity-resolved 240-symbol FEC window copied out per decoded page part
    """
    soft_page::Vector{Float32}
    """
    Bits of the even page part of a word, held until its odd partner arrives;
    `nothing` when no even part is in flight
    """
    even_page_part_bits::Union{Nothing,UInt128}
    """
    Almanac of chain position 1, part-filled by one word type and completed by
    the next (word types 7-10 spread three satellites over four words)
    """
    almanac_chain_pos1::GalileoAlmanac
    """
    Almanac of chain position 2, filled the same way
    """
    almanac_chain_pos2::GalileoAlmanac
    """
    Viterbi decoder and its scratch buffers, built once and reused across pages
    (cf. the GPS L1C-D LDPC decoders)
    """
    viterbi::GalileoViterbiScratch
    """
    Preallocated containers `raw_data` and `data` are decoded into (the almanac
    store); overwritten in place by `decode!`
    """
    storage::DataStorage{GalileoINAVData}
    """
    The subframe being collected: its words and, on E1-B, its OSNMA sections
    """
    subframe_collector::GalileoINAVSubframeCollector
    """
    Channel symbols received since the decoder was made, the clock the subframe collector
    dates words by
    """
    num_symbols::Base.RefValue{Int}
end

GalileoINAVCache() = GalileoINAVCache(
    CircularDeque{Float32}(GALILEO_INAV_PAGE_PART_SYMBOLS + GALILEO_INAV_SYNC_SYMBOLS),
    Vector{Float32}(undef, GALILEO_INAV_VITERBI_N),
    nothing,
    GalileoAlmanac(),
    GalileoAlmanac(),
    GalileoViterbiScratch(GALILEO_INAV_VITERBI_K, GALILEO_INAV_VITERBI_N),
    DataStorage{GalileoINAVData}(),
    GalileoINAVSubframeCollector(),
    Ref(0),
)

@inline function GalileoINAVCache(
    cache::GalileoINAVCache;
    soft_buffer = cache.soft_buffer,
    soft_page = cache.soft_page,
    even_page_part_bits = cache.even_page_part_bits,
    almanac_chain_pos1 = cache.almanac_chain_pos1,
    almanac_chain_pos2 = cache.almanac_chain_pos2,
    viterbi = cache.viterbi,
    storage = cache.storage,
    subframe_collector = cache.subframe_collector,
    num_symbols = cache.num_symbols,
)
    GalileoINAVCache(
        soft_buffer,
        soft_page,
        even_page_part_bits,
        almanac_chain_pos1,
        almanac_chain_pos2,
        viterbi,
        storage,
        subframe_collector,
        num_symbols,
    )
end

# For another satellite (`reset_decoder_state!(state, prn)`): the even page part
# awaiting its odd partner, the almanacs part-filled along the word-type chain and the
# subframe being collected.
function clear_satellite_cache(cache::GalileoINAVCache)
    clear!(cache.subframe_collector)
    GalileoINAVCache(
        cache;
        even_page_part_bits = nothing,
        almanac_chain_pos1 = GalileoAlmanac(),
        almanac_chain_pos2 = GalileoAlmanac(),
    )
end

# `soft_page` and the Viterbi handle are scratch (overwritten before being read), as
# is `GalileoE6BCache`'s `fec_window`, so they are excluded. The running symbol count is
# only read as the symbols received since the collector's time reference, so that is what
# is compared. `storage` only backs `raw_data` and `data`, which the state compares itself.
function Base.:(==)(a::GalileoINAVCache, b::GalileoINAVCache)
    deques_equal(a.soft_buffer, b.soft_buffer) &&
        a.even_page_part_bits == b.even_page_part_bits &&
        a.almanac_chain_pos1 == b.almanac_chain_pos1 &&
        a.almanac_chain_pos2 == b.almanac_chain_pos2 &&
        a.subframe_collector == b.subframe_collector &&
        symbols_since_anchor(a.subframe_collector, a.num_symbols[]) ==
        symbols_since_anchor(b.subframe_collector, b.num_symbols[])
end

# Flush a completed almanac-chain position into the raw almanac store, **overwriting**
# its SVID's slot, and return the store to put back into `raw_data`.
function flush_almanac!(state::GNSSDecoderState{<:GalileoINAVData}, almanac::GalileoAlmanac)
    almanacs = writable_container(state.raw_data.almanacs, state.cache.storage.raw.almanacs)
    set!(almanacs, something(almanac.SVID), almanac)
    return almanacs
end

# `is_ephemeris_decoded` and `is_clock_correction_decoded` are shared with F/NAV in
# `galileo/galileo.jl`. Word type 5 carries both E1-B/C and E5b health and validity;
# `is_sat_healthy` picks the facet for the decoded component (`e1b.jl` / `e5b.jl`).
function is_health_status_decoded(data::GalileoINAVData)
    !isnothing(data.E1B_SHS) &&
        !isnothing(data.E5b_SHS) &&
        !isnothing(data.E1B_DVS) &&
        !isnothing(data.E5b_DVS)
end

# I/NAV broadcasts the time of week as seconds (word types 0, 5 and 6).
get_broadcast_time_of_week(data::GalileoINAVData) = data.TOW

# I/NAV's week number is 12 bits from GST's 1999 origin, absolute until 2078.
get_broadcast_week(data::GalileoINAVData; approximate_year::Integer) = stamped_week(data)

# I/NAV's clock is for the E1/E5b pair, so E1 and E5b ranges use BGD_E1_E5b. Its
# BGD_E1_E5a is not used: an E5a range carries an F/NAV decoder.
function get_group_delay(
    state::GNSSDecoderState{<:GalileoINAVData},
    signal::Union{GalileoE1B,GalileoE1C,GalileoE5bI,GalileoE5bQ},
)
    has_positioning_messages(state.data) || return nothing
    galileo_group_delay_scaling(signal) * something(state.data.BGD_E1_E5b)
end

"""
$(TYPEDSIGNATURES)

The GST-to-GPS time offset from I/NAV word type 10, or `nothing` when the
satellite is not broadcasting a valid GGTO or `target` is not `GPST()`.
See `galileo_ggto_offset`.
"""
inter_system_time_offset_parameters(
    state::GNSSDecoderState{<:GalileoINAVData},
    target::TimeSystem,
) = galileo_ggto_offset(state, target)

function has_positioning_messages(data::GalileoINAVData)
    !isnothing(data.TOW) &&
        !isnothing(data.WN) &&
        !isnothing(data.BGD_E1_E5a) &&
        !isnothing(data.BGD_E1_E5b) &&
        is_ephemeris_decoded(data) &&
        is_clock_correction_decoded(data) &&
        is_health_status_decoded(data)
end

"""
$(TYPEDSIGNATURES)

Reset a Galileo I/NAV decoder state after a signal loss or reacquisition.

Clears the bit buffers, the time-of-week (TOW) field and the subframe and OSNMA records,
with the subframe being collected, but keeps other decoded ephemeris and clock data in
`raw_data`, for faster recovery after brief outages.

!!! note

    `WN` is intentionally not reset since it is broadcast less often than TOW. It is kept
    with the time of week it belongs to, so only an outage of more than a week can leave a
    wrong week number, until word type 5 or 0 is decoded again.

# Arguments

  - `state::GNSSDecoderState{<:GalileoINAVData}`: Current Galileo I/NAV (E1-B or E5b-I) decoder state

# Returns

  - `GNSSDecoderState{<:GalileoINAVData}`: Reset decoder state with cleared buffers

# Example

```julia
# After detecting signal loss
state = reset_decoder_state!(state)
# Continue decoding with preserved ephemeris
state = decode!(state, new_bits, num_bits)
```

# See Also

  - [`GalileoE1BDecoderState`](@ref) / [`GalileoE5bDecoderState`](@ref): Create a fresh decoder state
  - [`decode!`](@ref): Continue decoding after reset
"""
function reset_decoder_state!(state::GNSSDecoderState{<:GalileoINAVData})
    # Keep `raw_data` except TOW so a receiver can use the satellite after reacquisition
    # without re-decoding everything. WN is kept (resetting it would delay recovery),
    # which is wrong if the outage lasted more than a week, until the next word type 5 or
    # 0 broadcasts the new one; the subframe collector then dates its words afresh.
    # The subframe being collected is dropped with the time it was dated by.
    empty!(state.cache.soft_buffer)
    clear!(state.cache.subframe_collector)
    GNSSDecoderState(
        state;
        raw_data = GalileoINAVData(
            state.raw_data;
            TOW = nothing,
            num_bits_since_time_reference_at_last_TOW = nothing,
            subframe = nothing,
            osnma = nothing,
        ),
        data = GalileoINAVData(),
        num_bits_since_time_reference = nothing,
    )
end

# Count every channel symbol: the subframe collector dates words by it.
function count_symbols!(state::GNSSDecoderState{<:GalileoINAVData}, num_symbols::Int)
    state.cache.num_symbols[] += num_symbols
    return state
end

# No `packed_buffer_type` method: `try_sync` reads the page-sync patterns straight from
# the soft buffer, so the default 260-bit packed window is never needed.
"""
    try_sync(state::GNSSDecoderState{<:GalileoINAVData}) -> Union{Nothing,Bool}

I/NAV page-part sync: the 10-symbol pattern `0101100000` must appear at both ends of
the 260-symbol window, both upright or both inverted. Returns the resolved polarity,
or `nothing` when there is no sync.
"""
try_sync(state::GNSSDecoderState{<:GalileoINAVData}) = detect_preamble_pair(
    soft_buffer(state),
    state.constants.preamble,
    GALILEO_INAV_SYNC_SYMBOLS,
    GALILEO_INAV_PAGE_PART_SYMBOLS,
)

# Record the polarity `try_sync` resolved; `decode_sync_unit` reads it back.
function complement_buffer_if_necessary(
    state::GNSSDecoderState{<:GalileoINAVData},
    is_polarity_inverted::Bool,
)
    GNSSDecoderState(state; is_polarity_inverted), is_polarity_inverted
end

function decode_sync_unit(state::GNSSDecoderState{<:GalileoINAVData}, ::Bool)
    # The 240 encoded symbols lie between the leading and trailing preambles (deque
    # indices preamble_length+1 .. sync_unit_length). Negate the LLRs when the page was
    # flagged inverted to resolve the 180-degree ambiguity.
    soft_page = copy_soft_window!(
        state.cache.soft_page,
        soft_buffer(state),
        state.constants.preamble_length,
        GALILEO_INAV_VITERBI_N,
        state.is_polarity_inverted,
    )
    bits = galileo_viterbi(
        state.cache.viterbi,
        soft_page,
        GALILEO_INAV_INTERLEAVER_COLUMNS,
        UInt128,
    )
    is_even = !get_bit(bits, 114, 1)
    is_nominal_page = !get_bit(bits, 114, 2)
    state = GNSSDecoderState(
        state;
        raw_data = GalileoINAVData(
            state.raw_data;
            num_pages_since_last_TOW = state.raw_data.num_pages_since_last_TOW + 1,
        ),
    )
    if is_even
        # Two calls: a Union keyword value takes the allocating kw path on Julia 1.10.
        cache = if is_nominal_page
            GalileoINAVCache(state.cache; even_page_part_bits = bits)
        else
            GalileoINAVCache(state.cache; even_page_part_bits = nothing)
        end
        return GNSSDecoderState(state; cache)
    end
    even_bits = state.cache.even_page_part_bits
    # `nothing`, not a zero sentinel: an even part with 112 all-zero content bits is
    # legal (word type 0, Time field '00', zero spare); a `!= 0` test would discard its
    # odd partner.
    if !isnothing(even_bits) && is_nominal_page
        data = get_bits(even_bits, 114, 3, 112) << 16 + get_bits(bits, 114, 3, 16)
        bits_to_check_CRC = UInt288(even_bits) << 106 + get_bits(bits, 114, 1, 106)
        if crc24q(bits_to_check_CRC, GALILEO_INAV_CRC_OCTETS) == 0
            data_type = get_bits(data, 128, 1, 6)
            if data_type == 0
                if get_bits(data, 128, 7, 2) == 2 # '10'
                    WN = get_bits(data, 128, 97, 12)
                    TOW = get_bits(data, 128, 109, 20)
                    # split: a Union keyword value takes the allocating kw path (Julia 1.10)
                    TOW_anchor = state.num_bits_since_time_reference
                    state = @split_nothing TOW_anchor GNSSDecoderState(
                        state;
                        raw_data = GalileoINAVData(
                            state.raw_data;
                            WN,
                            time_of_week_at_last_WN = TOW,
                            TOW,
                            num_pages_since_last_TOW = 1,
                            num_bits_since_time_reference_at_last_TOW = TOW_anchor,
                        ),
                    )
                end
            elseif data_type == 1
                IOD_nav1 = get_bits(data, 128, 7, 10)
                t_0e = get_bits(data, 128, 17, 14) * 60
                M_0 = get_twos_complement_num(data, 128, 31, 32) * GNSS_PI * 2.0^-31
                e = get_bits(data, 128, 63, 32) * 2.0^-33
                sqrt_A = get_bits(data, 128, 95, 32) / 1 << 19
                state = GNSSDecoderState(
                    state;
                    raw_data = GalileoINAVData(
                        state.raw_data;
                        IOD_nav1,
                        t_0e,
                        M_0,
                        e,
                        sqrt_A,
                    ),
                )
            elseif data_type == 2
                IOD_nav2 = get_bits(data, 128, 7, 10)
                Ω_0 = get_twos_complement_num(data, 128, 17, 32) * GNSS_PI * 2.0^-31
                i_0 = get_twos_complement_num(data, 128, 49, 32) * GNSS_PI * 2.0^-31
                ω = get_twos_complement_num(data, 128, 81, 32) * GNSS_PI * 2.0^-31
                i_dot = get_twos_complement_num(data, 128, 113, 14) * GNSS_PI * 2.0^-43
                state = GNSSDecoderState(
                    state;
                    raw_data = GalileoINAVData(
                        state.raw_data;
                        IOD_nav2,
                        Ω_0,
                        i_0,
                        ω,
                        i_dot,
                    ),
                )
            elseif data_type == 3
                IOD_nav3 = get_bits(data, 128, 7, 10)
                Ω_dot = get_twos_complement_num(data, 128, 17, 24) * GNSS_PI * 2.0^-43
                Δn = get_twos_complement_num(data, 128, 41, 16) * GNSS_PI * 2.0^-43
                C_uc = get_twos_complement_num(data, 128, 57, 16) / 1 << 29
                C_us = get_twos_complement_num(data, 128, 73, 16) / 1 << 29
                C_rc = get_twos_complement_num(data, 128, 89, 16) / 1 << 5
                C_rs = get_twos_complement_num(data, 128, 105, 16) / 1 << 5
                SISA_E1_E5b = Int(get_bits(data, 128, 121, 8))
                state = GNSSDecoderState(
                    state;
                    raw_data = GalileoINAVData(
                        state.raw_data;
                        IOD_nav3,
                        Ω_dot,
                        Δn,
                        C_uc,
                        C_us,
                        C_rc,
                        C_rs,
                        SISA_E1_E5b,
                    ),
                )
            elseif data_type == 4
                IOD_nav4 = get_bits(data, 128, 7, 10)
                SVID = Int(get_bits(data, 128, 17, 6))
                C_ic = get_twos_complement_num(data, 128, 23, 16) / 1 << 29
                C_is = get_twos_complement_num(data, 128, 39, 16) / 1 << 29
                t_0c = get_bits(data, 128, 55, 14) * 60
                a_f0 = get_twos_complement_num(data, 128, 69, 31) * 2.0^-34
                a_f1 = get_twos_complement_num(data, 128, 100, 21) * 2.0^-46
                a_f2 = get_twos_complement_num(data, 128, 121, 6) * 2.0^-59
                state = GNSSDecoderState(
                    state;
                    raw_data = GalileoINAVData(
                        state.raw_data;
                        IOD_nav4,
                        SVID,
                        C_ic,
                        C_is,
                        t_0c,
                        a_f0,
                        a_f1,
                        a_f2,
                    ),
                )
            elseif data_type == 5
                a_i0 = get_bits(data, 128, 7, 11) / 1 << 2
                a_i1 = get_twos_complement_num(data, 128, 18, 11) / 1 << 8
                a_i2 = get_twos_complement_num(data, 128, 29, 14) / 1 << 15
                SF_1 = get_bit(data, 128, 43)
                SF_2 = get_bit(data, 128, 44)
                SF_3 = get_bit(data, 128, 45)
                SF_4 = get_bit(data, 128, 46)
                SF_5 = get_bit(data, 128, 47)
                BGD_E1_E5a = get_twos_complement_num(data, 128, 48, 10) * 2.0^-32
                BGD_E1_E5b = get_twos_complement_num(data, 128, 58, 10) * 2.0^-32
                E5b_SHS = SignalHealth(get_bits(data, 128, 68, 2))
                E1B_SHS = SignalHealth(get_bits(data, 128, 70, 2))
                E5b_DVS = DataValidityStatus(get_bit(data, 128, 72))
                E1B_DVS = DataValidityStatus(get_bit(data, 128, 73))
                WN = get_bits(data, 128, 74, 12)
                TOW = get_bits(data, 128, 86, 20)
                # split: a Union keyword value takes the allocating kw path on Julia 1.10
                TOW_anchor = state.num_bits_since_time_reference
                state = @split_nothing TOW_anchor GNSSDecoderState(
                    state;
                    raw_data = GalileoINAVData(
                        state.raw_data;
                        a_i0,
                        a_i1,
                        a_i2,
                        SF_1,
                        SF_2,
                        SF_3,
                        SF_4,
                        SF_5,
                        BGD_E1_E5a,
                        BGD_E1_E5b,
                        E5b_SHS,
                        E1B_SHS,
                        E5b_DVS,
                        E1B_DVS,
                        WN,
                        time_of_week_at_last_WN = TOW,
                        TOW,
                        num_pages_since_last_TOW = 1,
                        num_bits_since_time_reference_at_last_TOW = TOW_anchor,
                    ),
                )
            elseif data_type == 6
                A_0 = get_twos_complement_num(data, 128, 7, 32) / 1 << 30
                A_1 = get_twos_complement_num(data, 128, 39, 24) * 2.0^-50
                Δt_LS = Int(get_twos_complement_num(data, 128, 63, 8))
                t_0t = Int(get_bits(data, 128, 71, 8) * 3600)
                WN_0t = Int(get_bits(data, 128, 79, 8))
                WN_LSF = Int(get_bits(data, 128, 87, 8))
                DN = Int(get_bits(data, 128, 95, 3))
                Δt_LSF = Int(get_twos_complement_num(data, 128, 98, 8))
                TOW = get_bits(data, 128, 106, 20)
                # split: a Union keyword value takes the allocating kw path on Julia 1.10
                TOW_anchor = state.num_bits_since_time_reference
                state = @split_nothing TOW_anchor GNSSDecoderState(
                    state;
                    raw_data = GalileoINAVData(
                        state.raw_data;
                        A_0,
                        A_1,
                        Δt_LS,
                        t_0t,
                        WN_0t,
                        WN_LSF,
                        DN,
                        Δt_LSF,
                        TOW,
                        num_pages_since_last_TOW = 1,
                        num_bits_since_time_reference_at_last_TOW = TOW_anchor,
                    ),
                )
            elseif data_type == 7
                IOD_a = Int(get_bits(data, 128, 7, 4))
                WN_a = Int(get_bits(data, 128, 11, 2))
                t_0a = Int(get_bits(data, 128, 13, 10) * 600)
                SVID = Int(get_bits(data, 128, 23, 6))
                Δsqrt_A = get_twos_complement_num(data, 128, 29, 13) / 1 << 9
                e = get_bits(data, 128, 42, 11) / 1 << 16
                ω = get_twos_complement_num(data, 128, 53, 16) * GNSS_PI / 1 << 15
                δ_i = get_twos_complement_num(data, 128, 69, 11) * GNSS_PI / 1 << 14
                Ω_0 = get_twos_complement_num(data, 128, 80, 16) * GNSS_PI / 1 << 15
                Ω_dot = get_twos_complement_num(data, 128, 96, 11) * GNSS_PI * 2.0^-33
                M_0 = get_twos_complement_num(data, 128, 107, 16) * GNSS_PI / 1 << 15
                almanac_pos1 = GalileoAlmanac(;
                    SVID,
                    Δsqrt_A,
                    e,
                    ω,
                    δ_i,
                    Ω_0,
                    Ω_dot,
                    M_0,
                    IOD_a,
                    WN_a,
                    t_0a,
                )
                valid_SVID = SVID >= 1
                state = GNSSDecoderState(
                    state;
                    cache = GalileoINAVCache(
                        state.cache;
                        almanac_chain_pos1 = valid_SVID ? almanac_pos1 : GalileoAlmanac(),
                        almanac_chain_pos2 = GalileoAlmanac(),
                    ),
                )
            elseif data_type == 8
                IOD_a = Int(get_bits(data, 128, 7, 4))
                a_f0_pos1 = get_twos_complement_num(data, 128, 11, 16) / 1 << 19
                a_f1_pos1 = get_twos_complement_num(data, 128, 27, 13) * 2.0^-38
                signal_health_e5b_pos1 = SignalHealth(get_bits(data, 128, 40, 2))
                signal_health_e1b_pos1 = SignalHealth(get_bits(data, 128, 42, 2))
                SVID = Int(get_bits(data, 128, 44, 6))
                Δsqrt_A = get_twos_complement_num(data, 128, 50, 13) / 1 << 9
                e = get_bits(data, 128, 63, 11) / 1 << 16
                ω = get_twos_complement_num(data, 128, 74, 16) * GNSS_PI / 1 << 15
                δ_i = get_twos_complement_num(data, 128, 90, 11) * GNSS_PI / 1 << 14
                Ω_0 = get_twos_complement_num(data, 128, 101, 16) * GNSS_PI / 1 << 15
                Ω_dot = get_twos_complement_num(data, 128, 117, 11) * GNSS_PI * 2.0^-33
                # Flush position-1 almanac if its WT7 partial is intact and IODa matches
                completed_pos1 = GalileoAlmanac(
                    state.cache.almanac_chain_pos1;
                    a_f0 = a_f0_pos1,
                    a_f1 = a_f1_pos1,
                    E5b_SHS = signal_health_e5b_pos1,
                    E1B_SHS = signal_health_e1b_pos1,
                )
                # Rebuild `raw_data` only on a flush so the `almanacs` keyword is concrete
                # (a Union value takes the allocating kw path on Julia 1.10).
                raw_data = state.raw_data
                if completed_pos1.IOD_a == IOD_a && !isnothing(completed_pos1.SVID)
                    raw_data = GalileoINAVData(
                        raw_data;
                        almanacs = flush_almanac!(state, completed_pos1),
                    )
                end
                almanac_pos2 = GalileoAlmanac(; SVID, Δsqrt_A, e, ω, δ_i, Ω_0, Ω_dot, IOD_a)
                valid_SVID = SVID >= 1
                state = GNSSDecoderState(
                    state;
                    raw_data,
                    cache = GalileoINAVCache(
                        state.cache;
                        almanac_chain_pos1 = GalileoAlmanac(),
                        almanac_chain_pos2 = valid_SVID ? almanac_pos2 : GalileoAlmanac(),
                    ),
                )
            elseif data_type == 9
                IOD_a = Int(get_bits(data, 128, 7, 4))
                WN_a = Int(get_bits(data, 128, 11, 2))
                t_0a = Int(get_bits(data, 128, 13, 10) * 600)
                M_0_pos2 = get_twos_complement_num(data, 128, 23, 16) * GNSS_PI / 1 << 15
                a_f0_pos2 = get_twos_complement_num(data, 128, 39, 16) / 1 << 19
                a_f1_pos2 = get_twos_complement_num(data, 128, 55, 13) * 2.0^-38
                signal_health_e5b_pos2 = SignalHealth(get_bits(data, 128, 68, 2))
                signal_health_e1b_pos2 = SignalHealth(get_bits(data, 128, 70, 2))
                SVID = Int(get_bits(data, 128, 72, 6))
                Δsqrt_A = get_twos_complement_num(data, 128, 78, 13) / 1 << 9
                e = get_bits(data, 128, 91, 11) / 1 << 16
                ω = get_twos_complement_num(data, 128, 102, 16) * GNSS_PI / 1 << 15
                δ_i = get_twos_complement_num(data, 128, 118, 11) * GNSS_PI / 1 << 14
                completed_pos2 = GalileoAlmanac(
                    state.cache.almanac_chain_pos2;
                    M_0 = M_0_pos2,
                    a_f0 = a_f0_pos2,
                    a_f1 = a_f1_pos2,
                    E5b_SHS = signal_health_e5b_pos2,
                    E1B_SHS = signal_health_e1b_pos2,
                    WN_a,
                    t_0a,
                )
                # Rebuild `raw_data` only on a flush (see above).
                raw_data = state.raw_data
                if completed_pos2.IOD_a == IOD_a && !isnothing(completed_pos2.SVID)
                    raw_data = GalileoINAVData(
                        raw_data;
                        almanacs = flush_almanac!(state, completed_pos2),
                    )
                end
                almanac_pos3 = GalileoAlmanac(; SVID, Δsqrt_A, e, ω, δ_i, IOD_a, WN_a, t_0a)
                valid_SVID = SVID >= 1
                state = GNSSDecoderState(
                    state;
                    raw_data,
                    cache = GalileoINAVCache(
                        state.cache;
                        almanac_chain_pos1 = valid_SVID ? almanac_pos3 : GalileoAlmanac(),
                        almanac_chain_pos2 = GalileoAlmanac(),
                    ),
                )
            elseif data_type == 10
                IOD_a = Int(get_bits(data, 128, 7, 4))
                Ω_0_pos3 = get_twos_complement_num(data, 128, 11, 16) * GNSS_PI / 1 << 15
                Ω_dot_pos3 = get_twos_complement_num(data, 128, 27, 11) * GNSS_PI * 2.0^-33
                M_0_pos3 = get_twos_complement_num(data, 128, 38, 16) * GNSS_PI / 1 << 15
                a_f0_pos3 = get_twos_complement_num(data, 128, 54, 16) / 1 << 19
                a_f1_pos3 = get_twos_complement_num(data, 128, 70, 13) * 2.0^-38
                signal_health_e5b_pos3 = SignalHealth(get_bits(data, 128, 83, 2))
                signal_health_e1b_pos3 = SignalHealth(get_bits(data, 128, 85, 2))
                # GGTO: all four fields all ones means "not valid" (5.1.8), so they are
                # read raw and scaled by `galileo_ggto`.
                ggto = galileo_ggto(
                    get_bits(data, 128, 87, 16),
                    get_bits(data, 128, 103, 12),
                    get_bits(data, 128, 115, 8),
                    get_bits(data, 128, 123, 6),
                )
                # Position 3 partial sits in cache pos1 (set by WT9)
                completed_pos3 = GalileoAlmanac(
                    state.cache.almanac_chain_pos1;
                    Ω_0 = Ω_0_pos3,
                    Ω_dot = Ω_dot_pos3,
                    M_0 = M_0_pos3,
                    a_f0 = a_f0_pos3,
                    a_f1 = a_f1_pos3,
                    E5b_SHS = signal_health_e5b_pos3,
                    E1B_SHS = signal_health_e1b_pos3,
                )
                # Rebuild `raw_data` only on a flush (see above).
                raw_data = state.raw_data
                if completed_pos3.IOD_a == IOD_a && !isnothing(completed_pos3.SVID)
                    raw_data = GalileoINAVData(
                        raw_data;
                        almanacs = flush_almanac!(state, completed_pos3),
                    )
                end
                state = GNSSDecoderState(
                    state;
                    raw_data = with_ggto(raw_data, ggto),
                    cache = GalileoINAVCache(
                        state.cache;
                        almanac_chain_pos1 = GalileoAlmanac(),
                        almanac_chain_pos2 = GalileoAlmanac(),
                    ),
                )
            elseif data_type == 16
                ΔA_red = get_twos_complement_num(data, 128, 7, 5) * 256.0
                e_x_red = get_twos_complement_num(data, 128, 12, 13) / 1 << 22
                e_y_red = get_twos_complement_num(data, 128, 25, 13) / 1 << 22
                Δi_0_red = get_twos_complement_num(data, 128, 38, 17) * GNSS_PI / 1 << 22
                Ω_0_red = get_twos_complement_num(data, 128, 55, 23) * GNSS_PI / 1 << 22
                λ_0_red = get_twos_complement_num(data, 128, 78, 23) * GNSS_PI / 1 << 22
                a_f0_red = get_twos_complement_num(data, 128, 101, 22) / 1 << 26
                a_f1_red = get_twos_complement_num(data, 128, 123, 6) * 2.0^-35
                reduced_ced = GalileoReducedCED(;
                    ΔA_red,
                    e_x_red,
                    e_y_red,
                    Δi_0_red,
                    Ω_0_red,
                    λ_0_red,
                    a_f0_red,
                    a_f1_red,
                )
                state = GNSSDecoderState(
                    state;
                    raw_data = GalileoINAVData(state.raw_data; reduced_ced),
                )
            end
            # Word types 5 and 6 broadcast the time of week, and the Spare Word does when
            # its Time field is '10'.
            broadcasts_TOW =
                data_type == 5 ||
                data_type == 6 ||
                (data_type == 0 && get_bits(data, 128, 7, 2) == 2)
            state = collect_word(state, bits, data, Int(data_type), broadcasts_TOW)
        end
    end
    return state
end

# Whether a signal's odd page parts carry the OSNMA field: E1-B's do, E5b-I has
# "Reserved 1" in its place (OS SIS ICD Table 38).
carries_osnma(::GalileoINAVConstants) = false
carries_osnma(::GalileoINAVConstants{:GalileoE1B}) = true

"""
    collect_word(state, odd_bits, word, word_type, broadcasts_TOW) -> state

Add a CRC-valid word to the subframe being collected and, on E1-B, the OSNMA field of its
odd page part `odd_bits`; publish the subframe into `raw_data` once it is complete.

A word that broadcast a time of week (`broadcasts_TOW`) dates itself and becomes the
reference the next words are dated from by the channel symbols received since. If its time
disagrees with that count, the words collected since the last reference are dated wrong,
and the subframe being collected is discarded; so it is if a word is dated to a page
already received.
"""
function collect_word(
    state::GNSSDecoderState{<:GalileoINAVData},
    odd_bits::UInt128,
    word::UInt128,
    word_type::Int,
    broadcasts_TOW::Bool,
)
    raw = state.raw_data
    collector = state.cache.subframe_collector
    num_symbols = state.cache.num_symbols[]
    counted_time = counted_word_time(collector, num_symbols)
    WN = stamped_week(raw)
    TOW = raw.TOW
    time = counted_time
    if broadcasts_TOW && WN !== nothing && TOW !== nothing
        time = WN * SECONDS_PER_WEEK + TOW
        if counted_time !== nothing
            # Word type 6 broadcasts a time of week but no week number, and the last one is
            # wrong if it is more than a week old: take the week the count points to. Word
            # types 5 and 0 broadcast their own week number, which wins over the count: it
            # corrects an anchor dated by a stale week number (a word type 6 decoded first
            # after a reset that spanned more than a week).
            if word_type == 6
                time +=
                    SECONDS_PER_WEEK * round(Int, (counted_time - time) / SECONDS_PER_WEEK)
            end
            time == counted_time || restart!(collector, GALILEO_INAV_NO_SUBFRAME)
        end
        collector.anchor_time = time
        collector.anchor_symbols = num_symbols
    end
    time === nothing && return state
    offset = mod(time, GALILEO_INAV_SUBFRAME_SECONDS)
    GST_SF = time - offset
    if collector.GST_SF != GST_SF
        state = publish_subframe(state)
        restart!(collector, GST_SF)
    end
    # Dummy Messages carry no OSNMA data (OSNMA SIS ICD §2); alert pages never get here.
    collects_osnma =
        carries_osnma(state.constants) && word_type != GALILEO_INAV_DUMMY_WORD_TYPE
    page = offset ÷ 2
    # A second word dated to a page already received means the words are dated wrong:
    # discard what was collected rather than keep two words, or merge two OSNMA fields, for
    # one page.
    has_page(collector, page) && restart!(collector, GST_SF)
    add_word!(collector, word, word_type, page)
    if collects_osnma
        field = UInt64(
            get_bits(odd_bits, 114, GALILEO_OSNMA_FIELD_START, GALILEO_OSNMA_FIELD_BITS),
        )
        add_osnma_field!(collector, field, page)
    end
    # The last word of a subframe begins 1 or 2 s before its end.
    if offset >= GALILEO_INAV_SUBFRAME_SECONDS - 2
        state = publish_subframe(state)
        restart!(collector, GALILEO_INAV_NO_SUBFRAME)
    end
    return state
end

# Move the collected subframe, and its OSNMA message if it carried one, into `raw_data`.
function publish_subframe(state::GNSSDecoderState{<:GalileoINAVData})
    collector = state.cache.subframe_collector
    is_collecting(collector) || return state
    raw = state.raw_data
    subframe = collected_subframe(collector)
    if subframe !== nothing
        raw = GalileoINAVData(raw; subframe)
    end
    osnma = collected_osnma_message(collector)
    if osnma !== nothing
        raw = GalileoINAVData(raw; osnma)
    end
    return GNSSDecoderState(state; raw_data = raw)
end

function validate_data(state::GNSSDecoderState{<:GalileoINAVData})
    if has_positioning_messages(state.raw_data) &&
       state.raw_data.IOD_nav1 ==
       state.raw_data.IOD_nav2 ==
       state.raw_data.IOD_nav3 ==
       state.raw_data.IOD_nav4
        # Read the optional counters into locals: Julia 1.10 does not narrow a
        # field access through `isnothing`, so the arithmetic would dispatch dynamically.
        now = state.num_bits_since_time_reference
        TOW_anchor = state.raw_data.num_bits_since_time_reference_at_last_TOW
        num_bits_since_time_reference = 0
        if state.data.TOW == state.raw_data.TOW
            num_bits_since_time_reference = now
        elseif TOW_anchor !== nothing
            # `now` is set whenever a TOW anchor is: both are cleared together on reset.
            num_bits_since_time_reference =
                (now::Int) - (
                    TOW_anchor - 2 * state.constants.sync_unit_length -
                    state.constants.preamble_length
                )
        else # first succesful decoding
            num_bits_since_time_reference =
                state.constants.preamble_length +
                (state.raw_data.num_pages_since_last_TOW + 1) *
                state.constants.sync_unit_length
        end
        # `data` gets its own almanac store copy (`publish_data` overwrites the
        # preallocated validated one) so later almanac words do not leak into it.
        data = publish_data(state.cache.storage, state.raw_data)
        # split: a Union keyword value takes the allocating kw path on Julia 1.10
        state = @split_nothing num_bits_since_time_reference GNSSDecoderState(
            state;
            data,
            num_bits_since_time_reference,
        )
    else
        state = publish_subframe_records(state)
    end
    return state
end

# The subframe and OSNMA records stand on their own (each page passed the CRC-24Q and
# they carry their own time), so `data` takes them as they complete, also while the
# ephemeris is not yet consistent.
function publish_subframe_records(state::GNSSDecoderState{<:GalileoINAVData})
    raw = state.raw_data
    data = state.data
    subframe = raw.subframe
    osnma = raw.osnma
    is_new_subframe = subframe !== nothing && subframe !== data.subframe
    is_new_osnma = osnma !== nothing && osnma !== data.osnma
    is_new_subframe || is_new_osnma || return state
    if is_new_subframe
        data = GalileoINAVData(data; subframe)
    end
    if is_new_osnma
        data = GalileoINAVData(data; osnma)
    end
    return GNSSDecoderState(state; data)
end
