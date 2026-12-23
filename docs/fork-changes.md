# What this fork adds to the Readeck plugin

This is a fork of [viktomas/readeck.koplugin](https://github.com/viktomas/readeck.koplugin)
at commit `55c1a7f` (September 23, 2026), which is itself a fork of
[iceyear/readeck.koplugin](https://github.com/iceyear/readeck.koplugin). The
plugin is their work, under the [MIT License](../LICENSE). The
[README](../README.md) covers set-up and features.

It is used with the setup in
[ereader-setup](https://github.com/andre5542/ereader-setup/blob/main/docs/readeck.md),
where the same articles are also read on an Xteink X3.

## Reading position

- **A closed article opens where another reader left it.** Before, a sync said
  "KOReader progress updated", but in page view the article still opened on page
  1: KOReader reads the stored percentage, then goes back to the start. The
  plugin now goes to the place itself when the article opens. It does so once
  for each synced position, so it never undoes pages turned afterwards.
- **The page is the one that holds the synced place.** Before, with the article
  open during a sync, 60% of a six-page article went to page 3, which ends at
  50%. It now goes to page 4.

Both need `Settings > Article actions > Sync reading progress to Readeck (beta)`.
Progress still only moves forward. In scroll view nothing changes.

![Before and after, with a made-up article](images/open-at-synced-place.png)

Tested in KOReader 2026.07.1 for Linux against Readeck 0.23.6, not yet on a
Kindle.
