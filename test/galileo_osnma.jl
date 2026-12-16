# Galileo I/NAV subframe records and OSNMA data (Galileo OSNMA SIS ICD, Issue 1.1).
#
# The reference is the OSNMA Receiver Guidelines' own data (`osnma_test_vectors.jl`): page
# parts from the Annex B test vectors, downloaded at test time and run through the on-air
# transmit chain, must decode to the MACK messages, NMA Header and DSM-KROOT Annex A
# lists, and to words that equal the page bits they came from. Beyond that, the tests pin
# down what makes a subframe record: lost pages, satellites that send no OSNMA, the E5b
# decoder and resets.

using GNSSDecoder: GalileoINAVSubframe, GalileoOSNMAMessage, get_word, UInt512

"""
    osnma_page_parts(hex) -> Vector{Vector{Bool}}

The 114 information bits of each page part in a test vector excerpt (30 hexadecimal
digits per page part, the last 6 bits the tail).
"""
function osnma_page_parts(hex::AbstractString)
    digits = filter(!isspace, hex)
    @assert length(digits) % 30 == 0
    bits =
        Bool[(parse(UInt8, c; base = 16) >> (3 - i)) & 1 == 1 for c in digits for i = 0:3]
    [bits[((k-1)*120+1):((k-1)*120+114)] for k = 1:(length(digits)÷30)]
end

"""
    decode_osnma_records(state, parts) -> (state, subframes, messages)

Decode `parts` one page part per `decode!` call, the way a tracking loop hands over
symbols, collecting every subframe and OSNMA record `data` publishes, keyed by `TOW`.
"""
function decode_osnma_records(state, parts::Vector{Vector{Bool}})
    symbols = inav_symbol_stream(parts)
    subframes = Dict{Int,GalileoINAVSubframe}()
    messages = Dict{Int,GalileoOSNMAMessage}()
    for first = 1:250:length(symbols)
        chunk = symbols[first:min(first+249, end)]
        state = decode!(state, chunk, length(chunk))
        subframe = state.data.subframe
        subframe === nothing || (subframes[subframe.TOW] = subframe)
        message = state.data.osnma
        message === nothing || (messages[message.TOW] = message)
    end
    return state, subframes, messages
end

# The 128-bit word of an even and an odd page part: the even part's 112 data bits and the
# odd part's 16 (OS SIS ICD Table 38).
function inav_word(even::Vector{Bool}, odd::Vector{Bool})
    word = zero(UInt128)
    for bit in vcat(even[3:114], odd[3:18])
        word = word << 1 | UInt128(bit)
    end
    word
end

# An odd page part with its OSNMA field replaced and the CRC-24Q recomputed over the pair.
function with_osnma_field(even::Vector{Bool}, odd::Vector{Bool}, field::Vector{Bool})
    prefix = vcat(odd[1:18], field, odd[59:82])
    crc = Bool[]
    galileo_push_field!(crc, crc24q(vcat(even, prefix)), 24)
    vcat(prefix, crc, odd[107:114])
end

hex_uint(::Type{T}, hex::AbstractString) where {T} =
    parse(T, filter(!isspace, hex); base = 16)

# The MACK message with only the sections in `sections` (bit `k` for section `k`), the
# others zero, as a record of a subframe with pages lost holds it.
function mack_sections(mack::UInt512, sections::UInt16)
    mask = zero(UInt512)
    for k = 0:14
        (sections >> k) & 1 == 1 && (mask |= UInt512(0xffffffff) << (32 * (14 - k)))
    end
    mack & mask
end

const OSNMA_E02_PARTS =
    osnma_page_parts(osnma_page_parts_hex(2, OSNMA_E02_FIRST_TOW, OSNMA_E02_LAST_TOW))

