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
#include "../encodings/translations/train-attachment.lp".
#include "../encodings/pathfinding/path2drive/pathfinding-dpg.lp".

#const check = missed.

% cell level, as in drive-collisions.lp
viol_cell :- cell(C,_), T = 1..h, 2 { drive(Z,C,T) }.
viol_cell :- drive(Z,C,T), drive(Z,C',T+1), drive(Z',C',T), drive(Z',C,T+1), Z < Z'.

% compressed level: exactly the rules dpg-collisions.lp forbids
#include "../encodings/pathfinding/path2drive/dpg-conflicts.lp".
viol_edge :- dpg_conflict(_,_,_).

:- check = missed, viol_edge.
:- check = missed, not viol_cell.
:- check = extra,  viol_cell.
:- check = extra,  not viol_edge.

#show.
#show drive/3.
