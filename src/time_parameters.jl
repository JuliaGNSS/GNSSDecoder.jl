# Broadcast time parameters (UTC polynomial, leap seconds, inter-system offsets) with
# every truncated reference week lifted onto the decoder's own week count, so consumers
# need not know the ICD field widths. The conversions themselves (UTC from system time,
# between systems) are the consumer's.

"""
$(TYPEDEF)

The broadcast offset of a system's time from UTC: the polynomial `A_0 + A_1·Δt + A_2·Δt²`
(s) at `Δt` seconds from its reference epoch `(WN_0, t_0)`, on top of the leap seconds of
[`LeapSecondParameters`](@ref). [`get_utc_parameters`](@ref) returns it. The fields are
named as in [`InterSystemTimeOffsetParameters`](@ref), the same polynomial toward another
system's time. The decoders' data containers spell the UTC epoch and the coefficients as
their ICD does: GPS `(WN_t, t_ot)` on LNAV and `(WN_ot, t_ot)` on CNAV and CNAV-2 with
`A_0`, `A_1`, `A_2`; Galileo `(WN_0t, t_0t)` with `A_0`, `A_1`; BeiDou B-CNAV
`(WN_ot, t_ot)` with `A_0UTC`, `A_1UTC`, `A_2UTC`.

`WN_0` is a full week number on the decoder's own count, not the truncated field the
message carries. `A_2` is broadcast by GPS CNAV and CNAV-2 and BeiDou B-CNAV, and is `0.0`
elsewhere. BeiDou D1/D2 broadcasts no reference epoch: `t_0` and `WN_0` are `nothing` and
the polynomial's argument is the BDT time of week itself (BDS-SIS-ICD-B1I-3.0 §5.2.4.18).

# Fields

$(TYPEDFIELDS)
"""
struct UTCParameters
    """
    Bias (s)
    """
    A_0::Float64
    """
    Drift (s/s)
    """
    A_1::Float64
    """
    Drift rate (s/s²); `0.0` where not broadcast
    """
    A_2::Float64
    """
    Reference time of week (s); `nothing` on BeiDou D1/D2
    """
    t_0::Union{Nothing,Int}
    """
    Reference week, on the decoder's own week count; `nothing` on BeiDou D1/D2
    """
    WN_0::Union{Nothing,Int}
end

"""
$(TYPEDEF)

The broadcast leap seconds of a system's time against UTC: the count now and after the
announced event, and the week and day at whose end the event takes effect.
[`get_leap_second_parameters`](@ref) returns it.

The counts are the system's own, accumulated since its epoch: 18 s on GPS and Galileo (since
2017) and 4 s on BeiDou, 14 fewer. `event_week` is a full week number on the decoder's own
count, and `event_day` counts the days of that week from 0 (Sunday) to 6 on every system, so
the event takes effect at `(event_day + 1) · 86400` s of `event_week`. The ICDs write the
fields `Δt_LS`, `Δt_LSF`, `WN_LSF` and `DN`, and count `DN` from 1 on GPS and Galileo and
from 0 on BeiDou.

# Fields

$(TYPEDFIELDS)
"""
struct LeapSecondParameters
    """
    Leap seconds before the event (s)
    """
    leap_seconds::Int
    """
    Leap seconds after the event (s)
    """
    leap_seconds_after_event::Int
    """
    Week the event falls in, on the decoder's own week count
    """
    event_week::Int
    """
    Day of that week at whose end the event takes effect, 0 (Sunday) to 6
    """
    event_day::Int
end

"""
    get_utc_parameters(state::GNSSDecoderState; approximate_year::Integer)
        -> Union{Nothing,UTCParameters}

The broadcast UTC parameters of the decoder's validated data, with the reference week
resolved, or `nothing` until they and the decoder's week are decoded.

Every message here truncates the reference week (the ICDs' `WN_t`, `WN_ot` or `WN_0t`):
GPS LNAV and Galileo to 8 bits, GPS CNAV, CNAV-2 and BeiDou B-CNAV to 13. It is lifted
to the week nearest the decoder's own [`get_broadcast_week`](@ref), so a reference epoch
a few days into the next week, while the decoded week still lags, lands in the next week
rather than a modulus of weeks back. `approximate_year` is passed on to
[`get_broadcast_week`](@ref), where it resolves the 1024-week rollover on GPS L1 C/A; it
is ignored elsewhere.

BeiDou D1/D2 reports its UTC set without a reference epoch (see [`UTCParameters`](@ref));
Galileo E6-B broadcasts none and answers `nothing`.
"""
function get_utc_parameters(state::GNSSDecoderState; approximate_year::Integer)
    data = state.data
    week = get_broadcast_week(data; approximate_year)
    isnothing(week) && return nothing
    utc_parameters(data, week)
