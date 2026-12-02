//! Texture copies checked before they are recorded (Pelican).
//!
//! A `CopyTextureRegion` that D3D12 refuses (a subresource the texture does not have, a footprint larger than the
//! level it goes into, an offset or row pitch off its alignment) is not refused at the call: the list remembers it,
//! and `Close` fails with E_INVALIDARG ("a host command list did not close"), which ends the game. Upstream fixed
//! several such copies one by one (twins' levels, held copies' edges); on a 6-core PC with the texture pass given
//! more time a frame (`VICTORY_TEXSPK_PASS_MS=16`) about 4 runs in 10 ended so within minutes, and about 1 in 20
//! without it. [`copy`] records a copy only when it fits, and says once per place and kind which one did not:
//! a texture level left as it was for a moment, instead of the game ended.
//! `VICTORY_COPY_CHECK=0` records every copy as before.
use std::sync::atomic::{AtomicU64, Ordering};
use windows::Win32::Graphics::Direct3D12::*;

fn on() -> bool {
    static ON: std::sync::OnceLock<bool> = std::sync::OnceLock::new();
    *ON.get_or_init(|| std::env::var_os("VICTORY_COPY_CHECK").is_none_or(|v| v != "0"))
}

/// Copies left out since the start, and copies checked.
static LEFT_OUT: AtomicU64 = AtomicU64::new(0);
static CHECKED: AtomicU64 = AtomicU64::new(0);

/// The layout D3D12 gives subresource `sub` of `res`: its footprint, or None when the texture has no such
/// subresource (the total comes back as u64::MAX).
fn layout(res: &ID3D12Resource, sub: u32) -> Option<D3D12_PLACED_SUBRESOURCE_FOOTPRINT> {
    let host = crate::host::host()?;
    // SAFETY: a live resource; plain queries into locals.
    let desc = unsafe { res.GetDesc() };
    if desc.Dimension == D3D12_RESOURCE_DIMENSION_BUFFER {
        return None;
    }
    let mut fp = D3D12_PLACED_SUBRESOURCE_FOOTPRINT::default();
    let mut total = 0u64;
    // SAFETY: as above.
    unsafe { host.device.GetCopyableFootprints(&desc, sub, 1, 0, Some(&mut fp), None, None, Some(&mut total)) };
    (total != u64::MAX).then_some(fp)
}

fn resource(loc: &D3D12_TEXTURE_COPY_LOCATION) -> Option<&ID3D12Resource> {
    loc.pResource.as_ref()
}

/// Why `from` cannot be copied whole into `to` at (0, 0, 0), or None when it can (or cannot be told).
fn refusal(to: &D3D12_TEXTURE_COPY_LOCATION, from: &D3D12_TEXTURE_COPY_LOCATION) -> Option<String> {
    if to.Type != D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX {
        return None;
    }
    let dest_res = resource(to)?;
    // SAFETY: the union member the type names.
    let sub = unsafe { to.Anonymous.SubresourceIndex };
    let Some(dest) = layout(dest_res, sub) else {
        // SAFETY: a live resource.
        let d = unsafe { dest_res.GetDesc() };
        return Some(format!(
            "subresource {sub} of a {}x{}x{} texture with {} levels (format {}) that has no such subresource",
            d.Width, d.Height, d.DepthOrArraySize, d.MipLevels, d.Format.0
        ));
    };
    let d = dest.Footprint;
    let s = match from.Type {
        D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT => {
            // SAFETY: the union member the type names.
            let p = unsafe { from.Anonymous.PlacedFootprint };
            if p.Offset % u64::from(D3D12_TEXTURE_DATA_PLACEMENT_ALIGNMENT) != 0 {
                return Some(format!("a source offset {:#x} off the 512-byte alignment", p.Offset));
            }
            if p.Footprint.RowPitch % D3D12_TEXTURE_DATA_PITCH_ALIGNMENT != 0 {
                return Some(format!("a source row pitch {} off the 256-byte alignment", p.Footprint.RowPitch));
            }
            // (No size test against the buffer: a block-compressed level has a quarter as many rows as texels, and
            // a size test that missed that left good copies out; an oversized copy does not fail Close anyway.)
            p.Footprint
        }
        D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX => {
            let src_res = resource(from)?;
            // SAFETY: the union member the type names.
            let ssub = unsafe { from.Anonymous.SubresourceIndex };
            match layout(src_res, ssub) {
                Some(l) => l.Footprint,
                None => return Some(format!("source subresource {ssub} that its texture does not have")),
            }
        }
        _ => return None,
    };
    if s.Width > d.Width || s.Height > d.Height || s.Depth > d.Depth {
        return Some(format!(
            "{}x{}x{} into subresource {sub} of {}x{}x{} (format {} into {})",
            s.Width, s.Height, s.Depth, d.Width, d.Height, d.Depth, s.Format.0, d.Format.0
        ));
    }
    None
}

