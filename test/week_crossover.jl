# The week number across a week crossover, on every message type: an on-air stream that
# runs through the start of a week is decoded message by message, and after every message
# `get_broadcast_week` and `get_broadcast_time_of_week` must name one instant.

const CROSSOVER_WEEK_SECONDS = 604_800
# Counted from each system's own origin, and within Galileo's 12 bits.
const CROSSOVER_WEEK = 2348

"""
How to put one message type on the air.

  - `make_state()`: a new decoder
  - `seconds`: duration of a message
  - `symbols(messages)`: the soft symbols of consecutive `(kind, t)` messages, each
    starting `t` seconds after the system's origin
"""
struct CrossoverSignal
    name::String
    make_state::Function
    seconds::Int
    symbols::Function
end

# Signals whose messages are encoded one by one.
each_message(f) = messages -> reduce(vcat, [f(kind, t) for (kind, t) in messages])

week_and_time(t) = fldmod(t, CROSSOVER_WEEK_SECONDS)

soft_bits(bits) = Float32[b == 0 ? 1.0f0 : -1.0f0 for b in bits]

"""
    decode_crossover(signal, state, kinds, t_0) -> (state, weeks)

Decode one message of each of `kinds`, the first starting `t_0` seconds after the origin,
and check the published time after each against the transmit time. `weeks` holds a
`(broadcast_week, WN)` pair for each message after which the decoder had published data.
"""
function decode_crossover(signal, state, kinds, t_0; approximate_year = 2025)
    # One message more, whose first symbols let the last of `kinds` sync.
    messages = [
        (kind, t_0 + (i - 1) * signal.seconds) for (i, kind) in enumerate([kinds; kinds[1]])
    ]
    symbols = signal.symbols(messages)
    unit = length(symbols) ÷ length(messages)
    tail = state.constants.preamble_length
    rate = unit ÷ signal.seconds
    weeks = Tuple{Int,Int}[]
    first_symbol = 1
    for i in eachindex(kinds)
        last_symbol = i * unit + tail
        state = decode!(state, symbols[first_symbol:last_symbol])
        first_symbol = last_symbol + 1
        week = get_broadcast_week(state; approximate_year)
        isnothing(week) && continue
        push!(weeks, (week, state.data.WN))
        # The time decoded from the stamp is the transmit time of the last symbol, and it
        # is relative to the stamp's week, also where it runs past the end of that week.
        @test week * CROSSOVER_WEEK_SECONDS + get_decoded_time_of_week(state) ≈
              t_0 + last_symbol / rate
        @test 0 <= get_broadcast_time_of_week(state) < CROSSOVER_WEEK_SECONDS
        # Validated data and the data it was published from agree.
        raw_week = get_broadcast_week(state.raw_data; approximate_year)
        raw_time = get_broadcast_time_of_week(state.raw_data)
        if get_broadcast_time_of_week(state) == raw_time
            @test raw_week == week
        end
    end
    return state, weeks
end

# ---- GPS L1 C/A ---------------------------------------------------------------

# The word that sends 24 source bits, with its parity found by search. Words 2 and 10
# choose their bits 23-24 so that they end in two zero bits (IS-GPS-200 20.3.5).
function lnav_word(data24::UInt, previous::UInt; ends_in_zeros = false)
    prev29, prev30 = (previous >> 1) & 1 == 1, previous & 1 == 1
    for low = UInt(0):UInt(ends_in_zeros ? 3 : 0), parity = UInt(0):UInt(63)
        data = data24 | low
        word = (prev30 ? ~data & 0xffffff : data) << 6 | parity
        ends_in_zeros && word & 0b11 != 0 && continue
        GNSSDecoder.check_gpsl1_parity(word, prev29, prev30) && return word
    end
    error("no parity solution for the given word")
end

# Subframe `id`, all zero but for the TLM preamble, the HOW and, in subframe 1, `WN`.
function lnav_subframe_symbols(id, t)
    WN = mod(week_and_time(t)[1], 1024)
    TOW_count = week_and_time(t + 6)[2] ÷ 6
    symbols = Float32[]
    word = UInt(0)
    for i = 1:10
        data =
            i == 1 ? UInt(0b10001011) << 16 :
            i == 2 ? UInt(TOW_count) << 7 | UInt(id) << 2 :
            i == 3 && id == 1 ? UInt(WN) << 14 : UInt(0)
        word = lnav_word(data, word; ends_in_zeros = i in (2, 10))
        append!(symbols, soft_bits((word >> (30 - k)) & 1 for k = 1:30))
    end
    return symbols
