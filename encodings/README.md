# Encodings

## Directory preview
- 📂 [`aux`](#aux)
    - `aux.lp`
    - `directions.lp`
    - `grid-functions.lp`
    - `tracks.lp`
- 📁 [`base`](#base)
- 📁 [`extensions`](#extensions)
- 📁 [`mapf`](#mapf)
- 📂 [`pathfinding`](#pathfinding)
    - 📁 move2drive
    - 📁 move2path
    - 📁 path2drive
- 📂 [`translations`](#translations)
    - `edge-functions.lp`
    - `hypergraph.lp`
    - `subnodes.lp`
- 📁 [`wip`](#wip)

## Information

<a name="aux"></a>
### ⭐ `aux`
The `aux` files should remain unchanged. 
These include the necessary components for constructing the topology of the environments:
- `directions.lp` defines the cardinal directions, as well as the relative rotations and offsets
- `grid-functions.lp` defines adjacency, connectedness, and valid transitions
- `tracks.lp` defines the physical connections between different track types

`aux.lp` can be invoked as an `#include` statement in an encoding as shorthand for referencing all three files:

```
#include "./aux/aux.lp".
...
```
<a name="base"></a>
### `base`
The `base` files were migrated over from the first round of benchmarking.
The encodings here were adopted from the Routing and Scheduling paper,
and were modified to handle the directionality of the trains.

---

<a name="extensions"></a>
### `extensions` 
The `extensions` are currently a work-in-progress.
The goal is to introduce modularity to encodings,
for instance by optionally allowing for optimization or collision-handling.

These extensions can be invoked as an `#include` statement in an encoding:

```
#include "./extensions/optimization.lp".
...
```

---

<a name="mapf"></a>
### `mapf`
The `base` files were migrated over from the first round of benchmarking.
The encodings here were adopted from the Routing and Scheduling paper,
and were modified by adding wrappers that translate the Flatland environment
into a MAPF environment.

---

<a name="pathfinding"></a>
### `pathfinding`
The `pathfinding` directory includes both files and sub-directories.
There are simple files in here that handle basic pathfinding without collisions
for each environment representation.

---

<a name="translations"></a>
### ⭐ `translations`
The `translation` files should remain unchanged.
The encodings here convert a Flatland environment,
represented according to our established fact format,
from a grid into the corresponding graph representation.

---

<a name="graph-compression"></a>
### Graph compression (decision point graph)
Flatland (`flatland/envs/graph/graph_simplification.py`) can compress an environment into a
`DecisionPointGraph`. Only *decision points* stay as nodes: pins (cell + heading when entering it) with
more than one successor, i.e. facing switches. Each chain of cells in between, where a train has no
choice, becomes one edge weighted by its number of steps.

- `translations/pins.lp`: Flatland's microscopic graph (`pin/1`, `pedge/2`), node for node.
- `translations/decision-point-graph.lp`: the compression. Nodes are *key points* `kp/1`, edges
  `cedge(Id,S,E,L)`, with `epath/3` and `ecell/3` giving the cells hidden inside an edge and when they are reached.
  The graph depends only on the map (`cell/2`), never on the trains (`tests/check-invariance.sh`).
  - `-c merge_kp=0`: exactly Flatland's graph (checked against Flatland with
    `scripts/dpg_reference.py` and `tests/check-dpg.lp`).
  - `merge_kp=1` (default): the pin in front of each merge is a node, so trains can queue there.
- `translations/train-attachment.lp`: the only train-dependent part. Says where each train joins the
  graph (`startnode/2` or `start_on(Z,Id,K0)`: K0 steps into an edge) and where it leaves it
  (`goalnode/2` or `goal_on(Z,Id,K1)`).
- `pathfinding/path2drive/pathfinding-dpg.lp`: trains wait and choose only at key points, and drive
  edges without stopping. The first and last edge of a train can be partial (from its start pin, up to
  its target cell: Flatland finishes a train as soon as it enters its target). Outputs the usual `drive/3`.
- `pathfinding/path2drive/dpg-conflicts.lp` / `dpg-collisions.lp`: collision avoidance on compressed
  edges. Opposite
  directions, merges and crossings share cells hidden inside edges. Because there is no waiting inside an
  edge, a conflict depends only on the difference of departure times; these differences are
  precomputed (`forbid/3`). Partial edges are checked cell by cell. `tests/collision-equivalence.lp` checks that it forbids exactly the drives
  that `drive-collisions.lp` forbids.

Run with `setting-dpg.lp`; check a result in Flatland with `scripts/validate_drive.py ENV.pkl setting-dpg.lp`.

---

<a name="wip"></a>
### `work in progress`
Pathfinding or other encodings that have not yet been tested should be kept in the `wip` folder.
