"""
Reference output of Flatland's graph compression (DecisionPointGraph) as clingo facts.

Loads a pickled Flatland environment (as written by `flaspland build`), builds
    GraphTransitionMap -> DecisionPointGraph
with Flatland's own code and prints the result in the fact format used by
`encodings/translations/decision-point-graph.lp`, so both can be compared.

Pins are written as ((Row,Col),Dir) with Dir in {n,e,s,w}: the heading of a
train when it *enters* the cell (Flatland's entry-pin convention).

Output facts:
    ref_pin(P).              node of Flatland's microscopic graph
    ref_pedge(P,Q).          edge of Flatland's microscopic graph
    ref_dp(P).               node of the decision point graph
    ref_cedge(S,F,E,K).      edge of the decision point graph from S to E, whose
                             first step goes to F; K = len(path) - 1 steps

Usage (conda env with flatland-rl >= 4.3):
    python scripts/dpg_reference.py envs/test/test.pkl > /tmp/ref.lp
"""
import ast
import pickle
import sys

from flatland.envs.graph.graph_simplification import DecisionPointGraph
from flatland.envs.graph.rail_graph_transition_map import GraphTransitionMap

DIRS = "nesw"


def pin(node: str) -> str:
    # nodes are strings "(r, c, d)"; parsed directly, as the helper's name differs between flatland versions
    r, c, d = ast.literal_eval(node)
    return f"(({r},{c}),{DIRS[d]})"


def load_rail(path: str):
    """The rail of a pickled RailEnv (flaspland build) or of a persisted env dict (official benchmarks)."""
    with open(path, "rb") as f:
        obj = pickle.load(f)
    if isinstance(obj, dict):
        from flatland.envs.persistence import RailEnvPersister
        env, _ = RailEnvPersister.load_new(path)
        return env.rail
    return obj.rail


def main(path: str) -> None:
    gtm = GraphTransitionMap(GraphTransitionMap.grid_to_digraph(load_rail(path)))
    dpg = DecisionPointGraph.fromGraphTransitionMap(gtm)

    out = [f"% Flatland reference for {path}",
           f"% micro: {gtm.g.number_of_nodes()} pins, {gtm.g.number_of_edges()} edges; "
           f"dpg: {dpg.g.number_of_nodes()} nodes, {dpg.g.number_of_edges()} edges"]
    out += [f"ref_pin({pin(u)})." for u in gtm.g.nodes]
    out += [f"ref_pedge({pin(u)},{pin(v)})." for u, v in gtm.g.edges]
    out += [f"ref_dp({pin(u)})." for u in dpg.g.nodes]
    for s, e, data in dpg.g.edges(data=True):
        d = data["d"]
        out.append(f"ref_cedge({pin(s)},{pin(d.path[1])},{pin(e)},{d.len - 1}).")
    print("\n".join(out))


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(__doc__)
    main(sys.argv[1])
