using Random

BitIntegers.@define_integers 320

const GPSL1DATA = [
    uint4000"0x8baaa8beae7de8c0e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae7bd1c0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae79c94064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae77b6479aaaaa5555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8beae75aec500000a1f02d85ffffffffd7bc9904a35103943ee7972a0f43ab7fffff208baaa8beae73ee80e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae71d800100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae6fc74064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae6db307753509edab6e87b1abdfd6f2c2cb84d554e01250d045abb6b001394eab08baaa8beae6ba40510000960fd2789ffffff5a84366d2cdc02e9dc02f43b8b4b1557fffff208baaa8beae69ebc0e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae67d600100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae65ce8064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae63b54780502a400";
    uint4000"0x0363bfb000597bb47cf7fffbe84159f0eaa123802f84aaaae48baaa8beae61adc520000c9f02d876000000a57bc992ddc3f44b58d5fcbd59d51bfffffffac8baaa8beae5fec40e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae5ddac0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae5bcdc064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae59b987aaaaafaaaaaa95555555aaaaaaa95555555aaaaaaa95555555aaaaaaa308baaa8beae57aa4530000fe0fd27a00000000284366fb2ff3f47bc03b04ba9830d5ffffffac8baaa8beae55e580e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae53dc80100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae51c40064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae4fb787baaaacd55555435555550d55555435555550d55555435555550d55555108baaa8beae4daf05400007e0fd27a00000000284366fbde6fe89f29c092f53d5e088000008c8baaa8beae4bef40e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae49d9c0100c0660003861bf59b8e80864cfbccccc";
    uint4000"0xc5010ca84df264bc510429fa48baaa8beae47ca0064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae45be479aaaaa5555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8beae43a9455000049f02d876000000a57bc992d07616852504bee725d55928000008c8baaa8beae41e680e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae3fddc0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae3dc54064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae3bbe87caaaa4d55555435555550d55555435555550d55555435555550d55555108baaa8beae39a60560000160fd2789ffffff5a84366d223fe926d292add278574958000008c8baaa8beae37e280e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae35d400100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae33c30064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae31b747daaaa7aaaaaa95555555aaaaaaa95555555aaaaaaa95555555aaaaaaa308baaa8beae2fa8057000021f02d85ffffffffd7bc99044d4f1329d5c2342408582a7fffff20";
    uint4000"0x8baaa8beae2de7c0e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae2bdec0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae29c64064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae27b947eaaaa25555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8beae25a1c5800001e0fd27a00000000284366fb0625b42397c620ca2066007fffff208baaa8beae23e180e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae21d700100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae1fc1c064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae1db587f4444e11111127bbbbbb611111127bbbbbb61110600800000000003faac8baaa8beae1ba28737c3aafffffffffffffffffffffffffffffffffffffffffffffd5f81b448baaa8beae19ed40e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae17d080100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae15c80064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae13b3c79aaaaa555";
    uint4000"0x5556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8beae11ab4410000e60fd2789ffffff5a84366d225edcce4c3e450be054ca6ffffffac8baaa8beae0fe340e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae0dd5c0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae0bc2c064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beae09b68593333460eae9066b60003284366fbbb0e45fcc85ce66da87fc28e5568388baaa8beae07a54420000b9f02d876000000a57bc992d08b38141ba5466bb610b4f000000008baaa8beae05ea80e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beae03d380100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beae01cb0064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadffb985a0000760fd2789ffffff5a84366d24f3c05009db4c31d15f1708000008c8baaa8beadfda104300008e0fd27a00000000284366fb376afe489109d15c4ac2bc000000008baaa8beadfbe140e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beadf9d7c0100c0660003861bf59b8e80864cfbccccc";
    uint4000"0xc5010ca84df264bc510429fa48baaa8beadf7c40064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadf5b045b000041f02d85ffffffffd7bc9904756325ad0d196e36e8d469ffffffac8baaa8beadf3a744400000e0fd27a00000000284366fb07f24c07b2dd92942841497fffff208baaa8beadf1e880e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beadefd9c0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beadedc14064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadebba85c0000c1f02d85ffffffffd7bc9904a3a7f642b0bd25d7a022198000008c8baaa8beade9a2045000039f02d876000000a57bc992d61688c0f2cf334aad7ba53000000008baaa8beade7e680e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beade5d000100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beade3c70064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beade1b3479aaaaa5555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8beaddfa58460000660fd2789ffffff5a84366d2cb4c615cee6ef3ea234cee7fffff20";
    uint4000"0x8baaa8beadddea40e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beaddbd340100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beadd9cbc064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadd7b4c5d0000f60fd2789ffffff5a84366d2ce1586d4daf213f23afb1d000000008baaa8beadd5ac447000051f02d85ffffffffd7bc990477c9494e2389001002f5757fffff208baaa8beadd3ec00e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beadd1da80100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beadcfc5c064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadcdb185e0000a9f02d876000000a57bc992d5f3d37f8e64fcd56867d257fffff208baaa8beadcba684800006e0fd27a00000000284366fb85d8d4f9e518ecf1b7c9e0ffffffac8baaa8beadc9e940e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beadc7d480100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beadc5cc0064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadc3b7c5f00009e0f";
    uint4000"0xd27a00000000284366fb88525db4c29054efcd433a7fffff208baaa8beadc1af449000059f02d876000000a57bc992d89a21fcf1227270da0f7db000000008baaa8beadbfed40e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beadbddbc0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beadbbccc064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadb9b8840aaaab2aaaaabcaaaaaaf2aaaaabcaaaaaaf2aaaaabcaaaaaaf2aaaaabc8baaa8beadb7ab44a0000060fd2789ffffff5a84366d2237670279fb570b92fe353000000008baaa8beadb5e480e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beadb3dd80100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8beadb1c50064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beadafb6879aaaaa5555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8beadadae04b000031f02d85ffffffffd7bc9904ef5e76106f7c610fa2ff558000008c8baaa8beadabee40e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8beada9d8c0100c0660003861bf59b8e80864cfbccccc";
    uint4000"0xc5010ca84df264bc510429fa48baaa8beada7cb0064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8beada5bf47eaaaa25555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8beada3a844c0000b1f02d85ffffffffd7bc9904a2a212ac8475d9607982d7000000008baaa8beada1e780e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8bead9fdf40100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8bead9dc7c064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8bead9bbc074aaaaf2aaaaabcaaaaaaf2aaaaabcaaaaaaf2aaaaabcaaaaaaf2aaaaabc8baaa8bead99a484d0000860fd2789ffffff5a84366d24f51fb18f5784639a56b80000000008baaa8bead97e000e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8bead95d680100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8bead93c18064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8bead91b5c75aaaac5555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8bead8faa84e0000d9f02d876000000a57bc992db1722e05562a3efaa9dd528000008c";
    uint4000"0x8baaa8bead8de540e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8bead8bdc40100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8bead89c4c064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8bead87bbc76aaaa9aaaaaa95555555aaaaaaa95555555aaaaaaa95555555aaaaaaa308baaa8bead85a344f0000ee0fd27a00000000284366fbb370e85c78ed4199607d507fffff208baaa8bead83e300e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8bead81d580100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8bead7fc98064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8bead7dbdc79aaaaa5555556aaaaaaa55555556aaaaaaa55555556aaaaaaa55555559c8baaa8bead7baac500000a1f02d85ffffffffd7bc9904a35103943ee7972a0f43ab7fffff208baaa8bead79e500e9000f75555540aaaaaaf2aaaaabcaaaa0257fafbd4593dc273ffb9e8f48baaa8bead77d8c0100c0660003861bf59b8e80864cfbcccccc5010ca84df264bc510429fa48baaa8bead75c04064b410c9688d79f79cd40d52e77cdff5f32eba317a7ff29406c004370148baaa8bead73bb87753509eda";
]

@testset "GPS L1 C/A constructor" begin
    gpsl1 = GPSL1CA()

    state_1 = GPSL1CADecoderState(21)
    state_2 = GNSSDecoderState(gpsl1, 21)
    @test state_1.prn == state_2.prn &&
          state_1.raw_data == state_2.raw_data &&
          state_1.data == state_2.data &&
          state_1.constants == state_2.constants &&
          state_1.num_bits_since_time_reference == state_2.num_bits_since_time_reference &&
          state_1.is_polarity_inverted == state_2.is_polarity_inverted
end

