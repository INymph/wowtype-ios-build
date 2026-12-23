//! Build the memory-mappable lexicon sidecar used by the iOS keyboard.
//! Run this on the machine that will ship the resource (same endianness).

use std::path::Path;

fn main() -> anyhow::Result<()> {
    let input = std::env::args()
        .nth(1)
        .ok_or_else(|| anyhow::anyhow!("usage: wowtype-cache LEXICON.tsv"))?;
    let source = Path::new(&input);
    if !source.is_file() {
        anyhow::bail!("lexicon does not exist: {}", source.display());
    }
    let lexicon = wowtype_core::lexicon::MemoryLexicon::from_tsv_path_cached(source)?;
    let cache = source.with_extension("tsv.wcache");
    if !cache.is_file() {
        anyhow::bail!("cache sidecar was not written: {}", cache.display());
    }
    let bytes = cache.metadata()?.len();
    println!(
        "wowtype-cache: lexicon loaded ({} bytes in memory), sidecar {} ({} bytes)",
        std::mem::size_of_val(&lexicon),
        cache.display(),
        bytes
    );
    Ok(())
}
