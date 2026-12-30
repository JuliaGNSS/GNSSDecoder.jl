# BeiDou B1C (B-CNAV1) decoder — BDS-SIS-ICD-B1C-1.0 (2017-12).
#
# The B1C data component (`BeiDouB1C_D`) carries B-CNAV1 as 18 s frames of 1800 symbols
# at 100 sps (ICD §6.2.1):
#
#   - Subframe 1: 72 symbols — the 6-bit PRN as BCH(21,6), then the 8-bit Seconds-Of-Hour
#     (SOH) count as BCH(51,8) (ICD §6.2.2.1, §6.2.3.1). SOH is a BDT parameter counting
#     18 s units within the hour (§7.3, Table 7-2, range 0..3582 s) and serves as both
#     sync match and time stamp, like GPS L1C-D's TOI.
#   - Subframes 2 + 3: 1728 symbols, block-interleaved (36×48, staggered write, ICD
#     §6.2.2.4) over a 1200-symbol 64-ary LDPC(200,100) codeword for subframe 2 (600 info
#     bits) and a 528-symbol 64-ary LDPC(88,44) codeword for subframe 3 (264 info bits).
#     Decoded through the binary-image `.alist` matrices (see
#     `scripts/generate_beidou_alist.jl`) with `load_ldpc_decoder`/`ldpc_decode_word`.
#
# Subframe 2 carries WN/HOW, IODC/IODE, ephemeris, clock correction and group delays (ICD
# Figure 6-6); subframe 3 is paged (PageID 1-4: iono + BDT-UTC, reduced almanacs, EOP +
# BGTO, midi almanac; ICD Figures 6-8 .. 6-11).
#
# Frame sync follows the streaming framework in `src/gnss.jl`: the soft-bit
# `CircularDeque` holds one frame (1800) plus the next frame's 72-symbol subframe 1
# (1872), so the BCH match is confirmed at both ends of the window before locking (as for
# GPS L1C-D, with SOH in the role of TOI).

# ---- Subframe-1 BCH codewords (ICD §6.2.2.1, Table 6-1, Figure 6-2) ---------
#
# The 14 info bits are two concatenated cyclic codewords: PRN (6 bits) into 21 symbols,
# SOH (8 bits) into 51 symbols (21 + 51 = 72), PRN first, matching the MSB-first layout of
# Figure 6-5 (cross-checked against PocketSDR's `sync_BCNV1_frame`).
#
# Both come from `bch_lfsr_codeword` (`src/coding/bch_toi.jl`), the same Fibonacci-LFSR
# construction as the GPS L1C-D TOI table; only symbol count, register width and tap
# mask differ.
#
# The ICD's "generator polynomials" g21,6(x) = x⁶+x⁴+x²+x+1 and
# g51,8(x) = x⁸+x⁷+x⁴+x³+x²+x+1 have degree k (not n-k): they are the *characteristic
# polynomials* of the k-stage encoder registers of Figure 6-2. A codeword is the LFSR
# output clocked n times from the *bit-reversed* info value, emitting the register LSB,
# which makes the code systematic (the first k symbols spell the info value MSB-first),
# as for the TOI table and PocketSDR's `LFSR(n, rev_reg(v, k), taps, k)`. The tap masks
# below are the non-leading polynomial coefficients, as `bch_lfsr_codeword` takes them.

const B1C_PRN_BCH_WIDTH = 6
const B1C_PRN_BCH_TAP = 0b010111       # g21,6 = x⁶ + x⁴ + x² + x + 1
const B1C_PRN_CODEWORD_LEN = 21
const B1C_SOH_BCH_WIDTH = 8
const B1C_SOH_BCH_TAP = 0b10011111     # g51,8 = x⁸ + x⁷ + x⁴ + x³ + x² + x + 1
const B1C_SOH_CODEWORD_LEN = 51
const B1C_SOH_RANGE = 200              # SOH counts 18 s units within the hour (ICD §7.3)
const B1C_HOW_RANGE = 168              # HOW counts whole hours of the week (ICD Table 6-3)
const B1C_SOH_SECONDS = 18             # seconds per SOH step, i.e. per B-CNAV1 frame

const B1C_PRN_MASK21 = (UInt64(1) << B1C_PRN_CODEWORD_LEN) - UInt64(1)
const B1C_SOH_MASK51 = (UInt64(1) << B1C_SOH_CODEWORD_LEN) - UInt64(1)

# Correction radii for the subframe-1 BCH codes: the bounded-distance radius
# `t = floor((d_min - 1) / 2)`. Both d_min are properties of the generated codebooks;
# `test/beidou_b1c.jl` recomputes them exhaustively.
#
#   BCH(21,6) over the 63 assigned PRNs: d_min = 8 -> t = 3
#   BCH(51,8) over the 200 assigned SOH counts: d_min = 24 -> t = 11
#
# Exact matching would throw this away: at 28 dB-Hz a 72-symbol subframe 1 arrives
# error-free about 6 % of the time but within the radius about 99 %, roughly 6 dB of
# acquisition sensitivity. False sync stays negligible: `try_sync` demands two windows a
# frame apart with consecutive SOH counts (~1e-13 per window pair for random symbols), and
# the LDPC CRC on subframes 2 and 3 discards it anyway.
const B1C_PRN_MAX_ERRORS = 3
const B1C_SOH_MAX_ERRORS = 11

"""
21-symbol BCH(21,6) codeword for a PRN (1..63), bit 0 = first transmitted symbol.
"""
b1c_prn_codeword(prn::Int) =
    bch_lfsr_codeword(prn, B1C_PRN_CODEWORD_LEN, B1C_PRN_BCH_WIDTH, B1C_PRN_BCH_TAP)

"""
51-symbol BCH(51,8) codeword for an SOH count (0..199), bit 0 = first transmitted symbol.
"""
b1c_soh_codeword(SOH::Int) =
    bch_lfsr_codeword(SOH, B1C_SOH_CODEWORD_LEN, B1C_SOH_BCH_WIDTH, B1C_SOH_BCH_TAP)

# PRN codeword table (63 entries), built at precompile time. `try_sync` indexes it by
# `state.prn` rather than the cache holding one, so a state rebound to another PRN with
# the same cache syncs on the new PRN.
const B1C_PRN_CODEWORDS = ntuple(b1c_prn_codeword, 63)

# SOH codeword table (200 entries), built at precompile time.
const B1C_SOH_CODEWORDS = ntuple(i -> b1c_soh_codeword(i - 1), B1C_SOH_RANGE)

# ---- Frame geometry (ICD §6.2.1, §6.2.2.4) ----------------------------------

const B1C_FRAME_LENGTH = 1800
const B1C_SUBFRAME1_LENGTH = 72
const B1C_WINDOW_LENGTH = B1C_FRAME_LENGTH + B1C_SUBFRAME1_LENGTH  # 1872

const B1C_SF2_SYMBOLS = 1200
const B1C_SF3_SYMBOLS = 528
const B1C_PAYLOAD_SYMBOLS = B1C_SF2_SYMBOLS + B1C_SF3_SYMBOLS  # 1728
const B1C_INTERLEAVER_ROWS = 36
const B1C_INTERLEAVER_COLS = 48

const B1C_SF2_INFO_BITS = 600
const B1C_SF3_INFO_BITS = 264

# Staggered interleaver row assignment (ICD §6.2.2.4): the transmitter writes rows 1,2
# from subframe 2, row 3 from subframe 3, repeating until the 528 subframe-3 symbols fill
# 11 rows (row 33), then the last 3 rows with the remaining 144 subframe-2 symbols, and
# reads the 36×48 array by column. After `deinterleave(…, 36, 48)` restores row-major
# order, subframe 2 = rows {3k+1, 3k+2 : k=0..10} ∪ {34,35,36} in that order, subframe 3 =
# rows {3k+3 : k=0..10}.
const B1C_SF2_ROW_ORDER = (vcat([[3k + 1, 3k + 2] for k = 0:10]...)..., 34, 35, 36)
const B1C_SF3_ROW_ORDER = ntuple(k -> 3k, 11)