end
get_utc_parameters(::GNSSDecoderState{<:GalileoE6BData}; approximate_year::Integer) =
    nothing

"""
    get_leap_second_parameters(state::GNSSDecoderState; approximate_year::Integer)
        -> Union{Nothing,LeapSecondParameters}

The broadcast leap seconds of the decoder's validated data, with the event's week resolved
and its day counted from 0, or `nothing` until they and the decoder's week are decoded.

The event's week, the ICDs' `WN_LSF`, is truncated (8 bits on GPS LNAV, Galileo and BeiDou
D1/D2; 13 on GPS CNAV, CNAV-2 and BeiDou B-CNAV) and lifted like the UTC reference week (see
[`get_utc_parameters`](@ref)). Galileo E6-B broadcasts none and answers `nothing`.
"""
function get_leap_second_parameters(state::GNSSDecoderState; approximate_year::Integer)
    data = state.data
    week = get_broadcast_week(data; approximate_year)
    isnothing(week) && return nothing
    leap_second_parameters(data, week)
end
get_leap_second_parameters(
    ::GNSSDecoderState{<:GalileoE6BData};
    approximate_year::Integer,
) = nothing

"""
    get_broadcast_inter_system_time_offset(state::GNSSDecoderState, target::TimeSystem,
        time_of_week) -> Union{Nothing,Float64}

The broadcast offset from this satellite's own time system to `target` (s), at
`time_of_week` (s) on the satellite's own scale, or `nothing` when this decoder has no such
offset.

`target` is a `GNSSSignals.TimeSystem`: `GPST()`, `GST()` or `BDT()`. The satellite's own
scale is `get_time_system(state)`; asking for it returns `nothing`, since the offset from a
scale to itself is not a broadcast quantity.

The offset `Δt` is **the broadcasting system's time minus the target system's**,
`t_own - t_target`, the direction every ICD here uses (Galileo OS SIS ICD §5.1.8;
IS-GPS-800/200 GGTO; BDS-SIS-ICD-B1C §7.13.2 Eq. 7-30). To convert a seconds-of-week
reading, *subtract* it and add the leap seconds between the scales, GNSSSignals'
`get_time_system_offset(get_time_system(state), target)` (see the note below):
`t_target = t_own - Δt + leap_seconds`.

It is the broadcast polynomial

```julia
Δτ = time_of_week - t_0 + 604800 * (WN - WN_0)
Δt = A_0 + A_1 * Δτ + A_2 * Δτ^2
```

evaluated against the decoder's own week number `WN`. The reference week `WN_0` is sent
truncated, not always to the width of `WN` (Galileo's `WN_0G` is 6 bits against a 12-bit
`WN`), so it is lifted into the decoder's week numbering first and the caller needs only the
time of week. `WN` is the decoded one, so right after a week crossover, until the message
carrying it is decoded again, it can still be the previous week's. Galileo's GGTO has no
quadratic term. BeiDou D1/D2's two-term offsets carry no reference epoch: their argument is
the time of week itself (BDS-SIS-ICD-B1I-3.0 §5.2.4.19, `Δt_GPS = A_0GPS + A_1GPS · t_E`).

!!! note "The steering residual alone"

    Two systems differ by the leap seconds between them plus a broadcast steering residual;
    only the residual is on the air. The bias coefficient is 16 bits at 2⁻³⁵ s (±0.95 µs),
    or on BeiDou D1/D2 14 bits at 0.1 ns (±0.82 µs), so it cannot express a whole-second
    offset: real BeiDou satellites broadcast tens of nanoseconds against a BDT-to-GPST
    offset of 14 seconds. IS-GPS-800J §3.5.4.2.1.1 states the split: the GGTO parameters
    provide the offset "modulo one second", and "users must also apply any integer seconds
    difference between the systems using definitions of each system time scale".

    `Δt` is evaluated from the coefficients as broadcast (as RINEX navigation files and
    other receivers report them), so it is the steering residual alone. Each of these
    scales is a fixed offset from TAI, set to TAI − UTC when defined and never adjusted
    (19 s for GPST, which GST adopted, and 33 s for BDT), so two of them differ by the leap
    seconds UTC gained in between: zero between GPST and GST, +14 s from BDT toward either
    (a BDT reading is 14 s *behind*). A conversion only ever tried on Galileo never notices
    them missing.

!!! warning "Seconds of week, not week numbers"

    This converts a time *of week*, not which week. The scales do not share a week origin
    (BDT week 0 begins 14 s into GPS week 1356), so a full `(WN, TOW)` conversion goes
    through TAI, which carries the leap seconds, epoch offset and week over in one step:

    ```julia
    epoch = get_week_start_epoch(BDT(), WN_bdt) + t_bdt - Δt  # a GNSSSignals.TAITime
    WN_gps, t_gps = get_week(GPST(), epoch), get_time_of_week(GPST(), epoch)
    ```

    GNSSSignals takes the whole weeks off in integer seconds, so the nanoseconds of `Δt`
    survive the round trip.

`nothing` does not distinguish the three ways a signal can lack an offset:

  - it broadcasts no inter-system offset at all (GPS L1 C/A, Galileo E6-B),
  - it has not decoded one yet,
  - it has one, but for a different system than `target`: the GPS, B2a and B2b messages
    carry a single offset set tagged with its system (the satellite's choice), Galileo's
    is GPS-only by definition, and BeiDou B1C keys a set per system.

The ICDs' "not available" sentinels are screened, so a returned offset is real: a
GPS `GGTO_ID` or BeiDou `GNSS_ID` of 0 means "no offset in this message" (IS-GPS-800
Table 6.2-7, BDS-SIS-ICD-B1C §7.13.1), and Galileo marks an absent GGTO with all four
fields all ones (§5.1.8, handled at decode by `galileo_ggto`).

[`get_inter_system_time_offset_parameters`](@ref) returns the polynomial itself, with its
reference week resolved, for a RINEX writer. The coefficients as broadcast stay on the
decoded data (`data.A_0G`, `data.A_0BGTO`, `data.A_0GGTO`, reference weeks `data.WN_0G`,
`data.WN_0BGTO`, `data.WN_GGTO`, ...). GLONASS offsets are decoded and published there too
but cannot be asked for here: `GNSSSignals` defines no GLONASS `TimeSystem`.

# Example

```julia
# Steer a BeiDou observable onto GPS time.
Δt = get_broadcast_inter_system_time_offset(state, GPST(), t_bdt)
if !isnothing(Δt)
    # The leap seconds between the scales are not broadcast: +14 s from BDT to GPST.
    t_gps = t_bdt - Δt + get_time_system_offset(BDT(), GPST())
end
```

# See Also

  - [`get_broadcast_time_of_week`](@ref):
    the time of week the offset is evaluated at
  - [`get_broadcast_inter_system_time_offset_epoch`](@ref): the reference epoch it is
    evaluated from, to judge its age by
  - [`get_inter_system_time_offset_parameters`](@ref): the broadcast polynomial itself
"""
function get_broadcast_inter_system_time_offset(
    state::GNSSDecoderState,
    target::TimeSystem,
    time_of_week::Real,
)
    offset = inter_system_time_offset_parameters(state, target)
    isnothing(offset) && return nothing
    (; A_0, A_1, A_2, t_0, WN_0) = offset
    # A resolved `WN_0` implies a decoded `WN`: the record is only built with one.
    Δτ =
        isnothing(t_0) || isnothing(WN_0) ? Float64(time_of_week) :
        time_of_week - t_0 + SECONDS_PER_WEEK * (something(state.data.WN) - WN_0)
    return A_0 + A_1 * Δτ + A_2 * Δτ^2
