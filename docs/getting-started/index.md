# Getting started

Three short pages to take you from a clean machine to a running pipeline.

<div class="grid cards" markdown>

-   :material-package-down:{ .lg .middle } __Installation__

    ---

    Install everything with a single `pixi` command — docs and the full
    bioinformatics toolchain.

    [:octicons-arrow-right-24: Installation](installation.md)

-   :material-rocket-launch:{ .lg .middle } __Quickstart__

    ---

    Run the whole pipeline on the bundled test data in a few minutes.

    [:octicons-arrow-right-24: Quickstart](quickstart.md)

-   :material-lightbulb-on:{ .lg .middle } __Core concepts__

    ---

    Reads, amplicons, ASVs vs OTUs, denoising, chimeras, curation — explained.

    [:octicons-arrow-right-24: Core concepts](core-concepts.md)

</div>

## What you'll need

- A 64-bit Linux or macOS machine (Windows works via WSL2 for the pipeline tools).
- ~5 GB free disk for the toolchain environment.
- Paired-end (or single-end) demultiplexed FASTQ files — one pair per sample.
- The primer sequences used to generate your amplicons.

!!! info "Don't have data yet?"
    Every command in these docs can be run against the bundled
    [test dataset](../testing/test-data.md), so you can learn the pipeline
    before your sequencing run comes back.
