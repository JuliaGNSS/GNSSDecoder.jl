"""
Whether the zero-allocation assertions are checked on this Julia version.

`decode!` is allocation-free from Julia 1.11 on. Julia 1.10 compiles some keyword
calls with `Union`-typed values through the keyword sorter's generic path, which
allocates; the decoders work around the cases found so far, but a stray
allocation on 1.10 is accepted, so there the assertions are skipped (the tests
still run the decode and check its result).
"""
const CHECK_ALLOCATIONS = VERSION >= v"1.11"

"""
    decode_allocations(make_state, symbols; reset! = reset_decoder_state!) -> NamedTuple

Bytes `decode!` allocates when it runs `symbols` through a decoder state from
`make_state()`, measured three ways, once the call has been compiled:

  - `fresh`: on a newly constructed state, so every first write into the
    preallocated storage (first almanac, first promotion to `data`, ...) runs;
  - `warm`: the same stream a second time on the state the first pass returned,
    so every overwrite of an already-populated store runs;
  - `reset`: `reset!` on that state, then the stream once more. BeiDou D1/D2 needs
    [`restart_decoder_state!`](@ref) to publish data again.

All three must be zero for the decoder to be allocation-free. Each count is
taken inside this function (not at global scope), so it measures `decode!`
alone.
"""
function decode_allocations(
    make_state,
    symbols::Vector{Float32};
    reset! = reset_decoder_state!,
)
    n = length(symbols)
    # Compile every path first, including the reset.
    warmup = decode!(make_state(), symbols, n)
    warmup = decode!(reset!(decode!(warmup, symbols, n)), symbols, n)

    state = make_state()
    fresh = @allocated(state = decode!(state, symbols, n))
    warm = @allocated(state = decode!(state, symbols, n))
    reset = @allocated(state = decode!(reset!(state), symbols, n))
    return (; fresh, warm, reset, state)
end

"""
    restart_decoder_state!(state) -> GNSSDecoderState

Reset `state` to decode the same satellite's symbols from an earlier time, for which the
one-argument `reset_decoder_state!` is not meant: the repetition voting of BeiDou D1/D2
would take the earlier time of week to be a week later and its `WN` to be wrong.
"""
restart_decoder_state!(state) = reset_decoder_state!(state, state.prn)

"""
    copy_decode_allocations(make_state, symbols) -> Int

Bytes `decode!` allocates on a `copy` of a state that has already decoded
`symbols` once: `copy` must keep every buffer's capacity (the voting tallies
grow within it), so the copy stays allocation-free too.
"""
function copy_decode_allocations(make_state, symbols::Vector{Float32})
    n = length(symbols)
    state = decode!(make_state(), symbols, n)
    decode!(reset_decoder_state!(copy(state)), symbols, n)
    copied = reset_decoder_state!(copy(state))
    return @allocated decode!(copied, symbols, n)
end

"""
    inter_system_time_offset_allocations(state, target) -> Int

Bytes `GNSSDecoder.inter_system_time_offset_parameters(state, target)` allocates once
compiled. Navigation solvers read it per satellite per epoch, so a decoder holding a usable
offset must answer without allocating (issue #101). Unlike `decode!`, this holds on Julia
1.10 as well.

The offset is read the way a solver reads it, inside one function. Returned across a call
that is not inlined instead, an `InterSystemTimeOffsetParameters` is boxed on 1.10: its
`Union{Nothing,Int}` fields keep it from being a bits type.
"""
function inter_system_time_offset_allocations(state, target)
    read_inter_system_time_offset(state, target)
    return @allocated read_inter_system_time_offset(state, target)
end

function read_inter_system_time_offset(state, target)
    offset = GNSSDecoder.inter_system_time_offset_parameters(state, target)
    isnothing(offset) ? 0.0 : offset.A_0 + offset.A_1 + offset.A_2
end
