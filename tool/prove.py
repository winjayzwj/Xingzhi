# /// script
# requires-python = ">=3.11,<3.15"
# dependencies = ["z3-solver==4.15.4.0"]
# ///
"""Check the mathematical contracts in docs/invariants.md against their negations."""

from z3 import (
    And, Array, BitVecs, Bools, Exists, If, Implies, Ints, IntSort, Not, Or,
    Real, Solver, Store, ToInt, sat, unsat,
)


def check(name, domain, claim, *, counterexample=False):
    s = Solver()
    s.set(timeout=5000)
    s.add(domain)
    if s.check() != sat:
        raise ValueError(f"{name}: invalid or undecidable preconditions")
    s.add(Not(claim))
    result = s.check()
    if result != (sat if counterexample else unsat):
        raise AssertionError((name, result, s.model() if result == sat else s.reason_unknown()))
    print(name, "SAT " + str(s.model()).replace("\n", " ") if counterexample else "UNSAT")


n, t, p, q = Ints("count target p q")
valid = And(t >= 1, t <= 999, n >= 0)
added = If(n < t, n + 1, n)
check("goal", And(valid, n <= t), And(n <= added, added <= t, added - n <= 1))
check("target-edit", And(valid, n < t, p > 0, p < t), n <= p, counterexample=True)
# Model one identified event: p successes and n surviving copies. At start (p,n)=(0,1).
deleted = If(n > 0, 1, 0)
reported = If(deleted > 0, 1, 0)
check("undo-step", And(n >= 0, p >= 0, n + p == 1),
      And(n - deleted >= 0, n - deleted + p + reported == 1))
check("stale-undo", And(n == 0, p == 1), n - deleted + p + 1 == 1, counterexample=True)
threshold = (t + 4) / 5
check("threshold", valid, And(5 * (threshold - 1) < t, t <= 5 * threshold))
cross = And(t - n > q, t - n - 1 <= q)
check("quota", And(valid, q >= 1, q <= t), cross == (n + 1 == t - q))
marked, saved, later_cross = Bools("marked saved later_cross")
warn = And(cross, Not(marked))
retry = And(later_cross, Not(saved))
check("warning-retry", And(valid, saved == (marked | warn)), Not(And(warn, retry)))
check("old-note", And(valid, q == threshold, cross, Not(marked), p > 0),
      warn == And(warn, p == 0), counterexample=True)

a, b, s, e, d = Ints("first last start end day")
check("pause", And(a <= b, s < e),
      And(s <= b, e > a) == Exists(d, And(s <= d, d < e, a <= d, d <= b)))
check("unfinished-pause", a <= b, (s <= b) == Exists(d, And(d >= s, a <= d, d <= b)))
# Start with hits = eligible = streak = longest = 0. Preserve bounds for each day.
eligible, hit = Bools("eligible hit")
inc = If(eligible, 1, 0)
check("rate-step", And(n >= 0, p >= 0, p <= n),
      p + If(And(eligible, hit), 1, 0) <= n + inc)
run = If(eligible, If(hit, p + 1, 0), p)
best = If(run > q, run, q)
check("streak-step", And(p >= 0, p <= q, q <= n),
      And(run >= 0, run <= best, best <= n + inc))


def identity(habit, minute):
    return -(habit * 1440 + minute + 1)


minutes = And(a > 0, b > 0, p >= 0, p < 1440, q >= 0, q < 1440)
check("reminder", minutes, And(identity(a, p) < 0,
      Implies(identity(a, p) == identity(b, q), And(a == b, p == q))))
check("old-reminder", And(minutes, b == a + 1, p == 1439),
      a * 1000 + p != b * 1000 + q, counterexample=True)
x, y = BitVecs("x y", 32)
plan, alert = 0x40000000 | (x & 0x3fffffff), 0x20000000 | (y & 0x1fffffff)
check("id-namespace", True, And(plan > 0, alert > 0, plan != alert))

# Full iOS queue. Pending = foreign + old + new - released.
f, o, k, w, r = Ints("foreign old shared wanted released")
full = And(f >= 0, o >= 0, f + o <= 64, w <= 64 - f, k >= 0, k <= o,
           n >= 0, n < w - k, r >= 0, r <= n, f + o + n - r == 64)
check("one-freeable-slot", full, o - k - r > 0)
check("keep-all-on-failure", And(full, n == 0), f + o + 1 <= 64, counterexample=True)