"""
    BeiDouB1CConstants

B-CNAV1 message structure parameters for BeiDou B1C decoding.

The frame is modelled through the generic streaming framework:
`preamble_length` is the 72-symbol subframe-1 BCH segment of the *next* frame
retained at the tail of the sync window, and `sync_unit_length` is the
1800-symbol frame that is drained once a frame is decoded.

# Fields

$(TYPEDFIELDS)

# Reference

BDS-SIS-ICD-B1C-1.0, Sections 6.2 and 7.5-7.7 (Tables 7-8, 7-9).
"""
Base.@kwdef struct BeiDouB1CConstants <: AbstractGNSSConstants
    """
    Frame length drained after each decoded frame (1800 symbols)
    """
    sync_unit_length::Int = B1C_FRAME_LENGTH
    """
    Trailing next-frame subframe-1 BCH segment retained for sync (72 symbols)
    """
    preamble_length::Int = B1C_SUBFRAME1_LENGTH
end

"""
    BeiDouB1CBGTO

One BDT-GNSS time offset (BGTO) parameter set from B-CNAV1 subframe 3, page
type 3 (BDS-SIS-ICD-B1C-1.0 Figure 6-20, Table 7-21).

`Δt = t_BD - t_GNSS = A_0BGTO + A_1BGTO·Δτ + A_2BGTO·Δτ²` with
`Δτ = t_BD - t_0BGTO + 604800(WN - WN_0BGTO)` (ICD Eq. 7-30). Different
frames may broadcast offsets for different systems, so sets are keyed by
`GNSS_ID` in [`BeiDouCNAV1Data`](@ref).

# Fields

  - `GNSS_ID::Int`: GNSS type the offset refers to (1 GPS, 2 Galileo,
    3 GLONASS; 0 marks the parameters as unavailable and is never stored).
  - `WN_0BGTO::Int`: Reference week number.
  - `t_0BGTO::Int`: Reference time of week (seconds).
  - `A_0BGTO::Float64`, `A_1BGTO::Float64`, `A_2BGTO::Float64`: Bias /
    drift / drift-rate coefficients (s, s/s, s/s²).

# Reference

BDS-SIS-ICD-B1C-1.0, Figure 6-20, Table 7-21, §7.13.2.
"""
Base.@kwdef struct BeiDouB1CBGTO
    GNSS_ID::Int
    WN_0BGTO::Int
    t_0BGTO::Int
    A_0BGTO::Float64
    A_1BGTO::Float64
    A_2BGTO::Float64
end

