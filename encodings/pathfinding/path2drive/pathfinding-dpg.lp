% Pathfinding on the compressed graph (decision point graph), with time.
%
% A train only makes choices at key points (nodes of the compressed graph):
% wait one more step, or leave along one of the outgoing compressed edges.
% Once it has left, it drives the edge without stopping and arrives at the
% next key point L steps later. There is no waiting inside an edge; that is
% what the compression buys us (see decision-point-graph.lp for where key
% points are).
%
% The graph does not depend on the trains, so a train usually starts and ends
% partway along an edge (see train-attachment.lp):
%   - first edge: the train spawns K0 steps into an edge and drives the rest
%   - last edge:  the train leaves a node and stops K1 steps in, at its target
%     cell (in Flatland a train is done as soon as it enters its target cell,
%     so an edge through the target cell always ends there for that train)
%
% Output: drive(Z,C,T) on cell level, in the same format as drive-map.lp /
% drive.lp, so actions/drive-to-actions.lp and the drive-collisions*.lp files
% work unchanged. Internally:
%   spawn(Z,T)          train Z appears on its start pin at time T
%   atnode(Z,P,T)       train Z stands on key point P at time T
%   go(Z,Id,T)          train Z leaves along compressed edge Id at time T
%   full(Z,Id,T)        ... and drives all of it
%   pseg(Z,Id,V,A,B)    train Z drives only offsets A..B of edge Id, being at
%                       offset K at time V+K (V: virtual departure, may be < 0)
%
% Speed is 1 cell per step (all time arithmetic is "+ offset"; with speeds
% the offsets would be multiplied by the speed).
%
% requires: translations/pins.lp, translations/decision-point-graph.lp,
%           translations/train-attachment.lp

%% -- SPAWNING -------------------------------------------------------------

% Flatland cannot put a train on the map in step 0, even with earliest
% departure 0 (it is still WAITING then), so the first possible step is 1.
first_spawn(Z,E) :- start(Z,_,E,_), E >= 1.
first_spawn(Z,1) :- start(Z,_,0,_).

% a train starting inside an edge drives to the edge's end node, unless its
% target cell lies ahead on the same edge
start_goal_at(Z,K) :- start_on(Z,Id,K0), goal_at(Z,Id,K), K > K0.
start_goal(Z,K1)   :- start_goal_at(Z,K1), K1 = #min{ K : start_goal_at(Z,K) }.

start_end(Z,K1) :- start_goal(Z,K1).
start_end(Z,L)  :- start_on(Z,Id,_), cedge(Id,_,_,L), not start_goal(Z,_).

spawn_dur(Z,0)    :- startnode(Z,_).
spawn_dur(Z,B-K0) :- start_on(Z,_,K0), start_end(Z,B).

{ spawn(Z,T) : T = E..h-D } = 1 :- first_spawn(Z,E), spawn_dur(Z,D).

atnode(Z,P,T)        :- spawn(Z,T), startnode(Z,P).
pseg(Z,Id,T-K0,K0,B) :- spawn(Z,T), start_on(Z,Id,K0), start_end(Z,B).
atnode(Z,E,T+L-K0)   :- spawn(Z,T), start_on(Z,Id,K0), cedge(Id,_,E,L), not start_goal(Z,_).

%% -- MOVING ON THE COMPRESSED GRAPH ---------------------------------------

% on a key point that is not its goal, a train either leaves along one edge
% that it can drive within the horizon, or waits
{ go(Z,Id,T) : cedge(Id,P,_,L), not goal_on(Z,Id,_), T+L <= h ;
  go(Z,Id,T) : cedge(Id,P,_,_), goal_on(Z,Id,K1),    T+K1 <= h } 1
    :- atnode(Z,P,T), not goalnode(Z,P).

left(Z,T) :- go(Z,_,T).

atnode(Z,P,T+1) :- atnode(Z,P,T), not goalnode(Z,P), not left(Z,T), T < h.

full(Z,Id,T)      :- go(Z,Id,T), not goal_on(Z,Id,_).
atnode(Z,E,T+L)   :- full(Z,Id,T), cedge(Id,_,E,L).
pseg(Z,Id,T,0,K1) :- go(Z,Id,T), goal_on(Z,Id,K1).

%% -- ARRIVAL --------------------------------------------------------------
% every train reaches its target; it leaves the map on arrival
% (require_arrival=0 only for tests that look at partial drives)

#const require_arrival = 1.

arrived(Z) :- atnode(Z,P,_), goalnode(Z,P).
arrived(Z) :- go(Z,Id,_), goal_on(Z,Id,_).
arrived(Z) :- spawn(Z,_), start_goal(Z,_).

:- require_arrival = 1, train(Z), not arrived(Z).

%% -- CELL-LEVEL DRIVE -----------------------------------------------------

drive(Z,C,T)   :- atnode(Z,(C,_),T).
drive(Z,C,T+K) :- full(Z,Id,T), ecell(Id,C,K).
drive(Z,C,V+K) :- pseg(Z,Id,V,A,B), epath(Id,(C,_),K), A <= K, K <= B.

#show drive/3.