end

"""
    get_broadcast_inter_system_time_offset_epoch(state::GNSSDecoderState,
        target::TimeSystem) -> Union{Nothing,TAITime}

The reference epoch of the broadcast offset to `target` that
[`get_broadcast_inter_system_time_offset`](@ref) evaluates: its reference week and time of
week, dated on TAI as GNSSSignals' `get_week_start_epoch` dates the satellite's own time
system. `nothing` when there is no such offset or it carries no reference epoch.

The polynomial is extrapolated from this epoch, and a decoder keeps an offset set until the
satellite broadcasts a newer one (BeiDou B1C keeps one per system, which a satellite may
stop refreshing). How old is too old is the caller's decision, and where several
satellites broadcast the same offset, the latest epoch names the newest set:

```julia
epoch = get_week_start_epoch(BDT(), WN_bdt) + t_bdt
reference = get_broadcast_inter_system_time_offset_epoch(state, GPST())
age = isnothing(reference) ? nothing : epoch - reference  # s
```

The same epoch as [`get_inter_system_time_offset_parameters`](@ref)' `(WN_0, t_0)`, but a
`TAITime` rather than the record, so a navigation solver reading it per satellite per epoch
stays allocation-free on Julia 1.10 too. BeiDou D1/D2 answers `nothing` even where it has an
offset: its two-term offsets carry no reference epoch.
"""
function get_broadcast_inter_system_time_offset_epoch(
    state::GNSSDecoderState,
    target::TimeSystem,
)
    offset = inter_system_time_offset_parameters(state, target)
    isnothing(offset) && return nothing
    (; t_0, WN_0) = offset
    (isnothing(t_0) || isnothing(WN_0)) && return nothing
    return GNSSSignals.get_week_start_epoch(get_time_system(state), WN_0) + t_0