@testset "Galileo OSNMA: Annex A MACK messages and NMA Header" begin
    _, _, messages = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    # The excerpt starts inside the subframe GST_SF 345600, whose record holds the
    # sections of the pages decoded once the week number was: pages 8-14.
    @test sort(collect(keys(messages))) == [345600, 345630, 345660]
    @test messages[345600].sections == 0x7f00
    for (TOW, mack) in OSNMA_ANNEX_A_MACK
        message = messages[TOW]
        @test message.WN == 1248
        @test message.TOW == TOW
        @test message.sections == 0x7fff
        @test message.MACK == hex_uint(UInt512, mack)
        @test message.HKROOT >> 112 == OSNMA_ANNEX_A_NMA_HEADER
        @test message.NMAS == 2
        @test message.CID == 0
        @test message.CPKS == 1
    end
    # The DSM header and block are the HKROOT message after the NMA Header.
    message = messages[345630]
    @test message.DSM_ID == Int(message.HKROOT >> 108 & 0xf)
    @test message.BID == Int(message.HKROOT >> 104 & 0xf)
    @test message.DSM_block == message.HKROOT & (UInt128(1) << 104 - 1)
end

@testset "Galileo OSNMA: subframe words are the received page bits" begin
    _, subframes, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    @test sort(collect(keys(subframes))) == [345600, 345630, 345660]
    # The subframe GST_SF 345630 is the page parts starting at TOW 345631-345660 (Annex
    # A.6.3); the excerpt starts at TOW 345615.
    subframe = subframes[345630]
    @test subframe.WN == 1248
    expected = Dict{Int,UInt128}()
    for TOW = 345631:2:345659
        index = TOW - OSNMA_E02_FIRST_TOW + 1
        word = inav_word(OSNMA_E02_PARTS[index], OSNMA_E02_PARTS[index+1])
        word_type = Int(word >> 122)
        1 <= word_type <= 20 && (expected[word_type] = word)
    end
    # The words of ADKD 0 and 12 (word types 1-5) and of ADKD 4 (6 and 10, the latter
    # broadcast every other subframe, here in this one).
    @test all(in(keys(expected)), (1, 2, 3, 4, 5, 6, 10))
    for word_type = 1:20
        @test get_word(subframe, word_type) == get(expected, word_type, nothing)
    end
    @test get_word(subframe, 0) === nothing
    @test get_word(subframe, 63) === nothing
    @test get_word(subframes[345660], 10) === nothing
end

@testset "Galileo OSNMA: DSM-KROOT from the blocks of seven satellites" begin
    blocks = Dict{Int,UInt128}()
    for (svid, last_TOW) in OSNMA_DSM_KROOT_LAST_TOWS
        hex = osnma_page_parts_hex(svid, OSNMA_DSM_KROOT_FIRST_TOW, last_TOW)
        _, _, messages =
            decode_osnma_records(GalileoE1BDecoderState(svid), osnma_page_parts(hex))
        for message in values(messages)
            message.DSM_ID == 4 &&
                message.DSM_block !== nothing &&
                (blocks[message.BID] = message.DSM_block)
        end
    end
    @test sort(collect(keys(blocks))) == 0:7
    kroot = foldl((dsm, BID) -> dsm << 104 | big(blocks[BID]), 0:7; init = big(0))
    @test kroot == parse(BigInt, OSNMA_ANNEX_A_DSM_KROOT; base = 16)
end