@testset "GPS L1 C/A sync primitives" begin
    decoder = GPSL1CADecoderState(1)
    @test decoder.prn == 1
    @test GNSSDecoder.num_symbols_buffered(decoder) == 0
    @test isnothing(decoder.num_bits_since_time_reference)
    @test GNSSDecoder.calc_preamble_mask(decoder.constants) == 0b11111111

    # Push one soft symbol (positive ⇒ bit 0)
    state = GNSSDecoder.push_soft_bit!(decoder, 1.0f0)
    @test GNSSDecoder.num_symbols_buffered(state) == 1
    @test isnothing(state.num_bits_since_time_reference)
    @test GNSSDecoder.is_enough_buffered_symbols_to_decode(state) == false

    constants = GNSSDecoder.GPSL1CAConstants()
    @test constants.preamble == 0b10001011
    @test constants.preamble_length == 8
    @test constants.word_length == 30
    @test constants.sync_unit_length == 300

    # A 308-symbol soft buffer: the first subframe of the test capture and the
    # preamble of the next.
    # Use the package's UInt320 directly to avoid promotion mismatches against
    # the Main.UInt320 created by `BitIntegers.@define_integers 320` above —
    # those have distinct identities even though both are 320-bit primitives.
    PUInt320 = GNSSDecoder.UInt320
    subframe_window = PUInt320(GPSL1DATA[1] >> UInt(4000 - 308))
    window_mask = PUInt320(1) << UInt(308) - PUInt320(1)
    decoder = GPSL1CADecoderState(1)
    raw_buffer = subframe_window
    foreach(s -> GNSSDecoder.push_soft_bit!(decoder, s), to_soft_symbols(raw_buffer, 308))
    @test GNSSDecoder.is_enough_buffered_symbols_to_decode(decoder) == true
    # try_sync returns the packed buffer on a match (or nothing), rather than
    # stashing it in mutable cache state.
    buffer = GNSSDecoder.try_sync(decoder)
    @test buffer == raw_buffer

    state, resolved_buffer = GNSSDecoder.complement_buffer_if_necessary(decoder, buffer)
    @test state.is_polarity_inverted == false
    @test resolved_buffer == raw_buffer

    # Inverted: every bit flipped (180° polarity)
    decoder = GPSL1CADecoderState(1)
    raw_buffer = ~subframe_window & window_mask
    foreach(s -> GNSSDecoder.push_soft_bit!(decoder, s), to_soft_symbols(raw_buffer, 308))
    buffer = GNSSDecoder.try_sync(decoder)
    @test buffer == raw_buffer
    state, resolved_buffer = GNSSDecoder.complement_buffer_if_necessary(decoder, buffer)
    @test state.is_polarity_inverted == true
    @test resolved_buffer & window_mask == subframe_window

    # A preamble at both ends is not enough: the window must hold a HOW that
    # passes parity and the structural checks, in either polarity.
    @test GNSSDecoder.is_plausible_sync(decoder, buffer)
    @test GNSSDecoder.is_plausible_sync(decoder, subframe_window)
    for pattern in (constants.preamble, ~constants.preamble)
        bare = PUInt320(pattern) << UInt(300) + PUInt320(pattern)
        @test !GNSSDecoder.is_plausible_sync(decoder, bare)
    end

    # get_word reads the polarity-resolved buffer that decode_sync_unit
    # sees after sync. Pass a known buffer and check the word extraction.
    decoder = GPSL1CADecoderState(1)
    buffer =
        PUInt320(constants.preamble) << UInt(300) +
        PUInt320(constants.preamble) +
        PUInt320(1) << UInt(8)
    @test GNSSDecoder.get_word(buffer, decoder, 10) == 1
end

@testset "GPS L1 C/A test data decoding" begin
    decoder = GPSL1CADecoderState(25)

    e_values = zeros(31);
    e_values[25] = 0.006249904632568359
    t_0a_values = fill(507904, 31)
    δi_values = fill(0.017455023574651885, 31);
    δi_values[25] = 0.12939966841558787
    Ω_dot_values = zeros(31);
    Ω_dot_values[25] = 3.141616575226232e-7
    sv_healths = fill(0, 31)
    sqrt_A_values = fill(5153.70068359375, 31)
    Ω_0_values = [
        0.9309151162826294,
        -0.21355963682751117,
        -1.3601612153513243,
        -0.19503614470114108,
        -2.3907618634107664,
        -1.2934929722028254,
        2.939997392795146,
        2.9980856799254663,
        2.90515588043202,
        0.8703842943137864,
        -0.40818644534672865,
        -2.2915688083761583,
        1.9468114948902273,
        1.92800450094344,
        1.8790392050223226,
        -2.2747965111140833,
        -1.2333033261367568,
        0.8775070434848794,
        -1.1769426399279497,
        0.8237562967562418,
        -0.1811449300077196,
        0.8834358642497763,
        1.897445476448837,
        -0.15087727198112835,
        1.6921463411443713,
        1.9447060163771674,
        2.881117397807016,
        -2.266460359171323,
        -1.2251210965826247,
        -2.3375200717335782,
        2.9373462575418645,
    ]
    ω_values = [
        -1.2019776857552396,
        2.714100745441627,
        0.8899440473874415,
        0.4732911216521067,
        1.2949861317246272,
        -1.463009084475038,
        2.923551291154714,
        2.976520067208277,
        1.459411195454233,
        0.5908353955800706,
        0.6840685457664337,
        -0.8127667625180299,
        1.5061837527246984,
        -2.0994983848320645,
        -0.7419976674097294,
        -0.38597817856898975,
        -2.7500264556516596,
        -2.4382575937528643,
        -0.39128456865286465,
        1.3146076784579506,
        -2.6488990718159213,
        -1.82339682329378,
        2.8824027059281154,
        -0.6395231817932232,
        -1.2294114490987422,
        0.9676722320954713,
        -1.6511730252070136,
        -2.057136771340827,
        -1.3434334844256162,
        1.4131749322482823,
        -1.1938287873266253,
    ]
    M_0_values = [
        0.7772687393343071,
        1.8146314862965967,
        1.4561147845912032,
        -1.6325469181548915,
        -2.025272215345597,
        -2.302044518971553,
        -0.004539025182903811,
        -0.6746275980902107,
        -0.9311753986672926,
        2.675434018291522,
        -0.14266433285067617,
        0.18639551854437897,
        2.4951422152942526,
        2.095625233145465,
        2.600880155155299,
        -2.332779561769453,
        2.86441326082409,
        -2.204820247384678,
        2.1227365459376077,
        -2.0576318696322295,
        -0.9285714512995756,
        2.953611472287631,
        1.5835962280078775,
        -2.3064959095098363,
        -0.9196229803655571,
        1.1444365533932548,
        -2.7133509823709856,
        -2.994534978790226,
        -0.8758738183344963,
        -2.562498053346696,
        -0.07783042512675355,
    ]
    af0_values = zeros(31);
    af0_values[25] = 0.00043487548828125
    af1_values = zeros(31);
    af1_values[25] = 2.4920154828578234e-9
    # Listed in the order the decoder inserts entries into the almanac
    # Dictionary (subframe-4 pages 2-5, 7-10 interleaved with subframe-5
    # pages 1-24). Dictionaries.jl `==` is order-sensitive.
    prns = [
        16,
        17,
        18,
        19,
        20,
        21,
        22,
        23,
        24,
        1,
        25,
        2,
        26,
        3,
        27,
        4,
        28,
        5,
        6,
        29,
        7,
        30,
        8,
        31,
        9,
        10,
        11,
        12,
        13,
        14,
        15,
    ]
    test_almanac_data = Dictionary{Int64,GNSSDecoder.GPSL1CAAlmanac}(
        prns,
        [
            GNSSDecoder.GPSL1CAAlmanac(;
                e = e_values[prn],
                t_oa = t_0a_values[prn],
                δ_i = δi_values[prn],
                Ω_dot = Ω_dot_values[prn],
                sv_health = sv_healths[prn],
                sqrt_A = sqrt_A_values[prn],
                Ω_0 = Ω_0_values[prn],
                ω = ω_values[prn],
                M_0 = M_0_values[prn],
                a_f0 = af0_values[prn],
                a_f1 = af1_values[prn],
            ) for prn in prns
        ],
    )
    test_data = GNSSDecoder.GPSLNAVData(;
        last_subframe_id = 3,
        integrity_status_flag = false,
        TOW = 43333 * 6,
        alert_flag = false,
        anti_spoof_flag = false,
        # Rebased to preamble_length at every data promotion (see promote_data)
        num_bits_since_time_reference_at_last_TOW = 8,
        WN = 58,
        code_on_L2 = 1,
        URA_index = 0,
        sv_health = 0,
        IODC = 1,
        L2_P_data_flag = false,
        T_GD = 9.313225746154785e-10,
        t_oc = 266400,
        a_f2 = 2.9976021664879227e-15,
        a_f1 = 1.0431904229335487e-9,
        a_f0 = 8.355360478162766e-6,
        IODE_subframe2 = 1,
        C_rs = 6,
        Δn = 1.1702987476403108e-8,
        M_0 = 0.7425089733705321,
        C_uc = 1.000240445137024e-6,
        e = 0.09999999997671694,
        C_us = 2.000480890274048e-6,
        sqrt_A = 5153.700811386108,
        t_oe = 266400,
        fit_interval = false,
        AODO = 27900,
        C_ic = 3.0007213354110718e-6,
        Ω_0 = 1.6162756322990954,
        C_is = 3.999099135398865e-6,
        i_0 = 1.0717994640412103,
        C_rc = 5,
        ω = -1.2294114827458582,
        Ω_dot = 3.1415915741848384e-7,
        IODE_subframe3 = 1,
        IDOT = 3.142988060925545e-10,
        α_0 = 4.6566128730773926e-9,
        α_1 = 1.4901161193847656e-8,
        α_2 = -5.960464477539063e-8,
        α_3 = -5.960464477539063e-8,
        β_0 = 79872.0,
        β_1 = 65536.0,
        β_2 = -65536.0,
        β_3 = -393216.0,
        A_0 = 0.00024970434606075287,
        A_1 = 1.000000082740371e-9,
        Δt_LS = 18,
        t_ot = 507904,
        WN_t = 58,
        WN_LSF = 56,
        DN = 2,
        Δt_LSF = 18,
        sv_config = [4*ones(31); 1],
        sv_health_sf4_25 = [fill(0, 7); 63],
        almanacs = test_almanac_data,
        sv_health_sf5_25 = fill(0, 24),
        t_oa = 507904,
        WN_a = 58,
    )

    # Convert the hard-bit chunks into ±1.0f0 soft symbols at the test
    # boundary. Each chunk is 4000 bits = 500 bytes.
    state = reduce(
        (dec, data) ->
            decode!(dec, to_soft_symbols(data, sizeof(data) * 8), sizeof(data) * 8),
        GPSL1DATA;
        init = decoder,
    )
    @test all(
        field -> getfield(state.data, field) == getfield(test_data, field),
        fieldnames(GNSSDecoder.GPSLNAVData),
    )
    @test is_sat_healthy(state) == true

    # 180° polarity flip: bit-invert the hard literal then convert to soft symbols.
    decoder2 = GPSL1CADecoderState(25)
    state = reduce(
        (dec, data) ->
            decode!(dec, to_soft_symbols(~data, sizeof(data) * 8), sizeof(data) * 8),
        GPSL1DATA;
        init = decoder2,
    )
    @test all(
        field -> getfield(state.data, field) == getfield(test_data, field),
        fieldnames(GNSSDecoder.GPSLNAVData),
    )
    @test is_sat_healthy(state) == true

    # test confirm_data, at the epoch `data` was promoted at (the counter
    # re-anchors to `preamble_length` there), so that `data` predicts the TOW
    # `raw_data` carries
    max_vote = 1
    state = GNSSDecoder.GNSSDecoderState(
        state;
        num_bits_since_time_reference = state.constants.preamble_length,
    )
    state = GNSSDecoder.confirm_data(state, max_vote)
    state = GNSSDecoder.GNSSDecoderState(
        state;
        raw_data = GNSSDecoder.GPSLNAVData(state.data, C_ic = state.data.C_ic+1),
    )
    state = GNSSDecoder.confirm_data(state, max_vote)
    @test state.data.C_ic == test_data.C_ic # erroneous data not accepted
    state = GNSSDecoder.GNSSDecoderState(
        state;
        raw_data = GNSSDecoder.GPSLNAVData(state.data, C_ic = state.data.C_ic+1),
    )
    state = GNSSDecoder.confirm_data(state, max_vote)
    @test state.data.C_ic == test_data.C_ic # erroneous data not accepted
    state = GNSSDecoder.GNSSDecoderState(
        state;
        raw_data = GNSSDecoder.GPSLNAVData(state.data, C_ic = state.data.C_ic+1),
    )
    state = GNSSDecoder.confirm_data(state, max_vote)
    @test state.data.C_ic == test_data.C_ic+1 # erroneous data accepted as it has been provided more often than true data