end

const CROSSOVER_LNAV = CrossoverSignal(
    "GPS L1 C/A",
    () -> GPSL1CADecoderState(1),
    6,
    each_message(lnav_subframe_symbols),
)

# ---- GPS CNAV -----------------------------------------------------------------

function cnav_crossover_symbols(message_seconds)
    return function (messages)
        bits = Bool[]
        for (message_type, t) in messages
            message = falses(300)
            setbits!(message, 1, 8, 0b10001011)
            setbits!(message, 9, 6, 9)
            setbits!(message, 15, 6, message_type)
            setbits!(message, 21, 17, week_and_time(t + message_seconds)[2] ÷ 6)
            message_type == 10 && setbits!(message, 39, 13, week_and_time(t)[1])
            setbits!(message, 277, 24, crc24q(collect(message[1:276])))
            append!(bits, message)
        end
        fec_encode_soft(CNAVTestEncoder(), bits)
    end
end

const CROSSOVER_L5I =
    CrossoverSignal("GPS L5-I", () -> GPSL5IDecoderState(9), 6, cnav_crossover_symbols(6))
const CROSSOVER_L2C = CrossoverSignal(
    "GPS L2C-M",
    () -> GPSL2CMDecoderState(9),
    12,
    cnav_crossover_symbols(12),
)

# ---- GPS CNAV-2 ---------------------------------------------------------------

const CROSSOVER_SF2_PARITY = _systematic_parity_matrix(_alist_H(_SF2_ALIST))
const CROSSOVER_SF3_PARITY = _systematic_parity_matrix(_alist_H(_SF3_ALIST))

# `:lost` frames keep sync but fail the CRC of subframe 2.
function cnav2_frame_symbols(kind, t)
    week, time_of_week = week_and_time(t)
    sf2 = falses(600)
    _setbits!(sf2, 1, 13, week)
    _setbits!(sf2, 14, 8, time_of_week ÷ 7200)
    _append_crc!(sf2, 576)
    kind == :lost && (sf2[1] = !sf2[1])
    encoded = vcat(
        _ldpc_encode_systematic(CROSSOVER_SF2_PARITY, Int32.(collect(sf2))),
        _ldpc_encode_systematic(CROSSOVER_SF3_PARITY, zeros(Int32, 274)),
    )
    payload = Vector{Int}(undef, 1748)
    interleave!(payload, encoded, 38, 46)
    return _frame_symbols(mod(t + 18, 7200) ÷ 18, payload)
end

const CROSSOVER_CNAV2 = CrossoverSignal(
    "GPS L1C-D",
    () -> GPSL1C_DDecoderState(7),
    18,
    each_message(cnav2_frame_symbols),
)

# ---- Galileo ------------------------------------------------------------------

# Word types 1-4 of issue of data 0, word type 5 with `WN` and `TOW`, word type 6 with
# `TOW` alone, all zero otherwise.
function inav_word_symbols(word_type, t)
    week, time_of_week = week_and_time(t)
    word = if word_type == 5
        inav_word_type_5(; WN = week, TOW = time_of_week)
    else
        fields = galileo_push_field!(Bool[], word_type, 6)
        galileo_push_field!(fields, 0, 99)
        galileo_push_field!(fields, word_type == 6 ? time_of_week : 0, 20)
        galileo_push_field!(fields, 0, 3)
    end
    parts = inav_page_pair(word; reserved_1 = zeros(Bool, 64), reserved_2 = zeros(Bool, 8))
    return reduce(
        vcat,
        [galileo_page_symbols(part, GALILEO_INAV_SYNC, 30) for part in parts],
    )
end

const CROSSOVER_E5B = CrossoverSignal(
    "Galileo E5b-I",
    () -> GalileoE5bDecoderState(21),
    2,
    each_message(inav_word_symbols),
)

# Page types 1-4 of issue of data 0. Types 1-3 carry `WN` and `TOW`, type 4 `TOW` alone.
function fnav_page_symbols(page_type, t)
    week, time_of_week = week_and_time(t)
    WN_start = get((156, 183, 175), page_type, nothing)
    TOW_start = (168, 195, 187, 190)[page_type]
    bits = falses(238)
    setbits!(bits, 1, 6, page_type)
    isnothing(WN_start) || setbits!(bits, WN_start, 12, week)
    setbits!(bits, TOW_start, 20, time_of_week)
    setbits!(bits, 215, 24, crc24q(collect(bits[1:214])))
    return galileo_page_symbols(collect(bits), GALILEO_E5A_SYNC, 61)
