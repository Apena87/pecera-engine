# Results

All runs on la-pecera (i9-13900KF, RTX 4070 Ti 12 GB), 64k context unless stated, q4_0 KV cache, flash attention on, 8 threads, one slot. Raw output is in `pecera/results/`.

"Old build" is hridaya423 `inkling-fast` at 273fae8, the build the PC used before this project.

## Correction, 2026-11-23 evening

The first version of this file said the new build needs 0.9 GB less VRAM than the old one and that all experts fit on the GPU with a normal desktop. Both statements were wrong. The numbers came from `nvidia-smi`, which reports dedicated memory only. In those runs the card was full, so the reading stopped near 11.5 GB while the rest sat in shared system memory. `pecera\vram-probe.ps1` now reads the server process's dedicated and shared memory from the Windows GPU counters. Measured that way, the two builds need the same memory. The statement that the vision projector adds 0.56 GB was wrong for the same reason. It adds nothing.

## Memory and speed by file and placement

Server process memory after one 6.4k-token request, desktop holding 0.4 to 0.7 GB. Decode speed is at 6.4k depth in the same run.

| Build, file, expert blocks on CPU | Dedicated VRAM | Decode | Prefill, 6.4k prompt |
|---|---|---|---|
| Old build, mixB, 22-23 | 10,433 MiB | 65 t/s | 1,816 t/s |
| pecera, mixB, 22-23 | 10,515 MiB | 76 t/s | 1,417 t/s |
| pecera, mixB, none | 11,480 MiB | 81 t/s | 1,398 t/s |
| pecera, mixC, 22-23 | 11,055 MiB | 75 t/s | 1,399 t/s |
| pecera, mixC, 21-23 | 10,667 MiB | 72 t/s | 1,369 t/s |
| pecera, mixC, 20-23 | 10,281 MiB | 69 t/s | 1,239 t/s |

The card has 12,282 MiB. A config fits when its number plus the desktop's use stays under that. All experts on the GPU needs the desktop under about 600 MiB, which only happens with the PC locked or idle.

Short-context decode from `bench.ps1`, run back to back: old build 67 to 68 t/s, pecera 76 to 80 t/s with mixB in the same placement. An earlier all-GPU run measured 86 to 87 t/s and 2,064 t/s prefill while part of its memory was in shared RAM. Treat that as an upper reading, not as a usable mode.

Prefill is about 22% slower than the old build in every placement measured here. Roadmap item 2.

## Quant comparison

KL divergence against the Q8_0 file on 50 chunks of 512 tokens of wikitext-2 test, `llama-perplexity --kl-divergence`, old build's binary, blocks 22-23 on CPU. Q8_0 perplexity on this text: 6.914. The mixB value reproduces the 0.048 on its model card.

| File | Recipe for GPU-side experts | Size | Mean KLD | 99% KLD | Top token matches Q8_0 | PPL against Q8_0 |
|---|---|---|---|---|---|---|
| mixB | blocks 0-5 IQ2_S, loop core IQ3_XXS, 18-21 mixed | 10.29 GiB | 0.0471 ± 0.0009 | 0.423 | 91.11 ± 0.25% | +3.15% |
| mixC | all IQ3_XXS | 10.81 GiB | 0.0381 ± 0.0008 | 0.321 | 91.72 ± 0.24% | +2.06% |
| mixS | mixB with the loop core at IQ3_S | 10.84 GiB | 0.0424 ± 0.0010 | 0.415 | 91.92 ± 0.24% | +3.45% |

mixC is the better use of the extra half gigabyte: mean KLD drops 19%, the tail drops 24%, and the perplexity gap shrinks by a third. mixS improves the top-token match by a similar amount but leaves perplexity where it was. In all three files blocks 22-23 are IQ4_NL and non-expert tensors are Q6_K.

Speed is the same for all three in the same placement (78 to 80 t/s short context, 70 to 71 t/s at 6.4k depth in `bench.ps1`). mixC costs 540 MiB of VRAM, so it either needs a light desktop or one or two more expert blocks on the CPU, as in the table above.

