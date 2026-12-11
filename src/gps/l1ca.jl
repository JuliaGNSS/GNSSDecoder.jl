"""
    GPSL1CAConstants

LNAV message structure parameters for GPS L1 C/A signal decoding (IS-GPS-200).

# Fields

  - `sync_unit_length::Int`: Length of the sync unit in symbols (300 symbols = 10 words × 30 bits)
  - `preamble::UInt8`: TLM word preamble pattern (10001011 binary, 0x8B)
  - `preamble_length::Int`: Length of preamble in bits (8)
  - `word_length::Int`: Length of each LNAV word in bits (30)

# Reference

IS-GPS-200N, Section 20.3.3 and Table 20-IV
"""
Base.@kwdef struct GPSL1CAConstants <: AbstractGNSSConstants
    sync_unit_length::Int = 300
    preamble::UInt8 = 0b10001011
    preamble_length::Int = 8
    word_length::Int = 30
end

"""
    GPSL1CAAlmanac

Almanac data for one GPS satellite, decoded from a single LNAV almanac page
(subframe 4 pages 2-5 / 7-10 for SV 25-32, subframe 5 pages 1-24 for SV 1-24).

Reduced-precision orbital and clock parameters. Inclination is broadcast as a delta
from the nominal `i_nominal = 0.3 semi-circles ≈ 54°`, stored in `δ_i`.

# Fields

  - `e::Float64`: Eccentricity (dimensionless)
  - `t_oa::Int`: Almanac reference time of week (seconds)
  - `δ_i::Float64`: Inclination delta from nominal 0.3 semi-circles (rad)
  - `Ω_dot::Float64`: Rate of right ascension (rad/s)
  - `sv_health::Int64`: Raw 8-bit SV health word (0 = healthy; IS-GPS-200N
    20.3.3.5.1.3, Table 20-VII — the MSB summarises the navigation data and the
    five LSBs are a coded signal-component status, so the word is kept raw)
  - `sqrt_A::Float64`: Square root of semi-major axis (√m)
  - `Ω_0::Float64`: Longitude of ascending node at weekly epoch (rad)
  - `ω::Float64`: Argument of perigee (rad)
  - `M_0::Float64`: Mean anomaly at reference time (rad)
  - `a_f0::Float64`: SV clock bias correction coefficient (seconds)
  - `a_f1::Float64`: SV clock drift correction coefficient (s/s)

# Reference

IS-GPS-200N, Section 20.3.3.5.1.2, Table 20-VI
"""
Base.@kwdef struct GPSL1CAAlmanac
    e::Union{Nothing,Float64} = nothing
    t_oa::Union{Nothing,Int} = nothing
    δ_i::Union{Nothing,Float64} = nothing
    Ω_dot::Union{Nothing,Float64} = nothing
    sv_health::Union{Nothing,Int64} = nothing
    sqrt_A::Union{Nothing,Float64} = nothing
    Ω_0::Union{Nothing,Float64} = nothing
    ω::Union{Nothing,Float64} = nothing
    M_0::Union{Nothing,Float64} = nothing
    a_f0::Union{Nothing,Float64} = nothing
    a_f1::Union{Nothing,Float64} = nothing
end

"""
    GPSLNAVData

Decoded GPS L1 C/A LNAV navigation message data.

Ephemeris, clock correction, health, ionosphere, UTC and almanac parameters decoded
from the GPS LNAV message (IS-GPS-200N).

# Telemetry and Handover Word (TLM/HOW) Fields

  - `last_subframe_id::Int`: ID of the last decoded subframe (1-5)
  - `integrity_status_flag::Bool`: Integrity level of the URA (IS-GPS-200N 20.3.3.1).
    `false` is *legacy* (4.42 x URA bounds the instantaneous URE with probability
    1 - 1e-5 per hour); `true` is *enhanced* (5.73 x URA at 1 - 1e-8 per hour).
    `true` is not a fault; the fault indicator is `alert_flag`.
  - `TOW::Int64`: Time of Week at the start of the next subframe (seconds, 0-604794 in steps of 6)
  - `alert_flag::Bool`: URA may be worse than indicated (0=OK, 1=alert)
  - `anti_spoof_flag::Bool`: Anti-spoofing mode (0=off, 1=on)
  - `num_bits_since_time_reference_at_last_TOW::Int`: Time-reference counter reading when
    `TOW` was decoded

# Subframe 1 - Clock Correction Parameters

  - `WN::Int64`: GPS week number (modulo 1024)
  - `code_on_L2::Int64`: Code on L2 channel (0=invalid, 1=P-code, 2=C/A-code, 3=invalid)
  - `URA_index::Int64`: User Range Accuracy index, the raw 4-bit broadcast value
    (IS-GPS-200N 20.3.3.3.1.3, Table 20-I). Not converted to metres: the table maps
    it to a *bound*, and index 15 ("no accuracy prediction available - use at own
    risk") has no metre value.
  - `sv_health::Int64`: Raw 6-bit satellite health word (0 = healthy;
    IS-GPS-200N 20.3.3.3.1.4, Table 20-VIII)
  - `IODC::Int64`: Issue of Data, Clock (10 bits, 0-1023). An integer because the ICD
    defines arithmetic on it: `IODE == IODC & 0xff` (20.3.4.4), inequality against
    the preceding six hours, and the Table 20-XII range tests selecting the curve-fit
    interval (`IODC < 240`, `240-247`, `248-255, 496`)
  - `L2_P_data_flag::Bool`: L2 P-code data flag (1=LNAV OFF on P-code)
  - `T_GD::Float64`: L1-L2 group delay correction (seconds)
  - `t_oc::Int64`: Clock reference time (seconds)
  - `a_f0::Float64`: Clock bias correction coefficient (seconds)
  - `a_f1::Float64`: Clock drift correction coefficient (s/s)
  - `a_f2::Float64`: Clock drift rate correction coefficient (s/s²)

# Subframe 2 - Ephemeris Parameters (Part 1)

  - `IODE_subframe2::Int64`: Issue of Data, Ephemeris from subframe 2 (8 bits)
  - `C_rs::Float64`: Sine harmonic correction to orbit radius (meters)
  - `Δn::Float64`: Mean motion difference from computed value (rad/s)
  - `M_0::Float64`: Mean anomaly at reference time (rad)
  - `C_uc::Float64`: Cosine harmonic correction to argument of latitude (rad)
  - `e::Float64`: Eccentricity (dimensionless, range 0-0.03)
  - `C_us::Float64`: Sine harmonic correction to argument of latitude (rad)
  - `sqrt_A::Float64`: Square root of semi-major axis (√m)
  - `t_oe::Int64`: Ephemeris reference time (seconds)
  - `fit_interval::Bool`: Curve fit interval flag (0 = 4 h, 1 = more than 4 h)
  - `AODO::Int64`: Age of Data Offset for the NMCT (seconds; 5-bit broadcast
    count with an LSB of 900 s, so 27900 s means "NMCT unavailable")

# Subframe 3 - Ephemeris Parameters (Part 2)

  - `C_ic::Float64`: Cosine harmonic correction to inclination (rad)
  - `Ω_0::Float64`: Longitude of ascending node at weekly epoch (rad)
  - `C_is::Float64`: Sine harmonic correction to inclination (rad)
  - `i_0::Float64`: Inclination angle at reference time (rad)
  - `C_rc::Float64`: Cosine harmonic correction to orbit radius (meters)
  - `ω::Float64`: Argument of perigee (rad)
  - `Ω_dot::Float64`: Rate of right ascension (rad/s)
  - `IODE_subframe3::Int64`: Issue of Data, Ephemeris from subframe 3 (8 bits)
  - `IDOT::Float64`: Rate of inclination angle (rad/s)

# Subframe 4 Page 18 - Ionosphere and UTC

  - `α_0..α_3::Float64`: Klobuchar ionospheric delay coefficients (s, s/sc, s/sc², s/sc³)
  - `β_0..β_3::Float64`: Klobuchar ionospheric period coefficients (s, s/sc, s/sc², s/sc³)
  - `A_0::Float64`: Constant term of the UTC polynomial (s)
  - `A_1::Float64`: 1st-order term of the UTC polynomial (s/s)
  - `Δt_LS::Int64`: Leap-second count before the pending adjustment (s)
  - `t_ot::Int64`: UTC reference time of week (s)
  - `WN_t::Int64`: UTC reference week number (modulo 256)
  - `WN_LSF::Int64`: Week number of the leap-second adjustment (modulo 256)
  - `DN::Int64`: Day number at the end of which the leap second becomes effective (1-7)
  - `Δt_LSF::Int64`: Leap-second count after the pending adjustment (s)

# Subframe 4 Page 25 / Subframe 5 Page 25 - Configuration and health

  - `sv_config::Vector{Int64}`: 4-bit A-S flag and SV configuration per SV 1-32
  - `sv_health_sf4_25::Vector{Int64}`: Raw 6-bit health words for SV 25-32
  - `sv_health_sf5_25::Vector{Int64}`: Raw 6-bit health words for SV 1-24

# Subframe 5 Pages 1-24 - Almanac

  - `almanacs::SlotDictionary{GPSL1CAAlmanac,33}`: Per-SV almanacs, keyed by SV ID
  - `t_oa::Int64`: Almanac reference time of week (s)
  - `WN_a::Int64`: Almanac reference week number (modulo 256)

# Reference

IS-GPS-200N, Tables 20-I, 20-II, 20-III, Sections 20.3.3.3-20.3.3.4
"""
Base.@kwdef struct GPSLNAVData <: AbstractGPSData
    last_subframe_id::Int = 0
    integrity_status_flag::Union{Nothing,Bool} = nothing
    TOW::Union{Nothing,Int64} = nothing
    alert_flag::Union{Nothing,Bool} = nothing
    anti_spoof_flag::Union{Nothing,Bool} = nothing
    # `num_bits_since_time_reference` when `TOW` was decoded (see `is_plausible_TOW`, #82).
    num_bits_since_time_reference_at_last_TOW::Union{Nothing,Int} = nothing

    WN::Union{Nothing,Int64} = nothing
    code_on_L2::Union{Nothing,Int64} = nothing
    URA_index::Union{Nothing,Int64} = nothing
    sv_health::Union{Nothing,Int64} = nothing
    IODC::Union{Nothing,Int64} = nothing
    L2_P_data_flag::Union{Nothing,Bool} = nothing
    T_GD::Union{Nothing,Float64} = nothing
    t_oc::Union{Nothing,Int64} = nothing
    a_f2::Union{Nothing,Float64} = nothing
    a_f1::Union{Nothing,Float64} = nothing
    a_f0::Union{Nothing,Float64} = nothing

    IODE_subframe2::Union{Nothing,Int64} = nothing
    C_rs::Union{Nothing,Float64} = nothing
    Δn::Union{Nothing,Float64} = nothing
    M_0::Union{Nothing,Float64} = nothing
    C_uc::Union{Nothing,Float64} = nothing
    e::Union{Nothing,Float64} = nothing
    C_us::Union{Nothing,Float64} = nothing
    sqrt_A::Union{Nothing,Float64} = nothing
    t_oe::Union{Nothing,Int64} = nothing
    fit_interval::Union{Nothing,Bool} = nothing
    AODO::Union{Nothing,Int64} = nothing

    C_ic::Union{Nothing,Float64} = nothing
    Ω_0::Union{Nothing,Float64} = nothing
    C_is::Union{Nothing,Float64} = nothing
    i_0::Union{Nothing,Float64} = nothing
    C_rc::Union{Nothing,Float64} = nothing
    ω::Union{Nothing,Float64} = nothing
    Ω_dot::Union{Nothing,Float64} = nothing
    IODE_subframe3::Union{Nothing,Int64} = nothing
    IDOT::Union{Nothing,Float64} = nothing

    # Subframe 4 page 18: Ionospheric parameters
    α_0::Union{Nothing,Float64} = nothing
    α_1::Union{Nothing,Float64} = nothing
    α_2::Union{Nothing,Float64} = nothing
    α_3::Union{Nothing,Float64} = nothing
    β_0::Union{Nothing,Float64} = nothing
    β_1::Union{Nothing,Float64} = nothing
    β_2::Union{Nothing,Float64} = nothing
    β_3::Union{Nothing,Float64} = nothing

    # Subframe 4 page 18: UTC parameters
    A_0::Union{Nothing,Float64} = nothing
    A_1::Union{Nothing,Float64} = nothing
    Δt_LS::Union{Nothing,Int64} = nothing
    t_ot::Union{Nothing,Int64} = nothing
    WN_t::Union{Nothing,Int64} = nothing
    WN_LSF::Union{Nothing,Int64} = nothing
    DN::Union{Nothing,Int64} = nothing
    Δt_LSF::Union{Nothing,Int64} = nothing

    # Subframe 4 page 25: A-S flags and SV configurations (32 SVs)
    sv_config::Union{Nothing,Vector{Int64}} = nothing

    # Subframe 4 page 25: SV health for SV 25-32 (6-bit health words)
    sv_health_sf4_25::Union{Nothing,Vector{Int64}} = nothing

    # Subframe 5 pages 1-24: Almanac data (stored per SV ID)
    almanacs::Union{Nothing,SlotDictionary{GPSL1CAAlmanac,33}} = nothing

    # Subframe 5 page 25: SV health for SV 1-24 (6-bit health words)
    sv_health_sf5_25::Union{Nothing,Vector{Int64}} = nothing

    # Subframe 5 page 25: Almanac reference time and week
    t_oa::Union{Nothing,Int64} = nothing
    WN_a::Union{Nothing,Int64} = nothing
