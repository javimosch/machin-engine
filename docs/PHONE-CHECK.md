# How fast is a web build on a phone: `eng phone`

    ./build-eng.sh
    ./eng phone BUILD --places FILE [--config FILE] [--limit MS --factor N] [--judge card|queued] [--only a,b]

BUILD is a folder or a zip with an `index.html`. The check serves it on the measuring machine, opens it headless as a phone (844x390, pixel ratio 3, touch) and times pictures at chosen places, twice: at the **smallest** picture the page can go down to, and at its **own** setting. It answers in JSON. Exit 0: measured, and within the limit if one was given. 90: a place is over the limit. 95: the machine stayed busy. 105: could not measure.

**The phone figure is an estimate.** No real phone is in the loop. It is `card time x factor + the page's own code x 2`, and there is no default factor: the factor is how much slower your phone's chip is than the measuring card, and only a figure read on a real phone can confirm it. Without `--factor` you get the measured times only.

## Two readings a place
- `card_ms`: the graphics card's own timer. It can also count time the card waits for the page between passes, so it reads high.
- `queued_ms`: the picture queued behind a long job of known length, so the card never waits; what the pair takes longer than the job alone. `queued_check_ms` is the same reading for a job of known cost: if it is far from the yardstick's time, do not trust the column.

Both are given, as `phone_card_ms` and `phone_queued_ms`. `--judge` says which one decides (default `card`, the stricter).

A yardstick (fixed work) runs before and after. If it moved by more than `--moved` percent (15), the card changed speed during the run and the run is refused. A config's `yard_ref` (the yardstick on the idle card) lowers the factor when the card is slower than that.

## The measuring machine
Nothing about it is in this repo. A config file (`--config`, or `ENG_PHONE_CONFIG`) names it; without one the check runs here.

    {"host":"my-test-pc","dir":"D:\\work","shell":"windows","node":"node","browser":"",
     "take":"my-queue take phone","release":"my-queue free phone","factor":20,"yard_ref":1.3}

`host` is an ssh name; `dir` a folder there (each run makes its own subfolder and removes it); `shell` is `windows` or `posix`. On Windows the run is a scheduled task of the logged-on user, which is what gets the graphics card. `take` and `release` are commands run here around the measurement, for a machine that others share. `lock` is the file `eng phone` runs queue behind (`--wait` seconds, 3600), by default `~/.cache/eng/phone.lock`.

**Lock order.** `eng` takes `lock` first and runs `take` while holding it, so `lock` must be `eng`'s own. Never point it at a lock that other users of the machine take after their turn in that queue: you would hold it while waiting for them.

## A places file
How the check drives one page: `tools/phone/example/places.mjs`. `inject` is appended to the served copy of the page's module (`module`, default `app.js`) and must set `window.__phone = { draw, gl }` (`draw` draws exactly one picture without time moving on; `floor(scale)` and `tier()` are optional). `ready` is an expression that becomes true, `places()` lists `{name, go}`. It is a program that runs on your machine and in the page: use your own.

A run has 9 minutes; cut long lists with `--only`. Not covered: heat, memory, shader build time on a phone, tile-based chips.

`--allow-software` draws with no graphics card: it shows that a places file and a build work, and gives no verdict and no phone figure. Test: `tests/phone.sh`.
