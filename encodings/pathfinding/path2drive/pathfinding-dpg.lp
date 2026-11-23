% Pathfinding on the compressed graph (decision point graph), with time.
%
% A train only makes choices at key points (nodes of the compressed graph):
% wait one more step, or leave along one of the outgoing compressed edges.
% Once it has left, it drives the whole edge without stopping and arrives at
% the next key point L steps later. There is no waiting inside an edge; that is
% what the compression buys us (see decision-point-graph.lp for where key
% points are).
%
% Output: drive(Z,C,T) on cell level, in the same format as drive-map.lp /
% drive.lp, so actions/drive-to-actions.lp and the drive-collisions*.lp files
% work unchanged. Internally:
%   spawn(Z,T)     train Z appears on its start pin at time T (>= earliest departure)
%   atnode(Z,P,T)  train Z stands on key point P at time T
%   go(Z,Id,T)     train Z leaves along compressed edge Id at time T
%
% Speed is 1 cell per step (time arithmetic is T+L / T+K only, see go/3 and
% drive/3 below, if speeds are added later).
%
% requires: translations/pins.lp, translations/decision-point-graph.lp
% (with train_kp=1, so that starts and targets are key points)

train(Z) :- start(Z,_,_,_).

startnode(Z,(C,D)) :- start(Z,C,_,D).
goal(Z,(C,D))      :- end(Z,C,_), kp((C,D)).

% start and target pins must be key points
:- train_kp != 1.

%% -- MOVING ON THE COMPRESSED GRAPH ---------------------------------------

% Flatland cannot put a train on the map in step 0, even with earliest
% departure 0 (it is still WAITING then), so the first possible step is 1.
first_spawn(Z,E) :- start(Z,_,E,_), E >= 1.
first_spawn(Z,1) :- start(Z,_,0,_).

{ spawn(Z,T) : T = E..h } = 1 :- first_spawn(Z,E).

atnode(Z,P,T) :- spawn(Z,T), startnode(Z,P).

% on a key point that is not its goal, a train either leaves along one edge
% that it can finish within the horizon, or waits
{ go(Z,Id,T) : cedge(Id,P,_,L), T+L <= h } 1 :- atnode(Z,P,T), not goal(Z,P).

left(Z,T) :- go(Z,_,T).

atnode(Z,P,T+1) :- atnode(Z,P,T), not goal(Z,P), not left(Z,T), T < h.
atnode(Z,E,T+L) :- go(Z,Id,T), cedge(Id,_,E,L).

% every train reaches its target; it leaves the map on arrival
% (require_arrival=0 only for tests that look at partial drives)
#const require_arrival = 1.
arrived(Z) :- atnode(Z,P,_), goal(Z,P).
:- require_arrival = 1, train(Z), not arrived(Z).

%% -- CELL-LEVEL DRIVE -----------------------------------------------------

drive(Z,C,T)   :- atnode(Z,(C,_),T).
drive(Z,C,T+K) :- go(Z,Id,T), ecell(Id,C,K).

#show drive/3.
