% Attaching trains to the compressed graph.
%
% The compressed graph (decision-point-graph.lp) is built from the map alone,
% so train starts and targets usually lie somewhere inside an edge. This file
% is the only train-dependent part of the translation: it says where each
% train joins the graph and where it can leave it.
%
% Output:
%   startnode(Z,P)     train Z starts on key point P
%   start_on(Z,Id,K0)  train Z starts inside edge Id, K0 steps after its start
%                      node (0 < K0 < L). Inside an edge every pin has exactly
%                      one predecessor, so this edge is unique.
%   goalnode(Z,P)      P is a key point in the target cell of train Z
%   goal_on(Z,Id,K1)   the target cell of train Z is reached K1 steps into
%                      edge Id (0 < K1 < L); the smallest such K1 if the edge
%                      visits the cell twice
%
% In Flatland a train is done as soon as it ENTERS its target cell, so it can
% never drive through it: a train that uses an edge with goal_on ends there.
%
% requires: translations/decision-point-graph.lp

train(Z) :- start(Z,_,_,_).

startnode(Z,(C,D))  :- start(Z,C,_,D), kp((C,D)).
start_on(Z,Id,K0)   :- start(Z,C,_,D), not kp((C,D)),
                       epath(Id,(C,D),K0), cedge(Id,_,_,L), 0 < K0, K0 < L.

goalnode(Z,(C,D))   :- end(Z,C,_), kp((C,D)).
goal_at(Z,Id,K1)    :- end(Z,C,_), ecell(Id,C,K1).
goal_on(Z,Id,K1)    :- goal_at(Z,Id,K1), K1 = #min{ K : goal_at(Z,Id,K) }.

% every start pin must be on the graph (e.g. not a pin without track)
:- start(Z,_,_,_), not startnode(Z,_), not start_on(Z,_,_).