"""
    BeiDouCNAV1Data

Decoded BeiDou B1C (B-CNAV1) navigation message data.

Holds the subframe-2 system time, ephemeris, clock, and group-delay parameters
(BDS-SIS-ICD-B1C-1.0 Figure 6-6, Tables 7-5 .. 7-8) plus the paged subframe-3 contents
(Figures 6-8 .. 6-11). Semi-circle quantities are converted to radians on decode; all
fields are `Union{Nothing,…}` until first decoded.

# Sync / timing (ICD §7.3)

  - `SOH::Int`: Last validated Seconds-Of-Hour count (0..199, in 18 s units);
    the epoch it denotes is the leading edge of the *current* frame's
    subframe 1. Seconds of week at that epoch = `HOW·3600 + SOH·18`.
  - `HOW::Int64`: Hours of week (0..167, subframe 2).
  - `WN::Int64`: BDT week number (0..8191, subframe 2).
  - `time_of_week_at_last_WN::Int64`: Seconds of week at the leading edge of the frame
    `WN` was decoded from.

# Issue of data (ICD §7.4)

  - `IODC::Int64`: Issue of data, clock (10 bits).
  - `IODE::Int64`: Issue of data, ephemeris (8 bits). May differ from the 8 LSBs of
    `IODC` even within one CRC-protected subframe 2: §7.4.3 says a user "shall use the
    preceding matched pair" until they agree. `has_positioning_data` enforces the match.

# Ephemeris (Figure 6-12/6-13, Table 7-8)

  - `t_oe::Int64`: Ephemeris reference time of week (seconds).
  - `SatType::Int64`: Satellite orbit type (raw 2 bits: 1 GEO, 2 IGSO,
    3 MEO, 0 reserved). Selects the semi-major-axis reference
    `A_ref = 27 906 100 m` (MEO) or `42 162 200 m` (IGSO/GEO).
  - `ΔA::Float64`: Semi-major axis difference at reference time (meters).
  - `A_dot::Float64`: Change rate in semi-major axis (m/s).
  - `Δn_0::Float64`: Mean motion difference at reference time (rad/s).
  - `Δn_0_dot::Float64`: Rate of mean motion difference (rad/s²).
  - `M_0::Float64`: Mean anomaly at reference time (rad).
  - `e::Float64`: Eccentricity (dimensionless).
  - `ω::Float64`: Argument of perigee (rad).
  - `Ω_0::Float64`: Longitude of ascending node at weekly epoch (rad).
  - `i_0::Float64`: Inclination angle at reference time (rad).
  - `Ω_dot::Float64`: Rate of right ascension (rad/s).
  - `i_0_dot::Float64`: Rate of inclination angle (rad/s).
  - `C_is::Float64`, `C_ic::Float64`: Sine/cosine inclination harmonic corrections (rad).
  - `C_rs::Float64`, `C_rc::Float64`: Sine/cosine orbit-radius harmonic corrections (m).
  - `C_us::Float64`, `C_uc::Float64`: Sine/cosine argument-of-latitude harmonic corrections (rad).

# Clock and group delay (Figure 6-14, Tables 7-5, 7-6)

  - `t_oc::Int64`: Clock reference time of week (seconds).

  - `a_0::Float64`, `a_1::Float64`, `a_2::Float64`: Clock bias / drift /
    drift-rate (s, s/s, s/s²). The broadcast clock is referenced to the B3I signal
    (ICD §7.6.1).

  - `T_GDB2ap::Float64`: Group delay differential of the B2a pilot (s).

  - `ISC_B1Cd::Float64`: Group delay differential between the B1C data and
    pilot components (s).

  - `T_GDB1Cp::Float64`: Group delay differential of the B1C pilot, relative to
    B3I (s).

    The clock is referenced to B3I (§7.6.1), so reaching the B1C data component means
    adding `T_GDB1Cp` and then `ISC_B1Cd`. Both ride in the same CRC-protected subframe 2
    as the clock, so `has_positioning_data` requires them; `T_GDB2ap` is not required.

# Subframe 3 page header (Figures 6-8 .. 6-11, §7.14-7.17)

Present on every defined page type, refreshed whenever any page decodes:

  - `HS::Int64`: Satellite health status (Table 7-22: 0 healthy,
    1 unhealthy or in test, 2-3 reserved).
  - `DIF::Bool`, `SIF::Bool`, `AIF::Bool`: Data / signal / accuracy
    integrity flags for B1C (Table 7-23; `true` flags a problem).
  - `SISMAI::Int64`: Signal-in-space monitoring accuracy index (4 bits).
  - `SISAI_oe::Int64`: Orbit along-track/cross-track accuracy index
    (5 bits, pages 1 and 3).
  - `t_op::Int64`: Time of week for data prediction (s; 11-bit broadcast count
    with an LSB of 300 s — see `beidou_sisai_oc_block` for why the factor holds
    although B1C-1.0 §7.16 defers the block's parameter table), and
    `SISAI_ocb::Int64`, `SISAI_oc1::Int64`, `SISAI_oc2::Int64`: orbit
    radius / clock accuracy indices (pages 1, 2, and 4).

# Subframe 3, page type 1 — ionosphere + BDT-UTC (Figures 6-16, 6-17)

  - `α_1 .. α_9::Float64`: BDGIM ionospheric coefficients (TECu; Table 7-10;
    the broadcast `α_5` carries scale factor −2⁻³, applied on decode). The
    Klobuchar `α_0` … `α_3` of `GPSLNAVData`, `GPSCNAVData`, `GPSCNAV2Data` and
    `BeiDouDNAVData` are a different model in different units (s/π^n against TECu),
    so read the ionosphere through [`get_bdgim_parameters`](@ref) and
    [`get_klobuchar_parameters`](@ref), not by name.
  - `A_0UTC,A_1UTC,A_2UTC::Float64`: BDT-UTC polynomial (s, s/s, s/s²).
  - `Δt_LS,Δt_LSF::Int64`: `Δt_LS` current or past, `Δt_LSF` current or future
    leap-second count (s; Table 7-20 — the past case is what selects Eq. (7-29) over
    (7-25)).
  - `t_ot::Int64`: UTC reference time of week (s); `WN_ot::Int64`: reference
    week.
  - `WN_LSF::Int64`, `DN::Int64`: leap-second reference week/day (day 0..6).

# Subframe 3, page type 3 — EOP + BGTO (Figures 6-19, 6-20)

  - `t_EOP::Int64`: EOP reference time of week (s).
  - `PM_X,PM_X_dot,PM_Y,PM_Y_dot::Float64`: polar motion (arc-seconds, arc-seconds/day).
  - `ΔUT1::Float64`, `ΔUT1_dot::Float64`: UT1-UTC difference (s) and rate (s/day).
  - `bgtos::SlotDictionary{BeiDouB1CBGTO,8}`: BDT-GNSS time offsets keyed by the
    3-bit GNSS ID (1-7). Overwritten in place by [`decode!`](@ref).

# Subframe 3, page types 2/4 — keyed almanac dictionaries

  - `reduced_almanacs::SlotDictionary{BeiDouReducedAlmanac,64}` (page type 2).
  - `midi_almanacs::SlotDictionary{BeiDouMidiAlmanac,64}` (page type 4).

Both are keyed by `PRN_a` (1-63) and, like `bgtos`, preallocated in the
decoder's cache and overwritten in place by [`decode!`](@ref): one slot per
key, so a newer almanac for a PRN overwrites the older one.

# Counters

  - `num_sf3_pages_received::Int`: Count of CRC-valid subframe-3 pages received.

# Reference

BDS-SIS-ICD-B1C-1.0, Figures 6-5 .. 6-21 and Tables 7-2 .. 7-23.
"""
Base.@kwdef struct BeiDouCNAV1Data <: AbstractBeiDouCNAVData
    SOH::Union{Nothing,Int} = nothing
    HOW::Union{Nothing,Int64} = nothing
    WN::Union{Nothing,Int64} = nothing
    time_of_week_at_last_WN::Union{Nothing,Int64} = nothing

    IODC::Union{Nothing,Int64} = nothing
    IODE::Union{Nothing,Int64} = nothing

    t_oe::Union{Nothing,Int64} = nothing
    SatType::Union{Nothing,Int64} = nothing
    ΔA::Union{Nothing,Float64} = nothing
    A_dot::Union{Nothing,Float64} = nothing
    Δn_0::Union{Nothing,Float64} = nothing
    Δn_0_dot::Union{Nothing,Float64} = nothing
    M_0::Union{Nothing,Float64} = nothing
    e::Union{Nothing,Float64} = nothing
    ω::Union{Nothing,Float64} = nothing
    Ω_0::Union{Nothing,Float64} = nothing
    i_0::Union{Nothing,Float64} = nothing
    Ω_dot::Union{Nothing,Float64} = nothing
    i_0_dot::Union{Nothing,Float64} = nothing
    C_is::Union{Nothing,Float64} = nothing
    C_ic::Union{Nothing,Float64} = nothing
    C_rs::Union{Nothing,Float64} = nothing
    C_rc::Union{Nothing,Float64} = nothing
    C_us::Union{Nothing,Float64} = nothing
    C_uc::Union{Nothing,Float64} = nothing

    t_oc::Union{Nothing,Int64} = nothing
    a_0::Union{Nothing,Float64} = nothing
    a_1::Union{Nothing,Float64} = nothing
    a_2::Union{Nothing,Float64} = nothing
    T_GDB2ap::Union{Nothing,Float64} = nothing
    ISC_B1Cd::Union{Nothing,Float64} = nothing
    T_GDB1Cp::Union{Nothing,Float64} = nothing

    # --- Subframe 3 page header (every defined page type) ---
    HS::Union{Nothing,Int64} = nothing
    DIF::Union{Nothing,Bool} = nothing
    SIF::Union{Nothing,Bool} = nothing
    AIF::Union{Nothing,Bool} = nothing
    SISMAI::Union{Nothing,Int64} = nothing
    SISAI_oe::Union{Nothing,Int64} = nothing
    t_op::Union{Nothing,Int64} = nothing
    SISAI_ocb::Union{Nothing,Int64} = nothing
    SISAI_oc1::Union{Nothing,Int64} = nothing
    SISAI_oc2::Union{Nothing,Int64} = nothing

    # --- Subframe 3, page type 1: BDGIM iono + BDT-UTC ---
    α_1::Union{Nothing,Float64} = nothing
    α_2::Union{Nothing,Float64} = nothing
    α_3::Union{Nothing,Float64} = nothing
    α_4::Union{Nothing,Float64} = nothing
    α_5::Union{Nothing,Float64} = nothing
    α_6::Union{Nothing,Float64} = nothing
    α_7::Union{Nothing,Float64} = nothing
    α_8::Union{Nothing,Float64} = nothing
    α_9::Union{Nothing,Float64} = nothing
    A_0UTC::Union{Nothing,Float64} = nothing
    A_1UTC::Union{Nothing,Float64} = nothing
    A_2UTC::Union{Nothing,Float64} = nothing
    Δt_LS::Union{Nothing,Int64} = nothing
    t_ot::Union{Nothing,Int64} = nothing
    WN_ot::Union{Nothing,Int64} = nothing
    WN_LSF::Union{Nothing,Int64} = nothing
    DN::Union{Nothing,Int64} = nothing
    Δt_LSF::Union{Nothing,Int64} = nothing

    # --- Subframe 3, page type 3: EOP + BGTO ---
    t_EOP::Union{Nothing,Int64} = nothing
    PM_X::Union{Nothing,Float64} = nothing
    PM_X_dot::Union{Nothing,Float64} = nothing
    PM_Y::Union{Nothing,Float64} = nothing
    PM_Y_dot::Union{Nothing,Float64} = nothing
    ΔUT1::Union{Nothing,Float64} = nothing
    ΔUT1_dot::Union{Nothing,Float64} = nothing
    bgtos::Union{Nothing,SlotDictionary{BeiDouB1CBGTO,8}} = nothing

    # --- Subframe 3, page types 2/4: per-SV keyed dictionaries ---
    reduced_almanacs::Union{Nothing,SlotDictionary{BeiDouReducedAlmanac,64}} = nothing
    midi_almanacs::Union{Nothing,SlotDictionary{BeiDouMidiAlmanac,64}} = nothing

    num_sf3_pages_received::Int = 0
end