Whether a KLD of 0.038 against 0.047 changes task results is not shown. The 40-question and 70-question tests cannot resolve a difference this small.

## CUDA kernel launches per token

| Build | Launches per token | GPU op time per token under the profiler |
|---|---|---|
| Old build | 3,029 | 40.3 ms |
| upstream + realugbun fused kernels | 1,565 | 24.4 ms |
| + fused top-k weight normalization | 1,373 | 22.7 ms |

Measured with 12 expert layers on the CPU, so the 36 loop-core visits are the only expert matmuls counted.

## Correctness and quality of the engine (mixB, same seed and questions as the earlier comparisons)

| Test | Old build | pecera | Run time, old | Run time, pecera |
|---|---|---|---|---|
| GSM8K, 40 questions | 39 | 40 | 394 s | 395 s (longer answers, 72 t/s against 63) |
| MMLU-Pro, 70 questions | 55 | 56 | 2,097 s | 1,703 s (70 t/s) |

A one-question difference on either test is inside run-to-run variation at temperature 1.0. The result is that scores held.

- Greedy completion text is identical before and after the top-k fusion.
- `pecera\run.bat` test launches: server up in 9 s, text answered, and the test image (text plus a red circle) read correctly in 2.5 s.
- Long-context item (40,331-token log, five questions) on this engine with mixC, four expert blocks on the CPU: 5 of 5, the same answers as mixB on the old build. The prompt was read at 1,156 t/s against 1,685 on the old build, and the answer was written at 58 t/s at that depth. Total 45 s against 33 s. The slower prefill is roadmap item 2.
- Terminal-Bench 2.0 pipeline check: Harbor's oracle agent solved 2 of 2 sample tasks, and Terminus 2 with this engine and mixC solved `fix-git` in 2 minutes 10 seconds over 15 model calls. The full 89-task run started 2026-11-23 20:41. Results will be added here.
- Not rerun on this engine yet: HumanEval, the quiz, contexts above 64k.

## What did not work on the first try

- Upstream plus realugbun alone could not start at 64k. The dense relative-position bias needs a 6.5 GB compute buffer. Upstream's compact bias (#32740) has no CUDA path yet. capybaraonchain's commit that computes the bias inside flash attention fixed it.
- Upstream master does not build with MSVC from VS 2026 because of one `constexpr` in `llama-quant.cpp`. Patched locally.
- A single download connection to Hugging Face ran at 2 MB/s. `bf16\pdl.py` pulls the file over 8 ranged connections and checks the SHA-256.

## Terminal-Bench 2.0, Hermes with the pecera harness (2026-11-23 to 2026-11-25)

Setup: Inkling-2-Mini mixC, blocks 20-23 experts on CPU, 64k context, q4_0 KV cache, thinking capped at 3,000 tokens,
vision off. Hermes Agent with the terminal-ops skills, the work protocol prompt and an audit session
(`pecera/hermes/`). One attempt per task. Harbor, Docker Desktop on Windows.

| | Passed | Score |
|---|---|---|
| Run 1 (`tb2-hermes-run1`), all 89 tasks | 43 | 48.3% |
| Retry of the 17 tasks whose run 1 result ended with an exception | 5 | |
| Combined (run 1, with run 1 exceptions replaced by the retry result) | 47 | 52.8% |

Read the combined score with these limits:
- Only tasks that ended with an exception were retried. Tasks that failed normally got one attempt. This favors the
  combined number a little against a clean single-attempt score.
- Tasks 1 to 46 (alphabetical, through make-mips-interpreter) ran before the hard time cap was added. Tasks 47 to 89 and
  the retry ran with it.
- large-scale-text-editing passed in run 1 despite a timeout and passed again in the retry. It counts once.
- One attempt per task. At 89 tasks the score could be off by about 10 points either way.