end

"""
$(TYPEDEF)

One broadcast offset from the satellite's own time system to `target`: the polynomial
`A_0 + A_1·Δτ + A_2·Δτ²` (s) at `Δτ` seconds from its reference epoch `(WN_0, t_0)`, the
form [`get_broadcast_inter_system_time_offset`](@ref) evaluates.
[`get_inter_system_time_offset_parameters`](@ref) returns it.

It normalises the five forms the ICDs broadcast: Galileo's GGTO toward GPS time (OS SIS ICD
§5.1.8), GPS CNAV and CNAV-2's GGTO toward the system their `GGTO_ID` names
(IS-GPS-705/800), BeiDou B-CNAV's BGTO likewise (BDS-SIS-ICD-B1C-1.0 §7.13), and BeiDou
D1/D2's offsets toward GPS and Galileo time (BDS-SIS-ICD-B1I-3.0 §5.2.4.19). The
coefficients are the steering residual as broadcast, without the leap seconds between the
scales. `A_2` is `0.0` where only two terms are broadcast (Galileo, D1/D2).

`WN_0` is a full week number on the decoder's own count, not the truncated field the
message carries. BeiDou D1/D2 broadcasts no reference epoch: `t_0` and `WN_0` are
`nothing` and the polynomial's argument is the BDT time of week itself.

[`get_broadcast_inter_system_time_offset_epoch`](@ref) dates the reference epoch on TAI, to
judge the offset's age by.

# Fields

$(TYPEDFIELDS)
"""
struct InterSystemTimeOffsetParameters{T<:TimeSystem}
    """
    Time scale the offset is *to*; the satellite's own scale is `get_time_system(state)`
    """
    target::T
    """
    Bias (s)
    """
    A_0::Float64
    """
    Drift (s/s)
    """
    A_1::Float64
    """
    Drift rate (s/s²); `0.0` where not broadcast
    """
    A_2::Float64
    """
    Reference time of week (s); `nothing` on BeiDou D1/D2
    """
    t_0::Union{Nothing,Int}
    """
    Reference week, on the decoder's own week count; `nothing` on BeiDou D1/D2
    """
    WN_0::Union{Nothing,Int}
end

# The broadcast offset from the satellite's own scale to `target` as a
# `InterSystemTimeOffsetParameters`, or `nothing` in the cases
# `get_broadcast_inter_system_time_offset` lists. Every signal states its own method in its
# own file. No blanket `nothing` fallback, as for `get_orbit_class`: a future signal
# broadcasting an offset would silently inherit "none" and its correction would go
# unapplied.
function inter_system_time_offset_parameters end