@inline function BeiDouCNAV1Data(
    data::BeiDouCNAV1Data;
    SOH = data.SOH,
    HOW = data.HOW,
    WN = data.WN,
    time_of_week_at_last_WN = data.time_of_week_at_last_WN,
    IODC = data.IODC,
    IODE = data.IODE,
    t_oe = data.t_oe,
    SatType = data.SatType,
    ΔA = data.ΔA,
    A_dot = data.A_dot,
    Δn_0 = data.Δn_0,
    Δn_0_dot = data.Δn_0_dot,
    M_0 = data.M_0,
    e = data.e,
    ω = data.ω,
    Ω_0 = data.Ω_0,
    i_0 = data.i_0,
    Ω_dot = data.Ω_dot,
    i_0_dot = data.i_0_dot,
    C_is = data.C_is,
    C_ic = data.C_ic,
    C_rs = data.C_rs,
    C_rc = data.C_rc,
    C_us = data.C_us,
    C_uc = data.C_uc,
    t_oc = data.t_oc,
    a_0 = data.a_0,
    a_1 = data.a_1,
    a_2 = data.a_2,
    T_GDB2ap = data.T_GDB2ap,
    ISC_B1Cd = data.ISC_B1Cd,
    T_GDB1Cp = data.T_GDB1Cp,
    HS = data.HS,
    DIF = data.DIF,
    SIF = data.SIF,
    AIF = data.AIF,
    SISMAI = data.SISMAI,
    SISAI_oe = data.SISAI_oe,
    t_op = data.t_op,
    SISAI_ocb = data.SISAI_ocb,
    SISAI_oc1 = data.SISAI_oc1,
    SISAI_oc2 = data.SISAI_oc2,
    α_1 = data.α_1,
    α_2 = data.α_2,
    α_3 = data.α_3,
    α_4 = data.α_4,
    α_5 = data.α_5,
    α_6 = data.α_6,
    α_7 = data.α_7,
    α_8 = data.α_8,
    α_9 = data.α_9,
    A_0UTC = data.A_0UTC,
    A_1UTC = data.A_1UTC,
    A_2UTC = data.A_2UTC,
    Δt_LS = data.Δt_LS,
    t_ot = data.t_ot,
    WN_ot = data.WN_ot,
    WN_LSF = data.WN_LSF,
    DN = data.DN,
    Δt_LSF = data.Δt_LSF,
    t_EOP = data.t_EOP,
    PM_X = data.PM_X,
    PM_X_dot = data.PM_X_dot,
    PM_Y = data.PM_Y,
    PM_Y_dot = data.PM_Y_dot,
    ΔUT1 = data.ΔUT1,
    ΔUT1_dot = data.ΔUT1_dot,
    bgtos = data.bgtos,
    reduced_almanacs = data.reduced_almanacs,
    midi_almanacs = data.midi_almanacs,
    num_sf3_pages_received = data.num_sf3_pages_received,
)
    BeiDouCNAV1Data(
        SOH,
        HOW,
        WN,
        time_of_week_at_last_WN,
        IODC,
        IODE,
        t_oe,
        SatType,
        ΔA,
        A_dot,
        Δn_0,
        Δn_0_dot,
        M_0,
        e,
        ω,
        Ω_0,
        i_0,
        Ω_dot,
        i_0_dot,
        C_is,
        C_ic,
        C_rs,
        C_rc,
        C_us,
        C_uc,
        t_oc,
        a_0,
        a_1,
        a_2,
        T_GDB2ap,
        ISC_B1Cd,
        T_GDB1Cp,
        HS,
        DIF,
        SIF,
        AIF,
        SISMAI,
        SISAI_oe,
        t_op,
        SISAI_ocb,
        SISAI_oc1,
        SISAI_oc2,
        α_1,
        α_2,
        α_3,
        α_4,
        α_5,
        α_6,
        α_7,
        α_8,
        α_9,
        A_0UTC,
        A_1UTC,
        A_2UTC,
        Δt_LS,
        t_ot,
        WN_ot,
        WN_LSF,
        DN,
        Δt_LSF,
        t_EOP,
        PM_X,
        PM_X_dot,
        PM_Y,
        PM_Y_dot,
        ΔUT1,
        ΔUT1_dot,
        bgtos,
        reduced_almanacs,
        midi_almanacs,
        num_sf3_pages_received,
    )
end

# The default struct `==` falls back to `===` for the mutable `SlotDictionary`
# fields; compare field-by-field (mirrors `GPSCNAV2Data`).
Base.:(==)(a::BeiDouCNAV1Data, b::BeiDouCNAV1Data) = fields_equal(a, b)

# Every container field at its ICD size: one BGTO slot per 3-bit GNSS ID and
# one almanac slot per PRN (1-63).
preallocated_data(::Type{BeiDouCNAV1Data}) = BeiDouCNAV1Data(;
    bgtos = SlotDictionary{BeiDouB1CBGTO,8}(),
    reduced_almanacs = SlotDictionary{BeiDouReducedAlmanac,64}(),
    midi_almanacs = SlotDictionary{BeiDouMidiAlmanac,64}(),
)

"""
$(TYPEDEF)

Per-decoder cache for the BeiDou B1C signal.

Holds the soft-bit `CircularDeque{Float32}` (1872 symbols: one frame plus the next
frame's subframe 1) and two Aff3ct LDPC belief-propagation decoders for the binary images
of the 64-ary LDPC(200,100) / LDPC(88,44) codes (subframe 2: K=600, N=1200; subframe 3:
K=264, N=528; from `data/bcnv1_sf{2,3}.alist`). The mutable Aff3ct handles are shared by
reference through the otherwise-immutable [`GNSSDecoderState`](@ref).

The four symbol buffers for deinterleaving and LDPC decoding are scratch, sized once so a
decoded frame allocates nothing. Nothing depends on the PRN (`try_sync` takes the codeword
from `state.prn`), so a cache can be reused for another satellite.

# Fields

$(TYPEDFIELDS)
"""
struct BeiDouB1CCache <: AbstractGNSSCache
    """
    Soft-bit buffer (1872 = 1800 frame + 72 next subframe-1)
    """
    soft_buffer::CircularDeque{Float32}
    """
    Subframe-2 LDPC decoder and its scratch buffers (binary image, K=600, N=1200)
    """
    sf2_ldpc::LDPCScratch
    """
    Subframe-3 LDPC decoder and its scratch buffers (binary image, K=264, N=528)
    """
    sf3_ldpc::LDPCScratch
    """
    Polarity-resolved 1728-symbol interleaved SF2+SF3 payload, copied out per frame
    """
    payload::Vector{Float32}
    """
    The 36×48 interleaver array in row-major order, i.e. `payload` deinterleaved
    """
    array_rows::Vector{Float32}
    """
    The subframe-2 rows of `array_rows`, concatenated into its 1200-symbol codeword
    """
    sf2_symbols::Vector{Float32}
    """
    The subframe-3 rows of `array_rows`, concatenated into its 528-symbol codeword
    """
    sf3_symbols::Vector{Float32}
    """
    Preallocated containers `raw_data` and `data` are decoded into (almanac and
    BGTO stores), overwritten in place by [`decode!`](@ref)
    """
    storage::DataStorage{BeiDouCNAV1Data}
end

# Nothing belongs to the satellite (see `reset_decoder_state!(state, prn)`): the buffers
# are FEC scratch, refilled by every frame.
clear_satellite_cache(cache::BeiDouB1CCache) = cache

function BeiDouB1CCache()
    BeiDouB1CCache(
        CircularDeque{Float32}(B1C_WINDOW_LENGTH),
        committed_ldpc_scratch("bcnv1_sf2.alist"),
        committed_ldpc_scratch("bcnv1_sf3.alist"),
        Vector{Float32}(undef, B1C_PAYLOAD_SYMBOLS),
        Vector{Float32}(undef, B1C_PAYLOAD_SYMBOLS),
        Vector{Float32}(undef, B1C_SF2_SYMBOLS),
        Vector{Float32}(undef, B1C_SF3_SYMBOLS),
        DataStorage{BeiDouCNAV1Data}(),
    )
end

# The LDPC decoder handles are stateless w.r.t. equality; two B1C caches are
# equal when their soft buffers match (mirrors `GPSL1C_DCache`).
function Base.:(==)(a::BeiDouB1CCache, b::BeiDouB1CCache)
    deques_equal(a.soft_buffer, b.soft_buffer)
end

function is_subframe2_decoded(data::BeiDouCNAV1Data)
    !isnothing(data.WN) &&
        !isnothing(data.HOW) &&
        !isnothing(data.IODE) &&
        !isnothing(data.t_oe) &&
        is_known_sat_type(data.SatType) &&
        !isnothing(data.ΔA) &&
        !isnothing(data.M_0) &&
        !isnothing(data.e) &&
        !isnothing(data.ω) &&
        !isnothing(data.Ω_0) &&
        !isnothing(data.i_0) &&
        !isnothing(data.a_0) &&
        !isnothing(data.a_1)
