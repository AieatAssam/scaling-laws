# Scaling Laws 0.6 gameplay review

## What a player should understand

A fresh run starts with 38 cash. The first laptop costs 20 and the next costs 23. At 0.5 cash per second the wait drops from 46 seconds to 10. Layer resets still start with 20. Showing that wait, the output gain and the room powering on makes the first purchase legible. The goal rail now withholds alignment goals until the slider is usable.

![First laptop and the next purchase target](screenshots/07-first-laptop.png)

The purchase rail shows the share of the next price covered by cash. A logarithmic score still ranks distant goals internally. Bulk buying appears at five laptops or after funding.

Cash buys equipment and upgrades. Compute is a stock for training, while the production rate also generates cash. Spending the stock leaves that rate intact. The two resources give players a reason to expand and a reason to return to training. Equity buys staff after funding. No additional currency is needed for lab focus.

At 24 laptops, buying the 25th raises base output from 24 to 50. The next unit is worth 26 units of output. The auto-buyer now accounts for this jump. Each row previews its own gain, excluding spillovers to other tiers from synergy upgrades. A wait estimate assumes constant income and no intervening purchases.

After funding, cash focus speeds up purchases. Compute focus supplies more training stock and increases the income derived from production. The choice lasts through model releases. The simulator performed roughly ten thousand funding resets per ending, so tying a manual decision to each automated reset would make it hard to keep the benefit active.

## Pacing evidence

Godot 4.7.2, scripted active play, seed 1, aligned ending, 336-hour limit. All three paths passed the existing pacing checks. These are simulated game hours and days. They do not predict retention or the experience of a player checking in a few times a day.

| Focus | First funding | First model | First paradigm | First singularity | Ending |
| --- | ---: | ---: | ---: | ---: | ---: |
| None | 26 min | 3.83 h | 26.38 h | 105.63 h | 11.68 d |
| Cash +20% | 26 min | 3.38 h | 25.28 h | 86.03 h | 11.65 d |
| Compute +10% | 26 min | 3.32 h | 24.52 h | 89.42 h | 11.53 d |

These times use the highlighted payout of two. A first Funding Round for one Equity becomes possible around minute 21. With the faster start, +25% cash reached Paradigm Shift in 21.67 hours, below the 24-hour target. At +20% the cash path reaches Singularity first, while compute reaches the first model slightly sooner. The ending times are close enough that more seeds and human playtests are needed to compare the choices.

Players see Fine-tune first at 100 compute, Standard at 200 and Frontier at 400. The previous shared minimum spend made the all-in option available first. The AGI race now waits for the first Paradigm Shift so its timers and decisions are visible when it starts.

The unfocused simulation picked Fine-tune 20,882 times, Standard 1,500 times and Frontier 2,525 times. Fine-tune is the recurring cash action once beating the record becomes unlikely. That frequency is a reason to watch for repetitive tapping before automation in device playtests.

Reproduce with `godot --headless -s tools/simulate.gd -- --hours=336 --seed=1 --ending=aligned`. Append `--focus=cash` or `--focus=compute` to reselect that bonus throughout the run.

## Repetition before automation

[Training queue on a small phone](screenshots/08-training-batch.png)

After funding, the player can start one Fine-tune or schedule three. The queue lives in the active training record so it survives a save and clears on reset. Each start checks the current wallet and pays its own costs. Stopping the queue leaves the active job intact. Auto-train takes over once purchased.

Adding `--batches` to the no-focus simulation reduced manual training starts in the first 24 simulated hours from 2,093 to 902, a 57% reduction. Another 1,224 runs started from the queue. These are scripted actions under continuous play, not observed taps. Funding arrived at 0.44 hours, the first model at 3.81 hours, Paradigm Shift at 25.28 hours, Singularity at 100.55 hours and the ending at 11.53 days. All pacing checks passed.

Four runs reduced manual starts to 734 but missed the repeat earnings target in a later Paradigm cycle. Five reduced starts to 683 but brought the first Paradigm Shift forward to 22.78 hours and also missed a later earnings target. Recheck across more seeds before changing the batch size.

## Questions for device playtests

Watch a first-time player without prompting. Can they explain why cash keeps rising after training, find a lower-risk run, and say what survives funding? Check whether they wait through the first 10 seconds and whether they notice the doubling selector. Repeat with a returning player after a night offline. A scripted optimal run cannot answer these questions.