Retry results (17): passed cobol-modernization, crack-7z-hash, custom-memory-heap-crash, large-scale-text-editing,
mteb-retrieve. Failed caffe-cifar-10, chess-best-move, circuit-fibsqrt, dna-assembly, feal-differential-cryptanalysis,
feal-linear-cryptanalysis, gpt2-codegolf, make-doom-for-mips, make-mips-interpreter, mteb-leaderboard, qemu-alpine-ssh,
qemu-startup. None of the 17 ended with an exception the second time.

### Compared with other submissions

Field pass rate per task from Simon Willison's analysis of 27 Terminal-Bench 2.0 submissions (123 trials per task,
runs from 2025-11 to 2026-02; https://gist.github.com/simonw/3bff274abcbbbf8766e9437a542db248). The field averages
59.4% over all 89 tasks. For scale, in that data Terminus 2 with GLM-5 scored 54.0%, Kimi-k2.5 43.9%, DeepSeek-V3.2
39.8%, qwen3-coder-480b 27.5%, and the top entry (Droid, GPT-5.3-Codex) 77.3%. Those submissions mostly averaged five
attempts per task, so the comparison is rough.

| Field pass rate for the task | Tasks | Run 1 passed | Combined passed | Field average would pass |
|---|---|---|---|---|
| Under 25% | 19 | 0 | 1 | 2.5 |
| 25 to 60% | 20 | 5 | 5 | 9.2 |
| 60 to 80% | 22 | 14 | 14 | 15.8 |
| 80% and up | 28 | 24 | 27 | 25.2 |

The model matches or beats the field average on tasks most submissions solve and falls behind on the hard ones.
Passes the field rarely gets: mteb-retrieve (11%), tune-mjcf (54%), financial-document-processor (56%), overfull-hbox
(56%), sanitize-git-repo (57%), extract-elf (57%). The only task above 80% it failed after the retry:
merge-diff-arc-agi-task (88%).

Not yet separated: how much comes from the harness and how much from the model, and whether any of the score comes from
the tasks being in training data. Planned checks are in ROADMAP.md: a Terminus 2 run at the same settings, an
audit-off run on a subset, and the Terminal-Bench 2.1 revision of the 28 changed tasks.

### Harness bugs found during the run

1. Hermes's run budget is a soft limit. Sessions ran past it, 12 tasks hit the task's own time limit, and in most of
   them the audit session never started. Fixed by wrapping the session in coreutils `timeout` (commit 09323d10e).
   No time-limit failures in the 60 trials run after the fix.
2. qemu-alpine-ssh and qemu-startup use Debian bullseye images whose package index lists versions the mirror no longer
   serves (404). `apt-get` in the install step failed before the agent started. The prebuilt Hermes does not need those
   packages, so the failure is now logged and setup continues (commit 398b893c8).
3. mteb-leaderboard, mteb-retrieve and custom-memory-heap-crash hit Harbor's 10-minute container start limit, most
   likely while their large images downloaded. All three started on the retry once the images were cached. Pulling
   images before a run would avoid this. Not fixed yet.

## Upstream with PR #33063 against the current pecera build (2026-11-26)