end

@testset "confirm_data branches" begin
    # Setup: create a base state with valid data
    decoder = GPSL1CADecoderState(1)
    state = reduce(
        (dec, data) ->
            decode!(dec, to_soft_symbols(data, sizeof(data) * 8), sizeof(data) * 8),
        GPSL1DATA;
        init = decoder,
    )
    base_data = state.data
    # At the epoch `data` was promoted at, so that a validated `data` predicts
    # `base_data.TOW` (see "TOW that the validated data does not predict").
    state = GNSSDecoder.GNSSDecoderState(
        state;
        num_bits_since_time_reference = state.constants.preamble_length,
    )
    # A vote round clears `raw_data` but carries the TOW reference across.
    cleared = GNSSDecoder.GPSLNAVData(;
        TOW = base_data.TOW,
        num_bits_since_time_reference_at_last_TOW = base_data.num_bits_since_time_reference_at_last_TOW,
    )

    # Branch 1: New IODC (not in cache) and empty data - should use data immediately
    @testset "new IODC and empty data - uses data immediately" begin
        # Start with empty cache (fresh GPSL1CACache resets soft_buffer too)
        state_empty_cache = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache(),
            raw_data = base_data,
            data = GNSSDecoder.GPSLNAVData(),
        )
        result = GNSSDecoder.confirm_data(state_empty_cache)
        @test result.data == base_data  # data is used
        @test length(result.cache.old_data) == 1  # added to cache
        @test result.cache.old_data[1].vote == 0  # initial vote is 0
        @test result.cache.old_data[1].data == base_data
    end

    # Branch 2: Same IODC but different data - adds to cache, doesn't use data yet
    @testset "same IODC different data - adds to cache, doesn't use" begin
        existing_data = GNSSDecoder.GPSLNAVData(base_data; C_ic = base_data.C_ic + 1.0)
        state_with_cache = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([
                GNSSDecoder.VotedGPSLNAVData(5, existing_data),
            ]),
            raw_data = base_data,  # different data, same IODC
            data = GNSSDecoder.GPSLNAVData(),
        )
        result = GNSSDecoder.confirm_data(state_with_cache)
        @test result.data == GNSSDecoder.GPSLNAVData()  # data NOT used (empty)
        @test result.raw_data == cleared  # raw_data reset
        @test length(result.cache.old_data) == 2  # new entry added
        @test result.cache.old_data[2].vote == 0  # new entry has vote 0
        @test result.cache.old_data[2].data == base_data
    end

    # Branch 3: Matching entry exists but another entry has higher score - rejects data
    @testset "matching entry with lower score than best - rejects data" begin
        high_score_data = GNSSDecoder.GPSLNAVData(base_data; C_ic = base_data.C_ic + 1.0)
        low_score_data = base_data
        state_with_competing = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([
                GNSSDecoder.VotedGPSLNAVData(10, high_score_data),  # higher score
                GNSSDecoder.VotedGPSLNAVData(2, low_score_data),    # lower score, matches raw_data
            ]),
            raw_data = base_data,  # matches low_score_data
            data = high_score_data,  # currently using high score data
        )
        result = GNSSDecoder.confirm_data(state_with_competing)
        @test result.data == high_score_data  # data NOT changed (still high score data)
        @test result.raw_data == cleared  # raw_data reset
        @test result.cache.old_data[2].vote == 3  # vote incremented from 2 to 3
    end

    # Branch 4: Matching entry has best (or tied best) score - uses data
    @testset "matching entry with best score - uses data" begin
        state_with_match = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([GNSSDecoder.VotedGPSLNAVData(5, base_data)]),
            raw_data = base_data,
            data = GNSSDecoder.GPSLNAVData(),
        )
        result = GNSSDecoder.confirm_data(state_with_match)
        @test result.data == base_data  # data is used
        @test result.cache.old_data[1].vote == 6  # vote incremented from 5 to 6
    end

    # Branch 5: Matching entry at max_vote - removes other entries
    @testset "max_vote reached - removes other entries" begin
        other_data = GNSSDecoder.GPSLNAVData(base_data; C_ic = base_data.C_ic + 1.0)
        state_at_max = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([
                GNSSDecoder.VotedGPSLNAVData(20, base_data),  # already at max_vote (20)
                GNSSDecoder.VotedGPSLNAVData(5, other_data),  # should be removed
            ]),
            raw_data = base_data,
            data = GNSSDecoder.GPSLNAVData(),
        )
        result = GNSSDecoder.confirm_data(state_at_max)
        @test result.data == base_data  # data is used
        @test length(result.cache.old_data) == 1  # only one entry remains
        @test result.cache.old_data[1].vote == 20  # stays at max_vote (capped)
        @test result.cache.old_data[1].data == base_data
    end

    # Branch 6: max_vote reached but only one entry - doesn't try to remove
    @testset "max_vote reached with single entry - keeps entry" begin
        state_single_max = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([GNSSDecoder.VotedGPSLNAVData(19, base_data)]),
            raw_data = base_data,
            data = GNSSDecoder.GPSLNAVData(),
        )
        result = GNSSDecoder.confirm_data(state_single_max)
        @test result.data == base_data
        @test length(result.cache.old_data) == 1
        @test result.cache.old_data[1].vote == 20
    end

    # Branch 7: Vote capped at max_vote
    @testset "vote capped at max_vote" begin
        state_at_max = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([GNSSDecoder.VotedGPSLNAVData(20, base_data)]),
            raw_data = base_data,
            data = GNSSDecoder.GPSLNAVData(),
        )
        result = GNSSDecoder.confirm_data(state_at_max)
        @test result.cache.old_data[1].vote == 20  # stays at max, doesn't overflow
    end

    # Once `data` is validated, a TOW counts as the same broadcast only if it
    # advanced by 6 s per 300 symbols since the promotion, not merely forward:
    # otherwise a wrong TOW takes over the established entry's votes.
    @testset "TOW that the validated data does not predict - adds to cache, doesn't use" begin
        wrong = GNSSDecoder.GPSLNAVData(base_data; TOW = base_data.TOW + 189978)
        established() =
            GNSSDecoder.GPSL1CACache([GNSSDecoder.VotedGPSLNAVData(20, base_data)])
        result = GNSSDecoder.confirm_data(
            GNSSDecoder.GNSSDecoderState(
                state;
                cache = established(),
                raw_data = wrong,
                data = base_data,
            ),
        )
        @test result.data == base_data  # data NOT changed
        @test result.raw_data.TOW == wrong.TOW  # the reference survives the clear
        @test length(result.cache.old_data) == 2
        @test result.cache.old_data[1].vote == 20
        @test result.cache.old_data[2].vote == 0

        # One subframe on, the +6 s TOW is the predicted one...
        next = GNSSDecoder.GPSLNAVData(base_data; TOW = base_data.TOW + 6)
        at_next = GNSSDecoder.GNSSDecoderState(
            state;
            cache = established(),
            raw_data = next,
            data = base_data,
            num_bits_since_time_reference = 308,
        )
        result = GNSSDecoder.confirm_data(at_next)
        @test result.data.TOW == next.TOW
        @test result.num_bits_since_time_reference == 8
        # ...but not at a counter value off the 300-symbol grid, where no
        # subframe can start...
        off_grid = GNSSDecoder.GNSSDecoderState(
            at_next;
            cache = established(),
            num_bits_since_time_reference = 309,
        )
        @test GNSSDecoder.confirm_data(off_grid).data == base_data
        # (`align_time_reference_counter` keeps the counter on that grid at every
        # sync, so the decode loop never gets here off it.) The honest TOW
        # still meets the prediction after the TOW reference was replaced by
        # a confirmed candidate, and the promotion clears the flag...
        replaced = GNSSDecoder.GNSSDecoderState(
            at_next;
            cache = GNSSDecoder.GPSL1CACache(
                established();
                tow_reference_is_replaced = true,
            ),
        )
        result = GNSSDecoder.confirm_data(replaced)
        @test result.data.TOW == next.TOW
        @test result.num_bits_since_time_reference == 8
        @test !result.cache.tow_reference_is_replaced
        # ...while a wrong pair of HOWs that agree with each other replaces
        # the reference just the same, but does not meet the prediction, so it
        # cannot take over the established votes.
        wrong_pair = GNSSDecoder.GNSSDecoderState(
            replaced;
            cache = GNSSDecoder.GPSL1CACache(
                established();
                tow_reference_is_replaced = true,
            ),
            raw_data = GNSSDecoder.GPSLNAVData(base_data; TOW = base_data.TOW + 189990),
        )
        result = GNSSDecoder.confirm_data(wrong_pair)
        @test result.data == base_data
        @test result.cache.old_data[1].vote == 20
        # If nothing vouched for `data` (it came from the first HOW after a
        # reset), the replacement wins instead, even behind the entry's TOW.
        unvouched = GNSSDecoder.GNSSDecoderState(
            wrong_pair;
            cache = GNSSDecoder.GPSL1CACache(
                established();
                tow_reference_is_replaced = true,
                data_tow_is_vouched = false,
            ),
            raw_data = GNSSDecoder.GPSLNAVData(base_data; TOW = base_data.TOW - 600),
        )
        result = GNSSDecoder.confirm_data(unvouched)
        @test result.data.TOW == base_data.TOW - 600

        # Week crossover: the predicted TOW wraps, and the week number must
        # have advanced with it.
        last_of_week = GNSSDecoder.GPSLNAVData(base_data; TOW = 604794)
        rolled(WN) = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([
                GNSSDecoder.VotedGPSLNAVData(20, last_of_week),
            ]),
            raw_data = GNSSDecoder.GPSLNAVData(base_data; TOW = 6, WN),
            data = last_of_week,
            num_bits_since_time_reference = 608,
        )
        @test GNSSDecoder.confirm_data(rolled(base_data.WN + 1)).data.TOW == 6
        @test GNSSDecoder.confirm_data(rolled(base_data.WN)).data == last_of_week
    end

    # Edge case: Different IODC added to non-empty cache
    @testset "different IODC added to existing cache" begin
        existing_data = GNSSDecoder.GPSLNAVData(base_data; IODC = 1023)
        new_data = base_data  # has different IODC
        state_diff_iodc = GNSSDecoder.GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache([
                GNSSDecoder.VotedGPSLNAVData(20, existing_data),
            ]),
            raw_data = new_data,
            data = existing_data,
        )
        result = GNSSDecoder.confirm_data(state_diff_iodc)
        @test result.data == existing_data  # data NOT changed (still high score data)
        @test result.raw_data == cleared  # raw_data reset
        @test length(result.cache.old_data) == 2  # both entries kept
        @test result.cache.old_data[1].data.IODC == 1023  # old entry preserved
        @test result.cache.old_data[2].data == new_data  # new entry added
        state_diff_iodc = GNSSDecoder.GNSSDecoderState(result; raw_data = new_data)
        result = GNSSDecoder.confirm_data(state_diff_iodc)
        @test result.data == new_data  # new IODC data is used now
        @test result.raw_data == new_data  # raw_data is not reset
        @test length(result.cache.old_data) == 2  # both entries kept
        @test result.cache.old_data[1].data.IODC == 1023  # old entry preserved
        @test result.cache.old_data[2].data == new_data  # new entry preserved
    end