# One unique timer. Transitions read fresh state and commit session + event atomically.
live, running, cancel, matches = Bools("live running cancel matchingId")
now, end, sessions, cancelled = Ints("now deadline sessions cancelled")
pause, resume, length = Ints("pause resume lengthMs")
remaining = end - pause
paused = And(length > 0, length <= 86400000, remaining > 0, remaining <= length,
             resume >= pause)
stored = If(remaining < 1, 1, If(remaining > length, length, remaining))
resumed = resume + stored
check("pause-resume", paused,
      And(resumed > resume, resumed - end == resume - pause,
          resumed - resume <= length))
rounded = resume + ((remaining + 999) / 1000) * 1000
check("second-precision", paused, And(rounded >= resumed, rounded - resumed < 1000))
check("rounding-drift", And(paused, length == 300000, end == length, pause == 1, resume == 1001),
      rounded == resumed, counterexample=True)
check("extend", And(paused, length <= 86100000),
      And(length + 300000 <= 86400000,
          length - remaining == length + 300000 - ((end + 300000) - pause)))
single = And(sessions >= 0, cancelled >= 0,
             If(live, 1, 0) + sessions + cancelled == 1)
due = And(live, running, matches, now >= end)
stop = And(live, matches, cancel, Not(due))
pending = And(live, Not(due), Not(stop))
next_sessions = sessions + If(due, 1, 0)
next_cancelled = cancelled + If(stop, 1, 0)
check("settle-step", single,
      If(pending, 1, 0) + next_sessions + next_cancelled == 1)
check("early-cancel", And(single, live, matches, cancel, now < end),
      And(Not(pending), next_sessions == 0, next_cancelled == 1))
check("pause-hold", And(single, live, Not(running), Not(cancel), now >= end),
      And(pending, next_sessions == 0))
check("stale-token", And(single, live, Not(matches)), And(pending, next_sessions == 0))
check("deadline-priority", And(single, live, running, matches, cancel, now >= end),
      And(next_sessions == 1, next_cancelled == 0, Not(pending)))
can_start = And(Not(live), sessions == 0)
check("start-conflict", sessions >= 0,
      And(If(live, 1, 0) + If(can_start, 1, 0) <= 1, Implies(sessions > 0, Not(can_start))))
check("unlocked-callbacks", And(single, due, end > 0), next_sessions + If(due, 1, 0) <= 1,
      counterexample=True)

# Fold one historical session. Ignore other days, habits and breaks, even if recorded.
acc, duration, goal = Ints("acc seconds goalMinutes")
linked, rest, consumed = Bools("eligibleGoal break historicalCredit")
habit, source, day, previous = Ints("habit sourceHabit day previousDay")
bounds = And(acc >= 0, duration > 0, duration <= 86400, goal >= 0, goal <= 1440)
relevant = And(source == habit, previous == day, Not(rest))
folded = If(relevant, If(consumed, 0, acc + duration), acc)
check("history-step", bounds,
      And(folded >= 0, Implies(relevant, (folded == 0) == consumed),
          Implies(And(relevant, Not(consumed)), folded > acc),
          Implies(Not(relevant), folded == acc)))

# One newly completed session. linked includes a non-break, valid, eligible goal.
ready = acc + duration >= 60 * goal
write = And(due, linked, n < t, ready)
post = n + If(write, 1, 0)
credit = If(write, 0, acc + duration)
check("one-credit", And(single, valid, bounds, n <= t),
      And(post >= n, post <= n + 1, post <= t,
          Implies(Not(And(due, linked)), post == n)))
check("accumulate", And(valid, bounds, due, linked, n < t),
      And(Implies(goal == 0, write), Implies(goal > 0, credit < 60 * goal),
          Implies(Not(write), credit > acc), Implies(write, credit == 0)))
rounds, = Ints("quickRounds")
check("quick-20min", And(valid, due, linked, n < t, goal == 20, duration == 300,
                        rounds >= 0, acc == 300 * (rounds % 4), n == rounds / 4),
      And(post == (rounds + 1) / 4, credit == 300 * ((rounds + 1) % 4)))
late, new_count = Ints("retryTime afterUndo")
replay = And(pending, running, matches, late >= end, linked, new_count < t, ready)
check("undo-settlement", And(single, valid, bounds, write, late >= now, new_count == post - 1),
      And(new_count == n, credit == 0, Not(replay), next_sessions == 1))

# Adjacent local days need not be 24 hours long. Use the deadline, not callback time.
start, midnight, tomorrow = Ints("start midnight tomorrow")
crossed = And(start < midnight, midnight <= end, end < tomorrow, now >= end)
record_day = If(end < midnight, 0, If(end < tomorrow, 1, 2))
callback_day = If(now < midnight, 0, If(now < tomorrow, 1, 2))
check("cross-midnight", And(bounds, crossed, day == record_day, previous == 0),
      And(record_day == 1, folded == acc))