end

# `WN_t` and `WN_LSF` are broadcast in 8 bits (IS-GPS-200N Figure 20-1, subframe 4
# page 18), against a 10-bit `WN`: see `get_utc_parameters`.
const LNAV_UTC_WN_MODULUS = 256
const LNAV_LSF_WN_MODULUS = 256

@inline function GPSLNAVData(
    data::GPSLNAVData;
    last_subframe_id = data.last_subframe_id,
    integrity_status_flag = data.integrity_status_flag,
    TOW = data.TOW,
    alert_flag = data.alert_flag,
    anti_spoof_flag = data.anti_spoof_flag,
    num_bits_since_time_reference_at_last_TOW = data.num_bits_since_time_reference_at_last_TOW,
    WN = data.WN,
    code_on_L2 = data.code_on_L2,
    URA_index = data.URA_index,
    sv_health = data.sv_health,
    IODC = data.IODC,
    L2_P_data_flag = data.L2_P_data_flag,
    T_GD = data.T_GD,
    t_oc = data.t_oc,
    a_f2 = data.a_f2,
    a_f1 = data.a_f1,
    a_f0 = data.a_f0,
    IODE_subframe2 = data.IODE_subframe2,
    C_rs = data.C_rs,
    Δn = data.Δn,
    M_0 = data.M_0,
    C_uc = data.C_uc,
    e = data.e,
    C_us = data.C_us,
    sqrt_A = data.sqrt_A,
    t_oe = data.t_oe,
    fit_interval = data.fit_interval,
    AODO = data.AODO,
    C_ic = data.C_ic,
    Ω_0 = data.Ω_0,
    C_is = data.C_is,
    i_0 = data.i_0,
    C_rc = data.C_rc,
    ω = data.ω,
    Ω_dot = data.Ω_dot,
    IODE_subframe3 = data.IODE_subframe3,
    IDOT = data.IDOT,
    α_0 = data.α_0,
    α_1 = data.α_1,
    α_2 = data.α_2,
    α_3 = data.α_3,
    β_0 = data.β_0,
    β_1 = data.β_1,
    β_2 = data.β_2,
    β_3 = data.β_3,
    A_0 = data.A_0,
    A_1 = data.A_1,
    Δt_LS = data.Δt_LS,
    t_ot = data.t_ot,
    WN_t = data.WN_t,
    WN_LSF = data.WN_LSF,
    DN = data.DN,
    Δt_LSF = data.Δt_LSF,
    sv_config = data.sv_config,
    sv_health_sf4_25 = data.sv_health_sf4_25,
    almanacs = data.almanacs,
    sv_health_sf5_25 = data.sv_health_sf5_25,
    t_oa = data.t_oa,
    WN_a = data.WN_a,
)
    GPSLNAVData(
        last_subframe_id,
        integrity_status_flag,
        TOW,
        alert_flag,
        anti_spoof_flag,
        num_bits_since_time_reference_at_last_TOW,
        WN,
        code_on_L2,
        URA_index,
        sv_health,
        IODC,
        L2_P_data_flag,
        T_GD,
        t_oc,
        a_f2,
        a_f1,
        a_f0,
        IODE_subframe2,
        C_rs,
        Δn,
        M_0,
        C_uc,
        e,
        C_us,
        sqrt_A,
        t_oe,
        fit_interval,
        AODO,
        C_ic,
        Ω_0,
        C_is,
        i_0,
        C_rc,
        ω,
        Ω_dot,
        IODE_subframe3,
        IDOT,
        α_0,
        α_1,
        α_2,
        α_3,
        β_0,
        β_1,
        β_2,
        β_3,
        A_0,
        A_1,
        Δt_LS,
        t_ot,
        WN_t,
        WN_LSF,
        DN,
        Δt_LSF,
        sv_config,
        sv_health_sf4_25,
        almanacs,
        sv_health_sf5_25,
        t_oa,
        WN_a,
    )
end

# The default `==` is `===`, which fails for the `Vector` and `Dictionary` fields
# (`sv_config`, `sv_health_sf*_25`, `almanacs`) even when contents match. Compare
# field-by-field (mirrors `GPSCNAVData`).
#
# This is equality of the *published* data only; subframe voting uses `compare_data`
# below, which weighs just the ephemeris fields.
Base.:(==)(a::GPSLNAVData, b::GPSLNAVData) = fields_equal(a, b)

struct VotedGPSLNAVData
    vote::Int
    data::GPSLNAVData
end

# Not implied by the `GPSLNAVData` method: the default `==` compares fields with
# `===`, so without this the wrapper, `GPSL1CACache.old_data` and hence the whole
# decoder state would compare by reference.
Base.:(==)(a::VotedGPSLNAVData, b::VotedGPSLNAVData) = fields_equal(a, b)

"""
$(TYPEDEF)

HOW bookkeeping of the GPS L1 C/A TOW screen, beside the TOW reference (TOW and
anchor) that `raw_data` holds (see `read_how_word`). The default is a cold start,
which both resets return to.

# Fields

$(TYPEDFIELDS)
"""
Base.@kwdef struct GPSL1CATOWScreen
    """
    Whether the subframe just decoded wrote the TOW reference in `raw_data`
    """
    tow_is_new::Bool = false
    """
    TOW (s) of the last well-formed HOW that the TOW reference (if any) did not
    vouch for, held until the next HOW confirms it; -1 if none
    """
    candidate_TOW::Int64 = -1
    """
    Time-reference counter reading when `candidate_TOW` was decoded, or -1 if the
    counter was not running (such a candidate lasts until the next sync only)
    """
    candidate_TOW_anchor::Int64 = -1
    """
    Whether a candidate replaced the TOW reference since the last promotion; the
    next HOW that follows the new reference then outweighs `data` (see
    `data_tow_is_vouched`)
    """
    tow_reference_is_replaced::Bool = false
    """
    Whether the TOW reference was vouched for by an earlier HOW: it followed the
    previous reference or confirmed a candidate. Only the first HOW after a
    reset, trusted on its own, is not
    """
    tow_is_vouched::Bool = false
    """
    Whether the TOW reference `data` was last promoted from has been vouched for
    since, so that its timeline outweighs a confirmed candidate (see
    `predicted_TOW`)
    """
    data_tow_is_vouched::Bool = true
end

@inline GPSL1CATOWScreen(
    screen::GPSL1CATOWScreen;
    tow_reference_is_replaced = screen.tow_reference_is_replaced,
    data_tow_is_vouched = screen.data_tow_is_vouched,
) = GPSL1CATOWScreen(
    screen.tow_is_new,
    screen.candidate_TOW,
    screen.candidate_TOW_anchor,
    tow_reference_is_replaced,
    screen.tow_is_vouched,
    data_tow_is_vouched,
)

"""
$(TYPEDEF)

Per-decoder cache for the GPS L1 C/A signal.

Holds the soft-bit `CircularDeque{Float32}` (capacity = 300 + 8 = 308),
the data-voting cache used by `confirm_data` and the HOW bookkeeping of the TOW
screen (`GPSL1CATOWScreen`). The struct itself is immutable. The soft-bit
buffer and the `old_data` voting tally are overwritten in place; the TOW
bookkeeping is threaded through a rebuilt cache. The packed-bit buffer used for
sync is *not* stored here — it is computed as a local value at sync time and
threaded through the decode path (see `pack_buffer`).

# Fields

$(TYPEDFIELDS)
"""
struct GPSL1CACache <: AbstractGNSSCache
    """
    Soft-bit buffer (308 = 300 sync unit + 8 preamble)
    """
    soft_buffer::CircularDeque{Float32}
    """
    Voting tally used by `confirm_data` for subframe-level data validation,
    overwritten in place and capped at `GPSL1CA_MAX_VOTE_CANDIDATES` entries
    """
    old_data::Vector{VotedGPSLNAVData}
    """
    HOW bookkeeping of the TOW screen (see `read_how_word`)
    """
    tow_screen::GPSL1CATOWScreen
    """
    Preallocated containers `raw_data` and `data` are decoded into
    """
    storage::DataStorage{GPSLNAVData}
