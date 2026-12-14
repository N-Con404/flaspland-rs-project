% Conflicts between trains on the compressed graph.
%
% Same conflicts as drive-collisions.lp (two trains in one cell at the same
% time, or two trains swapping cells), but derived from atnode/3, full/3 and
% pseg/5 instead of every cell and time step. dpg-collisions.lp forbids them;
% tests/collision-equivalence.lp compares them with drive-collisions.lp.
%
% Why this is needed: compressed edges hide cells that other edges also use.
%   - opposite directions: the edge A->B and the edges back from B to A run
%     over the same cells; two trains entering from both ends meet inside
%   - merges: edges coming from different switches share their last cells
%   - crossings: perpendicular edges share the diamond crossing cell
%   - a key point in one direction is an inner cell of edges going the other way
% A train driving a full edge is at inner cell K exactly K steps after leaving
% (no waiting inside edges). So whether two full traversals conflict depends
% only on the difference of their departure times. These differences are
% computed once from the graph (forbid/3). The few partial edges (first and
% last edge of a train) are checked cell by cell (pocc/3, pmove/4).
%
% Output: dpg_conflict(Z,Z',Kind)
%
% requires: pathfinding-dpg.lp

%% -- STATIC: FROM THE GRAPH ONLY ------------------------------------------

nodecell(P,C) :- kp(P), P = (C,_).

% moving from cell C to C' in step K+1 of edge Id (endpoints included, since
% moving off or onto a key point is a move too); flat arguments so that clingo
% can look it up by cell
cellmove(C,C',Id,K) :- epath(Id,(C,_),K), epath(Id,(C',_),K+1).

% vertex: inner cell C is reached K steps after leaving on Id and K' steps
% after leaving on Id'. Trains leaving at T and T' meet there iff T' = T+K-K'.
forbid(Id,Id',K-K') :- ecell(Id,C,K), ecell(Id',C,K').

% swap: Id moves C->C' in step K+1 while Id' moves C'->C in step K'+1
forbid(Id,Id',K-K') :- cellmove(C,C',Id,K), cellmove(C',C,Id',K').

%% -- DYNAMIC: PARTIAL EDGES CELL BY CELL ----------------------------------

% inner cells occupied on a partial edge, and moves made on it
pocc(Z,C,V+K)     :- pseg(Z,Id,V,A,B), ecell(Id,C,K), A <= K, K <= B.
pmove(Z,C,C',V+K) :- pseg(Z,Id,V,A,B), cellmove(C,C',Id,K), A <= K, K < B.

%% -- CONFLICTS ------------------------------------------------------------

% two trains on key points of the same cell
dpg_conflict(Z,Z',node_node) :- atnode(Z,P,T), nodecell(P,C), nodecell(P',C), atnode(Z',P',T), Z < Z'.

% a train on a key point, another passing through that cell inside a full edge
dpg_conflict(Z,Z',node_edge) :- atnode(Z,P,T), nodecell(P,C), ecell(Id,C,K), T' = T-K, full(Z',Id,T'), Z != Z'.

% two trains inside full edges (vertex or swap)
dpg_conflict(Z,Z',edge_edge) :- full(Z,Id,T), forbid(Id,Id',D), T' = T+D, full(Z',Id',T'), Z < Z'.

% a train inside a partial edge against key points, full edges, partial edges
dpg_conflict(Z,Z',part_node) :- pocc(Z,C,T), nodecell(P,C), atnode(Z',P,T), Z != Z'.
dpg_conflict(Z,Z',part_edge) :- pocc(Z,C,T), ecell(Id,C,K), T' = T-K, full(Z',Id,T'), Z != Z'.
dpg_conflict(Z,Z',part_part) :- pocc(Z,C,T), pocc(Z',C,T), Z < Z'.

% swaps with a partial edge
dpg_conflict(Z,Z',part_swap) :- pmove(Z,C,C',T), cellmove(C',C,Id,K), T' = T-K, full(Z',Id,T'), Z != Z'.
dpg_conflict(Z,Z',part_swap) :- pmove(Z,C,C',T), pmove(Z',C',C,T), Z < Z'.