check("late-callback", And(crossed, start == -300000, midnight == 0, end == 0,
                          tomorrow == 86400000), callback_day == record_day,
      counterexample=True)

# Capacity is per persisted list. Reserve one history entry while a timer is active.
size, imported, cap = Ints("size incoming capacity")
reserve = If(live, 1, 0)
lists = And(cap > 0, size >= 0, size <= cap, imported >= 0, imported <= cap)
check("oversize-list", And(lists, cap == 10000, size == cap, imported == 1),
      size + imported <= cap, counterexample=True)
check("capacity-contract", And(lists, size + imported + reserve <= cap),
      size + imported + If(due, 1, 0) <= cap)

# Android review. These are mathematical models, not an execution of Dart or SQLite.
# Fold over unique positive event IDs. The prefix winner is eligible, or 0 for none.
i, j, ti, tj = Ints("winnerId incomingId winnerMillis incomingMillis")
same_cycle, = Bools("sameCycle")
keys = And(source == habit, same_cycle)
match = And(keys, previous == day)
newer = Or(tj > ti, And(tj == ti, j > i))
domain = And(i >= 0, j > 0, i != j, ti >= 0, tj >= 0)
selected = If(And(match, Or(i == 0, newer)), j, i)
check("day-undo-step", domain,
      And((selected == 0) == And(i == 0, Not(match)),
          Implies(Not(match), selected != j),
          Implies(And(match, i > 0), (selected == j) == newer),
          Implies(And(match, i == 0), selected == j)))
check("cycle-only-undo", And(domain, keys, i > 0, day == 1, previous == 3, tj == ti + 172800000),
      If(newer, j, i) == selected, counterexample=True)

# Immutable list in ascending rowId. p=n for ordered appends. More generally p
# is the sorted insertion position, or the removed row's index for deletion.
insert, committed = Bools("insert committed")
step = If(insert, 1, -1)
index = And(p >= 0, If(insert, p <= n, p < n))


def shift(z):
    return If(z < p, z, z + step)


survivors = And(index, i >= 0, i < j, j < n, Or(insert, And(i != p, j != p)))
check("delta-order", survivors,
      And(shift(i) >= 0, shift(i) < shift(j), shift(j) < n + step,
          Implies(insert, And(shift(i) != p, shift(j) != p))))
check("delta-inverse", And(index, i >= 0, i < n, Or(insert, i != p)),
      And(shift(i) >= 0, shift(i) < n + step, Implies(insert, shift(i) != p),
          If(shift(i) < p, shift(i), shift(i) - step) == i))
# 0 denotes no row. Payloads are abstract positive tokens. A successful write is
# applied once to a matching pre-state. Distinct IDs may complete in either order.
rows = Array("rows", IntSort(), IntSort())
delta = If(committed, Store(rows, i, p), rows)
check("delta-commit", And(i > 0, j > 0, p >= 0),
      delta[j] == If(And(committed, i == j), p, rows[j]))
check("delta-commute", And(i > 0, j > 0, i != j, p >= 0, q >= 0),
      Store(Store(rows, i, p), j, q) == Store(Store(rows, j, q), i, p))
# A stale full reload loses a row if it publishes after the insertion. For one
# intervening successful insert, a conflicting snapshot must be retried or ignored.
read, commit, publish = Ints("read commit publish")
interleave = And(i > 0, rows[i] == 0, p > 0, read >= 0, read < publish,
                 commit >= 0, commit < publish, read != commit)
database = Store(rows, i, p)
snapshot = If(commit < read, database, rows)
check("stale-reload", interleave, snapshot == database, counterexample=True)
check("reload-guard", interleave, If(commit > read, database, snapshot) == database)
check("reversed-append", And(i > 0, j > i, ti > tj, tj >= 0),
      If(ti < tj, i, j) < If(ti < tj, j, i), counterexample=True)

# A single active habit's contribution to a day, with count n on the viewed cycle.
daily, is_goal, scheduled = Bools("daily goalHabit scheduled")
old_dot = And(is_goal, scheduled, n >= t)
dot = And(daily, old_dot)
planned = And(daily, is_goal, scheduled)
check("week-dot-step", valid, And(If(dot, 1, 0) <= If(planned, 1, 0),
                                  Implies(planned, dot == (n >= t))))
check("repeated-week-dot", And(valid, Not(daily), is_goal, scheduled, n == t),
      old_dot == dot, counterexample=True)
