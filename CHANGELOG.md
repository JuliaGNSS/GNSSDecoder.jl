# Changelog

## [6.1.2](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v6.1.1...v6.1.2) (2026-12-31)


### Bug Fixes

* expire old Galileo E6-B pages across a fade ([a33b75e](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/a33b75e48e20bc01fc09f01f7ac777e71e556a86))

## [6.1.1](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v6.1.0...v6.1.1) (2026-12-30)


### Bug Fixes

* keep publishing data across a week crossover ([595e87e](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/595e87eb23c4721cd7dea83766896cf027051c2b))
* return the week the broadcast time of week falls in ([085fe34](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/085fe343b34067afa3114ddb0d8730d6e80786d0))

# [6.1.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v6.0.0...v6.1.0) (2026-12-17)


### Features

* decode the Galileo OSNMA data and the words of each I/NAV subframe ([2e539f5](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/2e539f5514f11010cc9832d147d966f6156e301e))

# [6.0.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v5.0.4...v6.0.0) (2026-11-29)


* feat!: decode the whole soft-bit vector and report the decoded time ([96e78fc](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/96e78fcb737178da0a2bcd369325cdd76687c758))
* feat!: report broadcast week, UTC, leap seconds and time offsets ([fc062ba](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/fc062baea8e7968a689abdbbbee2a3ed2925751c))
* fix!: decode the integrity support message as the IRN-004s lay it out ([a1da0aa](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/a1da0aa13de0af0f329e623aac43653931745de2))
* refactor!: build on GNSSSignals 5, use Unitful, drop unused helpers ([625ee78](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/625ee78ec9cbd0fad94b626494445472c4755165))
* refactor!: name data, fields and counters after message formats and ICDs ([0fd962b](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/0fd962b3f8fb11f70aaa1b8e53233142284ae05b))
* refactor!: name each decoder's fields as its ICD does ([a53b921](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/a53b9217fab2478f675978edbd4c5bb9d0958fa7))
* refactor!: narrow the exported API ([80b9881](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/80b9881410884a5d3779d769d72e13abcb9d555b))


### Features

* report broadcast ephemeris, group delay, ionosphere and accuracy ([05aad97](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/05aad97615f6a176134e059a024a4eca5057d430))
* reset a decoder for a new satellite ([b9b1bc7](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/b9b1bc7a7cbed902a42f26035f39131aa08b3ec2))


### BREAKING CHANGES

* GPSIntegritySupportMessage (GPSCNAVData.ism) follows Table
30-XIa. Removed: GNSS_ID (always 0100 when published), b_nom, P_const, MFD,
service_level, mask. Added: β_nom (m), MFD_sat and MFD_const (s), R_const (1/s),
Service_Level (Level 1-5, not the raw code), GPS_PRN_Inclusion_Mask::UInt64 (PRN
1 in the top bit of 63), ISM_CRC::UInt32. Changed: TOW_ISM is in seconds; γ_nom
is a Float64; t_correl (s) and R_sat (1/s) are, like the added lookup fields,
Union{Nothing,Float64} instead of raw Int codes. ism stays nothing until a valid
GPS packet arrives.

GPSCNAV2Data gains a field
ism::Union{Nothing,GPSIntegritySupportMessage} (subframe 3 page 8)
between text_message and num_sf3_pages_received, so its positional
constructor takes one more argument.