end

"""
$(TYPEDSIGNATURES)

Seconds of week of the epoch the SOH stamps: `HOW·3600 + SOH·18`.

`HOW` (subframe 2) counts whole hours of the week and `SOH` (subframe 1) 18 s frames
within the hour (BDS-SIS-ICD-B1C-1.0 §7.3, Table 7-2), so neither is a time of week alone.
Returns `nothing` until both are present.

The epoch is the leading edge of the *current* frame's subframe 1, which is what
`num_bits_since_time_reference` is anchored to (see `validate_data`); GPS L1C-D's TOI
stamps the next frame instead.
"""
function get_broadcast_time_of_week(data::BeiDouCNAV1Data)
    (isnothing(data.HOW) || isnothing(data.SOH)) && return nothing
    return cnav1_time_of_week(Int(data.HOW), Int(data.SOH))
end

cnav1_time_of_week(HOW::Int, SOH::Int) = HOW * 3600 + SOH * B1C_SOH_SECONDS

# B-CNAV1's week number is 13 bits from BDT's 2006 origin, absolute until 2163.
get_broadcast_week(data::BeiDouCNAV1Data; approximate_year::Integer) = stamped_week(data)

# B-CNAV1: the B1C pilot's group delay, plus the data component's ISC (both in subframe
# 2). `T_GDB2ap` is unused: a B2a range carries a B2a decoder.
function get_group_delay(state::GNSSDecoderState{<:BeiDouCNAV1Data}, ::BeiDouB1C_D)
    has_positioning_messages(state.data) || return nothing
    something(state.data.T_GDB1Cp) + something(state.data.ISC_B1Cd)
end
function get_group_delay(state::GNSSDecoderState{<:BeiDouCNAV1Data}, ::BeiDouB1C_P)
    has_positioning_messages(state.data) || return nothing
    something(state.data.T_GDB1Cp)
end

"""
$(TYPEDSIGNATURES)

The BDT-to-`target` offset from subframe 3 page type 3, or `nothing` when this satellite
has not broadcast one for `target`.

B1C keys its offsets by system: each set is filed under its `GNSS_ID` in `data.bgtos`
(see [`BeiDouB1CBGTO`](@ref GNSSDecoder.BeiDouB1CBGTO)) rather than overwriting the last,
so every system ever broadcast stays answerable. Sets with `GNSS_ID == 0` ("not
available", §7.13.1) are dropped at decode.
"""
function inter_system_time_offset_parameters(
    state::GNSSDecoderState{<:BeiDouCNAV1Data},
    target::TimeSystem,
)
    bgtos = state.data.bgtos
    isnothing(bgtos) && return nothing
    for (GNSS_ID, bgto) in pairs(bgtos)
        beidou_bgto_target(GNSS_ID) === target || continue
        return assemble_inter_system_time_offset_parameters(
            target,
            bgto.A_0BGTO,
            bgto.A_1BGTO,
            bgto.A_2BGTO,
            bgto.t_0BGTO,
            bgto.WN_0BGTO,
            stamped_week(state.data),
            BEIDOU_BGTO_WN_MODULUS,
        )
    end
    return nothing
end

# Positioning readiness: a validated SOH (time), the subframe-2 ephemeris + clock set, and
# the subframe-3 health status `HS`.
#
# IODE and IODC share the CRC-protected subframe 2 but must still be a matched pair:
# during an update they can disagree inside one valid block, and ICD §7.4.3 directs the
# user to keep the preceding matched pair until IODE equals the 8 LSBs of IODC (same gate
# as `b2a.jl`).
#
# The group delays are required here, unlike on most signals (policy on
# `has_positioning_data` in src/gnss.jl): ICD §7.6 references the clock to B3I, so a B1C
# receiver must add `T_GDB1Cp` and `ISC_B1Cd` (a metre-scale bias). Both are in the same
# CRC-protected subframe 2, so requiring them costs no time to first fix. `T_GDB2ap` is
# the B2a pilot's delta and not required.
function has_positioning_messages(data::BeiDouCNAV1Data)
    !isnothing(data.SOH) &&
        !isnothing(data.HS) &&
        is_subframe2_decoded(data) &&
        !isnothing(data.T_GDB1Cp) &&
        !isnothing(data.ISC_B1Cd) &&
        beidou_iode_matches_iodc(data.IODE, data.IODC)
end

"""
$(TYPEDSIGNATURES)

Create a decoder state for BeiDou B1C (B-CNAV1) navigation messages.

Wires up a [`GNSSDecoderState`](@ref) with a 1872-symbol soft-bit buffer, the BCH(21,6)
PRN / BCH(51,8) SOH codeword tables, and two Aff3ct LDPC decoders loaded from the
committed `.alist` matrices in `data/` (see `scripts/generate_beidou_alist.jl`).

As for GPS L1C-D, the flooding sum-product LDPC decode is scale-sensitive: feed
confidence-weighted, roughly LLR-scaled soft symbols (`≈ 2·r/σ²`) for best marginal-SNR
performance (see the soft-bit note on [`decode!`](@ref)).

# Arguments

  - `prn::Int`: Pseudo-Random Noise code identifier (1-63 for BeiDou).

# Returns

  - `GNSSDecoderState{BeiDouCNAV1Data}`: Initialized decoder state for BeiDou B1C.

# Example

```julia
state = BeiDouB1CDecoderState(30)          # PRN 30
state = decode!(state, soft_bits, num_bits)
if is_sat_healthy(state)
    # Use state.data for positioning
end
```

# See Also

  - [`GNSSDecoderState`](@ref): The underlying state structure
  - [`decode!`](@ref): Decode soft bits using this state
  - [`reset_decoder_state!`](@ref): Reset after signal loss
"""
function BeiDouB1CDecoderState(prn)
    1 <= prn <= 63 || throw(ArgumentError("BeiDou PRN must be in 1..63"))
    GNSSDecoderState(
        prn,
        BeiDouCNAV1Data(),
        BeiDouCNAV1Data(),
        BeiDouB1CConstants(),
        BeiDouB1CCache(),
        nothing,
        false,
    )
end

# Dispatch from the GNSSSignals type: B-CNAV1 rides on `BeiDouB1C_D`; `BeiDouB1C_P` is the
# dataless pilot.
function GNSSDecoderState(signal::BeiDouB1C_D, prn)
    BeiDouB1CDecoderState(prn)
end

# The signal this decoder demodulates; signal metadata is forwarded through it (see
# `src/gps/l1ca.jl`). Keyed to the data component, as Galileo E5a is to `GalileoE5aI`.
get_signal_type(::BeiDouB1CConstants) = BeiDouB1C_D

"""
$(TYPEDSIGNATURES)

Reset the BeiDou B1C decoder state after a signal loss or reacquisition.

Clears the sync state (soft-bit buffer, SOH and HOW) and validated data, keeping the
other ephemeris/clock fields in `raw_data` so the satellite can be reused without
re-decoding subframe 2; HOW is re-learned from the next decoded subframe 2, which brings a
new WN too, so the week number is never out of date afterwards. Mirrors GPS L1C-D.

# Arguments

  - `state::GNSSDecoderState{<:BeiDouCNAV1Data}`: Current BeiDou B1C decoder state.

# Returns

  - `GNSSDecoderState{<:BeiDouCNAV1Data}`: Reset decoder state with cleared buffers.

# See Also

  - [`BeiDouB1CDecoderState`](@ref): Create a fresh decoder state
  - [`decode!`](@ref): Continue decoding after reset
"""
function reset_decoder_state!(state::GNSSDecoderState{<:BeiDouCNAV1Data})
    empty!(state.cache.soft_buffer)
    GNSSDecoderState(
        state;
        # `HOW` is cleared with `SOH`: the pair only means a time as a pair, and
        # an outage can span any number of hour boundaries, so a kept `HOW`
        # re-paired with a fresh `SOH` would date the first re-locked frames
        # whole hours in the past. Re-learning it costs one decoded subframe 2.
        raw_data = BeiDouCNAV1Data(state.raw_data; SOH = nothing, HOW = nothing),
        data = BeiDouCNAV1Data(),
        num_bits_since_time_reference = nothing,
        is_polarity_inverted = false,
    )