end

# Distinct IODC candidates the voting tally keeps. Data only changes at an upload, so
# more than two live candidates means bit errors that slipped past parity.
const GPSL1CA_MAX_VOTE_CANDIDATES = 8

function GPSL1CACache(old_data::Vector{VotedGPSLNAVData} = VotedGPSLNAVData[])
    # Seeding `old_data` lets tests start from a known tally.
    GPSL1CACache(
        CircularDeque{Float32}(308),
        sizehint!(copy(old_data), GPSL1CA_MAX_VOTE_CANDIDATES),
        GPSL1CATOWScreen(),
        DataStorage{GPSLNAVData}(),
    )
end

GPSL1CACache(cache::GPSL1CACache; tow_screen = cache.tow_screen) =
    GPSL1CACache(cache.soft_buffer, cache.old_data, tow_screen, cache.storage)

# Every container field at its ICD size: 32 SV configurations, 8 + 24 SV
# health words and one almanac slot per SV ID (1-32).
preallocated_data(::Type{GPSLNAVData}) = GPSLNAVData(;
    sv_config = zeros(Int64, 32),
    sv_health_sf4_25 = zeros(Int64, 8),
    almanacs = SlotDictionary{GPSL1CAAlmanac,33}(),
    sv_health_sf5_25 = zeros(Int64, 24),
)

function Base.:(==)(a::GPSL1CACache, b::GPSL1CACache)
    deques_equal(a.soft_buffer, b.soft_buffer) &&
        a.old_data == b.old_data &&
        a.tow_screen == b.tow_screen
end

packed_buffer_type(::GNSSDecoderState{<:GPSLNAVData}) = UInt320

function is_subframe1_decoded(data::GPSLNAVData)
    !isnothing(data.WN) &&
        !isnothing(data.code_on_L2) &&
        !isnothing(data.URA_index) &&
        !isnothing(data.sv_health) &&
        !isnothing(data.IODC) &&
        !isnothing(data.L2_P_data_flag) &&
        !isnothing(data.T_GD) &&
        !isnothing(data.t_oc) &&
        !isnothing(data.a_f2) &&
        !isnothing(data.a_f1) &&
        !isnothing(data.a_f0)
end

function is_subframe2_decoded(data::GPSLNAVData)
    !isnothing(data.IODE_subframe2) &&
        !isnothing(data.C_rs) &&
        !isnothing(data.Δn) &&
        !isnothing(data.M_0) &&
        !isnothing(data.C_uc) &&
        !isnothing(data.e) &&
        !isnothing(data.C_us) &&
        !isnothing(data.sqrt_A) &&
        !isnothing(data.t_oe) &&
        !isnothing(data.fit_interval) &&
        !isnothing(data.AODO)
end

function is_subframe3_decoded(data::GPSLNAVData)
    !isnothing(data.C_ic) &&
        !isnothing(data.Ω_0) &&
        !isnothing(data.C_is) &&
        !isnothing(data.i_0) &&
        !isnothing(data.C_rc) &&
        !isnothing(data.ω) &&
        !isnothing(data.Ω_dot) &&
        !isnothing(data.IODE_subframe3) &&
        !isnothing(data.IDOT)
end

# `TOW` is already in seconds (the 17-bit HOW count is scaled by 6 at parse).
get_broadcast_time_of_week(data::GPSLNAVData) = data.TOW

# Resolve the 10-bit week's 1024-week rollover against `approximate_year` (see
# `get_broadcast_week`): the cycle that puts `WN` nearest the middle of that year.
const LNAV_WN_MODULUS = 1024

function get_broadcast_week(data::GPSLNAVData; approximate_year::Integer)
    isnothing(data.WN) && return nothing
    anchor = Date(approximate_year, 6, 30) - Date(DateTime(get_week_start_epoch(GPST(), 0)))
    weeks_at_anchor = Dates.value(anchor) ÷ 7
    cycles = round(Int, (weeks_at_anchor - data.WN) / LNAV_WN_MODULUS)
    return cycles * LNAV_WN_MODULUS + data.WN
end

# LNAV has no inter-GNSS offset; GGTO is CNAV / CNAV-2 only (`gps/cnav.jl`, `gps/l1c_d.jl`).
inter_system_time_offset_parameters(::GNSSDecoderState{<:GPSLNAVData}, ::TimeSystem) =
    nothing

# LNAV carries T_GD alone: no ISCs (see `get_group_delay`).
function get_group_delay(state::GNSSDecoderState{<:GPSLNAVData}, ::GPSL1CA)
    has_positioning_messages(state.data) || return nothing
    something(state.data.T_GD)
end

function has_positioning_messages(data::GPSLNAVData)
    !isnothing(data.integrity_status_flag) &&
        !isnothing(data.TOW) &&
        !isnothing(data.alert_flag) &&
        !isnothing(data.anti_spoof_flag) &&
        is_subframe1_decoded(data) &&
        is_subframe2_decoded(data) &&
        is_subframe3_decoded(data)
end

"""
$(TYPEDSIGNATURES)

Create a decoder state for GPS L1 C/A navigation messages.

Initializes a [`GNSSDecoderState`](@ref) for decoding GPS L1 C/A LNAV messages
(50 bps): ephemeris, clock correction, health, ionosphere, UTC and almanac data.

# Arguments

  - `prn::Int`: Pseudo-Random Noise code identifier (1-32 for GPS satellites)

# Returns

  - `GNSSDecoderState{GPSLNAVData}`: Initialized decoder state for GPS L1

# Example

```julia
state = GPSL1CADecoderState(1)  # Create decoder for PRN 1
state = decode!(state, bits, num_bits)
if is_sat_healthy(state)
    # Use state.data for positioning
end
```

# See Also

  - [`GNSSDecoderState`](@ref): The underlying state structure
  - [`decode!`](@ref): Decode bits using this state
  - [`reset_decoder_state!`](@ref): Reset after signal loss
  - [`is_sat_healthy`](@ref): Check satellite health status
"""
function GPSL1CADecoderState(prn)
    GNSSDecoderState(
        prn,
        GPSLNAVData(),
        GPSLNAVData(),
        GPSL1CAConstants(),
        GPSL1CACache(),
        nothing,
        false,
    )
end

function GNSSDecoderState(signal::GPSL1CA, prn)
    GPSL1CADecoderState(prn)
end

# The signal this decoder demodulates. All GNSSSignals metadata (ids, band, nav-message
# rate, GPS Time) is forwarded through this mapping. Keyed on the constants type, which
# is 1:1 with the signal and tells apart decoders sharing a data type (see `src/gps/l5.jl`).
get_signal_type(::GPSL1CAConstants) = GPSL1CA

"""
$(TYPEDSIGNATURES)

Reset the GPS L1 decoder state after a signal loss or reacquisition.

Clears the bit buffers, the published `data` and `TOW`, while preserving other decoded
ephemeris and clock data in `raw_data`, so a satellite is usable again after
reacquisition without re-decoding all subframes; `is_sat_healthy` is `false` until the
data is validated again.

The reset also drops the TOW reference the HOW screen checks against, as the
time-reference counter that relates it to later subframes stops. For a fast
reacquisition the first well-formed HOW after the reset is trusted on its own
if its TOW falls within the curve-fit interval of the kept ephemeris, so `data`
returns with the first complete subframe; otherwise a second HOW must confirm
it, as at a cold start. A wrong one that slips through is not kept: the next
two honest HOWs replace it (see `read_how_word`), and the promotion after that
restores the honest TOW.

!!! note

    `WN` is deliberately not reset (it is only broadcast in subframe 1), so it may be
    wrong briefly if a GPS week crossover occurs during an outage.

# Arguments

  - `state::GNSSDecoderState{<:GPSLNAVData}`: Current GPS L1 decoder state

# Returns

  - `GNSSDecoderState{<:GPSLNAVData}`: Reset decoder state with cleared buffers

# Example

```julia
# After detecting signal loss
state = reset_decoder_state!(state)
# Continue decoding with preserved ephemeris
state = decode!(state, new_bits, num_bits)
```

# See Also

  - [`GPSL1CADecoderState`](@ref): Create a fresh decoder state
  - [`decode!`](@ref): Continue decoding after reset
"""
function reset_decoder_state!(state::GNSSDecoderState{<:GPSLNAVData})
    # Keep the other `raw_data` fields so a GNSSReceiver can use the satellite after
    # reacquisition without waiting for all data. `WN` is kept too: it is only in
    # subframe 1, and clearing it would delay availability (see docstring).
    empty!(state.cache.soft_buffer)
    GNSSDecoderState(
        state;
        raw_data = GPSLNAVData(
            state.raw_data;
            TOW = nothing,
            num_bits_since_time_reference_at_last_TOW = nothing,
        ),
        data = GPSLNAVData(),
        cache = GPSL1CACache(state.cache; tow_screen = GPSL1CATOWScreen()),
        num_bits_since_time_reference = nothing,
    )
end

# For another satellite (`reset_decoder_state!(state, prn)`): its voting tally, and the
# HOW bookkeeping of the TOW screen, back to a cold start. Unlike after a same-satellite
# reset, nothing decoded is kept to make the first HOW worth trusting on its own.
function clear_satellite_cache(cache::GPSL1CACache)
    empty!(cache.old_data)
    return GPSL1CACache(cache; tow_screen = GPSL1CATOWScreen())
end

