% Checks that dpg-collisions.lp (on compressed edges) forbids exactly the same
% drives as drive-collisions.lp (on cells), for one instance and horizon.
%
%   clingo tests/collision-equivalence.lp ENV.lp -c h=H -c check=missed  -c require_arrival=0
%   clingo tests/collision-equivalence.lp ENV.lp -c h=H -c check=extra  -c require_arrival=0
%
% check=missed: a drive that dpg-collisions allows but that has a cell-level
%               collision (dpg-collisions would miss a collision)
% check=extra:  a drive without cell-level collision that dpg-collisions
%               forbids anyway (dpg-collisions would be too strict)
% UNSATISFIABLE means no such drive exists, i.e. both agree.
% With -c require_arrival=0, partial drives (trains not yet arrived) are
% compared as well.

#include "../encodings/aux/aux.lp".
#include "../encodings/translations/pins.lp".
#include "../encodings/translations/decision-point-graph.lp".
#include "../encodings/pathfinding/path2drive/pathfinding-dpg.lp".

#const check = missed.

% cell level, as in drive-collisions.lp
viol_cell :- cell(C,_), T = 1..h, 2 { drive(Z,C,T) }.
viol_cell :- drive(Z,C,T), drive(Z,C',T+1), drive(Z',C',T), drive(Z',C,T+1), Z < Z'.

% compressed level, as in dpg-collisions.lp
forbid(Id,Id',K-K') :- ecell(Id,C,K), ecell(Id',C,K').
forbid(Id,Id',K-K') :- epath(Id,(C,_),K),   epath(Id,(C',_),K+1),
                       epath(Id',(C',_),K'), epath(Id',(C,_),K'+1).
nodecell(P,C) :- kp(P), P = (C,_).
viol_edge :- atnode(Z,P,T), nodecell(P,C), nodecell(P',C), atnode(Z',P',T), Z < Z'.
viol_edge :- atnode(Z,P,T), nodecell(P,C), ecell(Id,C,K), T' = T-K, go(Z',Id,T'), Z != Z'.
viol_edge :- go(Z,Id,T), forbid(Id,Id',D), T' = T+D, go(Z',Id',T'), Z < Z'.

:- check = missed, viol_edge.
:- check = missed, not viol_cell.
:- check = extra,  viol_cell.
:- check = extra,  not viol_edge.

#show.
#show drive/3.