Upstream llama.cpp merged its own Inkling work between 24 and 26 November: fused glue kernels (#33060), the fused top-k MoE norm (#32943), the indexed bias in the Inkling graph (#33053), and DSpark and DFlash2 drafting (#32218, #33073). PR #33063, still open, adds the CUDA path for that indexed bias. The test build is branch `test/pr33063`: the PR head plus only our padded-expert load, the MSVC fix and the `pecera` folder. Same model (mixC), same placement (blocks 20-23 on CPU), 64k context, q4_0 KV, run back to back.

| | Current pecera | Upstream + #33063 |
|---|---|---|
| Decode, short (two runs) | 70.1-71.4 t/s | 69.2-71.0 t/s |
| Decode at 6.4k depth | 64.6-65.3 t/s | 64.7-65.3 t/s |
| Prefill, 6.4k prompt | 1,249-1,281 t/s | 1,281-1,296 t/s |
| Server VRAM after load (dedicated / shared) | 10,099 / 154 MiB | 10,214 / 284 MiB |
| Mean KLD vs Q8_0 (50 x 512 wikitext-2) | 0.0379 | 0.0377 |
| 99% KLD | 0.322 | 0.306 |
| GSM8K, 40 questions | 40/40 earlier (mixB) | 40/40 |
| 40k-token long-context item | 5/5 | 5/5, the same five answers |

Speed and quality are the same within run-to-run noise. The upstream build uses about 115 MiB more dedicated VRAM. Greedy text is not byte-identical between the two (it splits after about 60 characters), as expected from different kernels with the same math. The fully-masked-row NaN fix in #33063 was not tested directly.

Result: once #33063 merges, the engine can drop the capybaraonchain bias patch and the realugbun and top-k commits and keep only the padded-expert load, the MSVC fix and our own files. That removes the patches that conflict on every rebase.

## DFlash2 drafting (2026-11-26)

Drafter: incoai/Inkling-2-Mini-DFlash2 (0.5B, Apache-2.0), as the Q8_0 GGUF from maternion/Inkling-2-Mini-DFlash2-GGUF (revision 51ca9ca, SHA-256 checked), on the upstream + #33063 test build, which includes upstream's Inkling DFlash2 support (#33073).

**The community GGUF does not work on upstream as published.** With it, draft acceptance was 1 in 1,358. Upstream applies the target's embedding norm to the draft's input only when the draft GGUF carries `token_embd_norm.weight`, which upstream's converter copies from the target. The community file was made for a patched build that applied the norm at runtime, so it lacks the tensor. `pecera/draft/draft_add_embed_norm.py` copies the tensor from the target GGUF into the draft and checks that every other tensor and key is unchanged. With it, acceptance is about 50% on plain text.

**Memory.** The drafter needs about 0.5 GB. With blocks 20-23 on the CPU the first request ran out of GPU memory. All results below use blocks 19-23 on the CPU (11.75 GB used with the drafter, 10.34 GB without).

| Request (blocks 19-23 on CPU) | No draft | Draft, n-max 7 | Acceptance, mean accepted length |
|---|---|---|---|
| Plain completion, temperature 0 | 65-67 t/s | 87-91 t/s | 51%, 4.5 |
| Chat, short prompt, code question, temperature 0 | 64.0 t/s | 78.9 t/s | 49% |
| Chat, 9.6k prompt, explanation, temperature 0 | 63.7 t/s | 53.9 t/s | 28%, 2.9 |
| Chat at 6.4k depth, temperature 1.0 (daily settings) | 62 t/s | 41-42 t/s | 17%, 2.2 |
| Same, `--spec-draft-sampling probabilistic` | 62 t/s | 31-33 t/s | 22-26%, 2.5-2.8 |
| Same, n-max 3 | 62 t/s | 49-50 t/s | 26-27%, 1.8 |
| `--spec-draft-p-min 0.5` | | slower in every case | |

On this rig one verification step costs about 3.5 single-token steps, because the 8 drafted tokens together touch most experts in the five blocks on the CPU. Drafting therefore pays only above a mean accepted length of about 3.5: plain completion and short code answers gain 23-35%; long-context answers and sampled chat at temperature 1.0 get slower. Not enabled in the daily launcher. Greedy text with drafting was not byte-identical to greedy text without it after the first 60 characters, which matches the batched-versus-single kernel difference seen between builds; it was not investigated further.

## Roadmap item 1: quality check, new base (`next`) vs the current build (2026-11-27)

mixC, blocks 20-23 on the CPU, 64k, q4_0 KV, same seed and 4000-token thinking cap. HumanEval graded inside a throwaway Docker container with no network (`pecera\quality\he_grade_in_container.py`). The quiz was graded by reading the answers.

| Test | next | current build |
|---|---|---|
| HumanEval 40 | 37 | 37 |
| Quiz 26 | 25 | 25 |
| Long-context item (40k tokens) | 5/5 | 5/5 (earlier run) |
| MMLU-Pro 70 | 54 | 55 |

- HumanEval: both fail 38 and 50 (decode functions that need the encoder from the prompt, which the answer left out). Each build fails one more: 93 on next, 120 on the current build.
- Quiz: both fail H1 by summarizing a paper that does not exist. On T3 the current build also made an unneeded search_docs call next to the right run_sql call.
- The decode rate during the evals (57-61 vs 66 t/s) is not comparable, because the quantizer for item 3 was using every CPU core while next was being evaluated.

Verdict: no quality difference between the two builds.

## Roadmap item 6: agent-loop cache settings (2026-11-27)

Three recorded Hermes sessions (89 requests) replayed on next, daily settings (`pecera\cache\replay.py`).

| Setting | Tokens processed | Tokens reused | Prompt time |
|---|---|---|---|
| defaults (32 checkpoints, min step 8192, cache-ram 8192) | 63,210 | 1,149,965 | 67.9 s |
| --checkpoint-min-step 1024 | 63,210 | 1,149,965 | 67.3 s |
| --checkpoint-min-step 0 | 65,536 | 1,147,639 | 68.3 s |
| --cache-ram 0 | 63,210 | 1,149,965 | 66.6 s |
| --ctx-checkpoints 0 | 65,536 | 1,147,639 | 61.7 s |

The processed tokens are about what each turn adds, so the server already reuses the whole prefix. Defaults stay.

## Roadmap item 3: dense weights below Q6_K (2026-11-26)

Same experts as mixC, only the non-expert tensors and the output head change. KLD against Q8_0 (50 x 512 wikitext-2), speed from one bench.ps1 pass at 64k with blocks 20-23 on the CPU.

| File | GiB | KLD | Same top | short decode | 6.4k chat decode | VRAM after |
|---|---|---|---|---|---|---|
| mixC (Q6_K) | 10.81 | 0.0377 | 91.7% | 67.6 | 63.7 | 11,720 |
| mixC-d5 (Q5_K_M) | 10.74 | 0.0385 | 91.8% | 69.6 | 66.3 | 11,773 |
| mixC-d4 (Q4_K_M) | 10.66 | 0.0417 | 91.4% | 71.9 | 65.4 | 11,459 |
| mixC-d4o5 (Q4_K_M, Q5_K head) | 10.61 | 0.0420 | 91.3% | 71.3 | 65.4 | 11,422 |

One pass each, so the speed differences are small and not confirmed.

## ISTA-DASLab GSQ-RCO IQ3_S vs mixC (2026-11-28)

File from ISTA-DASLab/Inkling-2-Mini-GSQ-RCO-GGUF (revision f0da109, 10.64 GiB, sha256 checked). Current build, KLD against the Q8_0 reference (50 x 512 wikitext-2), speed from bench.ps1 at 128k.

| File | KLD | Same top | short decode | 6.4k chat decode | prefill | VRAM after |
|---|---|---|---|---|---|---|
| mixC, blocks 20-23 on CPU, 64k | 0.0377 | 91.7% | 67.6 | 63.7 | 1,288 | 11,720 |
| GSQ IQ3_S, blocks 21-22 on CPU | | | 48.6 | 24.4 | 473 | 11,953 (spills) |
| GSQ IQ3_S, blocks 20-22 on CPU | | | 61.8 | 42.2 | 1,024 | 11,867 (spills) |
| GSQ IQ3_S, blocks 20-23 on CPU | 0.0412 | 91.4% | 68.9 | 64.5 | 1,363 | 11,838 |

On our engine the GSQ file is no faster than mixC at the same placement and is slightly further from Q8_0 on wikitext. ISTA reports 99.2% of the base model's task average on AIME25, GPQA-Diamond and LiveCodeBench v6, which KLD does not measure. The 109.6 t/s in carteakey's post comes from PolyStrata's dynamic expert cache and DFlash2, not from the file. mixC stays the default.

## PolyStrata (carteakey/polystrata-lean fd9486a) in WSL2, GSQ-RCO IQ3_S + DFlash2 (2026-11-28)

Ubuntu 24.04 in WSL2 (22 GB, 16 threads), CUDA 12.5, strata-poly built for sm_89. Drafter: our DFlash2 GGUF with BF16 selector codebooks padded to 201,024 rows and dflash.vocab_size added (pecera\draft\draft_for_polystrata.py). Flags as in carteakey's post, 128k context. 2,326 of 3,072 experts in VRAM. Scripts in pecera\polystrata.

| Probe | PolyStrata | llama.cpp mixC (cpu5, 128k) |
|---|---|---|
| Greedy code, 1,500 tokens | 141-142 t/s | about 64 |
| Chat, temperature 1.0 | 96.9 t/s | 63.8 |
| Reply after an 8.7k prompt, temp 1.0 | 87.4 t/s | 58.0 (40k prompt) |
| Prefill (8.7k prompt) | about 2,380 t/s | about 930 |
| GSM8K 40 | 38 | 40 |

GSM8K answers used about 364 completion tokens on PolyStrata against 628 on llama.cpp, so the thinking is shorter by default. HumanEval 40 ran but is not graded yet: Docker Desktop failed to start after the WSL settings change.

After a reboot (2026-11-28 evening): HumanEval 40 graded in Docker: 39 (only HumanEval/93 fails; llama.cpp mixC: 37). GSM8K 40 with reasoning_effort high in the server config: 40/40 (593 tokens per answer). PolyStrata learns drafting costs per model and had switched DFlash2 off after the temperature-1.0 GSM8K run (greedy code fell to 37 t/s, 7 drafts in 1,500 tokens). With draft_costs false in the config it drafts again: greedy code 112-115 t/s at medium and high effort.

Hermes-sized prompts (2026-11-28 18:00): with the expert cache filling the card (2,680 experts, 11.9 of 12 GB), a 19k-token Hermes prompt read at 10-230 t/s and Hermes timed out. With --vram-reserve-mib 1536 (2,292 experts cached) a 20.9k-token prompt reads at 2,295 t/s (9 s), the next request reuses 20,899 of its tokens and starts in 0.8 s. Thinking streams as reasoning_content.

Hermes crash (2026-11-28 18:30): strata-poly segfaulted on every Hermes request (system prompt + 21 tools + user message, 19.3k tokens). Replays of the captured request: without tools OK, without the system prompt OK, short user message OK, drafter off still crashed. With --prompt-cache 0 (no mid-prompt checkpoints) the full request works, 7.7-8.2 s, drafter on. Cost: the repeated request reused 0 tokens, so each Hermes turn reads the whole prompt again (about 8 s at 19k).

Checkpoint crash fixed (2026-11-28 19:10). gdb on a RelWithDebInfo build: SIGSEGV in Engine::moe_rows (engine.cpp:6971) at layer 5, with expert id 128 (of 0-127) from the router, in a 2,032-row read call at position 16,400. The server asks for a checkpoint where the chat's last turn starts (16,400, after Hermes' system prompt and tools), which split the read into a 16-row call and a 2,032-row one. Workaround (pecera\polystrata\0001-align-turn-checkpoint.patch): that checkpoint goes on the multiple of --prompt-cache-every below it (16,384). Result: the captured Hermes request reads in 8.2 s, the repeat reuses 19,274 tokens and answers in 0.5 s. The underlying fault (uneven call after a short one) is not fixed and is worth reporting upstream.

Vision on PolyStrata (2026-11-28 20:05): setup --vision cpu built strata-vision and used the local mmproj-Inkling-2-Mini-BF16.gguf (no download); its vision section (CPU reader, 300 image tokens, 8 threads) added to our config. Test image read correctly (red circle, text KIWI 7341) in 3.0 s total. The captured 19k-token Hermes request with the image added: 10.2 s, no crash; the repeat reused 19,451 tokens (5.4 s). No VRAM cost.

Thinking loops (2026-11-28 22:10): no engine crashes, but PolyStrata gave each request a thinking budget sized from the free context (62,914 tokens, against 4,000 on llama.cpp), so loops ran until Hermes disconnected (last one: 4,761 tokens, 42 s, disconnect). Config now sets reasoning_budget_tokens 4000 and reasoning_loop_recovery recover.