@testset "Galileo OSNMA: page parts lost in a fade" begin
    # Erase the word starting at TOW 345657, the second last of the subframe GST_SF
    # 345630: its symbols arrive, but carry nothing. The words after it are still dated
    # right, so the subframe's OSNMA message lacks section 13 alone, and the next subframe
    # is whole.
    symbols = inav_symbol_stream(OSNMA_E02_PARTS)
    for TOW in (345657, 345658)
        first = (TOW - OSNMA_E02_FIRST_TOW) * 250 + 11
        symbols[first:(first+239)] .= 0
    end
    state = GalileoE1BDecoderState(2)
    subframes = Dict{Int,GalileoINAVSubframe}()
    messages = Dict{Int,GalileoOSNMAMessage}()
    for first = 1:250:length(symbols)
        chunk = symbols[first:min(first+249, end)]
        state = decode!(state, chunk, length(chunk))
        subframe = state.data.subframe
        subframe === nothing || (subframes[subframe.TOW] = subframe)
        message = state.data.osnma
        message === nothing || (messages[message.TOW] = message)
    end
    @test sort(collect(keys(subframes))) == [345600, 345630, 345660]
    partial = messages[345630]
    sections = 0x7fff & ~(0x0001 << 13)
    @test partial.sections == sections
    @test partial.MACK ==
          mack_sections(hex_uint(UInt512, OSNMA_ANNEX_A_MACK[345630]), sections)
    _, _, whole = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    @test partial.HKROOT == whole[345630].HKROOT & ~(UInt128(0xff) << 8)
    # The NMA and DSM Headers came, the DSM block, whose sections are 2-14, did not.
    @test (partial.NMAS, partial.CID, partial.CPKS) == (2, 0, 1)
    @test partial.DSM_ID !== nothing && partial.BID !== nothing
    @test partial.DSM_block === nothing
    @test messages[345660].sections == 0x7fff
    @test messages[345660].MACK == hex_uint(UInt512, OSNMA_ANNEX_A_MACK[345660])
end

@testset "Galileo OSNMA: a time of week that disagrees with the count" begin
    # Remove the word starting at TOW 345641 from the stream: the words after it are
    # counted 2 s early, until the word at 345647 broadcasts its time of week. The words
    # collected before it are dated by a wrong count and discarded, so the subframe GST_SF
    # 345630 lacks the word types sent before (word type 2 starts it), and its OSNMA
    # message holds the sections of pages 8-14 alone, the word at 345647 and those after.
    lost = 345641 - OSNMA_E02_FIRST_TOW + 1
    parts = [OSNMA_E02_PARTS[1:(lost-1)]; OSNMA_E02_PARTS[(lost+2):end]]
    _, subframes, messages = decode_osnma_records(GalileoE1BDecoderState(2), parts)
    @test get_word(subframes[345630], 2) === nothing
    partial = messages[345630]
    @test partial.sections == 0x7f00
    @test partial.MACK ==
          mack_sections(hex_uint(UInt512, OSNMA_ANNEX_A_MACK[345630]), 0x7f00)
    @test partial.NMAS === nothing && partial.CID === nothing && partial.CPKS === nothing
    @test partial.DSM_ID === nothing && partial.BID === nothing
    @test partial.DSM_block === nothing
    @test messages[345660].MACK == hex_uint(UInt512, OSNMA_ANNEX_A_MACK[345660])
end

@testset "Galileo OSNMA: satellites that send no OSNMA" begin
    # A satellite outside the OSNMA subset broadcasts 40 zero bits (OSNMA SIS ICD §2).
    parts = copy(OSNMA_E02_PARTS)
    for odd = 2:2:length(parts)
        parts[odd] = with_osnma_field(parts[odd-1], parts[odd], zeros(Bool, 40))
    end
    _, subframes, messages = decode_osnma_records(GalileoE1BDecoderState(2), parts)
    @test isempty(messages)
    @test haskey(subframes, 345630)
end

@testset "Galileo OSNMA: E5b-I collects words only" begin
    # Same page layout; E5b-I has "Reserved 1" where E1-B has the OSNMA field.
    _, subframes, messages =
        decode_osnma_records(GalileoE5bDecoderState(2), OSNMA_E02_PARTS)
    _, e1b_subframes, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    @test isempty(messages)
    @test subframes == e1b_subframes
end

@testset "Galileo OSNMA: records before the ephemeris is consistent" begin
    # The excerpt carries one subframe of ephemeris words, which does not complete the
    # positioning data; the records are published all the same.
    state, _, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    @test state.data.osnma.TOW == 345660
    @test state.data.subframe.TOW == 345660
end

@testset "Galileo OSNMA: resets" begin
    state, _, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    reset = reset_decoder_state!(state)
    @test reset.raw_data.osnma === nothing
    @test reset.raw_data.subframe === nothing
    @test reset.data.osnma === nothing
    @test reset.cache.subframe_collector == GNSSDecoder.GalileoINAVSubframeCollector()

    state, _, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    other = reset_decoder_state!(state, 3)
    @test other == GalileoE1BDecoderState(3)
