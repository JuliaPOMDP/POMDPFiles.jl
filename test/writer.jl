using POMDPFiles
using POMDPs
using POMDPTools
using POMDPModels
using Test
using SHA

# Small POMDP with a terminal state whose transitions and rewards are
# inconsistent with termination: from state 3 the model self-loops and
# still reports reward 3^2 = 9, while isterminal(3) == true, so by the
# POMDPs.jl contract no further reward may accrue and V(3) == 0.
# (Adapted from the example in JuliaPOMDP/POMDPFiles.jl#5.)
struct TerminalStatePOMDP <: POMDP{Int,Int,Int} end
POMDPs.states(::TerminalStatePOMDP) = 1:3
POMDPs.stateindex(::TerminalStatePOMDP, s::Int) = s
POMDPs.isterminal(::TerminalStatePOMDP, s::Int) = s >= 3
POMDPs.transition(::TerminalStatePOMDP, s::Int, a::Int) = Deterministic(min(s + 1, 3))
POMDPs.actions(::TerminalStatePOMDP) = 1:1
POMDPs.actionindex(::TerminalStatePOMDP, a::Int) = a
POMDPs.reward(::TerminalStatePOMDP, s::Int, a::Int, sp::Int) = Float64(s^2)
POMDPs.discount(::TerminalStatePOMDP) = 0.9
POMDPs.initialstate(::TerminalStatePOMDP) = Deterministic(1)
POMDPs.observations(::TerminalStatePOMDP) = 1:3
POMDPs.observation(::TerminalStatePOMDP, a::Int, sp::Int) = Deterministic(sp)
POMDPs.obsindex(::TerminalStatePOMDP, o::Int) = o

@testset "Writing TigerPOMDP" begin
    pomdp = TigerPOMDP()
    @testset "Numeric Representation" begin
        filename = tempname()
        numericprint(filename, pomdp)
        file_sha = open(sha256, filename)
        disk_sha = open(sha256, joinpath(TEST_DATA, "tiger.numeric.pomdp"))
        @test all(file_sha .== disk_sha)
    end
    @testset "Readable Representation" begin
        filename = tempname()
        sname = (idx) -> ["tiger-left", "tiger-right"][idx + 1]
        aname = (idx) -> ["listen", "open-left", "open-right"][idx + 1]
        oname = (idx) -> ["tiger-left", "tiger-right"][idx + 1]
        symbolicprint(filename, pomdp; sname=sname, aname=aname, oname=oname)
        file_sha = open(sha256, filename)
        disk_sha = open(sha256, joinpath(TEST_DATA, "tiger.symbolic.pomdp"))
        @test all(file_sha .== disk_sha)
    end
end

@testset "Writing terminal states" begin
    pomdp = TerminalStatePOMDP()
    @testset "Numeric Representation" begin
        filename = tempname()
        numericprint(filename, pomdp)
        lines = readlines(filename)
        # T rows for the single action follow the "T: 0" line, one per
        # start state; the terminal state (3rd row) must be an absorbing
        # self-loop, not the model's transition.
        tidx = findfirst(==("T: 0"), lines)
        @test lines[tidx + 1] == "0.0 1.0 0.0"
        @test lines[tidx + 2] == "0.0 0.0 1.0"
        @test lines[tidx + 3] == "0.0 0.0 1.0"
        # No reward may accrue from the terminal state (start-state
        # index 2 == state 3): every such R line must be 0.0, while the
        # reward for entering it from state 2 is still 4.0.
        rlines = filter(startswith("R: 0 : 2 :"), lines)
        @test !isempty(rlines)
        @test all(l -> endswith(l, " 0.0"), rlines)
        @test any(l == "R: 0 : 1 : 2 : 0 4.0" for l in lines)
    end
    @testset "Readable Representation" begin
        filename = tempname()
        symbolicprint(filename, pomdp)
        lines = readlines(filename)
        # Only the absorbing self-loop is written for the terminal state.
        @test "T: 1 : 3 : 3 : 1.0" in lines
        @test !any(l -> startswith(l, "T: 1 : 3 : 1") || startswith(l, "T: 1 : 3 : 2"), lines)
        # No nonzero reward is written for transitions out of it.
        @test !any(l -> startswith(l, "R: 1 : 3 :"), lines)
        @test "R: 1 : 2 : 3 : 3 4.0" in lines
    end
end