end

@testset "GPS L1 C/A TOW plausibility screen (issue #82)" begin
    # Arguments: 17-bit TOW count, reference TOW (s), time-reference counter reading when
    # the reference was decoded (anchor), current time-reference counter reading.
    is_plausible = GNSSDecoder.is_plausible_TOW

    # Out-of-week counts are impossible regardless of history: the HOW count
    # rolls over after 100799 (IS-GPS-200N, Section 20.3.3.2). 116459 is the
    # false-lock count from issue #82.
    @test !is_plausible(116459, nothing, nothing, nothing)
    @test !is_plausible(116459, 43333 * 6, 8, 308)
    @test !is_plausible(100800, 100799 * 6, 8, 308)

    # Nothing vouches for a count without a reference, or without the elapsed
    # symbols since it: `read_how_word` holds such a count as a candidate.
    @test !is_plausible(43333, nothing, nothing, nothing)
    @test !is_plausible(43333, nothing, 8, 308)
    @test !is_plausible(43334, 43333 * 6, nothing, nothing)
    @test !is_plausible(43334, 43333 * 6, 8, nothing)

    # Exact screen while the time-reference counter runs: the TOW must advance by
    # 6 s per 300 elapsed symbols. One subframe...
    @test is_plausible(43334, 43333 * 6, 8, 308)
    # ...missed subframes (the counter keeps running through them)...
    @test is_plausible(43336, 43333 * 6, 8, 908)
    # ...a day-long decode gap (14400 subframes)...
    @test is_plausible(43333 + 14400, 43333 * 6, 8, 8 + 86400 * 50)
    # ...and the week crossover, also across a gap.
    @test is_plausible(0, 100799 * 6, 8, 308)
    @test is_plausible(1, 100798 * 6, 8, 908)
    # A lock off the 300-symbol frame grid cannot be the same signal...
    @test !is_plausible(43334, 43333 * 6, 8, 309)
    # ...an aligned one must carry exactly the predicted count...
    @test !is_plausible(43335, 43333 * 6, 8, 308)
    @test !is_plausible(43333, 43333 * 6, 8, 308)
    # ...and time must actually have passed.
    @test !is_plausible(43334, 43333 * 6, 8, 8)

    # Before the counter runs, the elapsed symbols are known for a reference
    # set at the previous sync only: one subframe.
    elapsed_since = GNSSDecoder.elapsed_since
    @test elapsed_since(8, 908, false) == 900
    @test elapsed_since(nothing, nothing, true) == 300
    @test isnothing(elapsed_since(nothing, nothing, false))

    # HOW structure (IS-GPS-200N 20.3.3.2), independent of any history: the
    # transmitted parity bits 29-30 are zero, and the subframe ID follows the
    # count, which stamps the start of the next subframe.
    well_formed = GNSSDecoder.is_well_formed_HOW
    @test well_formed(UInt(0b1100), 43201, 1)
    @test well_formed(UInt(0), 43205, 5)
    @test well_formed(UInt(0), 0, 5)  # the last subframe of the week
    @test well_formed(UInt(0), 1, 1)
    @test !well_formed(UInt(0b01), 43201, 1)
    @test !well_formed(UInt(0b10), 43201, 1)
    @test !well_formed(UInt(0), 43201, 2)
    @test !well_formed(UInt(0), 43201, 6)
    @test !well_formed(UInt(0), 43200, 0)
    @test !well_formed(UInt(0), 116459, mod(116459 - 1, 5) + 1)