end

const CROSSOVER_E5A = CrossoverSignal(
    "Galileo E5a-I",
    () -> GalileoE5aDecoderState(21),
    10,
    each_message(fnav_page_symbols),
)

# ---- BeiDou -------------------------------------------------------------------

function d1_subframe_symbols(id, t)
    WN, SOW = week_and_time(t)
    content = dnav_test_content(
        (DNAV_TEST_PREAMBLE, 11),
        (0, 4),
        (id, 3),
        (SOW, 20),
        (0, 10),
        (id == 1 ? WN : 0, 13),
        (0, 163),
    )
    return dnav_test_soft_symbols(dnav_test_encode_subframe(content))[1:300]
end

const CROSSOVER_D1 = CrossoverSignal(
    "BeiDou B1I, D1",
    () -> BeiDouB1IDecoderState(20),
    6,
    each_message(d1_subframe_symbols),
)

# One 3 s frame: a page of subframe 1 and subframes 2-5, which are not decoded.
function d2_frame_symbols(page, t)
    WN, SOW = week_and_time(t)
    tail = page == 1 ? [(0, 10), (WN, 13)] : [(0, 23)]
    frame = [dnav_test_encode_subframe(dnav_test_d2_page_content(page, tail; SOW))]
    for id = 2:5
        content = dnav_test_content(
            (DNAV_TEST_PREAMBLE, 11),
            (0, 4),
            (id, 3),
            (SOW, 20),
            (0, 186),
        )
        push!(frame, dnav_test_encode_subframe(content))
    end
    return dnav_test_soft_symbols(frame...)[1:1500]
end

const CROSSOVER_D2 = CrossoverSignal(
    "BeiDou B1I, D2",
    () -> BeiDouB1IDecoderState(4),
    3,
    each_message(d2_frame_symbols),
)

# `:lost` frames keep sync but fail the CRC of subframe 2.
function b1c_frame_symbols(kind, t)
    WN, SOW = week_and_time(t)
    sf2 = Bool.(_golden_sf2_bits(merge(_B1C_G, (; WN, HOW = SOW ÷ 3600))))
    kind == :lost && (sf2[600] = !sf2[600])
    return _b1c_frame_symbols(20, mod(SOW, 3600) ÷ 18, sf2, Bool.(_golden_sf3_page1_bits()))
end

const CROSSOVER_B1C = CrossoverSignal(
    "BeiDou B1C",
    () -> BeiDouB1CDecoderState(20),
    18,
    each_message(b1c_frame_symbols),
)

function b2a_message_symbols(message_type, t)
    WN, SOW = week_and_time(t)
    build = Dict(10 => build_b2a_mt10, 11 => build_b2a_mt11, 30 => build_b2a_mt30)
    message = build[message_type](; sow = SOW)
    if message_type == 10
        b2a_setbits!(message, 31, 13, WN)
        b2a_setbits!(message, 265, 24, Int(crc24q(Vector{Bool}(message[1:264]))))
    end
    return b2a_frame_symbols(message)
end

const CROSSOVER_B2A = CrossoverSignal(
    "BeiDou B2a",
    () -> BeiDouB2aDecoderState(B2A_PRN),
    3,
    each_message(b2a_message_symbols),
)

function b2b_message_symbols(message_type, t)
    WN, SOW = week_and_time(t)
    build = Dict(10 => b2b_mt10_message, 30 => b2b_mt30_message, 40 => b2b_mt40_message)
    message = build[message_type](; sow_field = SOW)
    if message_type == 30
        b2b_set_field!(message, 27, 13, WN)
        b2b_set_field!(message, 463, 24, Int(crc24q(message[1:462])))
    end
    return b2b_frame_symbols(message; prn = 26)
end

const CROSSOVER_B2B = CrossoverSignal(
    "BeiDou B2b",
    () -> BeiDouB2bDecoderState(26),
    1,
    each_message(b2b_message_symbols),
)

# ---- Tests ----------------------------------------------------------------------