function check_gpsl1_parity(word::Unsigned, prev_29 = false, prev_30 = false)
    function bit(bit_number)
        cbit = get_bit(word, 30, bit_number)
        prev_30 ? !cbit : cbit
    end
    # Parity check to verify the data integrity:
    D_25 =
        prev_29 ⊻ bit(1) ⊻ bit(2) ⊻ bit(3) ⊻ bit(5) ⊻ bit(6) ⊻ bit(10) ⊻ bit(11) ⊻ bit(12) ⊻
        bit(13) ⊻ bit(14) ⊻ bit(17) ⊻ bit(18) ⊻ bit(20) ⊻ bit(23)
    D_26 =
        prev_30 ⊻ bit(2) ⊻ bit(3) ⊻ bit(4) ⊻ bit(6) ⊻ bit(7) ⊻ bit(11) ⊻ bit(12) ⊻ bit(13) ⊻
        bit(14) ⊻ bit(15) ⊻ bit(18) ⊻ bit(19) ⊻ bit(21) ⊻ bit(24)
    D_27 =
        prev_29 ⊻ bit(1) ⊻ bit(3) ⊻ bit(4) ⊻ bit(5) ⊻ bit(7) ⊻ bit(8) ⊻ bit(12) ⊻ bit(13) ⊻
        bit(14) ⊻ bit(15) ⊻ bit(16) ⊻ bit(19) ⊻ bit(20) ⊻ bit(22)
    D_28 =
        prev_30 ⊻ bit(2) ⊻ bit(4) ⊻ bit(5) ⊻ bit(6) ⊻ bit(8) ⊻ bit(9) ⊻ bit(13) ⊻ bit(14) ⊻
        bit(15) ⊻ bit(16) ⊻ bit(17) ⊻ bit(20) ⊻ bit(21) ⊻ bit(23)
    D_29 =
        prev_30 ⊻ bit(1) ⊻ bit(3) ⊻ bit(5) ⊻ bit(6) ⊻ bit(7) ⊻ bit(9) ⊻ bit(10) ⊻ bit(14) ⊻
        bit(15) ⊻ bit(16) ⊻ bit(17) ⊻ bit(18) ⊻ bit(21) ⊻ bit(22) ⊻ bit(24)
    D_30 =
        prev_29 ⊻ bit(3) ⊻ bit(5) ⊻ bit(6) ⊻ bit(8) ⊻ bit(9) ⊻ bit(10) ⊻ bit(11) ⊻ bit(13) ⊻
        bit(15) ⊻ bit(19) ⊻ bit(22) ⊻ bit(23) ⊻ bit(24)
    computed_parity_bits =
        (
            (((D_25 << UInt(1) + D_26) << UInt(1) + D_27) << UInt(1) + D_28) << UInt(1) +
            D_29
        ) << UInt(1) + D_30
    computed_parity_bits == get_bits(word, 30, 25, 6)
end

function get_word(buffer, state::GNSSDecoderState{<:GPSLNAVData}, word_number::Int)
    num_words = Int(state.constants.sync_unit_length / state.constants.word_length)
    word =
        buffer >> UInt(
            state.constants.word_length * (num_words - word_number) +
            state.constants.preamble_length,
        )
    UInt(word & (UInt(1) << UInt(state.constants.word_length) - UInt(1)))
end

function can_decode_word(
    decode_bits::Function,
    state::GNSSDecoderState,
    buffer,
    word_number::Int,
)
    word = get_word(buffer, state, word_number)
    prev_word = get_word(buffer, state, word_number - 1)
    prev_word_bit_30 = get_bit(prev_word, 30, 30)
    is_checked_word = word_number != 1 && word_number != 3
    if check_gpsl1_parity(
        word,
        is_checked_word * get_bit(prev_word, 30, 29),
        is_checked_word * prev_word_bit_30,
    )
        word_comp = (is_checked_word * prev_word_bit_30) ? ~word : word
        data = decode_bits(word_comp, state)
        state = GNSSDecoderState(state; raw_data = data)
    end
    return state
end

function can_decode_two_words(
    decode_bits::Function,
    state::GNSSDecoderState,
    buffer,
    word_number1::Int,
    word_number2::Int,
)
    word1 = get_word(buffer, state, word_number1)
    prev_word1 = get_word(buffer, state, word_number1 - 1)
    prev_word1_bit_30 = get_bit(prev_word1, 30, 30)
    is_checked_word1 = word_number1 != 1 && word_number1 != 3
    word2 = get_word(buffer, state, word_number2)
    prev_word2 = get_word(buffer, state, word_number2 - 1)
    prev_word2_bit_30 = get_bit(prev_word2, 30, 30)
    is_checked_word2 = word_number2 != 1 && word_number2 != 3
    if check_gpsl1_parity(
        word1,
        is_checked_word1 * get_bit(prev_word1, 30, 29),
        is_checked_word1 * prev_word1_bit_30,
    ) && check_gpsl1_parity(
        word2,
        is_checked_word2 * get_bit(prev_word2, 30, 29),
        is_checked_word2 * prev_word2_bit_30,
    )
        word1_comp = (is_checked_word1 * prev_word1_bit_30) ? ~word1 : word1
        word2_comp = (is_checked_word2 * prev_word2_bit_30) ? ~word2 : word2
        data = decode_bits(word1_comp, word2_comp, state)
        state = GNSSDecoderState(state; raw_data = data)
    end
    return state
end

# Largest legal TOW count in a HOW: steps once per 6 s subframe, rolls over after
# 100799 (IS-GPS-200N, Section 20.3.3.2), though the 17-bit field holds up to 131071.
const LNAV_MAX_TOW_COUNT = SECONDS_PER_WEEK ÷ 6 - 1

# An LNAV subframe is 300 symbols (6 s at 50 bps).
const LNAV_SYMBOLS_PER_SUBFRAME = 300

"""
    is_plausible_TOW(TOW_count, prev_TOW, prev_TOW_anchor, num_bits_since_time_reference)

Screen a truncated time-of-week count freshly decoded from a HOW against a TOW
reference: `prev_TOW` is a TOW decoded from an earlier subframe's HOW in
seconds (`nothing` if none is held), `prev_TOW_anchor` the time-reference counter reading
recorded when it was decoded, and the last argument the counter's current value
(`state.num_bits_since_time_reference`).

Frame sync is only a 16-bit preamble match and HOW parity only 6 bits, so both
a false lock on noise (issue #82) and bit errors on a weak signal occasionally
reach this point with an arbitrary 17-bit count behind valid parity. The count
is accepted only if

  - it lies inside the week (at most `LNAV_MAX_TOW_COUNT`), and
  - the elapsed symbols predict it exactly: `elapsed` must be a positive
    multiple of `LNAV_SYMBOLS_PER_SUBFRAME` — genuine locks always sit on the
    same 300-symbol frame grid — and the TOW must have advanced by 6 s per
    subframe (modulo `SECONDS_PER_WEEK`, so the week crossover passes). This
    holds across arbitrarily long decode gaps (a blockage, a satellite
    concealed for hours from a vector-tracking receiver) as long as tracking
    keeps symbols flowing, and needs no tuning constant.

Without a reference, or without an elapsed-symbol count, nothing can vouch for
the count and it is rejected: `read_how_word` then holds it as a candidate for
the next HOW to confirm.
"""
is_plausible_TOW(TOW_count, prev_TOW, prev_TOW_anchor, num_bits_since_time_reference) =
    is_plausible_TOW(
        TOW_count,
        prev_TOW,
        elapsed_symbols(prev_TOW_anchor, num_bits_since_time_reference),
    )

# The decoder calls this form: three `Union{Nothing,Int64}` arguments give eight
# union-split combinations, past inference's limit, so the four-argument call would
# dispatch dynamically, which `juliac --trim` rejects. Folding the two counter readings
# into `elapsed` leaves four.
function is_plausible_TOW(TOW_count, prev_TOW, elapsed)
    TOW_count <= LNAV_MAX_TOW_COUNT || return false
    (isnothing(prev_TOW) || isnothing(elapsed)) && return false
    return follows_TOW(TOW_count, prev_TOW, elapsed)
end

# Whether `TOW_count` is the count `elapsed` symbols after a HOW that carried
# `prev_TOW` seconds.
function follows_TOW(TOW_count, prev_TOW::Int64, elapsed::Int)
    (elapsed > 0 && elapsed % LNAV_SYMBOLS_PER_SUBFRAME == 0) || return false
    return Int64(TOW_count) * 6 ==
           mod(prev_TOW + 6 * (elapsed ÷ LNAV_SYMBOLS_PER_SUBFRAME), SECONDS_PER_WEEK)
end

# Symbols between the HOW that set a reference (or a candidate) and the HOW
# just synced. Before the counter runs — up to the first promotion, and after a
# reset — they are unknown. One case is known all the same: a HOW read at the
# sync right after the one that set the reference is one subframe on, because
# a sync only fires once a whole subframe is buffered behind the last one. If
# that subframe's preamble was missed and the next sync is later, the honest
# count is one higher than predicted and is rejected, which is the safe side.
function elapsed_since(anchor, num_bits, is_from_previous_sync::Bool)
    elapsed = elapsed_symbols(anchor, num_bits)
    isnothing(elapsed) || return elapsed
    return is_from_previous_sync ? LNAV_SYMBOLS_PER_SUBFRAME : nothing
end

# Longest curve-fit interval (s) of an LNAV ephemeris in normal operations: 4 h when the
# fit interval flag is clear, 6 h when it is set (IS-GPS-200N 20.3.3.4.3.1). The flag
# also covers the longer fits of extended operations, which this leaves out.
lnav_fit_interval(fit_interval::Bool) = fit_interval ? 6 * 3600 : 4 * 3600

# Whether `TOW` (s) can be a time at which the kept ephemeris in `data` is broadcast. An
# ephemeris is broadcast within its curve-fit interval, and `t_oe` lies inside that
# interval too, so the two are at most one interval apart, before or after: an
# ephemeris goes out ahead of its `t_oe` (in the PRN 25 test stream by up to 2 h). `false`
# without an ephemeris.
function is_within_ephemeris_fit(data::GPSLNAVData, TOW)
    t_oe = data.t_oe
    fit_interval = data.fit_interval
    (isnothing(t_oe) || isnothing(fit_interval)) && return false
    Δ = mod(TOW - t_oe + SECONDS_PER_WEEK ÷ 2, SECONDS_PER_WEEK) - SECONDS_PER_WEEK ÷ 2
    return abs(Δ) <= lnav_fit_interval(fit_interval)
end

# Structural checks on a HOW, independent of any history (IS-GPS-200N
# 20.3.3.2): the two noninformation-bearing bits 23-24 are solved for so that
# the transmitted parity bits 29-30 are zero, the count lies inside the week,
# the subframe ID is 1-5, and the ID follows the count — the count stamps the
# start of the *next* subframe, and subframe 1 starts every 30 s from the start
# of the week, so a count `c` sits in subframe `mod(c - 1, 5) + 1`. `how` is the
# word as transmitted, `TOW_count` and `subframe_id` read from its data bits.
is_well_formed_HOW(how, TOW_count, subframe_id) =
    get_bits(how, 30, 29, 2) == 0 &&
    TOW_count <= LNAV_MAX_TOW_COUNT &&
    subframe_id == mod(TOW_count - 1, 5) + 1