check("viewed-day-edit", And(valid, is_goal, n == 0, p == t),
      (n < t) == (p < t), counterexample=True)  # p is the current cycle count

# A linked non-break timer. Stable habit and clock until settlement. Here n, scheduled
# and acc are for the deadline day, not necessarily the day visible on screen.
archived, = Bools("archived")
hint = Not(Or(archived, Not(is_goal), Not(scheduled), n >= t))
check("deadline-hint", And(valid, bounds, due, linked == And(is_goal, Not(archived), scheduled)),
      write == And(hint, ready))
check("midnight-carry", And(bounds, crossed, acc == 0, duration == 300, goal == 10, p == 300,
                            start == -300000, midnight == 0, end == 0, tomorrow == 86400000),
      (p + duration >= 60 * goal) == ready, counterexample=True)
# ti is the latest completion today. Another row tied at ti wins by insertion order.
latest = If(And(day == previous, tj >= ti), tj, ti)
check("rest-after-merge", And(ti >= 0, tj >= 0),
      And(latest >= ti, Implies(day == previous, latest >= tj),
          Implies(Or(day != previous, tj < ti), latest == ti)))
check("append-order", And(ti > tj, tj >= 0, day == previous), tj == latest,
      counterexample=True)

# SQLite substr(BLOB, pos, B) is 1-based. For every byte i of a nonempty blob,
# exactly chunk floor(i/B) contains it. Decode UTF-8 only after ordered concatenation.
B = 256 * 1024
byte, chunk = Ints("byte chunk")
pos = 1 + chunk * B
stop = If(pos + B <= size + 1, pos + B, size + 1)
check("chunk-cover", And(byte >= 0, byte < size, chunk >= 0),
      And((chunk == byte / B) == And(pos <= byte + 1, byte + 1 < stop),
          Implies(pos <= size, And(stop > pos, stop - pos <= B,
                                   (pos + B <= size) == (stop <= size)))))
check("single-window", And(size == 3333128, size <= 10 * 1024**2),
      size <= 2 * 1024**2, counterexample=True)  # example device budget only
check("merged-export", And(lists, cap == 10000, size == imported, size == 5001),
      size + imported <= cap, counterexample=True)

# Generations abstract distinct immutable preference instances. Assume serialized
# completions, an initially synchronized cache, and no external writer.
request, current, durable, visible, prior = Ints("request current durable visible prior")
first_ok, = Bools("firstCommitted")
cached = If(first_ok, prior, durable)
rollback = If(request == current, cached, visible)
check("preference-race", request <= current,
      And(Implies(request < current, rollback == visible),
          Implies(request == current, rollback == If(first_ok, prior, durable))))
check("failed-reread", And(current == request, Not(first_ok), prior == 1, durable == 0),
      If(request == current, prior, visible) == rollback, counterexample=True)

# An import updates only theme, palette and tab. Navigation writes a whole row.
# 0 = theme, 1 = palette, 2 = tab. Any other column stays local.
local = Array("localPreferences", IntSort(), IntSort())
incoming = Array("importPreferences", IntSort(), IntSort())
restore, import_ok = Bools("restore importCommitted")
field, new_tab = Ints("field newTab")
merged = Store(Store(Store(local, 0, incoming[0]), 1, incoming[1]), 2, incoming[2])
published = If(And(restore, import_ok), merged, local)
navigated = Store(published, 2, new_tab)
stale = Store(local, 2, new_tab)
check("import-stale-tab", And(restore, import_ok, local[2] != new_tab),
      stale[1] == published[1], counterexample=True)
check("import-before-tab", True,
      navigated[field] == If(field == 2, new_tab,
          If(And(restore, import_ok, Or(field == 0, field == 1)), incoming[field], local[field])))

# Dock geometry in logical pixels. Ignore raster rounding, use safe-area width.
width = Real("safeWidth")
slot = (If(width > 448, 448, width) - 32 - 10 - 56 - 8) / 4
check("dock-target", width >= 298, slot >= 48)
check("dock-narrow", width == 297, slot >= 48, counterexample=True)
insets = If(width >= 298, 32, If(width >= 266, width - 266, 0))
adaptive_slot = (If(width > 448, 448, width) - insets - 10 - 56 - 8) / 4
check("dock-adaptive", width >= 266,
      And(adaptive_slot >= 48, Implies(width >= 298, adaptive_slot == slot)))
u = Real("dragInSlots")
drop = ToInt(If(u < 0.5, 0, If(u > 3.5, 3, u - 0.5)) + 0.5)
check("dock-selection", True,
      And(drop >= 0, drop < 4, Implies(And(u >= 0, u < 4), drop == ToInt(u))))
