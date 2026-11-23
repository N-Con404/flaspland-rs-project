% Compares the ASP graph compression with Flatland's own DecisionPointGraph.
%
%   python scripts/dpg_reference.py ENV.pkl > ref.lp
%   clingo tests/check-dpg.lp ENV.lp ref.lp -c train_kp=0 -c merge_kp=0
%
% Prints mismatch/2 atoms; an answer with no mismatch means both graphs agree
% (pins, micro edges, nodes, and edges with their first step and length).

#include "../encodings/aux/aux.lp".
#include "../encodings/translations/pins.lp".
#include "../encodings/translations/decision-point-graph.lp".

mismatch(pin_only_asp,P)        :- pin(P), not ref_pin(P).
mismatch(pin_only_ref,P)        :- ref_pin(P), not pin(P).
mismatch(pedge_only_asp,(P,Q))  :- pedge(P,Q), not ref_pedge(P,Q).
mismatch(pedge_only_ref,(P,Q))  :- ref_pedge(P,Q), not pedge(P,Q).
mismatch(node_only_asp,P)       :- kp(P), not ref_dp(P).
mismatch(node_only_ref,P)       :- ref_dp(P), not kp(P).
mismatch(cedge_only_asp,(S,F,E,L)) :- cedge(e(S,F),S,E,L), not ref_cedge(S,F,E,L).
mismatch(cedge_only_ref,(S,F,E,L)) :- ref_cedge(S,F,E,L), not cedge(e(S,F),S,E,L).

stat(pins,N)   :- N = #count{ P : pin(P) }.
stat(nodes,N)  :- N = #count{ P : kp(P) }.
stat(edges,N)  :- N = #count{ Id : cedge(Id,_,_,_) }.
stat(cells,N)  :- N = #count{ C : cell(C,T), T != 0 }.
stat(mismatches,N) :- N = #count{ K,X : mismatch(K,X) }.

#show mismatch/2.
#show stat/2.