"""
    read_how_word(state, buffer)

Decode the HOW of the subframe in `buffer` and decide whether its TOW count is
fresh, i.e. may stamp this subframe for promotion (`is_TOW_from_this_subframe`).

`raw_data.TOW` and its anchor hold the *TOW reference*: the last accepted TOW
and the time-reference counter reading it was decoded at. A well-formed HOW is
fresh if

 1. it follows the reference (`is_plausible_TOW`), which then advances to it;
    or
 2. it follows the *candidate*: the last well-formed HOW that the reference
    did not vouch for. The candidate then replaces the reference.

Any other well-formed HOW becomes the new candidate. A single HOW can thus
never replace a reference, yet two consecutive ones that agree with
each other recover from a genuine discontinuity — a symbol slip that moves the
counter off the 300-symbol grid, a re-sync, a week crossover across a long gap —
without an external reset. The validated `data` follows the replaced reference
once a third HOW does: two agreeing wrong HOWs cannot take over the votes (see
`predicted_TOW`), but a timeline confirmed three times in a row outweighs the one
`data` predicts, as after symbols missing for whole subframes, which leaves the
counter on the grid.

At a cold start there is no reference, so the first well-formed HOW is a
candidate, and the first HOW that follows it becomes the reference. `raw_data.TOW`
therefore stays empty until two HOWs agree. This costs no time to first fix, as
promotion needs subframes 1-3 anyway, so two HOWs at least.

After a reset, which keeps the subframes decoded so far and the votes on them,
waiting for a second HOW would delay the reacquisition by a subframe. So with no
reference but votes held, which only a reset leaves, the first well-formed HOW
is fresh on its own, provided its TOW falls within the curve-fit interval of the
kept ephemeris (`is_within_ephemeris_fit`). That bounds a wrong one to ±4 h
(±6 h for a longer fit), which about 1 random TOW in 20 meets. A HOW outside,
or without a kept ephemeris (or with one from before a long outage), is not
trusted on its own: it waits for a second HOW to confirm it, as at a cold
start. Should a trusted one be wrong, the honest HOWs after it fail against
it, and two of them replace it as above. As nothing vouched for the `data`
promoted from it, the replacement then wins over it (see `predicted_TOW`).

Neither a HOW failing parity or the structural checks, nor a rejected one,
touches the reference: clearing it would leave the next subframe unscreened.
Such a HOW also leaves a candidate anchored to the running counter in place, so
the confirmation spans the gap; a candidate without an anchor is only good for
the sync right after it. A HOW failing parity or the structural checks has no
trustworthy subframe ID either, so the subframe's words are not decoded.
"""
function read_how_word(state, buffer)
    tlm = get_word(buffer, state, 1)
    how = get_word(buffer, state, 2)
    prev_29 = get_bit(tlm, 30, 29)
    prev_30 = get_bit(tlm, 30, 30)
    how_data = prev_30 ? ~how : how
    TOW_count = Int64(get_bits(how_data, 30, 1, 17))
    subframe_id = Int(get_bits(how_data, 30, 20, 3))
    is_valid_how =
        check_gpsl1_parity(how, prev_29, prev_30) &&
        is_well_formed_HOW(how, TOW_count, subframe_id)

    cache = state.cache
    screen = cache.tow_screen
    num_bits = state.num_bits_since_time_reference
    follows_reference =
        is_valid_how && is_plausible_TOW(
            TOW_count,
            state.raw_data.TOW,
            elapsed_since(
                state.raw_data.num_bits_since_time_reference_at_last_TOW,
                num_bits,
                screen.tow_is_new,
            ),
        )
    # A candidate without an anchor is dropped at every sync it does not
    # survive as the new candidate, so one that is still held is from the
    # previous sync.
    candidate_elapsed =
        screen.candidate_TOW_anchor < 0 || isnothing(num_bits) ? LNAV_SYMBOLS_PER_SUBFRAME :
        num_bits - screen.candidate_TOW_anchor
    follows_candidate =
        is_valid_how &&
        !follows_reference &&
        screen.candidate_TOW >= 0 &&
        follows_TOW(TOW_count, screen.candidate_TOW, candidate_elapsed)
    # No reference but votes held: only a reset leaves that, as a cold start holds
    # no votes before its first promotion, and the reference outlives it.
    is_after_reset = isnothing(state.raw_data.TOW) && !isempty(cache.old_data)
    is_first_after_reset =
        is_valid_how &&
        is_after_reset &&
        is_within_ephemeris_fit(state.raw_data, TOW_count * 6)
    tow_is_new = follows_reference || follows_candidate || is_first_after_reset

    candidate_TOW, candidate_TOW_anchor = if tow_is_new
        -1, -1
    elseif is_valid_how
        TOW_count * 6, isnothing(num_bits) ? -1 : num_bits
    elseif screen.candidate_TOW_anchor >= 0 && !isnothing(num_bits)
        screen.candidate_TOW, screen.candidate_TOW_anchor
    else
        -1, -1
    end
    tow_screen = GPSL1CATOWScreen(;
        tow_is_new,
        candidate_TOW,
        candidate_TOW_anchor,
        tow_reference_is_replaced = screen.tow_reference_is_replaced ||
                                    follows_candidate && !isnothing(state.raw_data.TOW),
        tow_is_vouched = follows_reference ||
                         follows_candidate ||
                         !is_first_after_reset && screen.tow_is_vouched,
        # A HOW that follows the reference `data` was promoted from vouches
        # for that timeline. One that follows a reference replaced since is the
        # third HOW in a row on the new timeline, which outweighs `data`'s: the
        # symbols were not delivered for whole subframes, say, which leaves the
        # counter on the grid but `data` predicting the old timeline.
        data_tow_is_vouched = if follows_reference && screen.tow_reference_is_replaced
            false
        else
            screen.data_tow_is_vouched || follows_reference
        end,
    )
    cache = GPSL1CACache(cache; tow_screen)

    raw_data = if tow_is_new
        alert_flag = get_bit(how_data, 30, 18)
        anti_spoof_flag = get_bit(how_data, 30, 19)
        # split: a Union keyword value takes the allocating kw path on Julia 1.10
        @split_nothing num_bits GPSLNAVData(
            state.raw_data;
            last_subframe_id = subframe_id,
            TOW = TOW_count * 6,
            num_bits_since_time_reference_at_last_TOW = num_bits,
            alert_flag,
            anti_spoof_flag,
        )
    else
        GPSLNAVData(state.raw_data; last_subframe_id = is_valid_how ? subframe_id : 0)
    end
    GNSSDecoderState(state; raw_data, cache)
end

"""
True when `raw_data.TOW` was decoded from the subframe that just synced (see
`read_how_word`).

Freshness distinguishes a TOW read *now* from the reference carried over from
an earlier subframe. Promotion re-anchors the time-reference counter to this subframe,
which would shift the reported transmit time by a multiple of 6 s for a
carried-over TOW, so `validate_data` promotes only on a fresh one.
"""
is_TOW_from_this_subframe(state::GNSSDecoderState{<:GPSLNAVData}) =
    state.cache.tow_screen.tow_is_new

function read_tlm_and_how_words(state, buffer)
    state = can_decode_word(state, buffer, 1) do tlm_word, state
        integrity_status_flag = get_bit(tlm_word, 30, 23)
        GPSLNAVData(state.raw_data; integrity_status_flag)
    end
    read_how_word(state, buffer)
end

