% Graph compression: Flatland's DecisionPointGraph in ASP.
%
% Flatland (flatland/envs/graph/graph_simplification.py) keeps only decision
% points as nodes: pins with more than one successor, i.e. a facing switch
% entered from the side where the track splits. Every chain of pins between
% two such nodes, along which a train cannot choose, is collapsed into a single
% edge weighted by its number of steps.
%
% We generalise "decision point" to "key point" kp/1. Trains may only wait on
% key points, and every compressed edge runs from one key point to the next.
%   - dp/1:     Flatland's decision points (always key points)
%   - anchor/1: one pin on every closed loop without a decision point (Flatland
%               turns such loops into their own edges, too)
%   - train_kp=1: the start pin of every train and all pins of every target
%               cell, so trains begin and end on a node
%   - merge_kp=1: the pin right before every merge (trailing switch), so trains
%               can queue in front of a merge instead of far back
% With train_kp=0 and merge_kp=0 the result is exactly Flatland's graph
% (check with scripts/dpg_reference.py and tests/check-dpg.lp).
%
% Output:
%   kp(P)              key point (node of the compressed graph)
%   cedge(Id,S,E,L)    compressed edge Id = e(S,F) from S to E taking L steps,
%                      F being the first pin after S (parallel edges between
%                      the same nodes stay apart, like in Flatland's MultiDiGraph)
%   epath(Id,P,K)      pin P is reached K steps after leaving S, K = 0..L
%   ecell(Id,C,K)      interior cell C (K = 1..L-1) of the edge
%
% requires: translations/pins.lp

#const train_kp = 1.
#const merge_kp = 1.

%% -- DECISION POINTS ------------------------------------------------------

dp(P) :- pin(P), #count{ Q : pedge(P,Q) } > 1.

%% -- CLOSED LOOPS WITHOUT DECISIONS ---------------------------------------
% Pins on a chain leaving a decision point are covered. The rest lie on closed
% loops (or chains with no predecessor); each such loop gets its smallest pin
% as anchor.

covered(Q) :- dp(S), pedge(S,Q).
covered(Q) :- covered(P), not dp(P), pedge(P,Q).

uncovered(P) :- pin(P), not dp(P), not covered(P).

loopreach(P,Q) :- uncovered(P), pedge(P,Q), uncovered(Q).
loopreach(P,R) :- loopreach(P,Q), pedge(Q,R), uncovered(R).

anchor(P) :- uncovered(P), not pedge(_,P).
anchor(P) :- loopreach(P,P), P <= #min{ Q : loopreach(P,Q) }.

%% -- KEY POINTS -----------------------------------------------------------

kp(P) :- dp(P).
kp(P) :- anchor(P).

kp((C,D)) :- train_kp = 1, start(_,C,_,D), pin((C,D)).
kp((C,D)) :- train_kp = 1, end(_,C,_),     pin((C,D)).

% Q has two predecessors: the two routes join when moving into Q. Both
% predecessors lie in the merge cell, so B (in front of it) is where to wait.
merge(Q) :- pin(Q), #count{ P : pedge(P,Q) } > 1.
kp(B)    :- merge_kp = 1, merge(Q), pedge(P,Q), pedge(B,P).

%% -- COMPRESSED EDGES -----------------------------------------------------
% walk(S,F,P,K): K steps after leaving key point S via its successor F, the
% train is on pin P. The bound K < N only guards against chains that never
% reach a key point (not possible on well-formed rails).

npins(N) :- N = #count{ P : pin(P) }.

walk(S,F,F,1)    :- kp(S), pedge(S,F).
walk(S,F,Q,K+1)  :- walk(S,F,P,K), not kp(P), pedge(P,Q), npins(N), K < N.

cedge(e(S,F),S,E,K) :- walk(S,F,E,K), kp(E).

epath(e(S,F),S,0)   :- cedge(e(S,F),S,_,_).
epath(e(S,F),P,K)   :- cedge(e(S,F),_,_,L), walk(S,F,P,K), K <= L.

ecell(Id,C,K) :- epath(Id,(C,_),K), cedge(Id,_,_,L), 0 < K, K < L.