/// Records `CopyTextureRegion(to, 0, 0, 0, from, None)` into `list` when D3D12 would take it; otherwise leaves it
/// out and says so (the first five of each `place`, then every thousandth).
pub(crate) fn copy(
    list: &ID3D12GraphicsCommandList,
    to: &D3D12_TEXTURE_COPY_LOCATION,
    from: &D3D12_TEXTURE_COPY_LOCATION,
    place: &'static str,
) {
    if on() {
        CHECKED.fetch_add(1, Ordering::Relaxed);
        if let Some(why) = refusal(to, from) {
            let n = LEFT_OUT.fetch_add(1, Ordering::Relaxed) + 1;
            if n <= 5 || n.is_multiple_of(1000) {
                tracing::warn!(
                    place,
                    left_out = n,
                    checked = CHECKED.load(Ordering::Relaxed),
                    "a texture copy D3D12 would refuse was left out (it would end the list: 'did not close'): {why}"
                );
            }
            return;
        }
    }
    // SAFETY: an open list; both locations name live resources (the caller's promise, as before).
    unsafe { list.CopyTextureRegion(to, 0, 0, 0, from, None) };
}

/// The width, height and depth `loc` covers as a copy's source or destination: a placed footprint's, or the subresource's
/// (its footprint, block-aligned as D3D12 takes it). None: no such subresource, or nothing to tell.
fn extent(loc: &D3D12_TEXTURE_COPY_LOCATION) -> Result<Option<[u32; 3]>, String> {
    match loc.Type {
        D3D12_TEXTURE_COPY_TYPE_PLACED_FOOTPRINT => {
            // SAFETY: the union member the type names.
            let f = unsafe { loc.Anonymous.PlacedFootprint }.Footprint;
            Ok(Some([f.Width, f.Height, f.Depth]))
        }
        D3D12_TEXTURE_COPY_TYPE_SUBRESOURCE_INDEX => {
            let Some(res) = resource(loc) else { return Ok(None) };
            // SAFETY: the union member the type names.
            let sub = unsafe { loc.Anonymous.SubresourceIndex };
            match layout(res, sub) {
                Some(l) => Ok(Some([l.Footprint.Width, l.Footprint.Height, l.Footprint.Depth])),
                None => {
                    // SAFETY: a live resource.
                    let d = unsafe { res.GetDesc() };
                    if d.Dimension == D3D12_RESOURCE_DIMENSION_BUFFER {
                        return Ok(None);
                    }
                    Err(format!(
                        "subresource {sub} of a {}x{}x{} texture with {} levels (format {}) that has no such subresource",
                        d.Width, d.Height, d.DepthOrArraySize, d.MipLevels, d.Format.0
                    ))
                }
            }
        }
        _ => Ok(None),
    }
}

/// Why `CopyTextureRegion(to, x, y, z, from, area)` would be refused: a region past the destination or the source.
fn region_refusal(
    to: &D3D12_TEXTURE_COPY_LOCATION,
    [x, y, z]: [u32; 3],
    from: &D3D12_TEXTURE_COPY_LOCATION,
    area: Option<&D3D12_BOX>,
) -> Option<String> {
    let dest = match extent(to) { Ok(Some(e)) => e, Ok(None) => return None, Err(why) => return Some(why) };
    let src = match extent(from) { Ok(Some(e)) => e, Ok(None) => return None, Err(why) => return Some(format!("source {why}")) };
    // Whole 4x4 blocks: a block-compressed level smaller than a block takes a whole block (lenient for others).
    let up = |e: [u32; 3]| [e[0].next_multiple_of(4), e[1].next_multiple_of(4), e[2]];
    let (dest, src) = (up(dest), up(src));
    let size = match area {
        Some(b) => {
            if b.right <= b.left || b.bottom <= b.top || b.back <= b.front {
                return Some(format!("an empty box {b:?}"));
            }
            if b.right > src[0] || b.bottom > src[1] || b.back > src[2] {
                return Some(format!("a box {b:?} past its {}x{}x{} source", src[0], src[1], src[2]));
            }
            [b.right - b.left, b.bottom - b.top, b.back - b.front]
        }
        None => src,
    };
    let end = [u64::from(x) + u64::from(size[0]), u64::from(y) + u64::from(size[1]), u64::from(z) + u64::from(size[2])];
    if end[0] > u64::from(dest[0]) || end[1] > u64::from(dest[1]) || end[2] > u64::from(dest[2]) {
        return Some(format!(
            "a {}x{}x{} region at {x},{y},{z} past its {}x{}x{} destination",
            size[0], size[1], size[2], dest[0], dest[1], dest[2]
        ));
    }
    None
}

/// [`copy`] with the destination offset and source box of the title's own copies: records
/// `CopyTextureRegion(to, x, y, z, from, area)` when D3D12 would take it, otherwise leaves it out and says so.
pub(crate) fn copy_region(
    list: &ID3D12GraphicsCommandList,
    to: *const D3D12_TEXTURE_COPY_LOCATION,
    at: [u32; 3],
    from: *const D3D12_TEXTURE_COPY_LOCATION,
    area: Option<*const D3D12_BOX>,
    place: &'static str,
) {
    if on() {
        CHECKED.fetch_add(1, Ordering::Relaxed);
        // SAFETY: the caller's locations and box, alive for the call.
        let why = unsafe { region_refusal(&*to, at, &*from, area.and_then(|b| b.as_ref())) };
        if let Some(why) = why {
            let n = LEFT_OUT.fetch_add(1, Ordering::Relaxed) + 1;
            if n <= 5 || n.is_multiple_of(1000) {
                tracing::warn!(
                    place,
                    left_out = n,
                    checked = CHECKED.load(Ordering::Relaxed),
                    "a texture copy D3D12 would refuse was left out (it would end the list: 'did not close'): {why}"
                );
            }
            return;
        }
    }
    // SAFETY: an open list; the caller's locations name live resources (as before).
    unsafe { list.CopyTextureRegion(to, at[0], at[1], at[2], from, area) };
}