"""
    assemble_inter_system_time_offset_parameters(target, A_0, A_1, A_2, t_0, WN_0, WN,
                                                 WN_0_modulus)
        -> Union{Nothing,InterSystemTimeOffsetParameters}

Assemble an `InterSystemTimeOffsetParameters` from one message's broadcast coefficients,
resolving the truncated reference week `WN_0` against the decoder's week `WN` (see
`resolve_reference_week`). Every `inter_system_time_offset_parameters` method routes through
this instead of the constructor, so the resolution is right in one place.

Positional arguments on purpose: `t_0`, `WN_0` and `WN` are `Union{Nothing,Int}` fields at
every call site, and as keywords they would form a non-concrete `NamedTuple`, heap-allocated
per call, on a path (read once per satellite per epoch) that must stay allocation-free.
"""
function assemble_inter_system_time_offset_parameters(
    target::TimeSystem,
    A_0::Real,
    A_1::Real,
    A_2::Real,
    t_0::Union{Nothing,Integer},
    WN_0::Union{Nothing,Integer},
    WN::Union{Nothing,Integer},
    WN_0_modulus::Int,
)
    reference_week = resolve_reference_week(WN_0, WN, WN_0_modulus)
    # An epoch that cannot be placed in the decoder's week numbering cannot be evaluated
    # against (and `Δτ` needs `WN` anyway): no usable offset yet.
    isnothing(reference_week) && !isnothing(WN_0) && return nothing
    InterSystemTimeOffsetParameters(
        target,
        A_0,
        A_1,
        A_2,
        isnothing(t_0) ? nothing : Int(t_0),
        reference_week,
    )
end

"""
    get_inter_system_time_offset_parameters(state::GNSSDecoderState, target::TimeSystem)
        -> Union{Nothing,InterSystemTimeOffsetParameters}

The broadcast offset from the satellite's own time system to `target` (`GPST()`, `GST()` or
`BDT()`), with its reference week resolved to the week nearest the decoder's own. `nothing`
in the cases [`get_broadcast_inter_system_time_offset`](@ref) lists, which evaluates the
same set.

| Message                 | Broadcast                         | Targets           |
|:----------------------- |:--------------------------------- |:----------------- |
| Galileo I/NAV, F/NAV    | GGTO                              | `GPST()`          |
| GPS CNAV, CNAV-2        | GGTO, for the system of `GGTO_ID` | `GST()`           |
| BeiDou B2a, B2b         | BGTO, for the system of `GNSS_ID` | `GPST()`, `GST()` |
| BeiDou B1C              | BGTO, one set kept per system     | `GPST()`, `GST()` |
| BeiDou D1/D2 (B1I, B3I) | without a reference epoch         | `GPST()`, `GST()` |

GPS L1 C/A and Galileo E6-B broadcast none. No `approximate_year` is needed: the decoder's
week on every message that broadcasts an offset needs no rollover resolution.
"""
get_inter_system_time_offset_parameters(state::GNSSDecoderState, target::TimeSystem) =
    inter_system_time_offset_parameters(state, target)

