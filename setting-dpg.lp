% Graph compression (decision point graph) setting.
%
% Trains are routed on Flatland's compressed graph: they choose and wait only
% at key points and drive compressed edges without stopping. The output is the
% usual drive/3, translated to action/3 by drive-to-actions.lp.
%
% Options:
%   -c merge_kp=0   strict Flatland compression (no extra stop before merges)
%   collision module: see the include below

% environment physics
#include "encodings/aux/aux.lp".

% specific approach
#include "encodings/constant.lp".
#include "encodings/translations/pins.lp".
#include "encodings/translations/decision-point-graph.lp".
#include "encodings/translations/train-attachment.lp".
#include "encodings/pathfinding/path2drive/pathfinding-dpg.lp".

% collision avoidance -- choose one:
%   drive-collisions.lp : cell-level check on drive/3 (reference)
%   dpg-collisions.lp   : conflicts on compressed edges (dpg-conflicts.lp)
#include "encodings/pathfinding/path2drive/dpg-collisions.lp".

#include "encodings/actions/drive-to-actions.lp".