end

# ---- Sync (ICD §6.2.2.1 / §7.3) ---------------------------------------------
#
# B-CNAV1 has no preamble; sync runs the two-codeword BCH match on the soft-bit deque,
# with SOH in GPS L1C-D's TOI role: the first 72 symbols must equal [PRN₂₁ | SOH₅₁(s)] and
# the last 72 (next frame's subframe 1) [PRN₂₁ | SOH₅₁((s+1) mod 200)], in a common
# polarity.
#
# Unlike the TOI there is no MSB overlay, and the all-ones word is not a codeword of
# either BCH code (both generator polynomials have an odd number of terms), so a
# codeword's complement is never a codeword: the PRN segment alone fixes the polarity,
# even for SOH = 0 (all-zero 51-symbol codeword).

"""
    B1CSF1Sync(SOH::Int, is_polarity_inverted::Bool)

Result of a successful two-frame B-CNAV1 subframe-1 match. `SOH` is the
Seconds-Of-Hour count (0..199, 18 s units) of the *first* of the two frames.
`is_polarity_inverted == true` means the receiver is Costas-locked 180° off and
every symbol must be inverted before downstream processing.
"""
struct B1CSF1Sync
    SOH::Int
    is_polarity_inverted::Bool
end

# Decode one 72-symbol subframe-1 window as [PRN₂₁ | SOH₅₁(SOH)] under polarity `flip`,
# returning the SOH or `nothing`. Fields are read off the deque with
# `pack_bits_lsb_first` (src/gnss.jl; bit 0 = first symbol, the codeword tables' order).
#
# Both fields are decoded to the nearest codeword within the correction radius (see
# `B1C_PRN_MAX_ERRORS` / `B1C_SOH_MAX_ERRORS`). No tie-break is needed: `2t < d_min`, so
# at most one codeword lies within the radius; the search stops early only on an exact hit.
#
# Field order makes the SOH radius safe. SOH codewords are 24 apart from each other but
# only 19 from some *complement* of another, so a search over both polarities could not
# use the full radius of 11. The PRN field is decoded first (complement distance 9 against
# radius 3), so a PRN match settles the polarity before any SOH symbol is de-flipped.
function _match_sf1_soh(deque, start::Int, prn_codeword::UInt64, flip::Bool)
    prn_word = pack_bits_lsb_first(deque, start, B1C_PRN_CODEWORD_LEN)
    flip && (prn_word = ~prn_word & B1C_PRN_MASK21)
    count_ones(prn_word ⊻ prn_codeword) <= B1C_PRN_MAX_ERRORS || return nothing
    soh_word =
        pack_bits_lsb_first(deque, start + B1C_PRN_CODEWORD_LEN, B1C_SOH_CODEWORD_LEN)
    flip && (soh_word = ~soh_word & B1C_SOH_MASK51)
    best_soh = nothing
    best_distance = B1C_SOH_MAX_ERRORS + 1
    @inbounds for SOH = 0:(B1C_SOH_RANGE-1)
        distance = count_ones(soh_word ⊻ B1C_SOH_CODEWORDS[SOH+1])
        if distance < best_distance
            best_distance = distance
            best_soh = SOH
            distance == 0 && break
        end
    end
    return best_soh
end

"""
    try_sync(state::GNSSDecoderState{<:BeiDouCNAV1Data}) -> Union{Nothing,B1CSF1Sync}

Per-signal sync hook for BeiDou B1C. Hard-slices the leading 72 and trailing 72 soft symbols
of the 1872-symbol window and requires, under a common polarity: the own-PRN BCH(21,6)
codeword at both subframe-1 positions, some SOH `s` in the leading BCH(51,8) segment, and
`(s+1) mod 200` in the trailing one, each within its correction radius
(`B1C_PRN_MAX_ERRORS`, `B1C_SOH_MAX_ERRORS`). Returns the [`B1CSF1Sync`](@ref) on a match
(carrying the SOH and the detected polarity flip) or `nothing`.
"""
function try_sync(state::GNSSDecoderState{<:BeiDouCNAV1Data})
    deque = soft_buffer(state)
    prn_codeword = B1C_PRN_CODEWORDS[state.prn]
    for flip in (false, true)
        SOH = _match_sf1_soh(deque, 1, prn_codeword, flip)
        isnothing(SOH) && continue
        soh_next = _match_sf1_soh(deque, B1C_FRAME_LENGTH + 1, prn_codeword, flip)
        if !isnothing(soh_next) && soh_next == (SOH + 1) % B1C_SOH_RANGE
            return B1CSF1Sync(SOH, flip)
        end
    end
    return nothing
end

"""
    complement_buffer_if_necessary(state::GNSSDecoderState{<:BeiDouCNAV1Data}, sync)

Resolve the 180° polarity ambiguity for BeiDou B1C. `sync::B1CSF1Sync`
already carries the detected polarity from [`try_sync`](@ref); record it on
the state and pass the sync object through unchanged for
`decode_sync_unit`.
"""
function complement_buffer_if_necessary(
    state::GNSSDecoderState{<:BeiDouCNAV1Data},
    sync::B1CSF1Sync,
)
    GNSSDecoderState(state; is_polarity_inverted = sync.is_polarity_inverted), sync
end

# ---- Frame pipeline ----------------------------------------------------------

"""
    decode_sync_unit(state::GNSSDecoderState{<:BeiDouCNAV1Data}, sync::B1CSF1Sync)

Process one locked B-CNAV1 frame. Enforces a monotonic SOH (each frame's SOH
must be `(previous + 1) mod 200`; a break resets the decoder to searching),
then deinterleaves the 1728-symbol payload (36×48 staggered block interleaver,
ICD §6.2.2.4) and LDPC-decodes + CRC-checks subframes 2 and 3, parsing their
fields into `raw_data`.
"""
function decode_sync_unit(state::GNSSDecoderState{<:BeiDouCNAV1Data}, sync::B1CSF1Sync)
    prev_soh = state.raw_data.SOH
    if !isnothing(prev_soh) && (prev_soh + 1) % B1C_SOH_RANGE != sync.SOH
        return reset_decoder_state!(state)
    end
    # `SOH` advances with every locked frame but `HOW` only refreshes when a subframe 2
    # clears LDPC+CRC, so carry the hour across the SOH wrap; otherwise the one frame in
    # 200 that straddles an hour boundary with a noisy subframe 2 promotes a time of week
    # exactly 3600 s low. A decoded subframe 2 overwrites this. At the week crossover (HOW
    # 167 → 0) `WN` awaits its subframe 2 and `stamped_week` carries it.
    HOW = state.raw_data.HOW
    if !isnothing(prev_soh) && sync.SOH == 0 && !isnothing(HOW)
        HOW = (HOW + 1) % B1C_HOW_RANGE
    end
    # split: a Union keyword value takes the allocating kw path on Julia 1.10
    raw_data = @split_nothing HOW BeiDouCNAV1Data(state.raw_data; SOH = sync.SOH, HOW)
    state = GNSSDecoderState(state; raw_data)

    # Extract the 1728-symbol SF2+SF3 payload (symbols 73..1800), applying the polarity
    # flip by negating soft symbols. All buffers live in the cache: no allocation.
    interleaved = copy_soft_window!(
        state.cache.payload,
        soft_buffer(state),
        B1C_SUBFRAME1_LENGTH,
        B1C_PAYLOAD_SYMBOLS,
        state.is_polarity_inverted,
    )

    # Undo the column-wise readout (`deinterleave!(…, 36, 48)` restores row-major order),
    # then split the rows into the SF2 and SF3 codewords by the staggered row orders.
    array_rows = deinterleave!(
        state.cache.array_rows,
        interleaved,
        B1C_INTERLEAVER_ROWS,
        B1C_INTERLEAVER_COLS,
    )
    sf2_symbols = state.cache.sf2_symbols
    for (i, row) in enumerate(B1C_SF2_ROW_ORDER)
        copyto!(
            sf2_symbols,
            (i - 1) * B1C_INTERLEAVER_COLS + 1,
            array_rows,
            (row - 1) * B1C_INTERLEAVER_COLS + 1,
            B1C_INTERLEAVER_COLS,
        )
    end
    sf3_symbols = state.cache.sf3_symbols
    for (i, row) in enumerate(B1C_SF3_ROW_ORDER)
        copyto!(
            sf3_symbols,
            (i - 1) * B1C_INTERLEAVER_COLS + 1,
            array_rows,
            (row - 1) * B1C_INTERLEAVER_COLS + 1,
            B1C_INTERLEAVER_COLS,
        )
    end

    state = decode_b1c_subframe2(state, sf2_symbols)
    state = decode_b1c_subframe3(state, sf3_symbols)
    return state