function decode_sync_unit(state::GNSSDecoderState{<:GPSLNAVData}, buffer)
    state = read_tlm_and_how_words(state, buffer)
    subframe_id = state.raw_data.last_subframe_id

    if subframe_id == 1
        state = can_decode_word(state, buffer, 3) do word3, state
            WN = get_bits(word3, 30, 1, 10)

            # Codes on L2 Channel
            code_on_L2 = get_bits(word3, 30, 11, 2)

            # Raw URA index, unconverted (Table 20-I maps it to a bound; 15 means "no
            # accuracy prediction"). Mapping 15 to `nothing` was indistinguishable
            # from "subframe 1 not decoded" and kept the SV out of
            # `has_positioning_data` forever.
            URA_index = Int64(get_bits(word3, 30, 13, 4))

            # Satellite Health
            sv_health = Int64(get_bits(word3, 30, 17, 6))
            if get_bit(word3, 30, 17)
                @warn "Bad LNAV Data, SV-Health critical", sv_health
            end

            GPSLNAVData(state.raw_data; WN, code_on_L2, URA_index, sv_health)
        end

        state = can_decode_two_words(state, buffer, 3, 8) do word3, word8, state
            # Issue of Data Clock
            # IODC: 2 MSBs in word 3 bits 23-24, 8 LSBs in word 8 (Figure 20-1)
            IODC = Int64(get_bits(word3, 30, 23, 2)) << 8 | Int64(get_bits(word8, 30, 1, 8))
            GPSLNAVData(state.raw_data; IODC)
        end

        state = can_decode_word(state, buffer, 4) do word4, state
            # True: LNAV Datastream on PCode commanded OFF
            L2_P_data_flag = get_bit(word4, 30, 1)
            GPSLNAVData(state.raw_data; L2_P_data_flag)
        end

        state = can_decode_word(state, buffer, 7) do word7, state
            # group time differential
            T_GD = get_twos_complement_num(word7, 30, 17, 8) * 2.0^-31
            GPSLNAVData(state.raw_data; T_GD)
        end

        state = can_decode_word(state, buffer, 8) do word8, state
            # Clock data reference
            t_oc = get_bits(word8, 30, 9, 16) << 4
            GPSLNAVData(state.raw_data; t_oc)
        end

        state = can_decode_word(state, buffer, 9) do word9, state
            # clock correction parameter a_f2
            a_f2 = get_twos_complement_num(word9, 30, 1, 8) * 2.0^-55
            # clock correction parameter a_f1
            a_f1 = get_twos_complement_num(word9, 30, 9, 16) * 2.0^-43
            GPSLNAVData(state.raw_data; a_f2, a_f1)
        end

        state = can_decode_word(state, buffer, 10) do word10, state
            # Clock data reference
            a_f0 = get_twos_complement_num(word10, 30, 1, 22) * 2.0^-31
            GPSLNAVData(state.raw_data; a_f0)
        end
    elseif subframe_id == 2
        state = can_decode_word(state, buffer, 3) do word3, state
            # Issue of ephemeris data
            IODE_subframe2 = Int64(get_bits(word3, 30, 1, 8))
            C_rs = get_twos_complement_num(word3, 30, 9, 16) / 1 << 5
            GPSLNAVData(state.raw_data; IODE_subframe2, C_rs)
        end

        state = can_decode_word(state, buffer, 4) do word4, state
            # Mean motion difference from computed value
            Δn = get_twos_complement_num(word4, 30, 1, 16) * GNSS_PI * 2.0^-43
            GPSLNAVData(state.raw_data; Δn)
        end

        state = can_decode_two_words(state, buffer, 4, 5) do word4, word5, state
            # Mean anomaly at reference time
            combined_word =
                UInt(get_bits(word4, 30, 17, 8) << 24 + get_bits(word5, 30, 1, 24))
            M_0 = get_twos_complement_num(combined_word, 32, 1, 32) * GNSS_PI * 2.0^-31
            GPSLNAVData(state.raw_data; M_0)
        end

        state = can_decode_word(state, buffer, 6) do word6, state
            # Amplitude of the Cosine Harmonic Correction Term to the Argument Latitude
            C_uc = get_twos_complement_num(word6, 30, 1, 16) / 1 << 29
            GPSLNAVData(state.raw_data; C_uc)
        end

        state = can_decode_two_words(state, buffer, 6, 7) do word6, word7, state
            # Eccentricity
            e = (get_bits(word6, 30, 17, 8) << 24 + get_bits(word7, 30, 1, 24)) * 2.0^-33
            GPSLNAVData(state.raw_data; e)
        end

        state = can_decode_word(state, buffer, 8) do word8, state
            # Amplitude of the Sine Harmonic Correction Term to the Argument of Latitude
            C_us = get_twos_complement_num(word8, 30, 1, 16) / 1 << 29
            GPSLNAVData(state.raw_data; C_us)
        end

        state = can_decode_two_words(state, buffer, 8, 9) do word8, word9, state
            # Square Root of Semi-Major Axis
            sqrt_A =
                (get_bits(word8, 30, 17, 8) << 24 + get_bits(word9, 30, 1, 24)) / 1 << 19
            GPSLNAVData(state.raw_data; sqrt_A)
        end

        state = can_decode_word(state, buffer, 10) do word10, state
            # Reference Time ephemeris
            t_oe = get_bits(word10, 30, 1, 16) << 4
            fit_interval = get_bit(word10, 30, 17)
            # Five-bit unsigned count with LSB 900 s, 0-31 (IS-GPS-200N 20.3.3.4); 11111
            # is 27900 s (20.3.3.4.4). The raw count is not the value.
            AODO = Int64(get_bits(word10, 30, 18, 5)) * 900
            GPSLNAVData(state.raw_data; t_oe, fit_interval, AODO)
        end
    elseif subframe_id == 3
        state = can_decode_word(state, buffer, 3) do word3, state
            # Amplitude of the Cosine Harmonic Correction to Angle of Inclination
            C_ic = get_twos_complement_num(word3, 30, 1, 16) / 1 << 29
            GPSLNAVData(state.raw_data; C_ic)
        end

        state = can_decode_two_words(state, buffer, 3, 4) do word3, word4, state
            # Longitude of Ascending Node of Orbit Plane at Weekly Epoch
            combined_word =
                UInt(get_bits(word3, 30, 17, 8) << 24 + get_bits(word4, 30, 1, 24))
            Ω_0 = get_twos_complement_num(combined_word, 32, 1, 32) * GNSS_PI * 2.0^-31
            GPSLNAVData(state.raw_data; Ω_0)
        end

        state = can_decode_word(state, buffer, 5) do word5, state
            # Amplitude of the sine harmonic correction term to angle of Inclination
            C_is = get_twos_complement_num(word5, 30, 1, 16) / 1 << 29
            GPSLNAVData(state.raw_data; C_is)
        end

        state = can_decode_two_words(state, buffer, 5, 6) do word5, word6, state
            # inclination Angle at reference time
            combined_word =
                UInt(get_bits(word5, 30, 17, 8) << 24 + get_bits(word6, 30, 1, 24))
            i_0 = get_twos_complement_num(combined_word, 32, 1, 32) * GNSS_PI * 2.0^-31
            GPSLNAVData(state.raw_data; i_0)
        end

        state = can_decode_word(state, buffer, 7) do word7, state
            # Amplitude of the cosine harmonic correction term to orbit Radius
            C_rc = get_twos_complement_num(word7, 30, 1, 16) / 1 << 5
            GPSLNAVData(state.raw_data; C_rc)
        end

        state = can_decode_two_words(state, buffer, 7, 8) do word7, word8, state
            # Argument of Perigee
            combined_word =
                UInt(get_bits(word7, 30, 17, 8) << 24 + get_bits(word8, 30, 1, 24))
            ω = get_twos_complement_num(combined_word, 32, 1, 32) * GNSS_PI * 2.0^-31
            GPSLNAVData(state.raw_data; ω)
        end

        state = can_decode_word(state, buffer, 9) do word9, state
            # Rate of right ascension
            Ω_dot = get_twos_complement_num(word9, 30, 1, 24) * GNSS_PI * 2.0^-43
            GPSLNAVData(state.raw_data; Ω_dot)
        end

        state = can_decode_word(state, buffer, 10) do word10, state
            # Issue of Ephemeris Data
            IODE_subframe3 = Int64(get_bits(word10, 30, 1, 8))
            # Rate of Inclination Angle
            IDOT = get_twos_complement_num(word10, 30, 9, 14) * GNSS_PI * 2.0^-43
            GPSLNAVData(state.raw_data; IODE_subframe3, IDOT)
        end
    elseif subframe_id == 4
        # Page ID (SV ID) is word 3 bits 3-8. The closure's local must not share a name
        # with `sv_page_id` below: a captured, reassigned variable is boxed as `Any`,
        # which `juliac --trim` rejects.
        state = can_decode_word(state, buffer, 3) do word3, state
            page_id = get_bits(word3, 30, 3, 6)
            GPSLNAVData(state.raw_data; last_subframe_id = 4 + page_id * 100) # encode page in subframe_id temporarily
        end
        sv_page_id = (state.raw_data.last_subframe_id - 4) ÷ 100
        state = GNSSDecoderState(
            state;
            raw_data = GPSLNAVData(state.raw_data; last_subframe_id = 4),
        )

        if sv_page_id == 56 # Page 18: Ionospheric and UTC data
            state = decode_subframe4_page18(state, buffer)
        elseif sv_page_id == 63 # Page 25: A-S flags and SV health
            state = decode_subframe4_page25(state, buffer)
        elseif sv_page_id in 25:32 # Pages 2-5, 7-10: Almanac for SV 25-32
            state = decode_almanac_page(state, buffer, sv_page_id)
        end
    elseif subframe_id == 5
        # SV ID is word 3 bits 3-8 (named apart from `sv_id`, as above)
        state = can_decode_word(state, buffer, 3) do word3, state
            word3_sv_id = get_bits(word3, 30, 3, 6)
            GPSLNAVData(state.raw_data; last_subframe_id = 5 + word3_sv_id * 100) # encode SV ID temporarily
        end
        sv_id = (state.raw_data.last_subframe_id - 5) ÷ 100
        state = GNSSDecoderState(
            state;
            raw_data = GPSLNAVData(state.raw_data; last_subframe_id = 5),
        )

        if sv_id == 51 # Page 25: SV health and almanac reference
            state = decode_subframe5_page25(state, buffer)
        elseif sv_id in 1:24 # Pages 1-24: Almanac for SV 1-24
            state = decode_almanac_page(state, buffer, sv_id)
        end
    end

    return state
end

function decode_subframe4_page18(state::GNSSDecoderState{<:GPSLNAVData}, buffer)
    # Page 18 contains ionospheric parameters and UTC parameters
    # Word 3: bits 9-16 = α0, bits 17-24 = α1
    # Word 4: bits 1-8 = α2, bits 9-16 = α3, bits 17-24 = β0
    # Word 5: bits 1-8 = β1, bits 9-16 = β2, bits 17-24 = β3
    # Word 6: bits 1-24 = A1 (24 bits)
    # Word 7: bits 1-24 = A0 MSBs (24 bits)
    # Word 8: bits 1-8 = A0 LSBs (8 bits), bits 9-16 = tot, bits 17-24 = WNt
    # Word 9: bits 1-8 = ΔtLS, bits 9-16 = WNLSF, bits 17-24 = DN
    # Word 10: bits 1-8 = ΔtLSF

    state = can_decode_word(state, buffer, 3) do word3, state
        α_0 = get_twos_complement_num(word3, 30, 9, 8) / 1 << 30
        α_1 = get_twos_complement_num(word3, 30, 17, 8) / 1 << 27
        GPSLNAVData(state.raw_data; α_0, α_1)
    end

    state = can_decode_word(state, buffer, 4) do word4, state
        α_2 = get_twos_complement_num(word4, 30, 1, 8) / 1 << 24
        α_3 = get_twos_complement_num(word4, 30, 9, 8) / 1 << 24
        β_0 = get_twos_complement_num(word4, 30, 17, 8) * (1 << 11)
        GPSLNAVData(state.raw_data; α_2, α_3, β_0)
    end

    state = can_decode_word(state, buffer, 5) do word5, state
        β_1 = get_twos_complement_num(word5, 30, 1, 8) * (1 << 14)
        β_2 = get_twos_complement_num(word5, 30, 9, 8) * (1 << 16)
        β_3 = get_twos_complement_num(word5, 30, 17, 8) * (1 << 16)
        GPSLNAVData(state.raw_data; β_1, β_2, β_3)
    end

    state = can_decode_word(state, buffer, 6) do word6, state
        A_1 = get_twos_complement_num(word6, 30, 1, 24) * 2.0^-50
        GPSLNAVData(state.raw_data; A_1)
    end

    state = can_decode_two_words(state, buffer, 7, 8) do word7, word8, state
        # A0 is 32 bits: 24 MSBs in word 7, 8 LSBs in word 8
        combined_word = UInt(get_bits(word7, 30, 1, 24) << 8 + get_bits(word8, 30, 1, 8))
        A_0 = get_twos_complement_num(combined_word, 32, 1, 32) / 1 << 30
        GPSLNAVData(state.raw_data; A_0)
    end

    state = can_decode_word(state, buffer, 8) do word8, state
        t_ot = get_bits(word8, 30, 9, 8) << 12
        WN_t = get_bits(word8, 30, 17, 8)
        GPSLNAVData(state.raw_data; t_ot, WN_t)
    end

    state = can_decode_word(state, buffer, 9) do word9, state
        Δt_LS = get_twos_complement_num(word9, 30, 1, 8)
        WN_LSF = get_bits(word9, 30, 9, 8)
        DN = get_bits(word9, 30, 17, 8)
        GPSLNAVData(state.raw_data; Δt_LS, WN_LSF, DN)
    end

    state = can_decode_word(state, buffer, 10) do word10, state
        Δt_LSF = get_twos_complement_num(word10, 30, 1, 8)
        GPSLNAVData(state.raw_data; Δt_LSF)
    end

    return state
end