end

@testset "GPS L1 C/A HOW screening in read_tlm_and_how_words" begin
    # Build parity-valid TLM and HOW words. The six parity bits of a word are
    # unique given its 24 source data bits and bits 29-30 of the previous
    # word, so they can be found by search; a set bit 30 in the previous word
    # additionally complements the transmitted data bits (IS-GPS-200 20.3.5).
    function make_word(source_data24; prev29 = false, prev30 = false)
        data24 = prev30 ? ~UInt(source_data24) & 0xFFFFFF : UInt(source_data24)
        for parity = UInt(0):UInt(63)
            word = data24 << 6 | parity
            GNSSDecoder.check_gpsl1_parity(word, prev29, prev30) && return word
        end
        error("no parity solution for the given word")
    end

    PUInt320 = GNSSDecoder.UInt320
    # The HOW's two `t` bits are solved for so that its parity bits 29-30 are
    # zero, or so that they are not.
    function make_buffer(
        TOW_count;
        subframe_id = mod(TOW_count - 1, 5) + 1,
        zero_parity_end = true,
        break_parity = false,
    )
        tlm = make_word(UInt(0b10001011) << 16)
        how_for(t) = make_word(
            UInt(TOW_count) << 7 | UInt(subframe_id) << 2 | UInt(t);
            prev29 = GNSSDecoder.get_bit(tlm, 30, 29),
            prev30 = GNSSDecoder.get_bit(tlm, 30, 30),
        )
        how = first(w for w in how_for.(0:3) if (w & 3 == 0) == zero_parity_end)
        break_parity && (how ⊻= UInt(1) << 10)
        PUInt320(tlm) << (30 * 9 + 8) | PUInt320(how) << (30 * 8 + 8)
    end

    # A state holding a confirmed TOW reference, optionally a candidate, at a
    # given time-reference counter reading. `new` says the reference was set at the
    # previous sync.
    function with_TOW(
        state,
        TOW;
        anchor = nothing,
        num_bits = nothing,
        new = false,
        candidate = (-1, -1),
    )
        GNSSDecoder.GNSSDecoderState(
            state;
            raw_data = GNSSDecoder.GPSLNAVData(
                state.raw_data;
                TOW,
                num_bits_since_time_reference_at_last_TOW = anchor,
            ),
            cache = GNSSDecoder.GPSL1CACache(
                state.cache;
                tow_is_new = new,
                tow_is_confirmed = true,
                candidate_TOW = candidate[1],
                candidate_TOW_anchor = candidate[2],
            ),
            num_bits_since_time_reference = num_bits,
        )
    end
    read_how(state, TOW_count; kw...) =
        GNSSDecoder.read_tlm_and_how_words(state, make_buffer(TOW_count; kw...))
    at_counter(state, num_bits) =
        GNSSDecoder.GNSSDecoderState(state; num_bits_since_time_reference = num_bits)
    is_fresh(state) = GNSSDecoder.is_TOW_from_this_subframe(state)

    fresh = GPSL1CADecoderState(1)

    # Cold start: no single HOW is enough. A well-formed one becomes the
    # reference, but unconfirmed, so not fresh: `raw_data` shows it (and its
    # subframe ID is used to decode the subframe's words), `data` cannot be
    # promoted from it. The next sync's HOW, one count on, confirms it.
    state = read_how(fresh, 43334)
    @test !is_fresh(state)
    @test state.raw_data.TOW == 43334 * 6
    @test state.raw_data.last_subframe_id == 4
    @test !state.cache.tow_is_confirmed
    confirmed = read_how(state, 43335)
    @test is_fresh(confirmed)
    @test confirmed.raw_data.TOW == 43335 * 6
    @test isnothing(confirmed.raw_data.num_bits_since_time_reference_at_last_TOW)
    @test confirmed.raw_data.last_subframe_id == 5
    @test confirmed.raw_data.alert_flag == false
    @test confirmed.raw_data.anti_spoof_flag == false
    @test confirmed.cache.tow_is_confirmed
    # ...and the reference set at the previous sync vouches for the next count.
    state = read_how(confirmed, 43336)
    @test is_fresh(state)
    @test state.raw_data.TOW == 43336 * 6

    # Before confirmation, any other count replaces the reference: two HOWs
    # must agree.
    state = read_how(read_how(fresh, 43334), 43336)
    @test !is_fresh(state)
    @test state.raw_data.TOW == 43336 * 6
    @test !state.cache.tow_is_confirmed
    @test is_fresh(read_how(state, 43337))
    # Without a counter, the elapsed symbols are known for one sync only: a
    # HOW failing parity in between leaves a gap of unknown length.
    state = read_how(read_how(fresh, 43334), 43335; break_parity = true)
    @test state.raw_data.TOW == 43334 * 6
    @test !is_fresh(read_how(state, 43336))
    gap = read_how(confirmed, 43337; break_parity = true)
    @test !is_fresh(read_how(gap, 43338))

    # Once confirmed, a disagreeing HOW is held as the candidate instead, and
    # the reference stays...
    state = read_how(confirmed, 43400)
    @test !is_fresh(state)
    @test state.raw_data.TOW == 43335 * 6
    @test state.cache.candidate_TOW == 43400 * 6
    @test state.cache.candidate_TOW_anchor == -1
    # ...until the next HOW: a counter-less candidate is good for one sync.
    @test read_how(state, 43401).raw_data.TOW == 43401 * 6
    @test read_how(state, 43401).cache.tow_reference_is_replaced
    @test read_how(state, 43400; break_parity = true).cache.candidate_TOW == -1

    # Malformed HOWs are rejected outright, as if they failed parity: an
    # out-of-week count (issue #82's 698754 s of week), parity bits 29-30 not
    # zero, a subframe ID outside 1-5 or not the one the count implies. Their
    # subframe ID is not trusted, so no words of the subframe are decoded.
    for bad_how in (
        make_buffer(116459),
        make_buffer(43334; zero_parity_end = false),
        make_buffer(43334; subframe_id = 1),
        make_buffer(43334; subframe_id = 7),
        make_buffer(43334; break_parity = true),
    )
        state = GNSSDecoder.read_tlm_and_how_words(fresh, bad_how)
        @test !is_fresh(state)
        @test isnothing(state.raw_data.TOW)
        @test state.cache.candidate_TOW == -1
        @test state.raw_data.last_subframe_id == 0
    end

    # Once the time-reference counter runs (after the first data promotion), the exact
    # elapsed-symbols screen applies. The reference was anchored at counter
    # value 8, so at counter 308 (one subframe later) only the +6 s TOW fits
    # the frame grid, and the accepted TOW records the counter value as its
    # own anchor...
    anchored = with_TOW(fresh, 43333 * 6; anchor = 8, num_bits = 308)
    state = read_how(anchored, 43334)
    @test is_fresh(state)
    @test state.raw_data.TOW == 43334 * 6
    @test state.raw_data.num_bits_since_time_reference_at_last_TOW == 308
    # ...a small jump is rejected, and leaves the reference in place...
    state = read_how(anchored, 43335)
    @test !is_fresh(state)
    @test state.raw_data.TOW == 43333 * 6
    @test state.raw_data.num_bits_since_time_reference_at_last_TOW == 8
    @test state.cache.candidate_TOW == 43335 * 6
    @test state.cache.candidate_TOW_anchor == 308
    # ...while a day-long decode gap with tracking maintained (e.g. a
    # concealed satellite in a vector-tracking receiver) is accepted on the
    # first reappearing subframe.
    concealed = with_TOW(fresh, 43333 * 6; anchor = 8, num_bits = 8 + 86400 * 50)
    @test read_how(concealed, 43333 + 14400).raw_data.TOW == (43333 + 14400) * 6

    # After a HOW that fails parity or the screen, the reference is kept, so
    # the next HOW is screened against it over the two subframes since:
    # the honest count (+2) is accepted, an arbitrary one is not.
    for bad in ((; TOW_count = 43334, break_parity = true), (; TOW_count = 43400))
        rejected =
            read_how(anchored, bad.TOW_count; break_parity = get(bad, :break_parity, false))
        @test !is_fresh(rejected)
        @test rejected.raw_data.TOW == 43333 * 6
        @test rejected.raw_data.num_bits_since_time_reference_at_last_TOW == 8
        recovered = read_how(at_counter(rejected, 608), 43335)
        @test is_fresh(recovered)
        @test recovered.raw_data.TOW == 43335 * 6
        @test recovered.raw_data.num_bits_since_time_reference_at_last_TOW == 608
        @test recovered.cache.candidate_TOW == -1
        @test !recovered.cache.tow_reference_is_replaced
        @test !is_fresh(read_how(at_counter(rejected, 608), 43336))
        @test !is_fresh(read_how(at_counter(rejected, 608), 43334))
    end

    # A genuine discontinuity — here a symbol slip, which moves the counter
    # off the 300-symbol grid — fails every honest HOW against the reference.
    # Two consecutive ones that agree with each other replace it...
    slipped = at_counter(anchored, 309)
    first_after = read_how(slipped, 43334)
    @test !is_fresh(first_after)
    @test first_after.raw_data.TOW == 43333 * 6
    second_after = read_how(at_counter(first_after, 609), 43335)
    @test is_fresh(second_after)
    @test second_after.raw_data.TOW == 43335 * 6
    @test second_after.raw_data.num_bits_since_time_reference_at_last_TOW == 609
    @test second_after.cache.tow_reference_is_replaced
    # ...also across a HOW that fails parity in between: a candidate anchored
    # to the running counter is checked over however many subframes passed.
    gap = read_how(at_counter(first_after, 609), 43335; break_parity = true)
    @test gap.cache.candidate_TOW == 43334 * 6
    @test is_fresh(read_how(at_counter(gap, 909), 43336))
    # A disagreeing HOW in between restarts the confirmation.
    other = read_how(at_counter(first_after, 609), 43400)
    @test !is_fresh(other)
    @test other.cache.candidate_TOW == 43400 * 6
    @test !is_fresh(read_how(at_counter(other, 909), 43336))