# Each family defines the moduli of its own fields beside them and reads the set under its
# ICD's names: GPS LNAV `A_0`, `A_1`, `t_ot`, `WN_t`; GPS CNAV and CNAV-2 `A_0`, `A_1`,
# `A_2`, `t_ot`, `WN_ot`; Galileo `A_0`, `A_1`, `t_0t`, `WN_0t`; BeiDou B-CNAV `A_0UTC`,
# `A_1UTC`, `A_2UTC`, `t_ot`, `WN_ot`.
utc_parameters(data::GPSLNAVData, week::Int) = utc_parameters(
    @something(data.A_0, return nothing),
    @something(data.A_1, return nothing),
    0.0,
    @something(data.t_ot, return nothing),
    @something(data.WN_t, return nothing),
    week,
    LNAV_UTC_WN_MODULUS,
)
utc_parameters(data::GPSCNAVData, week::Int) = utc_parameters(
    @something(data.A_0, return nothing),
    @something(data.A_1, return nothing),
    @something(data.A_2, return nothing),
    @something(data.t_ot, return nothing),
    @something(data.WN_ot, return nothing),
    week,
    CNAV_UTC_WN_MODULUS,
)
utc_parameters(data::GPSCNAV2Data, week::Int) = utc_parameters(
    @something(data.A_0, return nothing),
    @something(data.A_1, return nothing),
    @something(data.A_2, return nothing),
    @something(data.t_ot, return nothing),
    @something(data.WN_ot, return nothing),
    week,
    CNAV2_UTC_WN_MODULUS,
)
utc_parameters(data::AbstractGalileoEphemerisData, week::Int) = utc_parameters(
    @something(data.A_0, return nothing),
    @something(data.A_1, return nothing),
    0.0,
    @something(data.t_0t, return nothing),
    @something(data.WN_0t, return nothing),
    week,
    GALILEO_UTC_WN_MODULUS,
)
utc_parameters(data::AbstractBeiDouCNAVData, week::Int) = utc_parameters(
    @something(data.A_0UTC, return nothing),
    @something(data.A_1UTC, return nothing),
    @something(data.A_2UTC, return nothing),
    @something(data.t_ot, return nothing),
    @something(data.WN_ot, return nothing),
    week,
    BEIDOU_CNAV_UTC_WN_MODULUS,
)
# D1/D2 broadcasts no reference epoch, so there is no week to resolve.
function utc_parameters(data::BeiDouDNAVData, week::Int)
    (isnothing(data.A_0UTC) || isnothing(data.A_1UTC)) && return nothing
    UTCParameters(something(data.A_0UTC), something(data.A_1UTC), 0.0, nothing, nothing)
end

# GPS and Galileo count `DN` from 1 (IS-GPS-200 §20.3.3.5.2.4, Galileo OS SIS ICD §5.1.7),
# BeiDou from 0 (BDS-SIS-ICD-B1I-3.0 §5.2.4.18, B1C-1.0 Table 7-20); Sunday either way.
leap_second_parameters(data::GPSLNAVData, week::Int) =
    leap_second_parameters(data, week, LNAV_LSF_WN_MODULUS, 1)
leap_second_parameters(data::GPSCNAVData, week::Int) =
    leap_second_parameters(data, week, CNAV_LSF_WN_MODULUS, 1)
leap_second_parameters(data::GPSCNAV2Data, week::Int) =
    leap_second_parameters(data, week, CNAV2_LSF_WN_MODULUS, 1)
leap_second_parameters(data::AbstractGalileoEphemerisData, week::Int) =
    leap_second_parameters(data, week, GALILEO_LSF_WN_MODULUS, 1)
leap_second_parameters(data::AbstractBeiDouCNAVData, week::Int) =
    leap_second_parameters(data, week, BEIDOU_CNAV_LSF_WN_MODULUS, 0)
leap_second_parameters(data::BeiDouDNAVData, week::Int) =
    leap_second_parameters(data, week, DNAV_LSF_WN_MODULUS, 0)

# A set with a reference epoch; `A_2` is `0.0` where none is broadcast. Each family
# narrows its fields with `@something` before the call, so the arguments arrive concrete:
# passed as `Union{Nothing,T}`, five of them are more combinations than Julia 1.10
# union-splits, and the call would dispatch dynamically and allocate.
function utc_parameters(A_0, A_1, A_2, t_0, WN_0, week::Int, WN_0_modulus::Int)
    UTCParameters(A_0, A_1, A_2, Int(t_0), resolve_reference_week(WN_0, week, WN_0_modulus))
end

function leap_second_parameters(data, week::Int, WN_LSF_modulus::Int, first_DN::Int)
    (
        isnothing(data.Δt_LS) ||
        isnothing(data.Δt_LSF) ||
        isnothing(data.WN_LSF) ||
        isnothing(data.DN)
    ) && return nothing
    LeapSecondParameters(
        Int(something(data.Δt_LS)),
        Int(something(data.Δt_LSF)),
        resolve_reference_week(something(data.WN_LSF), week, WN_LSF_modulus),
        Int(something(data.DN)) - first_DN,
    )
end