function decode_subframe4_page25(state::GNSSDecoderState{<:GPSLNAVData}, buffer)
    # Page 25 contains A-S flags and SV configurations for 32 SVs
    # and SV health for SV 25-32
    # Word 3: bits 9-24 = 4 SVs config (4 bits each)
    # Words 4-7: 24 MSBs = 6 SVs config each (4 bits each)
    # Word 8: bits 1-16 = 4 SVs config, bits 19-24 = SV25 health (6 bits)
    # Word 9: bits 1-24 = SV26-29 health (6 bits each)
    # Word 10: bits 1-18 = SV30-32 health (6 bits each)

    # Decode SV configurations (32 x 4-bit values) and SV 25-32 health into the
    # preallocated tables, overwriting what an earlier page 25 left there.
    storage = state.cache.storage.raw
    sv_config = writable_container(state.raw_data.sv_config, storage.sv_config)
    sv_health_sf4_25 =
        writable_container(state.raw_data.sv_health_sf4_25, storage.sv_health_sf4_25)

    state = can_decode_word(state, buffer, 3) do word3, state
        for i = 1:4
            sv_config[i] = get_bits(word3, 30, 9 + (i - 1) * 4, 4)
        end
        GPSLNAVData(state.raw_data; sv_config)
    end

    state = can_decode_word(state, buffer, 4) do word4, state
        for i = 1:6
            sv_config[4+i] = get_bits(word4, 30, 1 + (i - 1) * 4, 4)
        end
        GPSLNAVData(state.raw_data; sv_config)
    end

    state = can_decode_word(state, buffer, 5) do word5, state
        for i = 1:6
            sv_config[10+i] = get_bits(word5, 30, 1 + (i - 1) * 4, 4)
        end
        GPSLNAVData(state.raw_data; sv_config)
    end

    state = can_decode_word(state, buffer, 6) do word6, state
        for i = 1:6
            sv_config[16+i] = get_bits(word6, 30, 1 + (i - 1) * 4, 4)
        end
        GPSLNAVData(state.raw_data; sv_config)
    end

    state = can_decode_word(state, buffer, 7) do word7, state
        for i = 1:6
            sv_config[22+i] = get_bits(word7, 30, 1 + (i - 1) * 4, 4)
        end
        GPSLNAVData(state.raw_data; sv_config)
    end

    state = can_decode_word(state, buffer, 8) do word8, state
        for i = 1:4
            sv_config[28+i] = get_bits(word8, 30, 1 + (i - 1) * 4, 4)
        end
        # SV 25 health (6 bits) at bits 19-24
        sv_health_sf4_25[1] = Int64(get_bits(word8, 30, 19, 6))
        GPSLNAVData(state.raw_data; sv_config, sv_health_sf4_25)
    end

    state = can_decode_word(state, buffer, 9) do word9, state
        for i = 1:4
            sv_health_sf4_25[1+i] = Int64(get_bits(word9, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf4_25)
    end

    state = can_decode_word(state, buffer, 10) do word10, state
        for i = 1:3
            sv_health_sf4_25[5+i] = Int64(get_bits(word10, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf4_25)
    end

    return state
end

function decode_subframe5_page25(state::GNSSDecoderState{<:GPSLNAVData}, buffer)
    # Page 25 contains SV health for SV 1-24 and almanac reference time/week
    # Word 3: bits 9-16 = toa, bits 17-24 = WNa
    # Word 4: bits 1-24 = SV1-4 health (6 bits each)
    # Word 5-8: bits 1-24 = SV health (6 bits each, 4 SVs per word)
    # Word 9: bits 1-24 = SV21-24 health (6 bits each)

    state = can_decode_word(state, buffer, 3) do word3, state
        t_oa = get_bits(word3, 30, 9, 8) << 12
        WN_a = get_bits(word3, 30, 17, 8)
        GPSLNAVData(state.raw_data; t_oa, WN_a)
    end

    sv_health_sf5_25 = writable_container(
        state.raw_data.sv_health_sf5_25,
        state.cache.storage.raw.sv_health_sf5_25,
    )

    state = can_decode_word(state, buffer, 4) do word4, state
        for i = 1:4
            sv_health_sf5_25[i] = Int64(get_bits(word4, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf5_25)
    end

    state = can_decode_word(state, buffer, 5) do word5, state
        for i = 1:4
            sv_health_sf5_25[4+i] = Int64(get_bits(word5, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf5_25)
    end

    state = can_decode_word(state, buffer, 6) do word6, state
        for i = 1:4
            sv_health_sf5_25[8+i] = Int64(get_bits(word6, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf5_25)
    end

    state = can_decode_word(state, buffer, 7) do word7, state
        for i = 1:4
            sv_health_sf5_25[12+i] = Int64(get_bits(word7, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf5_25)
    end

    state = can_decode_word(state, buffer, 8) do word8, state
        for i = 1:4
            sv_health_sf5_25[16+i] = Int64(get_bits(word8, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf5_25)
    end

    state = can_decode_word(state, buffer, 9) do word9, state
        for i = 1:4
            sv_health_sf5_25[20+i] = Int64(get_bits(word9, 30, 1 + (i - 1) * 6, 6))
        end
        GPSLNAVData(state.raw_data; sv_health_sf5_25)
    end

    return state
end

function decode_almanac_page(state::GNSSDecoderState{<:GPSLNAVData}, buffer, sv_id::Int)
    # Almanac pages (subframe 4 pages 2-5, 7-10 for SV 25-32;
    #                subframe 5 pages 1-24 for SV 1-24)
    # Word 3: bits 9-24 = e (16 bits)
    # Word 4: bits 1-8 = toa, bits 9-24 = δ_i (16 bits)
    # Word 5: bits 1-16 = Ω_dot, bits 17-24 = SV health (8 bits)
    # Word 6: bits 1-24 = √A (24 bits)
    # Word 7: bits 1-24 = Ω0 (24 bits)
    # Word 8: bits 1-24 = ω (24 bits)
    # Word 9: bits 1-24 = M0 (24 bits)
    # Word 10: bits 1-8 = af0 MSBs (8 bits), bits 9-19 = af1 (11 bits),
    #          bits 20-22 = af0 LSBs (3 bits)

    if sv_id == 0
        # Dummy SV, skip decoding
        return state
    end

    word3 = get_word(buffer, state, 3)
    word4 = get_word(buffer, state, 4)
    word5 = get_word(buffer, state, 5)
    word6 = get_word(buffer, state, 6)
    word7 = get_word(buffer, state, 7)
    word8 = get_word(buffer, state, 8)
    word9 = get_word(buffer, state, 9)
    word10 = get_word(buffer, state, 10)

    # Check parity for all words
    prev_word2 = get_word(buffer, state, 2)
    prev_word3 = get_word(buffer, state, 3)
    prev_word4 = get_word(buffer, state, 4)
    prev_word5 = get_word(buffer, state, 5)
    prev_word6 = get_word(buffer, state, 6)
    prev_word7 = get_word(buffer, state, 7)
    prev_word8 = get_word(buffer, state, 8)
    prev_word9 = get_word(buffer, state, 9)

    parity_ok =
        check_gpsl1_parity(
            word3,
            get_bit(prev_word2, 30, 29),
            get_bit(prev_word2, 30, 30),
        ) &&
        check_gpsl1_parity(
            word4,
            get_bit(prev_word3, 30, 29),
            get_bit(prev_word3, 30, 30),
        ) &&
        check_gpsl1_parity(
            word5,
            get_bit(prev_word4, 30, 29),
            get_bit(prev_word4, 30, 30),
        ) &&
        check_gpsl1_parity(
            word6,
            get_bit(prev_word5, 30, 29),
            get_bit(prev_word5, 30, 30),
        ) &&
        check_gpsl1_parity(
            word7,
            get_bit(prev_word6, 30, 29),
            get_bit(prev_word6, 30, 30),
        ) &&
        check_gpsl1_parity(
            word8,
            get_bit(prev_word7, 30, 29),
            get_bit(prev_word7, 30, 30),
        ) &&
        check_gpsl1_parity(
            word9,
            get_bit(prev_word8, 30, 29),
            get_bit(prev_word8, 30, 30),
        ) &&
        check_gpsl1_parity(word10, get_bit(prev_word9, 30, 29), get_bit(prev_word9, 30, 30))

    if !parity_ok
        return state
    end

    # Complement per the previous word's bit 30
    word3_comp = get_bit(prev_word2, 30, 30) ? ~word3 : word3
    word4_comp = get_bit(prev_word3, 30, 30) ? ~word4 : word4
    word5_comp = get_bit(prev_word4, 30, 30) ? ~word5 : word5
    word6_comp = get_bit(prev_word5, 30, 30) ? ~word6 : word6
    word7_comp = get_bit(prev_word6, 30, 30) ? ~word7 : word7
    word8_comp = get_bit(prev_word7, 30, 30) ? ~word8 : word8
    word9_comp = get_bit(prev_word8, 30, 30) ? ~word9 : word9
    word10_comp = get_bit(prev_word9, 30, 30) ? ~word10 : word10

    # Decode almanac parameters
    alm_e = get_bits(word3_comp, 30, 9, 16) / 1 << 21
    alm_toa = Int(get_bits(word4_comp, 30, 1, 8) << 12)
    alm_δi = get_twos_complement_num(word4_comp, 30, 9, 16) * GNSS_PI / 1 << 19
    alm_Ω_dot = get_twos_complement_num(word5_comp, 30, 1, 16) * GNSS_PI * 2.0^-38
    alm_sv_health = Int64(get_bits(word5_comp, 30, 17, 8))
    alm_sqrt_A = get_bits(word6_comp, 30, 1, 24) / 1 << 11
    alm_Ω_0 = get_twos_complement_num(word7_comp, 30, 1, 24) * GNSS_PI / 1 << 23
    alm_ω = get_twos_complement_num(word8_comp, 30, 1, 24) * GNSS_PI / 1 << 23
    alm_M_0 = get_twos_complement_num(word9_comp, 30, 1, 24) * GNSS_PI / 1 << 23

    # af0: 8 MSBs at bits 1-8, 3 LSBs at bits 20-22 = 11 bits total
    af0_msbs = get_bits(word10_comp, 30, 1, 8)
    af0_lsbs = get_bits(word10_comp, 30, 20, 3)
    af0_combined = UInt(af0_msbs << 3 + af0_lsbs)
    alm_af0 = get_twos_complement_num(af0_combined, 11, 1, 11) / 1 << 20
    alm_af1 = get_twos_complement_num(word10_comp, 30, 9, 11) * 2.0^-38

    # Store almanac data for this SV
    almanac_entry = GPSL1CAAlmanac(;
        e = alm_e,
        t_oa = alm_toa,
        δ_i = alm_δi,
        Ω_dot = alm_Ω_dot,
        sv_health = alm_sv_health,
        sqrt_A = alm_sqrt_A,
        Ω_0 = alm_Ω_0,
        ω = alm_ω,
        M_0 = alm_M_0,
        a_f0 = alm_af0,
        a_f1 = alm_af1,
    )

    # Overwrites this SV's slot of the preallocated almanac store in place.
    almanacs = writable_container(state.raw_data.almanacs, state.cache.storage.raw.almanacs)
    set!(almanacs, sv_id, almanac_entry)
    state = GNSSDecoderState(state; raw_data = GPSLNAVData(state.raw_data; almanacs))

    return state
end

# `expected_TOW` is the TOW the validated `data` predicts for `new_data`
# (`predicted_TOW`), or `nothing` if it predicts none. Without it any TOW that
# moves forward counts as the same broadcast, so a wrong one would take over the
# votes of the entry it is compared with; the forward test stays on top for the
# week number, which a wrapped TOW must have advanced.
#
# When a confirmed candidate replaced the reference behind data that nothing
# vouched for (`is_TOW_ordered = false`, see `predicted_TOW`), the TOWs the
# entries carry may come from the abandoned timeline: a wrong TOW promoted
# right after a reset. An honest TOW can lie behind those, so only the week
# number is still required not to go back; otherwise the honest data could
# only win by out-voting the wrong entry, one subframe at a time.
function compare_data(
    data::GPSLNAVData,
    new_data::GPSLNAVData,
    expected_TOW = nothing,
    is_TOW_ordered = true,
)
    data.IODC == new_data.IODC && # IODE_subframe2 and IODE_subframe3 is already checked for in validate_data
        (isnothing(expected_TOW) || new_data.TOW == expected_TOW) &&
        (
            !is_TOW_ordered && data.WN <= new_data.WN ||
            data.TOW == new_data.TOW ||
            (data.TOW > new_data.TOW && data.WN < new_data.WN) ||
            (data.TOW < new_data.TOW && data.WN >= new_data.WN)
        ) &&
        data.T_GD == new_data.T_GD &&
        data.t_oc == new_data.t_oc &&
        data.a_f0 == new_data.a_f0 &&
        data.a_f1 == new_data.a_f1 &&
        data.a_f2 == new_data.a_f2 &&
        data.C_rs == new_data.C_rs &&
        data.Δn == new_data.Δn &&
        data.M_0 == new_data.M_0 &&
        data.C_uc == new_data.C_uc &&
        data.e == new_data.e &&
        data.C_us == new_data.C_us &&
        data.sqrt_A == new_data.sqrt_A &&
        data.t_oe == new_data.t_oe &&
        data.fit_interval == new_data.fit_interval &&
        data.AODO == new_data.AODO &&
        data.C_ic == new_data.C_ic &&
        data.Ω_0 == new_data.Ω_0 &&
        data.C_is == new_data.C_is &&
        data.i_0 == new_data.i_0 &&
        data.C_rc == new_data.C_rc &&
        data.ω == new_data.ω &&
        data.Ω_dot == new_data.Ω_dot &&
        data.IDOT == new_data.IDOT
end

# The TOW the validated `data` predicts for the subframe that just synced
# (`nothing` if it predicts none), and whether the vote entries' TOWs still
# order the broadcast (see `compare_data`). The counter is re-anchored to
# `preamble_length` at every promotion, so once `data` is validated it counts
# the symbols since the subframe `data.TOW` stamps, and the TOW can only have
# advanced by 6 s per 300 of them. Off that grid no subframe can start, so no
# TOW matches the -1 returned there.
#
# Once the TOW reference has been replaced by a confirmed candidate
# (`read_how_word`), the counter may have left the grid: after a symbol slip,
# say, which the next promotion re-anchors. The prediction then rounds the
# elapsed symbols to whole subframes, which the honest TOW still meets after a
# slip of a few symbols, while a wrong pair of HOWs that happen to agree does
# not, and cannot take over the votes of the established data.
#
# There is no prediction before the first promotion and after a reset (no
# counter), nor while the `data` promoted from the first HOW after a reset is
# not vouched for yet: should a replacement come then, it was that single HOW
# which was wrong, and the replacement wins regardless of the TOW order.
function predicted_TOW(state)
    TOW = state.data.TOW
    num_bits = state.num_bits_since_time_reference
    (isnothing(TOW) || isnothing(num_bits)) && return nothing, true
    state.cache.tow_screen.data_tow_is_vouched || return nothing, false
    elapsed = num_bits - state.constants.preamble_length
    subframes = if state.cache.tow_screen.tow_reference_is_replaced
        fld(elapsed + LNAV_SYMBOLS_PER_SUBFRAME ÷ 2, LNAV_SYMBOLS_PER_SUBFRAME)
    else
        (elapsed >= 0 && elapsed % LNAV_SYMBOLS_PER_SUBFRAME == 0) || return -1, true
        elapsed ÷ LNAV_SYMBOLS_PER_SUBFRAME
    end
    return mod(TOW + 6 * subframes, SECONDS_PER_WEEK), true
end

# Promote `raw_data` to validated `data`, re-anchoring the time-reference counter to
# the current subframe (`preamble_length` symbols past its boundary). The TOW
# anchor must be rebased into the same counting frame: promotion only happens
# with a TOW decoded in this very subframe (`validate_data` enforces that via
# `is_TOW_from_this_subframe`), so the anchor being rebased equals the counter
# being replaced. `data.TOW` then predicts the reference again.
#
# `data` gets its own copy of every container (`publish_data`), so later subframes
# written into `raw_data`'s containers do not leak into `data` before being voted on.
function promote_data(state)
    screen = state.cache.tow_screen
    promoted = GPSLNAVData(
        state.raw_data;
        num_bits_since_time_reference_at_last_TOW = state.constants.preamble_length,
    )
    GNSSDecoderState(
        state;
        raw_data = promoted,
        data = publish_data(state.cache.storage, promoted),
        cache = GPSL1CACache(
            state.cache;
            tow_screen = GPSL1CATOWScreen(
                screen;
                tow_reference_is_replaced = false,
                data_tow_is_vouched = screen.tow_is_vouched,
            ),
        ),
        num_bits_since_time_reference = state.constants.preamble_length,
    )
end

# The voting tally `state.cache.old_data` is overwritten in place throughout.
function confirm_data(state, max_vote = 20)
    old_data = state.cache.old_data
    expected_TOW, is_TOW_ordered = predicted_TOW(state)

    # Any entry with the same IODC?
    has_same_iodc = any(e.data.IODC == state.raw_data.IODC for e in old_data)

    # Find matching entry (same IODC and same data). An explicit loop rather
    # than a `findfirst` closure, which would capture the optional
    # `expected_TOW`.
    matching_idx = nothing
    for (i, entry) in enumerate(old_data)
        if entry.data.IODC == state.raw_data.IODC &&
           compare_data(entry.data, state.raw_data, expected_TOW, is_TOW_ordered)
            matching_idx = i
            break
        end
    end

    # The non-promoting branches clear `raw_data` for the next vote round, but
    # must carry the TOW reference across the clear: wiping it would leave the
    # next HOW without a reference to be screened against (see `read_how_word`).
    TOW = state.raw_data.TOW
    anchor = state.raw_data.num_bits_since_time_reference_at_last_TOW
    # split: a Union keyword value takes the allocating kw path on Julia 1.10
    cleared = @split_nothing (TOW, anchor) GPSLNAVData(;
        TOW,
        num_bits_since_time_reference_at_last_TOW = anchor,
    )

    if isnothing(matching_idx)
        if !has_same_iodc && state.data == GPSLNAVData()
            # New IODC and no data yet - add to cache and use data
            replace_vote_candidates!(old_data, VotedGPSLNAVData(0, state.raw_data))
            return promote_data(state)
        end
        # Same IODC with differing data, a new IODC while data is already in
        # use, or a TOW `data` does not predict - add as new entry, don't use
        # data yet
        push_vote_candidate!(
            old_data,
            VotedGPSLNAVData(0, state.raw_data),
            GPSL1CA_MAX_VOTE_CANDIDATES,
        )
        return GNSSDecoderState(state; raw_data = cleared)
    end

    # Upvote the match
    curr_score = old_data[matching_idx].vote
    new_vote = increment_voting(curr_score, max_vote)

    # Best score among entries with same IODC
    best_score = 0
    for entry in old_data
        if entry.data.IODC == state.raw_data.IODC
            best_score = max(best_score, entry.vote)
        end
    end

    if best_score > curr_score
        # Another entry leads: reject
        old_data[matching_idx] = VotedGPSLNAVData(new_vote, state.raw_data)
        return GNSSDecoderState(state; raw_data = cleared)
    end

    # Best (or tied) score: publish
    if new_vote == max_vote && length(old_data) > 1
        # Max votes: keep only this entry
        replace_vote_candidates!(old_data, VotedGPSLNAVData(new_vote, state.raw_data))
    else
        old_data[matching_idx] = VotedGPSLNAVData(new_vote, state.raw_data)
    end

    promote_data(state)
end

function validate_data(state::GNSSDecoderState{<:GPSLNAVData})
    # Promotion re-anchors the time-reference counter to this subframe, so it may only
    # run for a TOW decoded from the subframe that just synced.
    is_TOW_from_this_subframe(state) || return state
    IODC = state.raw_data.IODC
    if has_positioning_messages(state.raw_data) &&
       IODC !== nothing &&
       IODC & 0xff == state.raw_data.IODE_subframe2 == state.raw_data.IODE_subframe3
        state = confirm_data(state)
    end
    return state
end

"""
$(TYPEDSIGNATURES)

Check if the GPS satellite is healthy and usable for positioning.

Healthy only if the 6-bit `sv_health` field of subframe 1 is zero (`"000000"`).

!!! warning

    Requires subframe 1 to be decoded; check that `state.data.sv_health` is not
    `nothing` before relying on this result.

# Arguments

  - `state::GNSSDecoderState{<:GPSLNAVData}`: GPS L1 decoder state with decoded data

# Returns

  - `Bool`: `true` if satellite health status indicates normal operation

# Example

```julia
state = GPSL1CADecoderState(1)
state = decode!(state, bits, num_bits)
if is_sat_healthy(state)
    # Safe to use for positioning
end
```

# See Also

  - [`GPSL1CADecoderState`](@ref): Create decoder state
  - [`decode!`](@ref): Decode navigation data
"""
function is_sat_healthy(state::GNSSDecoderState{<:GPSLNAVData})
    state.data.sv_health == 0
end