end

# ---- Subframe 2 bit-field extraction (ICD Figure 6-6, 6-12 .. 6-14) --------
#
# `word` is the 600-bit subframe-2 info block packed MSB-first into a `UInt600` (bit 1 =
# MSB), read by 1-based start bit and length via `get_bits` / `get_twos_complement_num`.
# Layout:
# WN(13) HOW(8) IODC(10) IODE(8) EphemerisI(203) EphemerisII(222)
# Clock(69) T_GDB2ap(12) ISC_B1Cd(12) T_GDB1Cp(12) Rev(7) CRC(24).

function decode_b1c_subframe2(state::GNSSDecoderState{<:BeiDouCNAV1Data}, sf2_symbols)
    word = ldpc_decode_word(state.cache.sf2_ldpc, sf2_symbols, UInt600)
    isnothing(word) && return state  # silently drop on CRC failure
    word_length = B1C_SF2_INFO_BITS
    WN = Int(get_bits(word, word_length, 1, 13))
    HOW = Int(get_bits(word, word_length, 14, 8))
    IODC = Int(get_bits(word, word_length, 22, 10))
    IODE = Int(get_bits(word, word_length, 32, 8))
    # Ephemeris I (Figure 6-12, Table 7-8), bits 40-242.
    t_oe = Int(get_bits(word, word_length, 40, 11)) * 300
    SatType = Int(get_bits(word, word_length, 51, 2))
    ΔA = get_twos_complement_num(word, word_length, 53, 26) * 2.0^-9
    A_dot = get_twos_complement_num(word, word_length, 79, 25) * 2.0^-21
    Δn_0 = get_twos_complement_num(word, word_length, 104, 17) * 2.0^-44 * GNSS_PI
    Δn_0_dot = get_twos_complement_num(word, word_length, 121, 23) * 2.0^-57 * GNSS_PI
    M_0 = get_twos_complement_num(word, word_length, 144, 33) * 2.0^-32 * GNSS_PI
    # 33-bit field: convert through Int64 explicitly (a platform `Int` would
    # overflow on 32-bit), matching the sibling B2a/B2b parsers.
    e = Int64(get_bits(word, word_length, 177, 33)) * 2.0^-34
    ω = get_twos_complement_num(word, word_length, 210, 33) * 2.0^-32 * GNSS_PI
    # Ephemeris II (Figure 6-13, Table 7-8), bits 243-464.
    Ω_0 = get_twos_complement_num(word, word_length, 243, 33) * 2.0^-32 * GNSS_PI
    i_0 = get_twos_complement_num(word, word_length, 276, 33) * 2.0^-32 * GNSS_PI
    Ω_dot = get_twos_complement_num(word, word_length, 309, 19) * 2.0^-44 * GNSS_PI
    i_0_dot = get_twos_complement_num(word, word_length, 328, 15) * 2.0^-44 * GNSS_PI
    C_is = get_twos_complement_num(word, word_length, 343, 16) * 2.0^-30
    C_ic = get_twos_complement_num(word, word_length, 359, 16) * 2.0^-30
    C_rs = get_twos_complement_num(word, word_length, 375, 24) * 2.0^-8
    C_rc = get_twos_complement_num(word, word_length, 399, 24) * 2.0^-8
    C_us = get_twos_complement_num(word, word_length, 423, 21) * 2.0^-30
    C_uc = get_twos_complement_num(word, word_length, 444, 21) * 2.0^-30
    # Clock correction (Figure 6-14, Table 7-5), bits 465-533.
    (; t_oc, a_0, a_1, a_2) = beidou_clock_block(word, word_length, 465)
    # Group delay differentials (Table 7-6), bits 534-569.
    T_GDB2ap = get_twos_complement_num(word, word_length, 534, 12) * 2.0^-34
    ISC_B1Cd = get_twos_complement_num(word, word_length, 546, 12) * 2.0^-34
    T_GDB1Cp = get_twos_complement_num(word, word_length, 558, 12) * 2.0^-34

    # `WN`, `HOW` and the frame's `SOH` all stamp the leading edge of this frame (§7.3).
    raw = BeiDouCNAV1Data(
        state.raw_data;
        WN,
        time_of_week_at_last_WN = cnav1_time_of_week(HOW, something(state.raw_data.SOH)),
        HOW,
        IODC,
        IODE,
        t_oe,
        SatType,
        ΔA,
        A_dot,
        Δn_0,
        Δn_0_dot,
        M_0,
        e,
        ω,
        Ω_0,
        i_0,
        Ω_dot,
        i_0_dot,
        C_is,
        C_ic,
        C_rs,
        C_rc,
        C_us,
        C_uc,
        t_oc,
        a_0,
        a_1,
        a_2,
        T_GDB2ap,
        ISC_B1Cd,
        T_GDB1Cp,
    )
    GNSSDecoderState(state; raw_data = raw)
end

# ---- Subframe 3 page parsing (ICD Figures 6-7 .. 6-11) ----------------------
#
# Every SF3 page is a 264-bit info block: PageID (bits 1-6), for defined page types 1-4 a
# common header HS(2) DIF(1) SIF(1) AIF(1) SISMAI(4) at bits 7-15, page-specific fields,
# and a trailing CRC-24Q. After the CRC passes, the bits are packed MSB-first into a
# `UInt288` (`get_bits(word, 264, …)` addresses the right-aligned logical bits). Parsed
# fields merge into `raw_data`; the keyed stores (almanacs, BGTOs) are overwritten in
# place using spares from `state.cache.storage.raw` (see `writable_container`).

function decode_b1c_subframe3(state::GNSSDecoderState{<:BeiDouCNAV1Data}, sf3_symbols)
    word = ldpc_decode_word(state.cache.sf3_ldpc, sf3_symbols, UInt288)
    isnothing(word) && return state  # silently drop on CRC failure

    raw = BeiDouCNAV1Data(
        state.raw_data;
        num_sf3_pages_received = state.raw_data.num_sf3_pages_received + 1,
    )

    word_length = B1C_SF3_INFO_BITS
    page = Int(get_bits(word, word_length, 1, 6))
    # PageID 0 is invalid and > 4 reserved (Table 7-1); their layouts are
    # undefined, so only the header of the defined page types is parsed.
    if 1 <= page <= 4
        raw = BeiDouCNAV1Data(
            raw;
            HS = Int(get_bits(word, word_length, 7, 2)),
            DIF = get_bit(word, word_length, 9),
            SIF = get_bit(word, word_length, 10),
            AIF = get_bit(word, word_length, 11),
            SISMAI = Int(get_bits(word, word_length, 12, 4)),
        )
    end
    raw = if page == 1
        parse_b1c_sf3_page1(raw, word)
    elseif page == 2
        parse_b1c_sf3_page2!(raw, word, state.cache.storage.raw)
    elseif page == 3
        parse_b1c_sf3_page3!(raw, word, state.cache.storage.raw)
    elseif page == 4
        parse_b1c_sf3_page4!(raw, word, state.cache.storage.raw)
    else
        raw  # invalid/reserved page: counted, ignored
    end

    GNSSDecoderState(state; raw_data = raw)
