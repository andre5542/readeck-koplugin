# What this fork adds to the Readeck plugin

This is a fork of [viktomas/readeck.koplugin](https://github.com/viktomas/readeck.koplugin) at commit `55c1a7f` (September 23, 2026). That plugin is a fork of [iceyear/readeck.koplugin](https://github.com/iceyear/readeck.koplugin). The plugin is their work, under the [MIT License](../LICENSE), and the [README](../README.md) covers its setup and features.

[ereader-setup](https://github.com/andre5542/ereader-setup/blob/main/docs/readeck.md) uses this fork on a Kindle, with an Xteink X3 that reads the same articles.

## Reading position

A closed article now opens where another reader left it. Before, a sync said "KOReader progress updated", but in page view the article still opened on page 1. The plugin goes to the synced place once, so it never undoes the pages that you turn after that.

If the article is open during a sync, the plugin now shows the page that holds the synced place. Before, 60% of a six-page article went to page 3, which ends at 50%. Now it goes to page 4.

Both need `Settings > Article actions > Sync reading progress to Readeck (beta)`. Progress still only moves forward, and scroll view works as before.

![Before and after, with a made-up article](images/open-at-synced-place.png)

This was tested in KOReader 2026.07.1 for Linux with Readeck 0.23.6, but not on a Kindle.

## Links that you add offline

A link now stays in the queue until Readeck takes it. Before, a sync emptied the queue even if the server did not answer, and the links were lost. If Readeck refuses a link as invalid, a message names it and it leaves the queue.