GPSCNAVIntegritySupportMessage is renamed GPSIntegritySupportMessage, as
CNAV and CNAV-2 now share it.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* crc24q, BCHToiSync, sync_bch_toi, pack_hard_codeword,
deinterleave!, interleave!, GaloisField256, GALILEO_HAS_GF256,
rs_generator_polynomial, rs_systematic_generator_matrix, rs_erasure_decode!,
RSErasureScratch, the *Constants types, AbstractGPSCNAVData,
AbstractBeiDouCNAVData, AbstractGalileoEphemerisData,
GalileoHASSatelliteMaskList, GalileoHASMaskIndices and GalileoHASCellMask
are no longer part of the documented API. Code using them keeps working,
without the promise of stability; to move off them: use
get_signal_type(state) where a method dispatched on a *Constants type (an
E5b I/NAV decoder answers GalileoE5bI); use get_broadcast_ephemeris,
get_klobuchar_parameters, get_nequick_g_parameters and get_bdgim_parameters
where a method dispatched on AbstractGPSCNAVData, AbstractBeiDouCNAVData or
AbstractGalileoEphemerisData to read the ephemeris or ionospheric fields;
read a HAS mask's SVIDs, signal_indices and cell_mask through the
AbstractVector and AbstractMatrix interfaces; the channel-coding utilities
have no replacement. SlotDictionary, GPSL1CAAlmanac, GPSL1C_DReducedAlmanac,
GPSL1C_DMidiAlmanac, GPSL1C_DDifferentialCorrection, GPSCNAVReducedAlmanac,
GPSCNAVMidiAlmanac, GPSCNAVClockDifferentialCorrection,
GPSCNAVEphemerisDifferentialCorrection, GPSCNAVIntegritySupportMessage,
GalileoReducedCED, GalileoAlmanac, BeiDouDNAVAlmanac, BeiDouB1CBGTO,
BeiDouMidiAlmanac and BeiDouReducedAlmanac are no longer exported; write
GNSSDecoder.SlotDictionary etc., or import them by name.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* get_time_offset(state, target) and GNSSTimeOffset are
replaced by get_broadcast_inter_system_time_offset(state, target,
time_of_week), which returns the offset at that time of week (s), or
nothing. It no longer includes the leap seconds between the two time systems
(-14 s from BeiDou Time toward GPS Time or Galileo System Time, 0 s between
GPS and Galileo); subtract
get_time_system_offset(get_time_system(state), target) for the old value.
Read the broadcast coefficients from the decoded data fields where they are
needed raw, or from get_inter_system_time_offset_parameters with the
reference week resolved.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* decode! no longer accepts decode_once. Stop feeding input
when the caller has enough data, or copy the state to keep a snapshot.
is_decoding_completed_for_positioning is replaced by
has_positioning_data(state), which also requires
num_bits_since_time_reference to be set, and has no method for decoded data.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* raw container fields are renamed. Exported functions and
types are unchanged.

GPS LNAV (GPSLNAVData, GPSL1CAAlmanac): t_0c -> t_oc, t_0e -> t_oe, i_dot ->
IDOT, A_0UTC -> A_0, A_1UTC -> A_1, t_0t -> t_ot, WN_0t -> WN_t, t_0a -> t_oa,
δi -> δ_i (almanac).

GPS CNAV (GPSCNAVData and records): t_0e -> t_oe, t_0c -> t_oc, i_dot -> IDOT,
A_0UTC/A_1UTC/A_2UTC -> A_0/A_1/A_2, t_0t -> t_ot, WN_0t -> WN_ot,
ΔUT_GPS -> ΔUTGPS, ΔUT_GPS_dot -> ΔUTGPS_dot, GNSS_ID -> GGTO_ID; reduced and
midi almanacs t_0a -> t_oa, δA -> δ_A (reduced), δi -> δ_i (midi); clock and
ephemeris differential corrections PRN_a -> PRN_ID, UDRA_index -> UDRA,
UDRA_dot_index -> UDRA_dot. The integrity support message keeps GNSS_ID.

GPS CNAV-2 (GPSCNAV2Data and records): the same renames as CNAV, except
GGTO_ID, which CNAV-2 already uses, and with t_0c -> t_oc, and PRN_a ->
PRN_ID, UDRA_index -> UDRA and UDRA_dot_index -> UDRA_dot on the
differential correction.

Galileo I/NAV and F/NAV (GalileoINAVData, GalileoFNAVData): A_0UTC -> A_0,
A_1UTC -> A_1, iono_storm_flag_region1..5 -> SF_1..SF_5; almanac δi -> δ_i.