end

# SISAI_oc data block (Figure 6-15), 22 bits at 1-based `start`; the shared
# parser is in `beidou/beidou.jl` because B2a and B2b carry the same block.
_parse_b1c_sisai_oc(raw::BeiDouCNAV1Data, word::UInt288, start::Int) =
    BeiDouCNAV1Data(raw; beidou_sisai_oc_block(word, B1C_SF3_INFO_BITS, start)...)

"""
Subframe 3, page type 1 — SISAI + BDGIM iono + BDT-UTC (ICD Figures 6-8, 6-16, 6-17).
"""
function parse_b1c_sf3_page1(raw::BeiDouCNAV1Data, word::UInt288)
    word_length = B1C_SF3_INFO_BITS
    raw = BeiDouCNAV1Data(raw; SISAI_oe = Int(get_bits(word, word_length, 16, 5)))
    raw = _parse_b1c_sisai_oc(raw, word, 21)
    BeiDouCNAV1Data(
        raw;
        # BDGIM ionospheric coefficients (Figure 6-16, Table 7-10), bits 43-116:
        beidou_bdgim_block(word, word_length, 43)...,
        # BDT-UTC (Figure 6-17, Table 7-20), bits 117-213:
        beidou_bdt_utc_block(word, word_length, 117)...,
    )
end

"""
Subframe 3, page type 2 — SISAI + four reduced almanacs (ICD Figures 6-9, 6-18).

Overwrites each broadcast PRN's slot of `raw.reduced_almanacs` in place — or,
while that is still `nothing`, of the preallocated `spare.reduced_almanacs`.
"""
function parse_b1c_sf3_page2!(raw::BeiDouCNAV1Data, word::UInt288, spare::BeiDouCNAV1Data)
    word_length = B1C_SF3_INFO_BITS
    raw = _parse_b1c_sisai_oc(raw, word, 16)
    WN_a = Int(get_bits(word, word_length, 38, 13))
    t_oa = Int(get_bits(word, word_length, 51, 8)) * 2^12
    almanacs = raw.reduced_almanacs
    # Four 38-bit packets at bits 59, 97, 135, 173 (Figure 6-9).
    for start in (59, 97, 135, 173)
        packet = beidou_reduced_almanac(word, word_length, start, WN_a, t_oa)
        isnothing(packet) && continue
        almanacs = writable_container(almanacs, spare.reduced_almanacs)
        set!(almanacs, packet.PRN_a, packet)
    end
    # Only rebuild with a concrete store: a Union keyword value takes the
    # allocating kw path on Julia 1.10 (and `nothing` would leave `raw` as is).
    almanacs === nothing && return raw
    BeiDouCNAV1Data(raw; reduced_almanacs = almanacs)
end

"""
Subframe 3, page type 3 — SISAI + EOP + BGTO (ICD Figures 6-10, 6-19, 6-20).

Overwrites the broadcast GNSS ID's slot of `raw.bgtos` in place — or, while that
is still `nothing`, of the preallocated `spare.bgtos`.
"""
function parse_b1c_sf3_page3!(raw::BeiDouCNAV1Data, word::UInt288, spare::BeiDouCNAV1Data)
    word_length = B1C_SF3_INFO_BITS
    raw = BeiDouCNAV1Data(
        raw;
        SISAI_oe = Int(get_bits(word, word_length, 16, 5)),
        # EOP (Figure 6-19, Table 7-18), bits 21-158:
        beidou_eop_block(word, word_length, 21)...,
    )
    # BGTO (Figure 6-20, Table 7-21), bits 159-226. GNSS ID 0 means "not
    # available" (§7.13.1) — nothing is stored then.
    GNSS_ID = Int(get_bits(word, word_length, 159, 3))
    GNSS_ID == 0 && return raw
    bgto = BeiDouB1CBGTO(; beidou_bgto_block(word, word_length, 159)...)
    bgtos = writable_container(raw.bgtos, spare.bgtos)
    set!(bgtos, GNSS_ID, bgto)
    BeiDouCNAV1Data(raw; bgtos)
end

"""
Subframe 3, page type 4 — SISAI + one midi almanac (ICD Figures 6-11, 6-21, Table 7-13).

Overwrites the almanac PRN's slot of `raw.midi_almanacs` in place — or, while
that is still `nothing`, of the preallocated `spare.midi_almanacs`.
"""
function parse_b1c_sf3_page4!(raw::BeiDouCNAV1Data, word::UInt288, spare::BeiDouCNAV1Data)
    word_length = B1C_SF3_INFO_BITS
    raw = _parse_b1c_sisai_oc(raw, word, 16)
    # Midi almanac (Figure 6-21), bits 38-193.
    alm = beidou_midi_almanac(word, word_length, 38)
    isnothing(alm) && return raw  # empty almanac slot
    midi_almanacs = writable_container(raw.midi_almanacs, spare.midi_almanacs)
    set!(midi_almanacs, alm.PRN_a, alm)
    BeiDouCNAV1Data(raw; midi_almanacs)
end

"""
    validate_data(state::GNSSDecoderState{<:BeiDouCNAV1Data})

Promote `raw_data` to `data` once the positioning set is complete (SOH, subframe 2,
subframe-3 health status) and IODE/IODC match ([`has_positioning_data`](@ref)), publishing
it and arming the streaming counter. The BCH match happens in `try_sync` on every frame, and
SOH continuity in [`decode_sync_unit`](@ref).

`publish_data` overwrites the preallocated validated containers, so `data` never shares
an almanac or BGTO store with `raw_data`.

The counter is armed at the epoch the SOH stamps, the leading edge of the *current*
subframe 1 (ICD §7.3): `sync_unit_length + preamble_length` (1872 symbols = 18.72 s)
behind the newest buffered symbol, as in `b2a.jl` and `b2b.jl`. GPS L1C-D's TOI stamps
the *next* frame, so `gps/l1c_d.jl` anchors to `preamble_length` alone; that anchor here
would report the time 18 s early.
"""
function validate_data(state::GNSSDecoderState{<:BeiDouCNAV1Data})
    if has_positioning_messages(state.raw_data)
        return GNSSDecoderState(
            state;
            data = publish_data(state.cache.storage, state.raw_data),
            num_bits_since_time_reference = state.constants.sync_unit_length +
                                            state.constants.preamble_length,
        )
    end
    return state
end

"""
$(TYPEDSIGNATURES)

Check if the BeiDou B1C satellite is healthy and usable for positioning.

Examines the 2-bit satellite health status (HS) broadcast in every subframe-3
page (BDS-SIS-ICD-B1C-1.0 §7.14, Table 7-22): a satellite is healthy iff
`HS == 0` (the satellite provides services). The B1C integrity status flags
(`DIF`/`SIF`/`AIF`, §7.15) are reported separately on
[`BeiDouCNAV1Data`](@ref) and are deliberately not folded in here — they flag
message/signal integrity for precision users, not the satellite's service
state.

!!! warning

    Requires a subframe-3 page to have been decoded and the positioning set
    validated; returns `false` until then.

# Arguments

  - `state::GNSSDecoderState{<:BeiDouCNAV1Data}`: BeiDou B1C decoder state.

# Returns

  - `Bool`: `true` iff the health status word indicates a healthy satellite.
"""
function is_sat_healthy(state::GNSSDecoderState{<:BeiDouCNAV1Data})
    # `HS` is stored as Int64; compare against a typed zero so the egal check
    # cannot fail on a platform where the literal `0` is Int32.
    state.data.HS === Int64(0)
end