@testset "Week number across a week crossover" begin
    # For each signal, the messages before the crossover and after it. The first ones
    # complete the data. Where the last message before the crossover carries `WN` on GPS,
    # its time of week is already in the week after that `WN`.
    cases = [
        (CROSSOVER_LNAV, [2, 3, 1], [2, 3, 4, 5], [1, 2, 3, 4, 5]),
        (CROSSOVER_L5I, [11, 30, 10], [30, 11, 35], [10, 11, 30, 10]),
        (CROSSOVER_L5I, [10, 11, 30, 35], [30, 11], [10, 11, 30]),
        (CROSSOVER_L2C, [11, 30, 10], [30, 11, 35], [10, 11, 30, 10]),
        (CROSSOVER_L2C, [10, 11, 30, 35], [30, 11], [10, 11, 30]),
        (CROSSOVER_CNAV2, [:sent, :sent], [:lost, :lost], [:sent, :sent]),
        (CROSSOVER_CNAV2, [:sent, :lost], [:lost, :lost], [:sent, :lost]),
        (CROSSOVER_E5B, [1, 2, 3, 4, 5, 6], [6, 1, 6], [5, 6, 5]),
        (CROSSOVER_E5A, [1, 2, 3, 4, 1], [4, 4], [1, 4, 2, 3]),
        # D1 and D2 publish a dataset once it has been repeated.
        (CROSSOVER_D1, [1, 2, 3, 1, 2, 3], [2, 3, 4, 5], [1, 2, 3, 4, 5]),
        # Page 1 of the second cycle is sent before the crossover, page 10 after it.
        (CROSSOVER_D2, [1:10; 1:4], 5:10, 1:10),
        (CROSSOVER_B1C, [:sent, :sent], [:lost, :lost], [:sent, :sent]),
        (CROSSOVER_B2A, [10, 11, 30], [30, 30], [10, 11, 30]),
        (CROSSOVER_B2B, [10, 30, 40], [40, 10], [30, 10, 40]),
    ]
    crossover = (CROSSOVER_WEEK + 1) * CROSSOVER_WEEK_SECONDS
    @testset "$(signal.name), $(join(before, ' '))" for (
            signal,
            before,
            without_WN,
            after,
        ) in cases

        modulus = signal === CROSSOVER_LNAV ? 1024 : 8192
        kinds = [before; without_WN; after]
        t_0 = crossover - length(before) * signal.seconds
        _, weeks = decode_crossover(signal, signal.make_state(), kinds, t_0)
        # The crossover was published before the new week number was, …
        @test (CROSSOVER_WEEK + 1, mod(CROSSOVER_WEEK, modulus)) in weeks
        # … which then arrived and is not carried again.
        @test last(weeks) == (CROSSOVER_WEEK + 1, mod(CROSSOVER_WEEK + 1, modulus))

        # Mid-week, the same messages all report the broadcast week. The frames of CNAV-2
        # and B-CNAV1 keep their place in the two-hour interval and the hour.
        _, weeks = decode_crossover(signal, signal.make_state(), kinds, t_0 - 302_400)
        @test !isempty(weeks)
        @test all(==(CROSSOVER_WEEK), first.(weeks))
    end

    @testset "repetition voting, $(signal.name)" for (signal, kinds, first_published) in (
        (CROSSOVER_LNAV, repeat(1:5, 8), 3),
        (CROSSOVER_D1, repeat(1:5, 8), 8),
        (CROSSOVER_D2, repeat(1:10, 6), 20),
    )
        # Wherever the crossover falls, also once the old `WN` has collected all its votes,
        # every message from the first publication on is published: the new `WN` is not a
        # dataset that has to outvote the old one. Only D1's subframe 2 never is, as it
        # opens a new `t_oe` that subframe 3 completes.
        message_count = length(kinds)
        for week in (CROSSOVER_WEEK, 8191), before = 1:(message_count-1)
            t_0 = (week + 1) * CROSSOVER_WEEK_SECONDS - before * signal.seconds
            state = signal.make_state()
            published = Bool[]
            messages = [(k, t_0 + (i - 1) * signal.seconds) for (i, k) in enumerate(kinds)]
            symbols = signal.symbols([messages; (1, t_0 + message_count * signal.seconds)])
            unit = length(symbols) ÷ (message_count + 1)
            # The time of week stamps the start of the message, on LNAV that of the next.
            stamp_delay = signal === CROSSOVER_LNAV ? signal.seconds : 0
            first_symbol = 1
            for (i, (_, t)) in enumerate(messages)
                last_symbol = i * unit + state.constants.preamble_length
                state = decode!(state, symbols[first_symbol:last_symbol])
                first_symbol = last_symbol + 1
                push!(
                    published,
                    get_broadcast_time_of_week(state) == week_and_time(t + stamp_delay)[2],
                )
            end
            @test published == [
                i >= first_published && !(signal === CROSSOVER_D1 && kind == 2) for
                (i, kind) in enumerate(kinds)
            ]
            @test only(state.cache.old_data).vote == 20
        end
    end

    @testset "repetition voting still weighs the week" begin
        lnav(WN, stamp, TOW) =
            GPSLNAVData(; IODC = 1, WN, time_of_week_at_last_WN = stamp, TOW)
        dnav(WN, stamp, SOW) = BeiDouDNAVData(; WN, time_of_week_at_last_WN = stamp, SOW)
        for (make, agree, modulus) in (
            (lnav, GNSSDecoder.compare_data, 1024),
            (dnav, GNSSDecoder.dnav_compare_data, 8192),
        )
            old = make(300, 604_770, 604_790)
            # Later in the week, past its end, and with the new `WN`.
            @test agree(old, make(300, 604_770, 604_796))
            @test agree(old, make(300, 604_770, 0))
            @test agree(old, make(301, 0, 6))
            # Weeks that do not follow from the old one.
            @test !agree(old, make(299, 604_770, 604_796))
            @test !agree(old, make(301, 604_770, 604_796))
            @test !agree(old, make(302, 0, 6))
            # The end of the broadcast count.
            @test agree(make(modulus - 1, 604_770, 604_790), make(0, 0, 6))
            @test !agree(make(modulus - 1, 604_770, 604_790), make(1, 0, 6))
            # An earlier time of week is a week later, where `WN` must have changed.
            @test !agree(old, make(300, 0, 6))
        end
    end

    @testset "GPS L1 C/A, 1023 to 0" begin
        # The rollover of 2019-04-07: the carry from 1023 is week 0 of the next cycle.
        t_0 = 2048 * CROSSOVER_WEEK_SECONDS - 3 * 6
        kinds = [2, 3, 1, 2, 3, 4, 5, 1, 2, 3, 4, 5]
        for approximate_year = 2015:2023
            _, weeks = decode_crossover(
                CROSSOVER_LNAV,
                CROSSOVER_LNAV.make_state(),
                kinds,
                t_0;
                approximate_year,
            )
            @test (2048, 1023) in weeks
            @test last(weeks) == (2048, 0)
        end
        # The carried week resolves to the cycle the broadcast one does in every year.
        carried = GPSLNAVData(; WN = 1023, time_of_week_at_last_WN = 604_794, TOW = 0)
        broadcast = GPSLNAVData(; WN = 0, time_of_week_at_last_WN = 0, TOW = 6)
        @test all(1980:2060) do approximate_year
            get_broadcast_week(carried; approximate_year) ==
            get_broadcast_week(broadcast; approximate_year)
        end
    end

    @testset "an outage across the crossover: $(signal.name)" for (signal, before, after) in
                                                                  (
        (CROSSOVER_LNAV, [1, 2, 3], [4, 5]),
        (CROSSOVER_L5I, [10, 11, 30], [30, 11]),
        (CROSSOVER_L2C, [10, 11, 30], [30, 11]),
        (CROSSOVER_E5B, [1, 2, 3, 4, 5], [6, 1, 6]),
        (CROSSOVER_E5A, [1, 2, 3, 4], [4, 4]),
        (CROSSOVER_D1, [1, 2, 3, 1, 2, 3], [4, 5]),
        (CROSSOVER_D2, repeat(1:10, 2), [4, 5]),
        (CROSSOVER_B2A, [10, 11, 30], [30, 30]),
        (CROSSOVER_B2B, [10, 30, 40], [40, 10]),
    )
        # Lost an hour before the crossover and back six days after it.
        state, _ = decode_crossover(
            signal,
            signal.make_state(),
            before,
            crossover - 3600 - length(before) * signal.seconds,
        )
        state = reset_decoder_state!(state)
        @test isnothing(get_broadcast_week(state; approximate_year = 2025))
        _, weeks = decode_crossover(signal, state, after, crossover + 6 * 86_400)
        @test !isempty(weeks)
        modulus = signal === CROSSOVER_LNAV ? 1024 : 8192
        @test all(==((CROSSOVER_WEEK + 1, mod(CROSSOVER_WEEK, modulus))), weeks)
    end

    @testset "Galileo I/NAV subframe records after an outage" begin
        # The first word to date the subframe is a word type 6, which has no week number.
        state, _ = decode_crossover(
            CROSSOVER_E5B,
            CROSSOVER_E5B.make_state(),
            [1, 2, 3, 4, 5],
            crossover - 3600,
        )
        state = reset_decoder_state!(state)
        kinds = [6; fill(63, 14)]
        state, _ = decode_crossover(CROSSOVER_E5B, state, kinds, crossover + 60)
        @test state.data.subframe.WN == CROSSOVER_WEEK + 1
        @test state.data.subframe.TOW == 60
    end

    @testset "reference weeks and offsets" begin
        # The last message of a week, and the same instant with the new `WN` decoded, give
        # the same parameters. The reference weeks are 128 and 32 weeks from the new week,
        # where the old one resolves the 8-bit and 6-bit fields to another cycle.
        WN = 2347
        ggto = (; A_0G = 1.0e-9, A_1G = 1.0e-13, t_0G = 0, WN_0G = mod(WN + 1 + 32, 64))
        utc = (; A_0 = 1.0e-9, A_1 = 1.0e-13, t_0t = 0, WN_0t = mod(WN + 1 + 128, 256))
        leap = (; Δt_LS = 18, Δt_LSF = 18, WN_LSF = mod(WN + 1 + 128, 256), DN = 7)
        at(WN, time_of_week_at_last_WN) = GNSSDecoderState(
            GalileoE5aDecoderState(1);
            data = GalileoFNAVData(;
                WN,
                time_of_week_at_last_WN,
                TOW = 10,
                ggto...,
                utc...,
                leap...,
            ),
        )
        carried, decoded = at(WN, 604_790), at(WN + 1, 10)
        for state in (carried, decoded)
            offset = get_inter_system_time_offset_parameters(state, GPST())
            @test offset.WN_0 == WN + 1 + 32
            @test get_utc_parameters(state; approximate_year = 2025).WN_0 == WN + 1 + 128
            @test get_leap_second_parameters(state; approximate_year = 2025).event_week ==
                  WN + 1 + 128
            @test get_broadcast_inter_system_time_offset(state, GPST(), 10) ≈
                  1.0e-9 + 1.0e-13 * (10 - 32 * CROSSOVER_WEEK_SECONDS)
        end
        @test get_broadcast_inter_system_time_offset_epoch(carried, GPST()) ==
              get_broadcast_inter_system_time_offset_epoch(decoded, GPST())
    end

    @testset "without the time `WN` belongs to" begin
        # As in data a caller built from the ICD's fields: the broadcast week.
        data = GPSCNAVData(; WN = 2347, TOW = 12)
        @test get_broadcast_week(data; approximate_year = 2025) == 2347
        # And before a time of week, as in `raw_data` after a reset.
        data = GPSCNAVData(; WN = 2347, time_of_week_at_last_WN = 604_782)
        @test get_broadcast_week(data; approximate_year = 2025) == 2347
        # A HOW that was not accepted must not leave the time of an older `WN`.
        state = GNSSDecoderState(
            GPSL1CADecoderState(1);
            raw_data = GPSLNAVData(;
                WN = 299,
                time_of_week_at_last_WN = 604_770,
                TOW = 604_776,
                num_bits_since_time_reference_at_last_TOW = 8,
            ),
            num_bits_since_time_reference = 0,
        )
        symbols = [
            lnav_subframe_symbols(1, crossover)
            lnav_subframe_symbols(2, crossover + 6)[1:8]
        ]
        state = decode!(state, symbols)
        @test isnothing(state.raw_data.TOW)
        @test state.raw_data.WN == mod(CROSSOVER_WEEK + 1, 1024)
        @test isnothing(state.raw_data.time_of_week_at_last_WN)
    end

    @testset "allocation-free" begin
        allocations(state) = @allocated get_broadcast_week(state; approximate_year = 2025)
        for (signal, before, without_WN, _) in cases
            kinds = [before; without_WN]
            t_0 = crossover - length(before) * signal.seconds
            state, _ = decode_crossover(signal, signal.make_state(), kinds, t_0)
            allocations(state)
            @test allocations(state) == 0 skip = !CHECK_ALLOCATIONS
            # Decoding, with both the messages that carry `WN` and those that do not.
            messages = [(k, t_0 + (i - 1) * signal.seconds) for (i, k) in enumerate(kinds)]
            symbols = signal.symbols(messages)
            reset! =
                signal in (CROSSOVER_D1, CROSSOVER_D2) ? restart_decoder_state! :
                reset_decoder_state!
            decoding = decode_allocations(signal.make_state, symbols; reset!)
            @test decoding.fresh == 0 skip = !CHECK_ALLOCATIONS
            @test decoding.warm == 0 skip = !CHECK_ALLOCATIONS
            @test decoding.reset == 0 skip = !CHECK_ALLOCATIONS
        end
    end
end