Galileo E6-B (GalileoE6BData): HAS_status -> HASS.

BeiDou D1/D2 (BeiDouDNAVData, BeiDouDNAVAlmanac): t_0c -> t_oc, t_0e -> t_oe
(and t_0e_msb2/t_0e_lsb15 -> t_oe_msb2/t_oe_lsb15), a_f0/a_f1/a_f2 -> a_0/a_1/a_2,
i_dot -> IDOT, health -> Hea, t_0a -> t_oa, δi -> δ_i; almanac a_f0/a_f1 ->
a_0/a_1.

BeiDou B-CNAV1, B-CNAV2, B-CNAV3 (BeiDouCNAV1Data, BeiDouCNAV2Data,
BeiDouCNAV3Data): t_0e -> t_oe, t_0c -> t_oc, sat_type -> SatType, i_dot ->
i_0_dot, a_f0/a_f1/a_f2 -> a_0/a_1/a_2, T_GD_B2ap -> T_GDB2ap, T_GD_B1Cp ->
T_GDB1Cp, T_GD_B2bI -> T_GDB2bI (B-CNAV3), α_bdgim_1..9 -> α_1..9, t_0t -> t_ot,
WN_0t -> WN_ot; B-CNAV3 also DIF/SIF/AIF -> DIF_I/SIF_I/AIF_I and t_0a -> t_oa.

BeiDou almanac records (BeiDouMidiAlmanac, BeiDouReducedAlmanac): sat_type ->
SatType, t_0a -> t_oa, health -> Health, δi -> δ_i (midi), δA -> δ_A (reduced).

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* GNSSDecoderState's field and keyword
num_bits_after_valid_syncro_sequence is renamed
num_bits_since_time_reference; the data fields
num_bits_after_valid_syncro_sequence_after_last_TOW and
num_bits_after_valid_syncro_sequence_after_last_SOW are renamed
num_bits_since_time_reference_at_last_TOW and
num_bits_since_time_reference_at_last_SOW; the constants'
syncro_sequence_length is renamed sync_unit_length; GNSSDecoderState's field
and keyword is_shifted_by_180_degrees is renamed is_polarity_inverted; and
the I/NAV and F/NAV field num_pages_after_last_TOW is renamed
num_pages_since_last_TOW. GPSL1CAData, GPSL1C_DData, GalileoE5aData,
BeiDouB1CData, BeiDouB2aData and BeiDouB2bData are renamed GPSLNAVData,
GPSCNAV2Data, GalileoFNAVData, BeiDouCNAV1Data, BeiDouCNAV2Data and
BeiDouCNAV3Data, without compatibility aliases. The fields ura_ed_index and
ura_ned0_index, ura_ned1_index and ura_ned2_index are renamed URA_ED_index
and URA_NED0_index, URA_NED1_index and URA_NED2_index; IODE_Sub_2 and
IODE_Sub_3 IODE_subframe2 and IODE_subframe3; toi TOI on GPSCNAV2Data; soh
SOH on BeiDouCNAV1Data; and BCHToiSync's toi TOI.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
* GNSSDecoder requires GNSSSignals 5, and get_time_of_week is
renamed get_broadcast_time_of_week, for decoder states and decoded data. A
decoder state's bit rate is GNSSSignals 5's get_bit_rate, get_data_frequency
in GNSSSignals 4. A Galileo E1-B decoder is constructed from GalileoE1B() or
GalileoE1B(CBOC) rather than GalileoE1B_BOC11(), and
get_tai_system_start_time, get_system_start_time and get_tai_offset no
longer answer for a decoder state. rs_erasure_decode, documented in the API
reference, is removed. The PI, μ, F, Ω_dot_e and c fields of the per-signal
*Constants types, documented in 5.0.4, are removed. Read μ, F and the Earth
rotation rate from the constellation's ICD, and use the π 3.1415926535898
every ICD states and the speed of light c.

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>

## [5.0.4](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v5.0.3...v5.0.4) (2026-10-22)


