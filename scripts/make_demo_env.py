"""Make a small demo variant of a benchmark env, e.g. for render_dpg.py.

The copy keeps the map and the trains' start and target cells, but
  * every train runs at speed 1 (our encodings don't model speed yet),
  * departures are replaced by the given ones (pack them closely so trains meet and have to wait),
  * every latest arrival and the episode length are set to GLOBAL,
  * malfunctions are switched off (otherwise trains can break down during the replay).
Writes DST.pkl (Flatland) and DST.lp (facts with matching start/end/speed/global).

Usage:
  python scripts/make_demo_env.py envs/benchmarks/Test_00/Level_0 --departures 1,1,3,3,5,5,7 --global 80
  python scripts/render_dpg.py output/demo.pkl setting-dpg.lp -- -c h=40
"""
import argparse
import os
import re

from flatland.envs.malfunction_effects_generators import MalfunctionEffectsGenerator
from flatland.envs.malfunction_generators import MalfunctionProcessData, NoMalfunctionGen
from flatland.envs.persistence import RailEnvPersister
from flatland.envs.step_utils.speed_counter import SpeedCounter

REPO = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("src", help="benchmark env without extension (needs SRC.pkl and SRC.lp)")
    p.add_argument("--out", default=os.path.join(REPO, "output", "demo"), help="output path without extension")
    p.add_argument("--departures", required=True, help="comma-separated earliest departure per train")
    p.add_argument("--global", dest="glob", type=int, required=True, help="episode length / latest arrival")
    a = p.parse_args()

    src = a.src[:-4] if a.src.endswith((".pkl", ".lp")) else a.src
    deps = [int(x) for x in a.departures.split(",")]
    env, _ = RailEnvPersister.load_new(src + ".pkl")
    if len(deps) != len(env.agents):
        p.error(f"{len(env.agents)} trains but {len(deps)} departures given")
    if min(deps) < 1:
        p.error("departures must be >= 1 (flatland can't spawn a train at step 0)")

    for agent, dep in zip(env.agents, deps):
        agent.earliest_departure = dep
        agent.waypoints_earliest_departure = [dep, None]
        agent.latest_arrival = a.glob
        agent.waypoints_latest_arrival = [None, a.glob]
        agent.speed_counter = SpeedCounter(1.0)
    env._max_episode_steps = a.glob
    # malfunctions live in two places: the old generator and the effects generator (which is persisted)
    env.malfunction_generator = NoMalfunctionGen()
    env.malfunction_process_data = MalfunctionProcessData(0.0, 0, 0)
    env.effects_generator = MalfunctionEffectsGenerator(
        param_malfunction_gen={"malfunction_rate": 0.0, "min_duration": 0, "max_duration": 0},
        malfunction_cached_random_state=None, malfunction_rand_idx=0)

    os.makedirs(os.path.dirname(os.path.abspath(a.out)), exist_ok=True)
    RailEnvPersister.save(env, a.out + ".pkl")

    with open(src + ".lp") as f:
        lp = f.read()
    lp = re.sub(r"start\((\d+),(\([^)]*\)),\d+,", lambda m: f"start({m[1]},{m[2]},{deps[int(m[1])]},", lp)
    lp = re.sub(r"end\((\d+),(\([^)]*\)),\d+\)", lambda m: f"end({m[1]},{m[2]},{a.glob})", lp)
    lp = re.sub(r"speed\((\d+),\d+\)", r"speed(\1,1)", lp)
    lp = re.sub(r"global\(\d+\)", f"global({a.glob})", lp)
    with open(a.out + ".lp", "w") as f:
        f.write(lp)
    print(f"saved {a.out}.pkl and {a.out}.lp")


if __name__ == "__main__":
    main()
