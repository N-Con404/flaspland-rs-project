% Collision avoidance on the compressed graph: forbids every conflict that
% dpg-conflicts.lp derives (see there for how conflicts are found).
%
% requires: pathfinding-dpg.lp

#include "dpg-conflicts.lp".

:- dpg_conflict(_,_,_).