### Bug Fixes

* read a decoded time offset without allocating on Julia 1.10 too ([51b1da2](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/51b1da20ad8be0213403b372dc004d069aed86f3))

## [5.0.3](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v5.0.2...v5.0.3) (2026-10-15)


### Bug Fixes

* **beidou:** sync B1C on the codeword of state.prn, not the cache's ([3df4465](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/3df446582e1524ea94f3d85805a528cc68d911ec))

## [5.0.2](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v5.0.1...v5.0.2) (2026-10-04)


### Bug Fixes

* read a decoded time offset without allocating ([ddd9dc9](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/ddd9dc909943e9532f51155ac55bc5f721aad082)), closes [#101](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/101)

## [5.0.1](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v5.0.0...v5.0.1) (2026-09-30)


### Bug Fixes

* **beidou:** promote B2a data only from a frame that decoded ([62e4f58](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/62e4f58da1b37c04b437171db53cd3226f5e6c1d)), closes [#97](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/97)
* **gpsl1c:** carry the ITOW across the interval boundary, and forget it on reset ([1ea6ae6](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/1ea6ae6060e1098b4c075109b7919f14f895d6bf))

# [5.0.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v4.2.1...v5.0.0) (2026-09-28)


### Bug Fixes

* keep vector capacity when copying a state on Julia 1.10 ([2923cbb](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/2923cbb7e9101c340dca0f5c5780379769c1de23))
* **trim:** unroll duplicate into one method body per type ([5b2cf1a](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/5b2cf1a19cc6d5a45c01237392063f1c4f956ab0))


### Features

* make every decoder trimmable with juliac --trim=safe ([4289001](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/428900146a53186573e1f75b40956993ccb714a7))


### Performance Improvements

* **beidou-bcnav:** make B1C, B2a and B2b decode! allocation-free ([98a4a82](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/98a4a823e18f58a01ad054925f92623796f458c2))
* **beidou-dnav:** make B1I/B3I decode! allocation-free ([d5b4c8f](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/d5b4c8fdda1db0b5ddeedab053a58e942f37236e))
* **beidou:** keep decode! allocation-free on Julia 1.10 ([d3602f5](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/d3602f5cfbd1d7cce49624412b39e24b235e1ed4))
* bind interleaver lengths before the checks ([00bb30c](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/00bb30cdfc5f343201c48df47d8718a4f4981777))
* **galileo-e6b:** keep decode! allocation-free on Julia 1.10 ([afdcb12](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/afdcb12b16ecab56e774dac3ce26c5986eccbfc6))
* **galileo-e6b:** make decode! allocation-free ([bd68985](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/bd68985e75134d1fa7a2b654f2a2f049982dd425))
* **galileo-inav,galileo-fnav:** make decode! allocation-free ([68a6f06](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/68a6f06b4b34fefcdb63edbfca74d3b309e683b4))
* **galileo:** keep I/NAV and F/NAV decode! allocation-free on Julia 1.10 ([ac0edfb](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/ac0edfb8aca740cd4c6b1e15dfdfa037eb83d6e6))
* **gps-cnav:** make decode! allocation-free ([8686c40](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/8686c40db5d7c0b47a4b0bc62278c7ba8a0b068e))
* **gps-l1cd:** make decode! allocation-free ([6084aae](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/6084aae5b9885c2b9e30b9819895a8808e416aa3))
* hold DataStorage by reference in the caches ([206857f](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/206857f8d3086c3004c50f9bbc6bdcc7442111f1))
* inline the keyword rebuild constructors ([6e6cfa3](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/6e6cfa351355d1458c6fa1a45e04664621e9f770))
* keep decode! allocation-free on Julia 1.10 ([493cc81](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/493cc8151a605df6c8b4627ffdaab39c2cb7e889))

## [4.2.1](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v4.2.0...v4.2.1) (2026-09-10)


### Performance Improvements

* **gps-l1ca:** avoid late recovery specialization ([e9420c2](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/e9420c2af2ba654abc010fd9cfbe7a362c46c8b5)), closes [JuliaGNSS/GNSSReceiver.jl#107](https://github.com/JuliaGNSS/GNSSReceiver.jl/issues/107)

# [4.2.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v4.1.0...v4.2.0) (2026-09-04)


### Features

* name the modern civil message families as abstract types ([862d5db](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/862d5db8032f5424064ad908e965f526349918ed))

# [4.1.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v4.0.0...v4.1.0) (2026-09-03)


### Features

* precompile every decoder ([fe5a514](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/fe5a5144acb4d926dc494bb75143e963e7832c7f)), closes [GNSSReceiver.jl#107](https://github.com/GNSSReceiver.jl/issues/107)

# [4.0.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.14.0...v4.0.0) (2026-09-03)


* feat(beidou)!: gate positioning on exactly what it needs ([6d9ce8b](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/6d9ce8bbbea18ddabab0fa86a2486d020b59428d))
* refactor!: one name per quantity, raw broadcast values, corrected docs ([cd2b9c5](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/cd2b9c53999cad9b9ba594707eaef1cc7df49350)), closes [#37](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/37)


### Bug Fixes

* **beidou:** a t_op is seconds on every signal that carries one ([bdd32ae](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/bdd32aea2bb8d45c0cacb2af3ffb1bce9243549a))
* **beidou:** anchor the B2a/B2b symbol counter to the promoted frame ([57cf047](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/57cf047a888bad918d8cc39ea7e80c486afcb992))
* **beidou:** carry B1C's hour across the SOH wrap, and forget it on reset ([fa32580](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/fa325807188a4de2d999b71b03122ad030d1b21a))
* **beidou:** keep the D1/D2 SOW screen armed across vote-round clears ([d78cd1b](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/d78cd1b5c31e82b2a8d1a22835537240344507ae))
* correct four pre-existing decode defects ([985c57a](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/985c57a54f183f7804ee0672d530ec9f4db08028))
* **gpsl1c:** stamp TOI 0 on the next interval, and break the BCH tie in-band ([07461ac](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/07461ac1c5e5f7e89a8f3032319446326648db98))
* **gps:** no GPS signal broadcasts a BeiDou GGTO ([946fc4d](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/946fc4d344388b1f06b2b0a17616087c69e44d2a))
* include the defined scale offset in a broadcast time offset ([7104470](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/7104470f300af3d0bae434efef6fcee5b94bbde5))
* resolve the truncated reference week of a broadcast time offset ([78dcd78](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/78dcd78e3bf8afd73936293868e99ab7f8ad8aba))


### Features

* answer orbit class, time of week and inter-system offset per signal ([46e471d](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/46e471d840d7b69e7ae8a518c0b7def5caf3938e))
* **beidou:** decode B1C's subframe-1 BCH fields instead of matching them ([9ea8df4](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/9ea8df49c9dd9f910ae6741b9bee722800fcd3d8))
* forward the TAI epoch onto decoder states ([d24b432](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/d24b432c6ccf4397c91e8b0e6ea23aa13e4b13ee)), closes [JuliaGNSS/GNSSSignals.jl#157](https://github.com/JuliaGNSS/GNSSSignals.jl/issues/157)
* **gpsl1c:** parse the subframe-2 integrity status flag and WN_op ([78112c9](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/78112c961dc063c596686178b40dd5a67f7e3d02))


### Performance Improvements

* decode FEC blocks without allocating ([949b1c7](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/949b1c754ae7ee0cfbbb6e2875f81ed67a1ac960))


### BREAKING CHANGES

* unexports `crc24q`, `BCH_TOI_CODEWORDS`, `BCHToiSync`,
`sync_bch_toi`, `pack_hard_codeword`, `soft_to_hard_codeword`, `deinterleave!`
and `interleave!` — still reachable and documented as `GNSSDecoder.crc24q` etc.,
or via `using GNSSDecoder: crc24q`. Adds `GalileoReducedCED` to the export list,
and renames public fields on GPSL1CAData, GPSL1CAAlmanac,
GPSCNAVData, GPSL1C_DData, GalileoINAVData, GalileoE5aData, GalileoAlmanac,
GalileoE6BData and its HAS correction blocks, BeiDouDNAVData, BeiDouDNAVAlmanac,
BeiDouB1CData, BeiDouB1CBGTO, BeiDouB2aData and BeiDouB2bData; the mapping is
listed above. `GPSL1CAData.ura` and `BeiDouDNAVData.ura` are removed in favour
of the raw `URA_index` / `URAI`, so a consumer wanting metres must apply
IS-GPS-200N Table 20-I or BDS-SIS-ICD-B1I-3.0 Table 5-4 itself.
`GPSL1CAData.IODC`, `.IODE_Sub_2`, `.IODE_Sub_3`, `.sv_health`,
`GPSL1CAAlmanac.sv_health` and the two `sv_health_*_25` lists change from
`String`/`Vector{String}` holding binary literals to `Int64`/`Vector{Int64}`
holding the raw broadcast words — code comparing them against a string literal
compiles and silently evaluates false.

Co-Authored-By: Claude Opus 5 (1M context) <noreply@anthropic.com>
* `is_decoding_completed_for_positioning` now additionally
requires `T_GD_B1Cp` and `ISC_B1Cd` on BeiDou B1C and `T_GD_B2bI` on BeiDou
B2b, and no longer requires `T_GD2` on BeiDou B1I/B3I (a relaxation: the flag
can only turn `true` earlier than before, and in practice at the same subframe). No decode timing changes — on both signals those fields are decoded by the
same constructor call as the clock the gate already required — but code that
constructs a `BeiDouB1CData` or `BeiDouB2bData` by hand must now populate them
for the flag to read `true`.
* `is_decoding_completed_for_positioning` now reads `false` on
BeiDou B1C, B2a and B2b while the broadcast `sat_type` is the reserved value 0,
where B1C and B2a previously ignored the field and B2b only required it to be
present. A satellite transmitting a reserved orbit type is no longer offered for
positioning; live satellites transmit 1, 2 or 3, so this changes nothing against
real signals, but code that constructs one of the three data containers by hand
must set `sat_type` to an orbit class for the flag to read `true`.

Co-Authored-By: Claude Opus 5 (1M context) <noreply@anthropic.com>

# [3.14.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.13.0...v3.14.0) (2026-08-21)


### Bug Fixes

* 32-bit-safe wide-field extraction across the CNAV-family parsers ([9b89f75](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/9b89f759027f45d2594039a8815d95cb82750132))


### Features

* decode the five BeiDou open-service navigation messages ([f7b34ef](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/f7b34ef3c25ecd270171f3f568d516920fd91ae1))

# [3.13.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.12.0...v3.13.0) (2026-08-20)


### Features

* support Tracking 8 ([c660c40](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/c660c40b278eb02ac95be3707f6cbc13c5b0e73f)), closes [JuliaGNSS/Tracking.jl#229](https://github.com/JuliaGNSS/Tracking.jl/issues/229)

# [3.12.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.11.0...v3.12.0) (2026-08-18)


### Features

* support Tracking 7 ([4147c59](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/4147c59a96e02ec161ca5b3a0472f54994e0d1fc)), closes [JuliaGNSS/Tracking.jl#223](https://github.com/JuliaGNSS/Tracking.jl/issues/223)

# [3.11.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.10.0...v3.11.0) (2026-08-13)


### Bug Fixes

* **gpsl1:** screen HOW time of week for plausibility ([19dea2d](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/19dea2d49939cede6ea382dfdcf965640f1efa94)), closes [#82](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/82)


### Features

* **gpsl1:** predict the HOW time of week from elapsed symbols ([a7b31c7](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/a7b31c7fc638199a4ebf4e594f9eb48be8303f30)), closes [#82](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/82) [#82](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/82)

# [3.10.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.9.0...v3.10.0) (2026-08-12)


### Features

* report signal metadata for a decoder state ([7456410](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/745641095528bdc20f0d25c0f5828a7103b749d9))

# [3.9.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.8.0...v3.9.0) (2026-08-05)


### Features

* support Tracking.jl v6 ([185004e](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/185004e87eb4677eb60ce45c2851cfb3782f6f3f))

# [3.8.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.7.0...v3.8.0) (2026-08-03)


### Features

* support Tracking.jl v5 ([91e6936](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/91e6936ac0cf92f59759ca3eeca3e3d9ed6a0edf))

# [3.7.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.6.0...v3.7.0) (2026-07-07)


### Features

* export is_decoding_completed_for_positioning ([e4c9d87](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/e4c9d876a6493eb673fd64f1e6a9121760b6f6af))

# [3.6.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.5.0...v3.6.0) (2026-07-05)


### Features

* report nav-message data frequency for a decoder state ([3112804](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/3112804454d4d91f1e8fa363f566a8a1a2dc65fb))

# [3.5.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.4.0...v3.5.0) (2026-07-05)


### Features

* introduce per-constellation data supertypes ([9e5cba6](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/9e5cba66a2ff2dfc9d5a846ab000cf4c7f1f58e9))

# [3.4.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.3.1...v3.4.0) (2026-07-03)


### Features

* **galileo_e1b:** support the E1B BOC(1,1) signal ([ec2c597](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/ec2c597d97eedd7fb3e2f2950d7ae8c85a2e74a6))

## [3.3.1](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.3.0...v3.3.1) (2026-07-03)


### Bug Fixes

* **gpscnav:** don't require T_GD for positioning readiness ([b4a2bd5](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/b4a2bd5330795ee9e23f792e9cae938679f4662f))

# [3.3.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.2.0...v3.3.0) (2026-07-03)


### Features

* **galileo_e5a:** back-patch almanac reference epochs from a later WT5 ([1728ed4](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/1728ed45b2d75cc76d21b119ca46d4c94009b092))

# [3.2.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.1.0...v3.2.0) (2026-07-01)


### Features

* **gpsl2c:** add GPS L2C (CNAV) decoder ([bc9a607](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/bc9a60726c83384de00f89efa3a4d731104a4626))

# [3.1.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v3.0.0...v3.1.0) (2026-06-30)


### Features

* **galileo_e5a:** add Galileo E5a F/NAV decoder ([86e6c2b](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/86e6c2b70ea720efe8b8dca658bbe2fd8f509236)), closes [#83](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/83)

# [3.0.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v2.1.0...v3.0.0) (2026-06-24)


* fix(l1c_d)!: correct CNAV-2 EOP ΔUT_GPS per IS-GPS-800J Table 3.5-5 ([7fb25a7](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/7fb25a7e6ce2eb972a976f15d0a3e450b0d15190))
* refactor!: unify nav-data field names across signals ([f0bd94f](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/f0bd94fc37236c02c476dd92039c99a8fcce8236)), closes [#60](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/60) [#60](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/60) [#60](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/60)


### BREAKING CHANGES

* the GPSL1C_DData fields ΔUT1/ΔUT1_dot are renamed to
ΔUT_GPS/ΔUT_GPS_dot, and the decoded ΔUT_GPS value is now twice the
previous (incorrect) value due to the 2⁻²⁴ → 2⁻²³ scale-factor fix.
Downstream code reading data.ΔUT1 must be updated.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>
* renamed public struct fields on GPSL1CAData, GPSL1CAAlmanac,
GPSL5IData and GPSL1C_DData. Downstream code reading the old names must update.

Co-Authored-By: Claude Opus 4.8 (1M context) <noreply@anthropic.com>

# [2.1.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v2.0.0...v2.1.0) (2026-06-23)


### Bug Fixes

* **gpsl5:** use standard GPS L5 FEC polynomials 0o171/0o133 ([6bdaaa2](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/6bdaaa2f3d9671c84a5d2eaf1a56b8cb68170e68))


### Features

* **gpsl5:** add GPS L5I (CNAV) decoder on the v2 soft-symbol API ([#29](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/29)) ([57f17ff](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/57f17ff6685032c13e0ea102d8a80b04558e6745))


### Performance Improvements

* **gpsl5:** reuse preallocated Viterbi scratch; clarify decode comments ([b717275](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/b717275b69f1ec2c247058af74bd6e4b92d54a5d))

# [2.0.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v1.3.0...v2.0.0) (2026-06-23)


* feat(api)!: v2 soft-symbol decoder API + GPS L1 C/A migration ([#35](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/35)) ([1de348c](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/1de348cc1dcf6e554186b9d21c481569b2e79397)), closes [#37](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/37)


### Bug Fixes

* clamp drain_after_sync! to buffer length to survive mid-frame reset ([3c85f9c](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/3c85f9c153d25a36ba0ec05a186aee5cf782ede4))
* **test:** restore corrupted GPSL1DATA chunk 2 (issue [#35](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/35)) ([58dbcc9](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/58dbcc96a36f3cf4c0d8be7509380c53d6500ff9))


### Features

* **gpsl1c:** add GPS L1C-D decoder — TOI sync + subframe 2 ([#38](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/38)) ([3a9be1a](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/3a9be1a17c6782049fa6c6e72a292f1a43d7bf02)), closes [#39](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/39)
* **gpsl1c:** parse L1C-D subframe 3 pages ([#39](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/39)) ([d9c7233](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/d9c72337ad8ee9354ca7f58ece8438817fd9a288))
* **v2:** add LDPC alist files + shared decoder utilities (issue [#36](https://github.com/JuliaGNSS/GNSSDecoder.jl/issues/36)) ([bf27fd0](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/bf27fd0e91f232e78912e158c02ecf2925f410ad))


### BREAKING CHANGES

* decode now accepts AbstractVector{<:Real} soft symbols
instead of packed unsigned bits. Sign convention positive => bit 0,
negative => bit 1, magnitude => confidence (matches AFF3CT LLR).

# [1.3.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v1.2.0...v1.3.0) (2026-06-03)


### Features

* **deps:** bump GNSSSignals to v2.2 ([78e8597](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/78e8597d0f258bd8f4af94ad21be812d8fbf6d61))

# [1.2.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v1.1.0...v1.2.0) (2026-05-17)


### Bug Fixes

* discard Galileo E1B almanac data with SVID = 0 ([b2f5554](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/b2f55540ec1cdead5be9e61e2eab4cf73d8ac0be))
* store Galileo E1B IOD_a, WN_a, and t_0a for each satellite almanac separately ([1b006e8](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/1b006e891ea284b6c6a91005078da1adf76949b1))


### Features

* **galileo:** decode remaining I/NAV bits from word types 3-10 and 16 ([922be0e](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/922be0e06ee7e4ff44a5fe46fa55aa3078c9ad54))

# [1.1.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v1.0.0...v1.1.0) (2026-05-08)


### Features

* implement GPS L1 subframe 4 and 5 decoding ([3d77cc2](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/3d77cc2b0d3b9dd05014b5d5018063f65a08eeef))

# [0.2.0](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v0.1.5...v0.2.0) (2026-01-04)


### Bug Fixes

* handling of new IODCs ([bd26ac8](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/bd26ac8f808eb6b6852028c9474c5ff72889af0c))


### Features

* voting based gps ca data validation ([47e75dd](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/47e75dd61e452904e25a2006bce54f4f83aba687))

## [0.1.5](https://github.com/JuliaGNSS/GNSSDecoder.jl/compare/v0.1.4...v0.1.5) (2025-12-31)


### Bug Fixes

* num_bits_after_valid_syncro_sequence computation after missed pages ([b5dd500](https://github.com/JuliaGNSS/GNSSDecoder.jl/commit/b5dd500b4309f10740c2e0ca96a181481851700d))
