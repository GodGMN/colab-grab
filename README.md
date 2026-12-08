# colab-grab

Wait for a free Google Colab GPU from the terminal.

When Colab has no capacity, `colab new --gpu L4` fails with HTTP 503 and the [official Colab CLI](https://github.com/googlecolab/google-colab-cli) tells you to wait and retry. `colab-grab` does the waiting: it keeps calling `colab new` at a polite interval until one of the GPUs you asked for is assigned.

It is a small bash script on top of the official CLI. No browser automation, no extra accounts, nothing that hides from Colab.

## Install

You need the `colab` CLI installed and signed in.

```sh
curl -fsSL https://raw.githubusercontent.com/GodGMN/colab-grab/main/colab-grab -o ~/.local/bin/colab-grab
chmod +x ~/.local/bin/colab-grab
```

## Use

```sh
colab-grab -s my-job --gpu L4                        # wait for an L4
colab-grab -s my-job --gpu L4,G4 --max-wait 2h       # whichever comes first, in that order
colab ssh -s my-job -- nvidia-smi                    # then use the session as usual
```

| Option | Default | |
|---|---|---|
| `-s`, `--session` | required | session name passed to `colab new` |
| `--gpu` | required | `T4`, `L4`, `G4`, `H100`, `A100`, comma separated, in order of preference |
| `--every` | `90` | seconds between rounds, plus up to 50% random jitter; never below 60 |
| `--max-wait` | `3h` | give up after `30m`, `2h`, `5400s`… |
| `--high-mem` | off | passed through to `colab new` |

Each round tries every GPU in the list once. What happens on each answer:

| Colab answers | colab-grab |
|---|---|
| session created | prints `GRABBED <GPU>`, exits 0 |
| 502 / 503 / 504 (no capacity) | tries again next round |
| 400 (no quota for that GPU) | drops that GPU from the list |
| anything else | prints the error, exits 1 |

Exit 2 means every GPU in the list got a 400. Exit 3 means `--max-wait` ran out.

The session bills from the moment it is created, so have your job ready before you start waiting, and `colab stop -s <name>` when you are done.

## Be nice to the service

Colab's [terms](https://research.google.com/colaboratory/tos_v6.html) and [FAQ](https://research.google.com/colaboratory/faq.html) forbid abusive use and using several accounts to get around limits. The 60 second floor and the jitter are there on purpose. Don't lower them, and don't run several copies for the same job.

## Tests

```sh
bash tests/run.sh
```

The tests run against a fake `colab`, so they need no account and spend nothing.

## License

MIT