end

@testset "Galileo OSNMA: a reset across a week boundary" begin
    # Reset after the subframe GST_SF 345600, and let the decoder keep a week number one
    # week old, as after an outage that spanned the start of WN 1248. The first word to
    # broadcast a time of week, word type 6 at TOW 345635, has no week number and dates
    # the words by the stale one; word type 5 at TOW 345657 broadcasts WN 1248, which wins
    # over the count, so the subframe GST_SF 345660 is dated in the right week.
    split = 345631 - OSNMA_E02_FIRST_TOW
    state, _, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS[1:split])
    @test state.raw_data.WN == 1248
    state = reset_decoder_state!(state)
    state = GNSSDecoder.GNSSDecoderState(
        state;
        raw_data = GNSSDecoder.GalileoINAVData(state.raw_data; WN = 1247),
    )
    _, subframes, messages = decode_osnma_records(state, OSNMA_E02_PARTS[(split+1):end])
    @test subframes[345660].WN == 1248
    @test messages[345660].WN == 1248
    @test messages[345660].MACK == hex_uint(UInt512, OSNMA_ANNEX_A_MACK[345660])
end

# Two words dated to one page of a subframe (both counted at TOW 345633, page 1).
function collect_two_words_on_one_page(state, first_field, second_field)
    collector = state.cache.subframe_collector
    collector.anchor_time = 345633
    collector.anchor_symbols = 0
    word(type) = UInt128(type) << 122
    odd(field) = UInt128(field) << (114 - 18 - 40)
    state = GNSSDecoder.collect_word(state, odd(first_field), word(4), 4, false)
    @test GNSSDecoder.has_page(collector, 1)
    @test collector.word_types == 1 << 3
    state = GNSSDecoder.collect_word(state, odd(second_field), word(2), 2, false)
    @test collector.pages == 0b10
    @test collector.word_types == 1 << 1
    return collector
end

@testset "Galileo OSNMA: two words dated to the same page" begin
    # The second discards what was collected instead of keeping two words for one page,
    # or merging its OSNMA field into the first's.
    first_field = 0x12_3456789a
    second_field = 0xab_cdef0123
    collector =
        collect_two_words_on_one_page(GalileoE1BDecoderState(2), first_field, second_field)
    @test collector.sections == 0b10
    @test collector.HKROOT == UInt128(second_field >> 32) << (8 * 13)
    @test collector.MACK == UInt512(second_field & 0xffffffff) << (32 * 13)
    # E5b-I discards the same way, and collects no OSNMA field.
    collector =
        collect_two_words_on_one_page(GalileoE5bDecoderState(2), first_field, second_field)
    @test collector.sections == 0
    @test iszero(collector.HKROOT) && iszero(collector.MACK)
end

@testset "Galileo OSNMA: states equal whatever symbols came before" begin
    # The time reference is compared as symbols since it, not as the running count.
    a, _, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    b, _, _ = decode_osnma_records(GalileoE1BDecoderState(2), OSNMA_E02_PARTS)
    b.cache.num_symbols[] += 250
    b.cache.subframe_collector.anchor_symbols += 250
    @test a == b
    b.cache.num_symbols[] += 1
    @test a != b
end

@testset "Galileo OSNMA: decode! is allocation-free" begin
    symbols = inav_symbol_stream(OSNMA_E02_PARTS)
    allocations = decode_allocations(() -> GalileoE1BDecoderState(2), symbols)
    @test allocations.fresh == 0 skip = !CHECK_ALLOCATIONS
    @test allocations.warm == 0 skip = !CHECK_ALLOCATIONS
    @test allocations.reset == 0 skip = !CHECK_ALLOCATIONS
    @test allocations.state.data.osnma.TOW == 345660
    @test copy_decode_allocations(() -> GalileoE1BDecoderState(2), symbols) == 0 skip =
        !CHECK_ALLOCATIONS
end
