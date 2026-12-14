% Flatland's microscopic graph (GraphTransitionMap) in ASP.
%
% A pin ((R,C),D) is a cell plus the heading D a train has when it ENTERS the
% cell. This is exactly Flatland's node (r,c,d) and differs from subnodes.lp,
% whose third argument is the heading when LEAVING the cell.
%
% pedge(P,Q): a train on pin P can move to pin Q in one step. As in Flatland,
% the edge [P,Q) occupies the cell of P.
%
% requires: aux/aux.lp (transition/2, offset/3)
%
% The neighbour is computed from offset/3 directly instead of adjacent/3:
% adjacent/3 joins every cell with every other cell, which dominates grounding
% on large maps (about 10s for 60x60), while this rule is linear.

pin((C,D)) :- cell(C,T), transition(T,(D,_)).

% Grounding note: the rule looks up cell/2 (indexed on the cell) rather than
% pin/1 for both ends; clingo does not index pin/1 on its nested tuple and
% would scan all pins per candidate (0.7s vs 0.05s on a 60x60 map). The last
% two literals are exactly "pin(((X',Y'),D'))".
pedge(((X,Y),D),((X',Y'),D')) :- cell((X,Y),T), transition(T,(D,D')),
                                 offset(D',DX,DY), X' = X+DX, Y' = Y+DY,
                                 cell((X',Y'),T'), transition(T',(D',_)).

pcell((C,D),C) :- pin((C,D)).
