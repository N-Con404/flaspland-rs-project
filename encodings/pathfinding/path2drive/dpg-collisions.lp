% Collision avoidance on the compressed graph.
%
% Same conflicts as drive-collisions.lp (two trains in one cell at the same
% time, or two trains swapping cells), but checked on atnode/3 and go/3
% instead of every cell and time step.
%
% Why this is needed: compressed edges hide cells that other edges also use.
%   - opposite directions: the edge A->B and the edge B->A run over the same
%     cells; two trains entering such a stretch from both ends meet inside
%   - merges: edges coming from different switches share their last cells
%   - crossings: perpendicular edges share the diamond crossing cell
%   - a key point in one direction is an inner cell of edges going the other way
% A train on an edge is at inner cell K exactly K steps after leaving (no
% waiting inside edges). So whether two edge traversals conflict depends only
% on the difference of their departure times. These differences are computed
% once from the graph (forbid/3) and then checked with one constraint.
%
% requires: pathfinding-dpg.lp

%% -- STATIC: CONFLICTING DEPARTURE OFFSETS --------------------------------

% vertex: inner cell C is reached K steps after leaving on Id and K' steps
% after leaving on Id'. Trains leaving at T and T' meet there iff T' = T+K-K'.
forbid(Id,Id',K-K') :- ecell(Id,C,K), ecell(Id',C,K').

% swap: Id moves C->C' in step K+1 while Id' moves C'->C in step K'+1
% (endpoints included, since moving off or onto a key point is a move too)
forbid(Id,Id',K-K') :- epath(Id,(C,_),K),   epath(Id,(C',_),K+1),
                       epath(Id',(C',_),K'), epath(Id',(C,_),K'+1).

nodecell(P,C) :- kp(P), P = (C,_).

%% -- CONFLICTS ------------------------------------------------------------

% two trains on key points of the same cell
:- atnode(Z,P,T), nodecell(P,C), nodecell(P',C), atnode(Z',P',T), Z < Z'.

% a train on a key point, another passing through that cell inside an edge
:- atnode(Z,P,T), nodecell(P,C), ecell(Id,C,K), T' = T-K, go(Z',Id,T'), Z != Z'.

% two trains inside edges (vertex or swap)
:- go(Z,Id,T), forbid(Id,Id',D), T' = T+D, go(Z',Id',T'), Z < Z'.