end

@testset "GPS L1 C/A HOW errors in a real bit stream" begin
    # The PRN 25 capture above, continued with subframes re-encoded from its
    # own: one real subframe per ID 1-5 supplies the 24 source bits of each
    # word, the HOW (and, across the week crossover, the week number) is
    # rewritten, and the parity is computed again (IS-GPS-200N 20.3.5). That is
    # what a HOW looks like to the decoder when bit errors on a weak signal
    # happen to turn it into another parity-valid word.
    bits = reduce(vcat, [to_soft_symbols(d, sizeof(d) * 8) .< 0 for d in GPSL1DATA])
    soft(b) = Float32[x ? -1 : 1 for x in b]
    to_uint(b) = foldl((a, x) -> a << 1 | UInt(x), b; init = UInt(0))
    from_uint(v, n) = [isodd(v >> (n - k)) for k = 1:n]

    # Source data bits of each word: a set bit 30 of the previous word
    # complements a word's data bits.
    function source_words(subframe)
        words = [to_uint(subframe[(30w-29):30w]) for w = 1:10]
        [
            w == 1 || iseven(words[w-1]) ? words[w] >> 6 : ~words[w] >> 6 & 0xFFFFFF for
            w = 1:10
        ]
    end
    function encode_word(source, prev)
        data = isodd(prev) ? ~source & 0xFFFFFF : source
        parity = findfirst(
            p -> GNSSDecoder.check_gpsl1_parity(
                data << 6 | p,
                isodd(prev >> 1),
                isodd(prev),
            ),
            UInt(0):UInt(63),
        )
        data << 6 | UInt(parity - 1)
    end
    # Words 2 and 10 end in the two `t` bits, solved for so that parity bits
    # 29-30 are zero (20.3.3.2).
    function encode_subframe(source)
        words = UInt[]
        for (w, data) in enumerate(source)
            prev = w == 1 ? UInt(0) : words[end]
            push!(
                words,
                w in (2, 10) ?
                first(
                    word for word in (encode_word(data & ~UInt(3) | t, prev) for t = 0:3) if
                    word & 3 == 0
                ) : encode_word(data, prev),
            )
        end
        reduce(vcat, from_uint.(words, 30))
    end

    # The subframes: a preamble at either end, and every word passing parity,
    # which is when re-encoding reproduces them (the stream also matches the
    # preamble 20 bits into many subframes).
    preamble = from_uint(0x8b, 8)
    starts = [
        i for i = 1:(length(bits)-307) if bits[i:(i+7)] == preamble &&
            bits[(i+300):(i+307)] == preamble &&
            encode_subframe(source_words(bits[i:(i+299)])) == bits[i:(i+299)]
    ]
    @test length(starts) == 133
    @test all(==(300), diff(starts))
    templates = Dict{Int,Vector{UInt}}()
    for i in starts
        source = source_words(bits[i:(i+299)])
        get!(templates, Int(source[2] >> 2 & 7), source)
    end
    @test sort(collect(keys(templates))) == 1:5

    # The subframe whose HOW should carry `count`, i.e. which ends at TOW
    # `6 * count` (its ID follows from that), carrying `how_count` instead.
    # `WN` rewrites the week number, for a subframe 1.
    function subframe(count; how_count = count, WN = nothing, break_parity = false)
        id = mod(count - 1, 5) + 1
        source = copy(templates[id])
        source[2] =
            UInt(mod(how_count, 100800)) << 7 | source[2] & 0b1100000 | UInt(id) << 2
        isnothing(WN) || id != 1 || (source[3] = source[3] & 0x3FFF | UInt(WN) << 14)
        sf = encode_subframe(source)
        break_parity && (sf[40] = !sf[40])
        sf
    end

    # The real stream up to the end of its last complete subframe.
    prefix = bits[1:(starts[end]+299)]
    last_count = Int(source_words(bits[starts[end]:(starts[end]+299)])[2] >> 7)
    WN = Int(templates[1][3] >> 14)
    from_prefix() = decode!(GPSL1CADecoderState(25), soft(prefix), length(prefix))
    feed(state, sf) = decode!(state, soft(sf), length(sf))
    # The time the decoder reports for the end of the stream fed so far
    # (`get_time_of_week` plus the symbols counted since).
    reported_time(state) =
        isnothing(state.data.TOW) ? nothing :
        mod(state.data.TOW + state.num_bits_since_time_reference // 50, 604800)
    # Subframe `count` ends at that time.
    true_time(count) = mod(6 * count, 604800)

    @testset "first fix after subframes 1-3, as before" begin
        state = feed(GPSL1CADecoderState(25), bits[1:(3*300+8)])
        @test has_positioning_data(state)
        @test state.data.TOW == 6 * 43203
        state = feed(GPSL1CADecoderState(25), bits[1:(3*300+7)])
        @test isnothing(state.data.TOW)
    end

    # A reset keeps the decoded subframes, so for a fast reacquisition the
    # first HOW after it is trusted on its own: `data` returns with it.
    @testset "after a reset, data returns with the first HOW" begin
        state = feed(GPSL1CADecoderState(25), bits[1:(starts[40]+299)])
        state = reset_decoder_state!(state)
        state = feed(state, bits[starts[41]:(starts[42]+7)])
        @test state.data.TOW == 6 * (43201 + 40)
    end

    # Each step feeds one subframe; the decoder decodes it once the next
    # one's preamble arrives, so the reported time is checked against the end
    # of the fed stream. `data.TOW` is never wrong if that time always is.
    function run_scenario(state, steps)
        times = Any[]
        for (count, sf) in steps
            state = feed(state, sf)
            push!(times, (reported_time(state), true_time(count)))
        end
        state, times
    end
    ok(k) = (last_count + k, subframe(last_count + k))
    # A wrong count, 189990 s ahead: a multiple of 5 subframes, so that the
    # subframe ID still fits it and only the TOW screen can tell.
    wrong(k; Δ = 31665) =
        (last_count + k, subframe(last_count + k; how_count = last_count + k + Δ))
    parity_fail(k) = (last_count + k, subframe(last_count + k; break_parity = true))

    @testset "A: good, good, WRONG, good, good" begin
        state, times = run_scenario(from_prefix(), [ok(1), ok(2), wrong(3), ok(4), ok(5)])
        @test all(((reported, truth),) -> reported == truth, times)
        @test state.data.TOW == 6 * (last_count + 4)
    end

    # 189978 s ahead (issue's reproduction) moves the count off its subframe
    # ID, which the HOW's structural check rejects before the TOW screen.
    @testset "a wrong count that does not fit the subframe ID" begin
        steps = [ok(1), parity_fail(2), wrong(3; Δ = 31663), ok(4), ok(5)]
        state, times = run_scenario(from_prefix(), steps)
        @test all(((reported, truth),) -> reported == truth, times)
        @test state.data.TOW == 6 * (last_count + 4)
    end

    @testset "B: good, PARITY FAIL, WRONG, good, good, good" begin
        steps = [ok(1), parity_fail(2), wrong(3), ok(4), ok(5), ok(6)]
        state, times = run_scenario(from_prefix(), steps)
        @test all(((reported, truth),) -> reported == truth, times)
        @test state.data.TOW == 6 * (last_count + 5)
    end

    @testset "C: as B, then 200 good subframes" begin
        steps = [ok(1), parity_fail(2), wrong(3), (ok(k) for k = 4:203)...]
        state, times = run_scenario(from_prefix(), steps)
        @test all(((reported, truth),) -> reported == truth, times)
        @test state.data.TOW == 6 * (last_count + 202)
        @test all(e -> e.data.TOW <= 6 * (last_count + 202), state.cache.old_data)
    end

    @testset "D: a symbol slip, then good subframes" for slip in (deleteat!, insert!)
        slipped_sf = subframe(last_count + 3)
        slip === deleteat! ? deleteat!(slipped_sf, 150) : insert!(slipped_sf, 150, true)
        steps = [ok(1), ok(2), (last_count + 3, slipped_sf), (ok(k) for k = 4:13)...]
        state, times = run_scenario(from_prefix(), steps)
        # Off by the slipped symbol until the decoder recovers by itself...
        @test all(((reported, truth),) -> abs(reported - truth) <= 1 // 50, times)
        recovered = findlast(((reported, truth),) -> reported != truth, times) + 1
        @test recovered <= 3 + 3
        # ...and exact from then on, with `data` promoted again.
        @test all(((reported, truth),) -> reported == truth, times[recovered:end])
        @test state.data.TOW == 6 * (last_count + 12)
    end

    @testset "E: week crossover across a parity failure ($broken)" for broken in (100799, 0)
        # From a cold start late in the week; subframe 1 carries the next week
        # number once the count has wrapped.
        counts = 100770:(100800+20)
        steps = map(counts) do c
            in_next_week = c > 100800
            (
                c,
                subframe(
                    c;
                    WN = in_next_week ? WN + 1 : WN,
                    break_parity = mod(c, 100800) == broken,
                ),
            )
        end
        state = GPSL1CADecoderState(25)
        for (count, sf) in steps
            state = feed(state, sf)
            isnothing(state.data.TOW) && continue
            @test reported_time(state) == true_time(count)
            @test state.data.WN == (state.data.TOW < 604800 ÷ 2 ? WN + 1 : WN)
        end
        @test state.data.TOW == true_time(counts[end] - 1)
        @test state.data.WN == WN + 1
    end

    # Two wrong HOWs that agree with each other replace the TOW reference, as
    # a genuine discontinuity would, but cannot move the validated data.
    @testset "two agreeing wrong HOWs" begin
        steps = [ok(1), wrong(2), wrong(3), (ok(k) for k = 4:14)...]
        state, times = run_scenario(from_prefix(), steps)
        @test all(((reported, truth),) -> reported == truth, times)
        @test state.data.TOW == 6 * (last_count + 13)
    end

    # The price of the fast reacquisition: a wrong HOW right after a reset
    # meets no reference to fail against, only the curve-fit interval of the
    # kept ephemeris (its `t_oe` is 1.8 h ahead of the stream here).
    @testset "a wrong HOW right after a reset ($case)" for (case, Δ) in (
        ("far ahead", 31665),
        ("ahead within the fit interval", 300),
        ("behind within the fit interval", -1000),
    )
        state = reset_decoder_state!(from_prefix())
        steps = [wrong(1; Δ), (ok(k) for k = 2:12)...]
        state, times = run_scenario(state, steps)
        is_wrong((reported, truth)) = !isnothing(reported) && reported != truth
        if case == "ahead within the fit interval"
            # A TOW ahead of the established data inherits its votes and is
            # promoted. The next two honest HOWs replace the reference, and
            # their data wins the votes back at once.
            @test count(is_wrong, times) == 2
            @test all(((reported, truth),) -> reported == truth, times[4:end])
        else
            # Out of the fit interval it is not trusted on its own; one behind
            # the established entry is, but does not match it, so it is never
            # promoted. Either way `data` returns with the honest HOWs.
            @test !any(is_wrong, times)
        end
        @test state.data.TOW == 6 * (last_count + 11)
    end

    # An ephemeris kept across a long outage no longer vouches for the first HOW
    # after the reset, which then waits for a second one, as at a cold start.
    @testset "a reset after a long outage" begin
        later = last_count + 3600   # 6 h on, past the fit interval
        state = reset_decoder_state!(from_prefix())
        steps = [(later + k, subframe(later + k)) for k = 1:6]
        state, times = run_scenario(state, steps)
        @test all(((reported, truth),) -> isnothing(reported) || reported == truth, times)
        @test isnothing(times[2][1])   # the first HOW alone is not trusted...
        @test times[3][1] == times[3][2]   # ...the second confirms it
        # In the fit interval, the first HOW alone brings `data` back.
        state, times = run_scenario(reset_decoder_state!(from_prefix()), [ok(1), ok(2)])
        @test times[2][1] == times[2][2]
    end

    @testset "F: random well-formed HOWs at a cold start" begin
        rng = Random.MersenneTwister(82)
        state = GPSL1CADecoderState(25)
        for _ = 1:40
            # Its own ID, so that the subframe's words decode under it.
            state = feed(state, subframe(rand(rng, 0:100799)))
            @test isnothing(state.data.TOW)
        end
        for k = 1:10
            state = feed(state, subframe(43400 + k))
            isnothing(state.data.TOW) || @test reported_time(state) == true_time(43400 + k)
        end
        @test state.data.TOW == true_time(43400 + 9)
    end

    # The TLM of this stream reads the preamble at its bits 21-28, so every
    # subframe carries a false preamble pair 300 symbols apart, 20 symbols in.
    # A decoder that meets it before the true pair must not sync on it, or it
    # stays on that grid with every HOW failing.
    tlm = subframe(last_count + 1)[1:30]
    @test tlm[21:28] == preamble
    counts = (last_count+1):(last_count+12)
    stream = [subframe(c) for c in counts]
    # The time reported once the decoder has seen the preamble of the
    # subframe after `count` (so that it has synced on `count` itself), in a
    # copy, so as not to disturb the decoder.
    function reported_after(state, count; inverted = false)
        probe = decode!(copy(state), soft(inverted ? .!preamble : preamble), 8)
        (reported_time(probe), mod(true_time(count) + 8 // 50, 604800))
    end
    function run_stream(state, subframes; inverted = false)
        times = Any[]
        for (count, sf) in zip(counts, subframes)
            state = decode!(state, soft(inverted ? .!sf : sf), length(sf))
            push!(times, reported_after(state, count; inverted))
        end
        state, times
    end
    is_right((reported, truth)) = reported == truth
    is_never_wrong(times) = all(((r, t),) -> isnothing(r) || r == t, times)
    polarities = (("upright", false), ("inverted", true))
    slips = (("dropped", deleteat!), ("inserted", (sf, p) -> insert!(sf, p, !sf[p])))

    @testset "a cold start at every offset into a subframe ($polarity)" for (
            polarity,
            inverted,
        ) in polarities

        for offset = 0:299
            subframes = [stream[1][(offset+1):end], stream[2:end]...]
            _, times = run_stream(GPSL1CADecoderState(25), subframes; inverted)
            @test is_never_wrong(times)
            # Subframes 1-3 and two HOWs, so data with the fourth sync at the
            # latest, the first subframe being cut.
            @test all(is_right, times[5:end])
        end
    end

    @testset "a reset at every offset into a subframe" begin
        established = run_stream(from_prefix(), stream[1:2])[1]
        for offset = 0:299
            state = decode!(copy(established), soft(stream[3][1:offset]), offset)
            state = reset_decoder_state!(state)
            rest = [stream[3][(offset+1):end], stream[4:end]...]
            times = Any[]
            for (count, sf) in zip(counts[3:end], rest)
                state = feed(state, sf)
                push!(times, reported_after(state, count))
            end
            @test is_never_wrong(times)
            # The subframes are kept, so data returns with the first HOW.
            @test all(is_right, times[2:end])
        end
    end

    # A slip is invisible until the next sync, where the HOW the established
    # data predicts moves the counter back onto the grid.
    @testset "one symbol $what at every position ($polarity)" for (what, slip) in slips,
        (polarity, inverted) in polarities

        established = decode!(
            GPSL1CADecoderState(25),
            soft(inverted ? .!prefix : prefix),
            length(prefix),
        )
        for position = 1:300
            subframes = copy(stream)
            subframes[3] = slip(copy(stream[3]), position)
            state, times = run_stream(copy(established), subframes; inverted)
            @test all(is_right, times[1:2])
            # From the next sync on, right, and never withdrawn.
            @test all(is_right, times[4:end])
            @test state.data.TOW == 6 * (counts[end] - 1)
        end
    end
end

@testset "GPS L1 C/A time-reference counter alignment" begin
    data = GNSSDecoder.GPSLNAVData(; TOW = 6 * 43334)
    established =
        GNSSDecoderState(GPSL1CADecoderState(25); data, num_bits_since_time_reference = 308)
    align(state, buffer) = GNSSDecoder.align_time_reference_counter(
        state,
        buffer,
        GNSSDecoder.counter_offset(state),
    )
    # Encodes the TLM (preamble, zero message) and a HOW for `count` into a
    # packed 308-symbol window, the rest zero.
    function window_with_how(count)
        tlm = UInt(0x8b) << 22
        tlm |= first(p for p = UInt(0):UInt(63) if GNSSDecoder.check_gpsl1_parity(tlm | p))
        id = mod(count - 1, 5) + 1
        source = UInt(count) << 7 | UInt(id) << 2
        how = first(
            w for t = UInt(0):UInt(3), p = UInt(0):UInt(63) for
            w in ((isodd(tlm) ? ~(source | t) & 0xFFFFFF : source | t) << 6 | p,) if
            w & 3 == 0 && GNSSDecoder.check_gpsl1_parity(w, isodd(tlm >> 1), isodd(tlm))
        )
        GNSSDecoder.UInt320(tlm) << UInt(278) | GNSSDecoder.UInt320(how) << UInt(248)
    end
    @test first(GNSSDecoder.decode_how_word(established.constants, window_with_how(43335)))
    # On the grid, nothing to do.
    @test GNSSDecoder.counter_offset(established) == 0
    @test align(established, window_with_how(43335)) == established
    # One symbol dropped, or one inserted, since the promotion: the predicted
    # HOW moves the counter back onto the grid.
    for (counter, aligned) in ((307, 308), (309, 308), (907, 908), (450, 308))
        slipped = GNSSDecoderState(established; num_bits_since_time_reference = counter)
        count = 43334 + (aligned - 8) ÷ 300
        result = align(slipped, window_with_how(count))
        @test result.num_bits_since_time_reference == aligned
        @test result.data == data
        # Any other HOW leaves the counter off the grid, so `data` is
        # withdrawn until the next promotion.
        result = align(slipped, window_with_how(count + 5))
        @test result.num_bits_since_time_reference == counter
        @test isnothing(result.data.TOW)
    end
    # Without validated data there is no grid to keep.
    unvalidated = GNSSDecoderState(
        established;
        data = GNSSDecoder.GPSLNAVData(),
        num_bits_since_time_reference = 309,
    )
    @test GNSSDecoder.counter_offset(unvalidated) == 0
    @test align(unvalidated, window_with_how(43400)) == unvalidated
end

@testset "GPS L1 C/A drops a grid that brings no fresh HOW" begin
    state = GPSL1CADecoderState(25)
    foreach(s -> GNSSDecoder.push_soft_bit!(state, s), ones(Float32, 308))
    # As the default: the next window tested is the next subframe...
    for misses = 0:(GNSSDecoder.LNAV_MAX_SYNCS_WITHOUT_FRESH_TOW-1)
        state = GNSSDecoderState(
            state;
            cache = GNSSDecoder.GPSL1CACache(state.cache; syncs_without_fresh_TOW = misses),
        )
        GNSSDecoder.drain_after_sync!(state)
        @test GNSSDecoder.num_symbols_buffered(state) == 8
        foreach(s -> GNSSDecoder.push_soft_bit!(state, s), ones(Float32, 300))
    end
    # ...until too many syncs in a row brought no fresh HOW: then the window
    # slides on by one symbol.
    state = GNSSDecoderState(
        state;
        cache = GNSSDecoder.GPSL1CACache(
            state.cache;
            syncs_without_fresh_TOW = GNSSDecoder.LNAV_MAX_SYNCS_WITHOUT_FRESH_TOW,
        ),
    )
    GNSSDecoder.drain_after_sync!(state)
    @test GNSSDecoder.num_symbols_buffered(state) == 307
end

@testset "GPS L1 C/A reset_decoder_state" begin
    decoder = GPSL1CADecoderState(1)
    state = reduce(
        (dec, data) ->
            decode!(dec, to_soft_symbols(data, sizeof(data) * 8), sizeof(data) * 8),
        GPSL1DATA;
        init = decoder,
    )

    # test reset_decoder_state
    state = reset_decoder_state!(state)
    @test length(state.cache.soft_buffer) == 0
    @test isnothing(state.raw_data.TOW)
    @test isnothing(state.raw_data.num_bits_since_time_reference_at_last_TOW)
    @test isnothing(state.data.TOW)
    @test GNSSDecoder.num_symbols_buffered(state) == 0
    @test isnothing(state.num_bits_since_time_reference)
    @test !state.cache.tow_is_new
    # No reference, but the first HOW after the reset is trusted on its own.
    @test state.cache.tow_is_confirmed
    @test state.cache.candidate_TOW == -1
    @test state.cache.candidate_TOW_anchor == -1
    @test !state.cache.tow_reference_is_replaced
end

@testset "GPS L1 C/A data equality is structural" begin
    # `GPSLNAVData` carries `Vector` and `Dictionary` fields, so the default
    # struct `==` would be reference equality and two decoders fed the same
    # subframes would never compare equal once an almanac page had been decoded.
    mk(M_0) = GNSSDecoder.GPSLNAVData(;
        IODC = 42,
        sv_config = Int64[1, 2, 3],
        sv_health_sf4_25 = [0, 1],
        almanacs = Dictionary(Int64[7], [GNSSDecoder.GPSL1CAAlmanac(; M_0)]),
    )
    @test mk(0.1) == mk(0.1)
    @test mk(0.1) != mk(0.2)
    @test GNSSDecoder.GPSLNAVData() == GNSSDecoder.GPSLNAVData()

    # The voting wrapper needs its own method rather than inheriting that one:
    # Julia's default struct `==` is `===`, which compares fields with `===`
    # instead of dispatching to their `==`. Without it the cache's `old_data`
    # vector — and so the whole state — stays reference-compared.
    voted(M_0) = [GNSSDecoder.VotedGPSLNAVData(3, mk(M_0))]
    @test voted(0.1) == voted(0.1)
    @test voted(0.1) != voted(0.2)
    @test GNSSDecoder.VotedGPSLNAVData(4, mk(0.1)) !=
          GNSSDecoder.VotedGPSLNAVData(3, mk(0.1))
    @test GNSSDecoder.GPSL1CACache(voted(0.1)) == GNSSDecoder.GPSL1CACache(voted(0.1))
    @test GNSSDecoder.GPSL1CACache(voted(0.1)) != GNSSDecoder.GPSL1CACache(voted(0.2))

    # ...so that it reaches the decoder state, which compares field by field.
    twin(M_0) = GNSSDecoderState(
        GPSL1CADecoderState(1);
        raw_data = mk(M_0),
        data = mk(M_0),
        cache = GNSSDecoder.GPSL1CACache(voted(M_0)),
    )
    @test twin(0.1) == twin(0.1)
    @test twin(0.1) != twin(0.2)

    # Subframe voting is deliberately *not* this comparison: `compare_data`
    # weighs the ephemeris fields the vote is about, and the almanac is not one
    # of them, so these two still count as the same candidate.
    @test GNSSDecoder.compare_data(mk(0.1), mk(0.2))
end

@testset "GPS L1 C/A decode! is allocation-free" begin
    # The full test capture: every subframe, including the subframe 4/5 almanac
    # and page-25 health pages that write the preallocated stores.
    symbols = reduce(vcat, (to_soft_symbols(data, sizeof(data) * 8) for data in GPSL1DATA))
    allocations = decode_allocations(() -> GPSL1CADecoderState(25), symbols)
    @test allocations.fresh == 0 skip = !CHECK_ALLOCATIONS
    @test allocations.warm == 0 skip = !CHECK_ALLOCATIONS
    @test allocations.reset == 0 skip = !CHECK_ALLOCATIONS
    @test has_positioning_data(allocations.state)
    @test !isnothing(allocations.state.data.almanacs)
    @test copy_decode_allocations(() -> GPSL1CADecoderState(25), symbols) == 0 skip =
        !CHECK_ALLOCATIONS

    # A `copy` is independent: decoding into it leaves the original untouched.
    state = GPSL1CADecoderState(25)
    decoded = decode!(copy(state), symbols, length(symbols))
    @test has_positioning_data(decoded)
    @test state == GPSL1CADecoderState(25)
    @test GNSSDecoder.num_symbols_buffered(state) == 0
end
