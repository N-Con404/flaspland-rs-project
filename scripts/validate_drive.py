"""
Solve an environment with an encoding and replay the result in Flatland.

Runs clingo on ENV.lp (next to ENV.pkl) with the given encodings, takes the
first model, steps the Flatland environment with its action/3 atoms, and checks
at every step that each train is in the cell that drive/3 says it is in.
Flatland itself refuses moves into occupied cells, so any collision our
encoding missed shows up as a train lagging behind its plan.

Usage (conda env with flatland-rl 4.3 and clingo):
    python scripts/validate_drive.py envs/test/test.pkl setting-dpg.lp [-- clingo args]

Exit code 0 iff all trains follow their plan and arrive.
"""
import pickle
import sys
from collections import defaultdict

import clingo
from flatland.envs.rail_env_action import RailEnvActions
from flatland.envs.step_utils.states import TrainState

ACTIONS = {"move_forward": RailEnvActions.MOVE_FORWARD, "move_left": RailEnvActions.MOVE_LEFT,
           "move_right": RailEnvActions.MOVE_RIGHT, "wait": RailEnvActions.STOP_MOVING}


def solve(lp: str, encodings, args):
    ctl = clingo.Control(["--models=1"] + args)
    for f in encodings + [lp]:
        ctl.load(f)
    ctl.add("base", [], "#show drive/3. #show action/3.")  # some settings only show action/3
    ctl.ground([("base", [])])
    model = []
    res = ctl.solve(on_model=lambda m: model.extend(m.symbols(shown=True)))
    if not res.satisfiable:
        sys.exit(f"UNSAT/unknown: {res}")
    actions, drive = defaultdict(dict), {}
    for s in model:
        if s.name == "action":
            actions[s.arguments[2].number][s.arguments[0].arguments[0].number] = ACTIONS[s.arguments[1].name]
        elif s.name == "drive":
            c = s.arguments[1]
            drive[(s.arguments[0].number, s.arguments[2].number)] = (c.arguments[0].number, c.arguments[1].number)
    return actions, drive


def main(argv) -> int:
    clingo_args = argv[argv.index("--") + 1:] if "--" in argv else []
    argv = argv[:argv.index("--")] if "--" in argv else argv
    pkl, encodings = argv[0], argv[1:]
    actions, drive = solve(pkl[:-4] + ".lp", encodings, clingo_args)

    with open(pkl, "rb") as f:
        env = pickle.load(f)
    trains = range(env.get_num_agents())
    horizon = max(actions) + 1
    errors = 0
    for t in range(horizon):
        if env.dones["__all__"]:
            # Flatland ends the episode once all trains are done or max_episode_steps is reached
            print(f"episode ended before t={t} (max_episode_steps={env._max_episode_steps})")
            break
        env.step(actions.get(t, {}))
        for z in trains:
            conf = env.agents[z].current_configuration
            have = tuple(int(x) for x in conf[0]) if conf is not None else None
            want = drive.get((z, t))
            done = env.agents[z].state == TrainState.DONE
            # Flatland removes a train as soon as it enters its target cell, while drive/3 still
            # lists the target cell for that step; afterwards drive/3 has no atom for it either
            if have is None and done and (want is None or drive.get((z, t + 1)) is None):
                continue
            if have != want:
                errors += 1
                print(f"t={t} train {z}: flatland {have} ({env.agents[z].state.name}), plan {want}")
    for z in trains:
        a = env.agents[z]
        print(f"train {z}: {a.state.name}, arrival {a.arrival_time}, latest {a.latest_arrival}")
        if a.state != TrainState.DONE:
            errors += 1
    print("OK" if errors == 0 else f"{errors} problem(s)")
    return 0 if errors == 0 else 1


if __name__ == "__main__":
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    sys.exit(main(sys.argv[1:]))
